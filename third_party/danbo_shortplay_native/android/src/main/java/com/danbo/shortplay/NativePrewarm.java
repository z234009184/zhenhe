package com.danbo.shortplay;
import android.net.*;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import com.example.shortplay.CryptoNative;
import com.example.shortplay.HttpBridge;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.*;
import java.util.*;
import java.util.concurrent.*;
/** 单个预热执行器；控制队列可取消其独立 HTTP 所有者，不与播放/下载共用 URL key。 */
final class NativePrewarm implements MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
 private final MethodChannel channel;
 private final EventChannel events;
 private final ExecutorService worker=Executors.newSingleThreadExecutor();
 private final Handler main=new Handler(Looper.getMainLooper());
 private final ConnectivityManager connectivity;
 private ConnectivityManager.NetworkCallback callback;
 private EventChannel.EventSink sink;
 private Task task;
 private volatile boolean detached;
 private static final class Task {
  final String id,url,key,mode; HttpBridge.Owner owner;boolean cancelled;
  Task(String i,String u,String k,String m){id=i;url=u;key=k;mode=m;}
  synchronized void cancel(){cancelled=true;if(owner!=null)owner.cancel();}
  boolean run(){
   boolean success=false,closed=false;
   try {
    CryptoNative.ensureInit();
    synchronized(this){if(cancelled)return false;owner=HttpBridge.register(url);}
    int status=mode.equals("header")?CryptoNative.nativePrewarmHeaderOnly(url,key):mode.equals("seed")?CryptoNative.nativePrewarmSeedMdat(url):CryptoNative.nativePrewarm(url,key);
    synchronized(this){success=status==0&&!cancelled;}
   }catch(Exception|LinkageError e){success=false;}
   finally {synchronized(this){if(owner!=null){owner.cancel();try{owner.awaitClosed();HttpBridge.unregister(url,owner);owner=null;closed=true;}catch(Exception ignored){}}else closed=true;}}
   return success&&closed;
  }
 }
 NativePrewarm(FlutterPlugin.FlutterPluginBinding binding){
  connectivity=(ConnectivityManager)binding.getApplicationContext().getSystemService(Context.CONNECTIVITY_SERVICE);
  channel=new MethodChannel(binding.getBinaryMessenger(),"danbo/shortplay_prewarm",StandardMethodCodec.INSTANCE,binding.getBinaryMessenger().makeBackgroundTaskQueue());channel.setMethodCallHandler(this);
  events=new EventChannel(binding.getBinaryMessenger(),"danbo/shortplay_prewarm/network");events.setStreamHandler(this);
 }
 @Override public synchronized void onMethodCall(MethodCall call,MethodChannel.Result result){
  if(detached){result.error("detached","预热已关闭",null);return;}
  if(call.method.equals("stats")){Map<String,Integer> stats=new HashMap<>();stats.put("activeTasks",task==null?0:1);stats.put("activeRequests",task==null||task.owner==null?0:task.owner.requestCount());result.success(stats);return;}
  Object raw=call.argument("requestId");if(!(raw instanceof String)||((String)raw).isEmpty()||((String)raw).length()>128){result.error("invalid_arguments","预热参数无效",null);return;}
  String id=(String)raw;
  if(call.method.equals("cancel")){if(task!=null&&task.id.equals(id))task.cancel();result.success(null);return;}
  if(!call.method.equals("warm")){result.notImplemented();return;}
  if(task!=null){result.success(false);return;}
  Object address=call.argument("url"),key=call.argument("keyHex"),mode=call.argument("mode");
  if(!(address instanceof String)||!(key instanceof String)||!(mode instanceof String)||!((String)key).matches("[a-fA-F0-9]{32}")||!Arrays.asList("data","header","seed").contains(mode)){result.success(false);return;}
  Uri uri=Uri.parse((String)address);
  if(!Arrays.asList("http","https").contains(uri.getScheme())||uri.getHost()==null||uri.getFragment()==null||!uri.getFragment().startsWith("danbo-prewarm-")){result.success(false);return;}
  Task current=task=new Task(id,(String)address,(String)key,(String)mode);
  worker.execute(()->{boolean success=current.run();synchronized(this){if(task==current)task=null;}main.post(()->{if(!detached)result.success(success);});});
 }
 private void emit(ConnectivityManager.NetworkCallback expected){
  main.post(()->{if(sink==null||callback!=expected||detached)return;
   String kind="unknown";
   try{Network active=connectivity.getActiveNetwork();NetworkCapabilities caps=connectivity.getNetworkCapabilities(active);
    if(active==null)kind="none";
    else if(caps!=null){if(!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET))kind="none";
     else if(!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED))kind="cellular";
     else if(caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI))kind="wifi";
     else if(caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR))kind="cellular";else kind="other";}
   }catch(RuntimeException ignored){}sink.success(kind);
  });
 }
 @Override public void onListen(Object args,EventChannel.EventSink eventSink){
  onCancel(null);sink=eventSink;
  callback=new ConnectivityManager.NetworkCallback(){
   @Override public void onAvailable(Network n){emit(this);}
   @Override public void onLost(Network n){emit(this);}
   @Override public void onCapabilitiesChanged(Network n,NetworkCapabilities c){emit(this);}
  };
  try{connectivity.registerDefaultNetworkCallback(callback);emit(callback);}catch(RuntimeException e){sink.success("unknown");}
 }
 @Override public void onCancel(Object args){sink=null;if(callback!=null){try{connectivity.unregisterNetworkCallback(callback);}catch(RuntimeException ignored){}callback=null;}}
 synchronized void detach(){detached=true;if(task!=null)task.cancel();channel.setMethodCallHandler(null);onCancel(null);events.setStreamHandler(null);worker.shutdown();}
}
