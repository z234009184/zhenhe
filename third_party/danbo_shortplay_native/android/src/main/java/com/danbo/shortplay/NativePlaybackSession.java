package com.danbo.shortplay;
import android.os.Handler;
import android.os.Looper;
import java.util.*;
import java.util.concurrent.*;
import androidx.media3.common.*;
import androidx.media3.common.util.UnstableApi;
import androidx.media3.exoplayer.ExoPlayer;
import androidx.media3.exoplayer.source.ProgressiveMediaSource;
import androidx.media3.datasource.DefaultDataSource;
import android.net.Uri;
import java.io.File;
import com.example.shortplay.CryptoNative;
import com.example.shortplay.HttpBridge;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.*;
import io.flutter.view.TextureRegistry;
/** 所有 Media3/Texture 操作在主线程；网络及 C 流终结等待在 worker 中。 */
@UnstableApi
final class NativePlaybackSession implements MethodChannel.MethodCallHandler,EventChannel.StreamHandler {
 private final FlutterPlugin.FlutterPluginBinding binding;
 private final Handler main=new Handler(Looper.getMainLooper());
 private final ExecutorService worker=Executors.newCachedThreadPool();
 private final RequestLedger ledger=new RequestLedger();
 private final Map<Integer,Session> sessions=new LinkedHashMap<>();
 private final MethodChannel methods;private final EventChannel events;
 private EventChannel.EventSink sink;private int nextId;private boolean detached;
 NativePlaybackSession(FlutterPlugin.FlutterPluginBinding b){
  binding=b;methods=new MethodChannel(b.getBinaryMessenger(),"danbo/shortplay_playback");methods.setMethodCallHandler(this);
  events=new EventChannel(b.getBinaryMessenger(),"danbo/shortplay_playback/events");events.setStreamHandler(this);
 }
 @Override public void onListen(Object arguments,EventChannel.EventSink e){sink=e;}
 @Override public void onCancel(Object arguments){sink=null;}
 private void error(MethodChannel.Result r,String code){r.error(code,"原生播放操作失败",null);}
 @Override public void onMethodCall(MethodCall call,MethodChannel.Result result){
  try {
   if(call.method.equals("create")||call.method.equals("createLocal")){create(call,result);return;}
   if(call.method.equals("cancelCreate")){
    String id=call.argument("requestId");ledger.cancel(id);Session found=null;for(Session s:sessions.values())if(s.requestId.equals(id)){found=s;break;}
    if(found==null)result.success(null);else dispose(found,result);return;
   }
   if(call.method.equals("debugResourceStats")){result.success(stats());return;}
   Number id=call.argument("playerId");Session s=id==null?null:sessions.get(id.intValue());
   if(call.method.equals("dispose")){if(s==null)result.success(null);else dispose(s,result);return;}
   if(s==null||s.closing||s.player==null){error(result,"player_unavailable");return;}
   switch(call.method){
    case "play":s.player.play();result.success(null);break;
    case "pause":s.player.pause();result.success(null);break;
    case "setMuted":s.player.setVolume(Boolean.TRUE.equals(call.argument("muted"))?0f:1f);result.success(null);break;
    case "setSpeed":Number rate=call.argument("speed");if(rate==null||!Double.isFinite(rate.doubleValue())||rate.doubleValue()<0.5||rate.doubleValue()>2)throw new IllegalArgumentException();s.player.setPlaybackSpeed(rate.floatValue());result.success(null);break;
    case "seek":Number ms=call.argument("positionMs");if(ms==null)throw new IllegalArgumentException();s.player.seekTo(Math.max(0,ms.longValue()));result.success(null);break;
    default:result.notImplemented();
   }
  }catch(RuntimeException|LinkageError e){error(result,"native_failure");}
 }
 private void create(MethodCall call,MethodChannel.Result result){
  String requestId=call.argument("requestId"),url=call.argument("url"),key=call.argument("keyHex");Number generation=call.argument("generation");
  final boolean local=call.method.equals("createLocal");
  if(local){try{String path=call.argument("path");File file=new File(path).getCanonicalFile();File root=new File(binding.getApplicationContext().getFilesDir(),"shortplay_cache_v1").getCanonicalFile();if(!file.getPath().startsWith(root.getPath()+File.separator)||!file.getName().endsWith(".mp4")||!file.isFile()||!file.canRead())throw new IllegalArgumentException();url=file.getPath();key=null;}catch(Exception e){error(result,"invalid_local_file");return;}}
  if(detached||requestId==null||requestId.isEmpty()||generation==null||url==null||!local&&(key==null||!key.matches("[0-9a-fA-F]{32}")||!(url.startsWith("https://")||url.startsWith("http://")))){error(result,"invalid_create");return;}
  if(!ledger.begin(requestId)){error(result,"create_cancelled_or_busy");return;}
  Session s=new Session(++nextId,requestId,generation.intValue(),url,key,result);sessions.put(s.id,s);
  main.post(()->{
   if(s.closing||detached||!ledger.activate(requestId)){dispose(s,null);s.failCreate();return;}
   try {
    if(!local){CryptoNative.ensureInit();s.owner=HttpBridge.register(s.url);}
    s.texture=binding.getTextureRegistry().createSurfaceProducer();s.texture.setSize(360,640);s.texture.setCallback(s);
    s.player=new ExoPlayer.Builder(binding.getApplicationContext()).setReleaseTimeoutMs(1000).build();
    s.player.addListener(s);s.player.setVideoSurface(s.texture.getSurface());
    final String sourceKey=s.key;
    ProgressiveMediaSource source=local
      ?new ProgressiveMediaSource.Factory(new DefaultDataSource.Factory(binding.getApplicationContext())).createMediaSource(MediaItem.fromUri(Uri.fromFile(new File(s.url))))
      :new ProgressiveMediaSource.Factory(()->new CryptoDataSource(s.url,sourceKey,s.owner)).createMediaSource(MediaItem.fromUri("https://shortplay.invalid/stream.mp4"));
    s.player.setMediaSource(source);s.player.prepare();
    event(s,"created",s.texture.id());
    Map<String,Object> handle=new HashMap<>();handle.put("playerId",s.id);handle.put("textureId",s.texture.id());
    s.createResult.success(handle);s.createResult=null;s.key=null;
    main.post(s.progress);
   }catch(RuntimeException|LinkageError e){s.failCreate();dispose(s,null);}
  });
 }
 private Map<String,Object> stats(){
  Map<String,Object> m=new HashMap<>();int players=0,textures=0,streams=0,requests=0;
  for(Session s:sessions.values()){if(s.player!=null)players++;if(s.texture!=null)textures++;if(s.owner!=null){streams+=s.owner.streamCount();requests+=s.owner.requestCount();}}
  m.put("activePlayers",players);m.put("activeTextures",textures);m.put("pendingCreates",ledger.pending());m.put("openStreams",streams);m.put("activeRequests",requests);return m;
 }
 private void event(Session s,String type,Object value){
  if(s.closing||detached||sink==null)return;
  Map<String,Object> m=new HashMap<>();m.put("requestId",s.requestId);m.put("generation",s.generation);m.put("playerId",s.id);m.put("type",type);m.put("value",value);sink.success(m);
 }
 private void dispose(Session s,MethodChannel.Result result){
  if(result!=null)s.waiters.add(result);
  if(s.cleaning)return;
  s.cleaning=true;s.closing=true;ledger.cancel(s.requestId);main.removeCallbacks(s.progress);s.failCreate();
  // 提前断网会让黑盒解密库在 C read 内不断重开失败的流，DataSource.close 无法取得锁。
  // 先退役新读取并释放 Media3；已有读取自然返回后，由同一 DataSource 线程关闭 C handle。
  if(s.owner!=null)s.owner.retire();
  try {if(s.player!=null){s.player.pause();s.player.removeListener(s);s.player.clearVideoSurface();s.player.release();s.player=null;}}
  catch(RuntimeException e){s.cleaning=false;completeCleanup(s,false);return;}
  worker.execute(()->{
   boolean ok=true;try{if(s.owner!=null){s.owner.awaitClosed();s.owner.cancel();}}catch(Exception|LinkageError e){ok=false;}
   final boolean success=ok;main.post(()->{
    s.cleaning=false;
    boolean completed=success;
    try{if(completed){if(s.texture!=null){s.texture.setCallback(null);s.texture.release();s.texture=null;}if(s.owner!=null){HttpBridge.unregister(s.url,s.owner);s.owner=null;}s.key=null;sessions.remove(s.id);ledger.finish(s.requestId);}}
    catch(RuntimeException e){completed=false;}
    completeCleanup(s,completed);
    if(detached&&sessions.isEmpty())worker.shutdown();
   });
  });
 }
 private void completeCleanup(Session s,boolean success){for(MethodChannel.Result r:s.waiters){if(success)r.success(null);else error(r,"cleanup_failed");}s.waiters.clear();}
 void detach(){detached=true;methods.setMethodCallHandler(null);events.setStreamHandler(null);sink=null;for(Session s:new ArrayList<>(sessions.values()))dispose(s,null);if(sessions.isEmpty())worker.shutdown();}
 private final class Session implements Player.Listener,TextureRegistry.SurfaceProducer.Callback {
  final int id,generation;final String requestId,url;String key;
  ExoPlayer player;TextureRegistry.SurfaceProducer texture;HttpBridge.Owner owner;
  boolean closing,cleaning;MethodChannel.Result createResult;final List<MethodChannel.Result> waiters=new ArrayList<>();
  Session(int i,String r,int g,String u,String k,MethodChannel.Result c){id=i;requestId=r;generation=g;url=u;key=k;createResult=c;}
  void failCreate(){if(createResult!=null){error(createResult,"create_failed_or_cancelled");createResult=null;}}
  final Runnable progress=new Runnable(){@Override public void run(){if(closing||player==null)return;Map<String,Object> value=new HashMap<>();value.put("positionMs",player.getCurrentPosition());value.put("durationMs",Math.max(0,player.getDuration()));value.put("bufferedMs",player.getBufferedPosition());event(Session.this,"progress",value);main.postDelayed(this,250);}};
  @Override public void onPlaybackStateChanged(int state){event(this,"buffering",state==Player.STATE_BUFFERING);if(state==Player.STATE_ENDED)event(this,"completed",true);}
  @Override public void onIsPlayingChanged(boolean playing){event(this,"playing",playing);}
  @Override public void onRenderedFirstFrame(){event(this,"firstFrame",true);}
  @Override public void onVideoSizeChanged(VideoSize size){if(size.width>0&&size.height>0&&texture!=null){texture.setSize(size.width,size.height);if(player!=null)player.setVideoSurface(texture.getSurface());Map<String,Object> v=new HashMap<>();v.put("width",size.width);v.put("height",size.height);v.put("rotation",size.unappliedRotationDegrees);event(this,"videoSize",v);}}
  @Override public void onPlayerError(PlaybackException e){event(this,"error","播放器加载失败（"+e.errorCode+"）");}
  @Override public void onSurfaceCleanup(){if(!closing&&player!=null){player.pause();player.clearVideoSurface();}}
  @Override public void onSurfaceAvailable(){if(!closing&&player!=null&&texture!=null)player.setVideoSurface(texture.getSurface());}
 }
}
