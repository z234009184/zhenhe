package com.danbo.shortplay;

final class NativeBridge {
    private NativeBridge() {}
    // 没有静态 loadLibrary；只由用户发起的后台自检触发加载。
    static native int checkSymbols();
}
