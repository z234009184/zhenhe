package com.danbo.danbo

import android.Manifest
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.widget.RemoteViews
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.Future

/** 安静的影视与短剧续播入口，不持有播放器，也不启动前台服务。 */
class ShortplayResumeCardManager(private val activity: Activity, private val channel: MethodChannel) {
    companion object {
        const val CHANNEL = "danbo/shortplay_resume_card"
        const val CLICK_ACTION = "com.danbo.danbo.SHORTPLAY_RESUME"
        const val DELETE_ACTION = "com.danbo.danbo.SHORTPLAY_RESUME_DISMISS"
        const val TOKEN_EXTRA = "shortplay_resume_token"
        const val PERMISSION_REQUEST = 48127
        private const val NOTIFICATION_ID = 48128
        private const val CHANNEL_ID = "shortplay_resume_v1"
        private const val PREFS = "shortplay_resume_card_native_v1"
        private const val ISSUED_TOKEN = "issued_token"
        private const val ISSUED_EXPIRY = "issued_expiry"
        private const val REMOVED_TOKEN = "removed_token"

        // Receiver 与 Activity 共用持久化标记；不依赖 Activity 是否仍存活。
        fun recordDismissal(context: Context, token: String?) {
            if (!ShortplayResumeCardState.validToken(token)) return
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (prefs.getString(ISSUED_TOKEN, null) == token) {
                prefs.edit().putString(REMOVED_TOKEN, token).apply()
            }
        }
    }

    private val context = activity.applicationContext
    private val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private val notifications = NotificationManagerCompat.from(context)
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val state = ShortplayResumeCardState()
    private var generation = 0L
    private var content: ShortplayResumeCardState.Content? = null
    private var cover: Bitmap? = null
    private var coverTask: Future<*>? = null
    private var foreground = false
    private var showing = false
    private var closed = false
    private var permissionResult: MethodChannel.Result? = null

    init {
        ensureChannel()
        // 系统回收后保留的过期通知不再允许恢复。
        if (prefs.getLong(ISSUED_EXPIRY, 0) <= System.currentTimeMillis()) invalidate()
    }

    fun setForeground(value: Boolean) { foreground = value }

