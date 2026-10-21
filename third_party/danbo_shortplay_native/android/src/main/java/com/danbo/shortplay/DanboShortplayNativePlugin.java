package com.danbo.shortplay;

import android.os.Build;
import android.os.Process;
import android.system.Os;
import android.system.OsConstants;
import androidx.annotation.NonNull;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.HashMap;
import java.util.Map;

public final class DanboShortplayNativePlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private MethodChannel channel;
    private NativePlaybackSession playback;
    private NativeDownload download;
    private NativePrewarm prewarm;

    @Override public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        channel = new MethodChannel(binding.getBinaryMessenger(), "danbo/shortplay_native",
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            binding.getBinaryMessenger().makeBackgroundTaskQueue());
        channel.setMethodCallHandler(this);
        playback = new NativePlaybackSession(binding);
        download = new NativeDownload(binding);
        prewarm = new NativePrewarm(binding);
    }

    @Override public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        playback.detach();
        download.detach();
        prewarm.detach();
        playback = null;
        channel.setMethodCallHandler(null);
        channel = null;
    }

    private Map<String, Object> probe() {
        Map<String, Object> result = new HashMap<>();
        String abi = Build.SUPPORTED_ABIS.length == 0 ? "unknown" : Build.SUPPORTED_ABIS[0];
        long pageSize = Os.sysconf(OsConstants._SC_PAGESIZE);
        result.put("platform", "android"); result.put("abi", abi); result.put("pageSize", pageSize);
        result.put("cryptoAvailable", false);
        if (!abi.equals("arm64-v8a") || !Process.is64Bit()) {
            result.put("reason", "unsupported_abi"); return result;
        }
        if (pageSize != 4096) {
            result.put("reason", "page_size_unsupported"); return result;
        }
        try {
            System.loadLibrary("danbo_shortplay_bridge");
            System.loadLibrary("shortplay_crypto");
            boolean ready = NativeBridge.checkSymbols() == 1;
            result.put("cryptoAvailable", ready);
            result.put("reason", ready ? "" : "crypto_unavailable");
        } catch (LinkageError | SecurityException error) {
            result.put("reason", "crypto_unavailable");
        }
        return result;
    }

    @Override public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        try {
            if (call.method.equals("probe")) {
                result.success(probe());
            } else {
                result.notImplemented();
            }
        } catch (RuntimeException | LinkageError error) {
            result.error("native_failure", "原生调用失败", null);
        }
    }
}
