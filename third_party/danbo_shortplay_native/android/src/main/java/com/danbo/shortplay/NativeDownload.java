package com.danbo.shortplay;
import android.os.Handler;
import android.os.Looper;
import android.net.Uri;
import android.os.StatFs;
import java.util.Arrays;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import com.example.shortplay.CryptoNative;
import com.example.shortplay.HttpBridge;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.*;
/** 单任务串行 IO；先等 read 返回，再取消 HTTP 并关闭流。 */
final class NativeDownload implements MethodChannel.MethodCallHandler {
 private final MethodChannel channel;
 private final ExecutorService worker=Executors.newSingleThreadExecutor();
 private final Handler main=new Handler(Looper.getMainLooper());
 private volatile boolean detached;
 private final String storagePath;
 private long stream,size,position; private String identity,url; private HttpBridge.Owner owner;
 NativeDownload(FlutterPlugin.FlutterPluginBinding binding){storagePath=binding.getApplicationContext().getFilesDir().getAbsolutePath();channel=new MethodChannel(binding.getBinaryMessenger(),"danbo/shortplay_download");channel.setMethodCallHandler(this);}
 @Override public void onMethodCall(MethodCall call,MethodChannel.Result result){
  worker.execute(()->{try{Object value=handle(call);main.post(()->{if(!detached)result.success(value);});}
   catch(Exception|LinkageError e){main.post(()->{if(!detached)result.error("download_failed","缓存数据读取失败，请重试",null);});}});
 }
 private Object handle(MethodCall call)throws Exception {
  if(call.method.equals("availableBytes"))return new StatFs(storagePath).getAvailableBytes();
  String id=call.argument("requestId");if(id==null||id.isEmpty()||id.length()>128)throw new IllegalArgumentException();
  switch(call.method){
   case "open":String address=call.argument("url"),key=call.argument("keyHex");
    if(owner!=null||address==null||key==null||!key.matches("[0-9a-fA-F]{32}")||!(address.startsWith("https://")||address.startsWith("http://")))throw new IllegalArgumentException();
    CryptoNative.ensureInit();identity=id;url=Uri.parse(address).buildUpon().fragment("danbo-download-"+id).build().toString();
    owner=HttpBridge.register(url);stream=CryptoNative.nativePlayerStreamOpen(url,key);
    if(stream!=0)owner.streamStarted();size=stream==0?-1:CryptoNative.nativePlayerStreamSize(stream);position=0;
    if(size<=0)throw new IllegalStateException();return size;
   case "read":Number offset=call.argument("offset"),length=call.argument("length");
    if(!id.equals(identity)||stream==0||offset==null||length==null||offset.longValue()<0||offset.longValue()>size||length.intValue()<=0||length.intValue()>262144)throw new IllegalArgumentException();
    long at=offset.longValue();if(at!=position&&CryptoNative.nativePlayerStreamSeek(stream,at)!=at)throw new IllegalStateException();
    byte[] buffer=new byte[(int)Math.min(length.intValue(),size-at)];if(buffer.length==0)return buffer;
    int n=CryptoNative.nativePlayerStreamRead(stream,buffer,buffer.length);if(n<=0||n>buffer.length)throw new IllegalStateException();position=at+n;
    return n==buffer.length?buffer:Arrays.copyOf(buffer,n);
   case "close":if(owner!=null&&!id.equals(identity))throw new IllegalArgumentException();close();return null;
   default:throw new IllegalArgumentException();
  }
 }
 private void close()throws Exception {
  if(owner==null)return;owner.cancel();
  if(stream!=0){CryptoNative.nativePlayerStreamClose(stream);stream=0;owner.streamFinished();}
  owner.awaitClosed();HttpBridge.unregister(url,owner);owner=null;identity=null;url=null;
 }
 void detach(){detached=true;channel.setMethodCallHandler(null);worker.execute(()->{try{close();}catch(Exception|LinkageError ignored){}finally{worker.shutdown();}});}
}
