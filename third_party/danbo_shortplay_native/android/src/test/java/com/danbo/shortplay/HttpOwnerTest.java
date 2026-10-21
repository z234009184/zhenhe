package com.danbo.shortplay;
import com.example.shortplay.HttpBridge;
import org.junit.Test;
import java.util.concurrent.*;
import static org.junit.Assert.*;
public class HttpOwnerTest {
 @Test public void retiringPlaybackAllowsInFlightReadToFinishBeforeCancellation()throws Exception{
  HttpBridge.Owner o=new HttpBridge.Owner();o.sourceStarted();o.streamStarted();
  o.retire();
  assertFalse("解密读取完成前不能中断其网络生产线程",o.cancelled);
  try{o.sourceStarted();fail("退役后不能再打开解密源");}catch(IllegalStateException expected){}
  o.streamFinished();o.sourceFinished();o.awaitClosed();o.cancel();
  assertTrue(o.cancelled);assertEquals(0,o.streamCount());
 }
 @Test public void retiredPlaybackWaitsForSourceCloseAndWakesCleanupWorker()throws Exception{
  HttpBridge.Owner o=new HttpBridge.Owner();o.sourceStarted();o.streamStarted();o.retire();
  ExecutorService worker=Executors.newSingleThreadExecutor();
  CountDownLatch waiting=new CountDownLatch(1);
  Future<?> cleanup=worker.submit(()->{waiting.countDown();o.awaitClosed();o.cancel();return null;});
  try{
   assertTrue(waiting.await(1,TimeUnit.SECONDS));
   try{cleanup.get(100,TimeUnit.MILLISECONDS);fail("读取未结束时不能报告释放成功");}catch(TimeoutException expected){}
   assertFalse(o.cancelled);
   o.streamFinished();o.sourceFinished();
   cleanup.get(1,TimeUnit.SECONDS);assertTrue(o.cancelled);
  }finally{cleanup.cancel(true);worker.shutdownNow();}
 }
 @Test public void incompleteCryptoStreamIsNotReportedCleanAndCanRetry()throws Exception{
  HttpBridge.Owner o=new HttpBridge.Owner();o.streamStarted();
  try{o.awaitClosed();fail("仍有流必须失败");}catch(IllegalStateException expected){}
  o.streamFinished();o.awaitClosed();assertEquals(0,o.streamCount());
 }
 @Test public void cancellationPreventsNewWork(){
  HttpBridge.Owner o=new HttpBridge.Owner();o.cancel();
  try{o.sourceStarted();fail("取消后不能新建流");}catch(IllegalStateException expected){}
 }
}
