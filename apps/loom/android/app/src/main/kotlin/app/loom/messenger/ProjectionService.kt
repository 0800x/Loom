package app.loom.messenger

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel

// Launched only after the user accepts Android's MediaProjection prompt.
class ProjectionService : Service() {
    companion object {
        private var pending: MethodChannel.Result? = null
        private var active = false
        fun handle(context: Context, method: String, result: MethodChannel.Result) {
            val intent = Intent(context, ProjectionService::class.java)
            when (method) {
                "start" -> {
                    if (pending != null || active) return result.error("busy", "Already sharing", null)
                    pending = result
                    try {
                        if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                        else context.startService(intent)
                        Handler(Looper.getMainLooper()).postDelayed({
                            if (pending === result) {
                                pending = null
                                context.stopService(intent)
                                result.error("timeout", "Capture unavailable", null)
                            }
                        }, 5000)
                    } catch (_: Exception) {
                        pending = null
                        result.error("denied", "Capture unavailable", null)
                    }
                }
                "stop" -> {
                    active = false
                    context.stopService(intent)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onBind(intent: Intent?) = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val result = pending ?: run { stopSelf(); return START_NOT_STICKY }
        pending = null
        try {
            val channel = "loom_screen_capture"
            val builder = if (Build.VERSION.SDK_INT >= 26) {
                getSystemService(NotificationManager::class.java).createNotificationChannel(
                    NotificationChannel(channel, "Screen sharing", NotificationManager.IMPORTANCE_LOW)
                )
                Notification.Builder(this, channel)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            val notice = builder.setSmallIcon(android.R.drawable.ic_menu_view)
                .setContentTitle("Loom is sharing your screen").setOngoing(true).build()
            if (Build.VERSION.SDK_INT >= 29) startForeground(8493, notice, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
            else startForeground(8493, notice)
            active = true
            result.success(null)
        } catch (_: Exception) {
            stopSelf()
            result.error("denied", "Capture unavailable", null)
        }
        return START_NOT_STICKY
    }
}