    fun available(): Boolean {
        if (closed || !notifications.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(
                activity, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        if (Build.VERSION.SDK_INT >= 26) {
            val manager = context.getSystemService(NotificationManager::class.java)
            if (manager.getNotificationChannel(CHANNEL_ID)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        }
        return true
    }

    fun requestPermission(result: MethodChannel.Result) {
        if (available()) { result.success(true); return }
        // 通知总开关/频道被关闭时，重复申请已有权限无效。
        if (Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(
                activity, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            result.success(false)
            return
        }
        if (activity.isFinishing || !ShortplayResumeCardState.shouldRequestPermission(
                Build.VERSION.SDK_INT, false, foreground,
                prefs.getBoolean("permission_requested", false), permissionResult != null)) {
            result.success(false)
            return
        }
        // 提交标记后再请求，旋转/重启或拒绝后不会重复打扰。
        if (!prefs.edit().putBoolean("permission_requested", true).commit()) {
            result.success(false)
            return
        }
        permissionResult = result
        ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST)
    }

    fun onPermissionResult(requestCode: Int) {
        if (requestCode != PERMISSION_REQUEST) return
        permissionResult?.success(available())
        permissionResult = null
    }

    fun prepare(arguments: Any?): Boolean {
        if (closed || !foreground || !available()) return false
        val parsed = ShortplayResumeCardState.parse(arguments as? Map<*, *>, System.currentTimeMillis()) ?: return false
        val sameCover = content?.token == parsed.token && content?.coverUrl == parsed.coverUrl
        content = parsed
        if (sameCover) {
            state.refresh(parsed)
        } else {
            generation = state.prepare(parsed)
            cover = null
            coverTask?.cancel(true)
        }
        // prepare 仅预热，不得在前台产生通知。
        val expected = generation
        if (!sameCover && parsed.coverUrl != null) {
            coverTask = worker.submit {
                val bitmap = downloadCover(parsed.coverUrl)
                main.post {
                    if (closed || !state.canPublish(expected, System.currentTimeMillis())) return@post
                    cover = bitmap
                    if (showing && !foreground) content?.let { publish(it, expected) }
                }
            }
        }
        return true
    }

    fun show(arguments: Any?): Boolean {
        if (closed || foreground || !available()) return false
        val parsed = ShortplayResumeCardState.parse(arguments as? Map<*, *>, System.currentTimeMillis()) ?: return false
        if (content?.token != parsed.token || content?.coverUrl != parsed.coverUrl) {
            cover = null
            coverTask?.cancel(true)
            generation = state.prepare(parsed)
        }
        // 后台不启动网络；使用前台缓存或内置占位。
        content = parsed
        state.refresh(parsed)
        if (prefs.getString(REMOVED_TOKEN, null) == parsed.token) state.swipedAway(parsed.token)
        showing = publish(parsed, generation)
        return showing
    }

    private fun publish(value: ShortplayResumeCardState.Content, expected: Long): Boolean {
        if (closed || foreground || !available() || !state.canPublish(expected, System.currentTimeMillis()) ||
            prefs.getString(REMOVED_TOKEN, null) == value.token) return false
        val click = Intent(context, MainActivity::class.java).apply {
            action = CLICK_ACTION
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(TOKEN_EXTRA, value.token)
        }
        val clickIntent = PendingIntent.getActivity(context, NOTIFICATION_ID, click,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val deleted = Intent(context, ShortplayResumeDismissReceiver::class.java).apply {
            action = DELETE_ACTION
            putExtra(TOKEN_EXTRA, value.token)
        }
        val deleteIntent = PendingIntent.getBroadcast(context, NOTIFICATION_ID, deleted,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val subtitle = value.displaySubtitle()
        val small = remoteViews(R.layout.shortplay_resume_notification, value, subtitle, clickIntent)
        val expanded = remoteViews(R.layout.shortplay_resume_notification_expanded, value, subtitle, clickIntent)
        val publicVersion = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_media_playback)
            .setContentTitle("继续观看")
            .setContentText("打开应用继续播放")
            .setContentIntent(clickIntent)
            .setSilent(true)
            .build()
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_media_playback)
            .setContentTitle(value.title)
            .setContentText(subtitle)
            .setCustomContentView(small)
            .setCustomBigContentView(expanded)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setContentIntent(clickIntent)
            .setDeleteIntent(deleteIntent)
            .setPublicVersion(publicVersion)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setSilent(true)
            .setOnlyAlertOnce(true)
            .setOngoing(false)
            .setAutoCancel(true)
            .setShowWhen(false)
            .setTimeoutAfter((value.expiresAtMs - System.currentTimeMillis()).coerceIn(1L, ShortplayResumeCardState.MAX_LIFETIME_MS))
            .build()
        // 在系统展示前落盘，点击冷启动只接收本地签发的 token。
        if (!prefs.edit().putString(ISSUED_TOKEN, value.token).putLong(ISSUED_EXPIRY, value.expiresAtMs).commit()) return false
        return try {
            notifications.notify(NOTIFICATION_ID, notification)
            true
        } catch (_: RuntimeException) { false }
    }

    private fun remoteViews(layout: Int, value: ShortplayResumeCardState.Content, subtitle: String, click: PendingIntent): RemoteViews {
        return RemoteViews(context.packageName, layout).apply {
            setTextViewText(R.id.shortplay_resume_title, value.title)
            setTextViewText(R.id.shortplay_resume_episode, subtitle)
            if (cover != null) setImageViewBitmap(R.id.shortplay_resume_cover, cover)
            setContentDescription(R.id.shortplay_resume_cover, "${value.title}封面")
            setOnClickPendingIntent(R.id.shortplay_resume_button, click)
        }
    }

    fun handleIntent(intent: Intent?) {
        if (intent?.action != CLICK_ACTION) return
        val token = intent.getStringExtra(TOKEN_EXTRA)
        intent.removeExtra(TOKEN_EXTRA)
        intent.action = null
        val valid = state.acceptClick(token, prefs.getString(ISSUED_TOKEN, null),
            prefs.getLong(ISSUED_EXPIRY, 0), System.currentTimeMillis())
        if (valid) channel.invokeMethod("onClick", token)
    }

    fun takePendingClick(): String? = state.takePendingClick()

    fun dismiss() {
        generation++
        state.dismiss()
        showing = false
        content = null
        coverTask?.cancel(true)
        coverTask = null
        cover = null
        notifications.cancel(NOTIFICATION_ID)
        prefs.edit().remove(REMOVED_TOKEN).apply()
        // 保留已签发 token 和本次已接收点击，避免 resumed 与 Intent 顺序竞态。
    }

    fun invalidate() {
        dismiss()
        state.invalidate()
        prefs.edit().remove(ISSUED_TOKEN).remove(ISSUED_EXPIRY).apply()
    }

    fun close() {
        closed = true
        state.dismiss()
        content = null
        cover = null
        worker.shutdownNow()
        permissionResult?.success(false)
        permissionResult = null
        channel.setMethodCallHandler(null)
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(CHANNEL_ID, "继续观看", NotificationManager.IMPORTANCE_LOW).apply {
            description = "影视或短剧暂停后，点击回到当前条目和观看进度"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
            lockscreenVisibility = NotificationCompat.VISIBILITY_PRIVATE
        })
    }

    private fun downloadCover(initialUrl: String): Bitmap? {
        return try {
            var address = initialUrl
            var image: ByteArray? = null
            for (redirect in 0..4) {
                if (!ShortplayResumeCardState.allowedCoverUrl(address) || Thread.currentThread().isInterrupted) return null
                val connection = URL(address).openConnection() as HttpURLConnection
                try {
                    connection.instanceFollowRedirects = false
                    connection.connectTimeout = 4000
                    connection.readTimeout = 4000
                    val status = connection.responseCode
                    if (status in 300..399) {
                        val location = connection.getHeaderField("Location") ?: return null
                        address = URL(URL(address), location).toExternalForm()
                        continue
                    }
                    if (status != 200 || connection.contentLength > 2 * 1024 * 1024) return null
                    connection.inputStream.use { input ->
                        val output = ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        while (true) {
                            if (Thread.currentThread().isInterrupted) return null
                            val count = input.read(buffer)
                            if (count < 0) break
                            if (output.size() + count > 2 * 1024 * 1024) return null
                            output.write(buffer, 0, count)
                        }
                        image = output.toByteArray()
                    }
                    break
                } finally { connection.disconnect() }
            }
            val bytes = image ?: return null
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var sample = 1
            while (bounds.outWidth / sample > 256 || bounds.outHeight / sample > 384) sample *= 2
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = sample })
        } catch (_: Exception) { null }
    }
}

class ShortplayResumeDismissReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ShortplayResumeCardManager.DELETE_ACTION) {
            ShortplayResumeCardManager.recordDismissal(context, intent.getStringExtra(ShortplayResumeCardManager.TOKEN_EXTRA))
        }
    }
}
