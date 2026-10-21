package com.danbo.danbo

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.os.Build
import android.util.Rational
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class PictureInPictureManager(private val activity: Activity) {
    
    companion object {
        private const val TAG = "PictureInPictureManager"
    }
    
    private var channel: MethodChannel? = null
    private var isInPipMode = false
    
    fun setMethodChannel(channel: MethodChannel) {
        this.channel = channel
    }
    
    /**
     * 检查设备是否支持画中画
     */
    fun isPictureInPictureSupported(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
        } else {
            false
        }
    }
    
    /**
     * 检查是否正在画中画模式
     */
    fun isPictureInPictureRunning(): Boolean {
        return isInPipMode
    }
    
    /**
     * 启动画中画
     * Android 不需要传递视频URL等参数，直接将整个Activity进入PiP模式
     */
    fun startPictureInPicture(call: MethodCall, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                // 构建画中画参数
                val aspectRatio = Rational(16, 9) // 默认16:9宽高比

                val pipParamsBuilder = PictureInPictureParams.Builder()
                    .setAspectRatio(aspectRatio)

                // Android 12+ 支持自动进入画中画
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    pipParamsBuilder.setAutoEnterEnabled(true)
                }

                val pipParams = pipParamsBuilder.build()

                // 进入画中画模式
                val success = activity.enterPictureInPictureMode(pipParams)

                if (success) {
                    isInPipMode = true
                    // 通知Flutter画中画已启动
                    channel?.invokeMethod("onPictureInPictureStateChanged", mapOf(
                        "state" to "starting",
                        "isInPipMode" to true
                    ))
                }

                result.success(success)
            } catch (e: Exception) {
                e.printStackTrace()
                result.success(false)
            }
        } else {
//            result.success(true)
            return
        }


    }
    
    /**
     * 停止画中画（Android会自动处理，这里只是通知状态）
     */
    fun stopPictureInPicture(result: MethodChannel.Result) {
        // Android没有主动退出PiP的API，用户需要通过系统UI退出
        // 这里可以通过finish或moveTaskToBack让Activity进入后台
        result.success(true)
    }
    
    /**
     * 画中画模式变化回调（需要在MainActivity中调用）
     */
    fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean) {
        isInPipMode = isInPictureInPictureMode
        
        if (isInPictureInPictureMode) {
            // 进入画中画模式
            channel?.invokeMethod("onPictureInPictureModeChanged", mapOf(
                "isInPipMode" to true
            ))
            channel?.invokeMethod("onPictureInPictureStateChanged", mapOf(
                "state" to "active",
                "isInPipMode" to true
            ))
        } else {
            // 退出画中画模式
            channel?.invokeMethod("onPictureInPictureModeChanged", mapOf(
                "isInPipMode" to false
            ))
            channel?.invokeMethod("onPictureInPictureStateChanged", mapOf(
                "state" to "none",
                "isInPipMode" to false
            ))
        }
    }
    
    /**
     * 清理资源
     */
    fun cleanup() {
        // Android PiP不需要清理额外资源
        isInPipMode = false
    }
}



