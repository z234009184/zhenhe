package com.danbo.danbo

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

class CastRelayForegroundService : Service() {
    companion object {
        private const val CHANNEL_ID = "cast_relay"
        private const val NOTIFICATION_ID = 4102
        private const val ACTION_STOP = "com.danbo.danbo.STOP_CAST_RELAY"

        fun start(context: Context) {
            ContextCompat.startForegroundService(
                context,
                Intent(context, CastRelayForegroundService::class.java),
            )
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification())
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            MainActivity.notifyCastStopRequested()
            stopSelf()
            return START_NOT_STICKY
        }
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onTimeout(startId: Int, fgsType: Int) {
        MainActivity.notifyCastStopRequested()
        stopSelf(startId)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                "投屏连接",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "保持电视能够访问本机媒体代理"
            },
        )
    }

    private fun buildNotification() = NotificationCompat.Builder(this, CHANNEL_ID)
        .setSmallIcon(R.mipmap.appicon)
        .setContentTitle("正在投屏")
        .setContentText("正在保持电视播放连接")
        .setOngoing(true)
        .setCategory(NotificationCompat.CATEGORY_SERVICE)
        .addAction(
            0,
            "停止",
            PendingIntent.getService(
                this,
                0,
                Intent(this, CastRelayForegroundService::class.java).setAction(ACTION_STOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
        .build()
}
