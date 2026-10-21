package com.danbo.shortplay;
import android.net.Uri;
import java.io.IOException;
import androidx.media3.common.C;
import androidx.media3.datasource.BaseDataSource;
import androidx.media3.datasource.DataSpec;
import androidx.media3.common.util.UnstableApi;
import com.example.shortplay.CryptoNative;
import com.example.shortplay.HttpBridge;
/** 所有 handle 操作在同一锁内；取消只断网络，不能从取消线程释放 C 指针。 */
@UnstableApi
final class CryptoDataSource extends BaseDataSource {
 private final String url,key;private final HttpBridge.Owner owner;
 private long handle,remaining;private boolean registered,started;private Uri uri;
 CryptoDataSource(String u,String k,HttpBridge.Owner o){super(true);url=u;key=k;owner=o;}
 @Override public synchronized long open(DataSpec spec)throws IOException {
  transferInitializing(spec);uri=spec.uri;
  try {
   owner.sourceStarted();registered=true;
   if(owner.cancelled)throw new IOException();
   handle=CryptoNative.nativePlayerStreamOpen(url,key);
   if(handle==0)throw new IOException();owner.streamStarted();
   if(owner.cancelled)throw new IOException();
   long total=CryptoNative.nativePlayerStreamSize(handle);
   if(spec.position<0||spec.position>total||CryptoNative.nativePlayerStreamSeek(handle,spec.position)!=spec.position)throw new IOException();
   remaining=spec.length==C.LENGTH_UNSET?total-spec.position:Math.min(spec.length,total-spec.position);
   started=true;transferStarted(spec);return remaining;
  } catch(Exception | LinkageError e){close();throw new IOException("解密流打开失败");}
 }
 @Override public synchronized int read(byte[] buffer,int offset,int length)throws IOException {
  if(owner.cancelled)throw new IOException("播放请求已取消");if(length==0)return 0;if(remaining==0)return C.RESULT_END_OF_INPUT;
  int size=(int)Math.min(length,remaining);byte[] temp=new byte[size];
  int n=CryptoNative.nativePlayerStreamRead(handle,temp,size);if(n<0)throw new IOException("解密读取失败");if(n==0)return C.RESULT_END_OF_INPUT;
  System.arraycopy(temp,0,buffer,offset,n);remaining-=n;bytesTransferred(n);return n;
 }
 @Override public Uri getUri(){return uri;}
 @Override public synchronized void close(){
  try{if(handle!=0){long h=handle;handle=0;try{CryptoNative.nativePlayerStreamClose(h);}finally{owner.streamFinished();}}}
  finally{if(started){started=false;transferEnded();}if(registered){registered=false;owner.sourceFinished();}}
 }
}
