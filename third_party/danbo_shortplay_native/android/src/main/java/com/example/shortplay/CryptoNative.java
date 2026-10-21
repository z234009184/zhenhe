package com.example.shortplay;
/** 保留上游 JNI 包名与签名；仅在真实播放时安装网络桥。 */
public final class CryptoNative {
 private static final CryptoNative instance=new CryptoNative();
 private static boolean initialized;
 public static synchronized void ensureInit() {
  if(initialized)return;
  System.loadLibrary("shortplay_crypto");
  if(!instance.nativeInit(HttpBridge.class))throw new IllegalStateException("解密网络桥初始化失败");
  initialized=true;
 }
 private native boolean nativeInit(Class<?> bridge);
 public static native int nativePrewarm(String url,String keyHex);
 public static native int nativePrewarmHeaderOnly(String url,String keyHex);
 public static native int nativePrewarmSeedMdat(String url);
 public static native long nativePlayerStreamOpen(String url,String keyHex);
 public static native int nativePlayerStreamRead(long handle,byte[] buffer,int length);
 public static native long nativePlayerStreamSeek(long handle,long offset);
 public static native long nativePlayerStreamSize(long handle);
 public static native void nativePlayerStreamClose(long handle);
}
