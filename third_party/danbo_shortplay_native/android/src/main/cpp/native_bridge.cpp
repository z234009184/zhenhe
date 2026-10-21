#include <jni.h>
#include <dlfcn.h>

// 进程生命周期内保留引用，避免其他调用仍在使用函数时卸载二进制。
static void* cryptoLibrary() {
    static void* crypto = dlopen("libshortplay_crypto.so", RTLD_NOW | RTLD_LOCAL);
    return crypto;
}

extern "C" JNIEXPORT jint JNICALL
Java_com_danbo_shortplay_NativeBridge_checkSymbols(JNIEnv*, jclass) {
    void* crypto = cryptoLibrary();
    if (crypto == nullptr) return 0;
    const char* symbols[] = {
        "Java_com_example_shortplay_CryptoNative_nativeInit",
        "Java_com_example_shortplay_CryptoNative_nativePlayerStreamOpen",
        "Java_com_example_shortplay_CryptoNative_nativePlayerStreamRead",
        "Java_com_example_shortplay_CryptoNative_nativePlayerStreamSeek",
        "Java_com_example_shortplay_CryptoNative_nativePlayerStreamSize",
        "Java_com_example_shortplay_CryptoNative_nativePlayerStreamClose"
    };
    for (const auto* symbol : symbols) {
        if (dlsym(crypto, symbol) == nullptr) return 0;
    }
    return 1;
}
