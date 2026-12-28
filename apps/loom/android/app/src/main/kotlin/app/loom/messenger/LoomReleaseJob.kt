package app.loom.messenger

import android.app.*
import android.app.job.*
import android.content.*
import android.net.Uri
import android.os.*
import org.json.JSONArray
import java.net.URL
import javax.net.ssl.HttpsURLConnection
import kotlin.concurrent.thread

/** Metadata only. Never fetch or install a package in the background. */
class LoomReleaseJob : JobService() {
    private var running: JobParameters? = null

    override fun onStartJob(params: JobParameters): Boolean {
        if (!enabled(this)) return false
        running = params
        thread(name = "Loom release check") {
            val result = runCatching { latest(this) }
            mainExecutorCompat {
                if (running !== params) return@mainExecutorCompat
                running = null
                val version = result.getOrNull()
                if (version != null && enabled(this)) runCatching { announce(version) }
                jobFinished(params, result.isFailure)
            }
        }
        return true
    }

    private fun mainExecutorCompat(action: () -> Unit) {
        Handler(Looper.getMainLooper()).post { action() }
    }

    override fun onStopJob(params: JobParameters): Boolean {
        running = null
        return true
    }

    @Suppress("DEPRECATION")
    private fun announce(version: String) {
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!manager.areNotificationsEnabled() || prefs.getString("announced", "") == version) return
        val fa = resources.configuration.locales[0].language == "fa"
        val channel = "loom_updates"
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(channel,
                if (fa) "به‌روزرسانی" else "App updates", NotificationManager.IMPORTANCE_DEFAULT))
            if (manager.getNotificationChannel(channel)?.importance == NotificationManager.IMPORTANCE_NONE) return
            Notification.Builder(this, channel)
        } else Notification.Builder(this)
        val intent = Intent(this, LoomDownloadReceiver::class.java).putExtra("version",version)
        val open = PendingIntent.getBroadcast(this, ID, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        manager.notify(ID, builder.setSmallIcon(R.mipmap.ic_launcher).setAutoCancel(true)
            .setContentTitle(if (fa) "نسخهٔ $version لوم منتشر شد" else "Loom $version is available")
            .setContentText(if (fa) "دانلود برای این دستگاه" else "Download for this device")
            .setContentIntent(open).build())
        prefs.edit().putString("announced", version).apply()
    }

    companion object {
        private const val ID = 670731
        private const val PREFS = "loom_release_checks"
        fun enabled(context: Context) = context.getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean("githubOptIn", false)

        fun schedule(context: Context, enable: Boolean = enabled(context)) {
            val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            context.getSharedPreferences(PREFS, MODE_PRIVATE).edit().putBoolean("githubOptIn", enable).apply()
            if (!enable) {
                scheduler.cancel(ID)
                (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(ID)
                return
            }
            if (scheduler.getPendingJob(ID) == null)
                scheduler.schedule(JobInfo.Builder(ID, ComponentName(context, LoomReleaseJob::class.java))
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPeriodic(12L * 3600000).setPersisted(true).build())
        }

        @Synchronized fun download(context: Context, version: String): Boolean {
            val prefs = context.getSharedPreferences(PREFS, MODE_PRIVATE)
            val tag = prefs.getString("tag", null) ?: return false
            val abi = prefs.getString("abi", null) ?: return false
            if (abi !in Build.SUPPORTED_ABIS || abi !in listOf("arm64-v8a","armeabi-v7a","x86_64")) return false
            if (!Regex("""(?:preview-|v)?([0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6})(?:-[a-f0-9]{12})?""").matchEntire(tag)
                    .let { it?.groupValues?.get(1) == version }) return false
            val file = "Loom-$version-$abi.apk"
            val uri = Uri.parse("https://github.com/0800x/Loom/releases/download/$tag/$file")
            val manager = context.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
            val digest = prefs.getString("digest", null) ?: return false
            if (!digest.matches(Regex("[0-9a-f]{64}"))) return false
            val previous = prefs.getLong("pending", -1)
            if (previous != -1L && prefs.getString("expected", "") == digest) {
                manager.query(DownloadManager.Query().setFilterById(previous))?.use {
                    if (it.moveToFirst() && it.getInt(it.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS)) != DownloadManager.STATUS_FAILED) return true
                }
            }
            if (previous != -1L) manager.remove(previous)
            val id = manager.enqueue(DownloadManager.Request(uri).setTitle(file)
                .setMimeType("application/vnd.android.package-archive")
                .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
                .setDestinationInExternalFilesDir(context, Environment.DIRECTORY_DOWNLOADS, "update-$digest.apk"))
            prefs.edit().putString("targetVersion",version).remove("opened").putLong("pending",id).putString("expected",digest).remove("asked").apply()
            return true
        }

        private val versions = compareBy<List<Int>>({ it[0] }, { it[1] }, { it[2] })
        @Suppress("DEPRECATION")
        fun latest(context: Context): String? {
            val installed = context.packageManager.getPackageInfo(context.packageName, 0)
                .versionName!!.substringBefore('+').split('.').map { it.toInt() }
            val connection = URL("https://api.github.com/repos/0800x/Loom/releases?per_page=30").openConnection() as HttpsURLConnection
            val releases = try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = 8000
                connection.readTimeout = 10000
                connection.setRequestProperty("User-Agent", "Loom-Update")
                check(connection.responseCode == 200)
                JSONArray(connection.inputStream.bufferedReader().use { it.readText() })
            } finally { connection.disconnect() }
            val tag = Regex("""(?:preview-|v)?([0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6})(?:-[a-f0-9]{12})?""")
            var newest = installed
            var selectedTag: String? = null
            var digest: String? = null
            var selectedAbi: String? = null
            for (i in 0 until releases.length()) {
                val release = releases.getJSONObject(i)
                if (release.optBoolean("draft")) continue
                val match = tag.matchEntire(release.optString("tag_name")) ?: continue
                val candidate = match.groupValues[1].split('.').map { it.toInt() }
                if (versions.compare(candidate, newest) <= 0) continue
                val assets = release.optJSONArray("assets") ?: continue
                val abi = Build.SUPPORTED_ABIS.firstOrNull { arch ->
                    arch in listOf("arm64-v8a","armeabi-v7a","x86_64") &&
                    (0 until assets.length()).any { index ->
                        val asset = assets.optJSONObject(index) ?: return@any false
                        asset.optString("name") == "Loom-${match.groupValues[1]}-$arch.apk" &&
                            asset.optString("state") == "uploaded" && asset.optString("digest").matches(Regex("sha256:[0-9a-f]{64}"))
                    }
                } ?: continue
                digest = (0 until assets.length()).mapNotNull { assets.optJSONObject(it) }
                    .first { it.optString("name") == "Loom-${match.groupValues[1]}-$abi.apk" }.getString("digest").removePrefix("sha256:")
                newest = candidate
                selectedTag = match.value
                selectedAbi = abi
            }
            if (selectedTag != null) context.getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                .putString("digest", digest).putString("tag", selectedTag).putString("abi", selectedAbi).apply()
            return if (newest == installed) null else newest.joinToString(".")
        }
    }
}

class LoomDownloadReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val version = intent.getStringExtra("version") ?: return
        if (!runCatching { LoomReleaseJob.download(context,version) }.getOrDefault(false)) {
            android.widget.Toast.makeText(context, "Open Loom to check for updates", android.widget.Toast.LENGTH_LONG).show()
        }
    }
}
