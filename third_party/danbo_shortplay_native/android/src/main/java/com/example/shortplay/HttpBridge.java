package com.example.shortplay;
import java.net.HttpURLConnection;
import java.net.URL;
import java.io.InputStream;
import java.io.ByteArrayOutputStream;
import java.util.Set;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
/** JNI 的阻塞 Range/流回调，使用系统网络环境；不覆盖代理/TLS，不记录地址或响应。 */
public final class HttpBridge {
 private static final Map<String,Owner> owners=new ConcurrentHashMap<>();
 private static final Map<Long,Stream> streams=new ConcurrentHashMap<>();
 private static final AtomicLong ids=new AtomicLong();
 public static final class Owner {
  public volatile boolean cancelled;
  final Set<HttpURLConnection> requests=ConcurrentHashMap.newKeySet();
  private int sources,cryptoStreams;private boolean retiring;
  // 停止接收新 DataSource，但当前 C read 必须先自然返回，随后才能关闭网络。
  public synchronized void retire(){retiring=true;}
  public synchronized void sourceStarted(){if(cancelled||retiring)throw new IllegalStateException("请求已取消");sources++;}
  public synchronized void sourceFinished(){sources--;notifyAll();}
  public synchronized void streamStarted(){cryptoStreams++;}
  public synchronized void streamFinished(){cryptoStreams--;notifyAll();}
  public synchronized int streamCount(){return cryptoStreams;}
  public int requestCount(){return requests.size();}
  public void cancel(){cancelled=true;for(HttpURLConnection c:requests)c.disconnect();for(Map.Entry<Long,Stream> e:streams.entrySet())if(e.getValue().owner==this)streamClose(e.getKey());}
  public synchronized void awaitClosed() throws Exception {
   long deadline=System.nanoTime()+30_000_000_000L;
   while(sources>0){long left=deadline-System.nanoTime();if(left<=0)throw new IllegalStateException("解密流清理超时");wait(Math.max(1,left/1_000_000));}
   if(cryptoStreams!=0||!requests.isEmpty())throw new IllegalStateException("网络资源尚未释放");
  }
 }
 private static final class Stream {
  final Owner owner;final HttpURLConnection connection;final InputStream input;
  Stream(Owner o,HttpURLConnection c,InputStream i){owner=o;connection=c;input=i;}
 }
 public static Owner register(String url){Owner o=new Owner();if(owners.putIfAbsent(url,o)!=null)throw new IllegalStateException("播放资源仍在清理");return o;}
 public static void unregister(String url,Owner o){owners.remove(url,o);}
 private static HttpURLConnection connect(String url,long start,Long end,Owner o)throws Exception {
  if(o==null||o.cancelled||start<0)throw new IllegalStateException("请求已取消");
  URL parsed=new URL(url);if(!parsed.getProtocol().equals("https")&&!parsed.getProtocol().equals("http"))throw new IllegalArgumentException();
  HttpURLConnection c=(HttpURLConnection)parsed.openConnection();c.setInstanceFollowRedirects(false);c.setConnectTimeout(15000);c.setReadTimeout(15000);c.setRequestProperty("Range","bytes="+start+"-"+(end==null?"":end));o.requests.add(c);
  try {
   if(o.cancelled)throw new IllegalStateException();int status=c.getResponseCode();
   String range=c.getHeaderField("Content-Range");
   if(status!=206 || range==null || !range.startsWith("bytes "+start+"-"))throw new IllegalStateException("Range 响应无效");
   if(o.cancelled)throw new IllegalStateException();return c;
  }catch(Exception e){c.disconnect();o.requests.remove(c);throw e;}
 }
 public static byte[] httpRange(String url,long start,long end){
  Owner o=owners.get(url);HttpURLConnection c=null;
  try {
   long size=end-start+1;if(size<=0||size>16*1024*1024)return null;
   c=connect(url,start,end,o);
   try(InputStream in=c.getInputStream();ByteArrayOutputStream out=new ByteArrayOutputStream()){
    byte[] buffer=new byte[8192];int n;while((n=in.read(buffer))!=-1){if(o.cancelled||out.size()+n>size)return null;out.write(buffer,0,n);}return out.toByteArray();
   }
  }catch(Exception e){return null;}finally{if(c!=null){c.disconnect();o.requests.remove(c);}}
 }
 public static long streamOpen(String url,long start){
  Owner o=owners.get(url);HttpURLConnection c=null;
  try{c=connect(url,start,null,o);Stream s=new Stream(o,c,c.getInputStream());long id=ids.incrementAndGet();streams.put(id,s);if(o.cancelled){streamClose(id);return 0;}return id;}
  catch(Exception e){if(c!=null){c.disconnect();o.requests.remove(c);}return 0;}
 }
 public static int streamRead(long id,byte[] buffer){Stream s=streams.get(id);if(s==null||s.owner.cancelled)return -1;try{int n=s.input.read(buffer);return n<0?0:n;}catch(Exception e){return -1;}}
 public static void streamClose(long id){Stream s=streams.remove(id);if(s==null)return;s.connection.disconnect();try{s.input.close();}catch(Exception ignored){}finally{s.owner.requests.remove(s.connection);}}
}
