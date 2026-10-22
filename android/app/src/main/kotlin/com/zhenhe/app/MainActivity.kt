package com.zhenhe.app

import android.content.Intent
import android.content.res.Configuration
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.ryanheise.audioservice.AudioServiceActivity

class MainActivity : AudioServiceActivity() {
    companion object {
        private var castRelayChannel: MethodChannel? = null

        fun notifyCastStopRequested() {
            castRelayChannel?.invokeMethod("onStopRequested", null)
        }
    }
    
    private val CHANNEL = "zhenhe/pip"
    private val CAST_RELAY_CHANNEL = "zhenhe/cast_relay"
    private var pipManager: PictureInPictureManager? = null
    private var shortplayResumeCard: ShortplayResumeCardManager? = null
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        val resumeChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            ShortplayResumeCardManager.CHANNEL,
        )
        shortplayResumeCard?.close()
        shortplayResumeCard = ShortplayResumeCardManager(this, resumeChannel)
        resumeChannel.setMethodCallHandler { call, result ->
            val manager = shortplayResumeCard
            when (call.method) {
                "available" -> result.success(manager?.available() ?: false)
                "requestPermission" -> if (manager != null) manager.requestPermission(result) else result.success(false)
                "prepare" -> result.success(manager?.prepare(call.arguments) ?: false)
                "show" -> result.success(manager?.show(call.arguments) ?: false)
                "dismiss" -> { manager?.dismiss(); result.success(null) }
                "invalidate" -> { manager?.invalidate(); result.success(null) }
                "takePendingClick" -> result.success(manager?.takePendingClick())
                else -> result.notImplemented()
            }
        }
        shortplayResumeCard?.handleIntent(intent)

        // 初始化画中画管理器
        pipManager = PictureInPictureManager(this)
        
        // 创建MethodChannel
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        pipManager?.setMethodChannel(channel)
        
        // 处理来自Flutter的方法调用
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isPictureInPictureSupported" -> {
                    result.success(pipManager?.isPictureInPictureSupported() ?: false)
                }
                "isPictureInPictureRunning" -> {
                    result.success(pipManager?.isPictureInPictureRunning() ?: false)
                }
                "startPictureInPicture" -> {
                    pipManager?.startPictureInPicture(call, result)
                }
                "stopPictureInPicture" -> {
                    pipManager?.stopPictureInPicture(result)
                }
                "cleanupPictureInPicture" -> {
                    pipManager?.cleanup()
                    result.success(true)
                }
                "cleanupForRetry" -> {
                    // Android不需要特殊的重试清理
                    result.success(true)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }

        castRelayChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CAST_RELAY_CHANNEL,
        )
        castRelayChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    CastRelayForegroundService.start(this)
                    result.success(null)
                }
                "stop" -> {
                    stopService(Intent(this, CastRelayForegroundService::class.java))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
    
    override fun onResume() {
        super.onResume()
        shortplayResumeCard?.setForeground(true)
    }

    override fun onPause() {
        shortplayResumeCard?.setForeground(false)
        super.onPause()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        shortplayResumeCard?.handleIntent(intent)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        shortplayResumeCard?.onPermissionResult(requestCode)
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipManager?.onPictureInPictureModeChanged(isInPictureInPictureMode)
    }
    
    override fun onDestroy() {
        super.onDestroy()
        pipManager?.cleanup()
        shortplayResumeCard?.close()
        shortplayResumeCard = null
        castRelayChannel = null
    }
}
