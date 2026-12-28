package app.loom.messenger

import android.app.Activity
import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.widget.Toast
import androidx.core.content.FileProvider
import java.io.File
import java.security.MessageDigest
import kotlin.concurrent.thread

/** Only processes a download that was explicitly requested by the user. */
class LoomInstall(private val activity: Activity) {
    private val prefs = activity.getSharedPreferences("loom_release_checks", Context.MODE_PRIVATE)
    private val handler = Handler(Looper.getMainLooper())
    private var generation = 0

    private var phase = "idle"
    private var percent = -1
    fun status() = mapOf("phase" to phase, "percent" to percent)

    fun pause() {
        generation++
        handler.removeCallbacksAndMessages(null)
    }

    fun watch(explicit: Boolean) {
        pause()
        val id = prefs.getLong("pending", -1)
        if (id == -1L) return
        if (explicit) {
            prefs.edit().remove("asked").remove("opened").apply()
            percent = -1
        } else if (prefs.getLong("opened", -1L) == id) {
            @Suppress("DEPRECATION")
            val installed = activity.packageManager.getPackageInfo(activity.packageName, 0).versionName
            if (installed != null && installed == prefs.getString("targetVersion", null)) {
                phase = "idle"
                prefs.edit().remove("pending").remove("expected").remove("opened").remove("targetVersion").apply()
                thread {
                    runCatching { (activity.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager).remove(id) }
                    File(activity.cacheDir, "updates").listFiles()?.filter { it.name.startsWith("loom-") && it.extension == "apk" }?.forEach { it.delete() }
                }
            } else phase = "opened"
            return
        }
        phase = "downloading"
        val attempt = generation
        handler.postDelayed({ poll(id, attempt) }, 800)
    }

    private fun poll(id: Long, attempt: Int) {
        val manager = activity.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
        val expected = prefs.getString("expected", null) ?: return
        thread {
            var failure = "downloadFailed"
            val result = runCatching {
                val state = manager.query(DownloadManager.Query().setFilterById(id)).use {
                    check(it.moveToFirst())
                    val bytes = it.getLong(it.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR))
                    val total = it.getLong(it.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES))
                    val code = it.getInt(it.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
                    handler.post {
                        if (generation == attempt) {
                            percent = if (total > 0) (100L * bytes / total).toInt().coerceIn(0,100) else -1
                            phase = when (code) {
                                DownloadManager.STATUS_PAUSED -> "paused"
                                DownloadManager.STATUS_SUCCESSFUL -> "verifying"
                                else -> "downloading"
                            }
                        }
                    }
                    code
                }
                check(state != DownloadManager.STATUS_FAILED)
                if (state != DownloadManager.STATUS_SUCCESSFUL) return@runCatching null
                failure = "readFailed"
                val directory = File(activity.cacheDir, "updates").apply { mkdirs() }
                val output = File.createTempFile("loom-", ".apk", directory)
                try {
                    val hash = MessageDigest.getInstance("SHA-256")
                    manager.openDownloadedFile(id).let { fd ->
                        android.os.ParcelFileDescriptor.AutoCloseInputStream(fd).use { input ->
                            output.outputStream().use { out ->
                                val buf = ByteArray(65536)
                                var total = 0L
                                while (true) {
                                    val count = input.read(buf)
                                    if (count < 0) break
                                    total += count
                                    check(total <= 512L * 1024 * 1024)
                                    hash.update(buf, 0, count)
                                    out.write(buf, 0, count)
                                }
                            }
                        }
                    }
                    failure = "checksum"
                    check(hash.digest().joinToString("") { "%02x".format(it) } == expected)
                    failure = "package"
                    @Suppress("DEPRECATION")
                    val info = checkNotNull(activity.packageManager.getPackageArchiveInfo(output.path, 0))
                    check(info.packageName == activity.packageName)
                    prefs.getString("targetVersion", null)?.let { check(info.versionName == it) }
                    output
                } catch (e: Exception) {
                    output.delete()
                    throw e
                }
            }
            handler.post {
                val file = result.getOrNull()
                if (attempt != generation || activity.isFinishing || activity.isDestroyed || prefs.getLong("pending",-1) != id) {
                    file?.delete()
                    return@post
                }
                if (result.isSuccess && file == null) {
                    handler.postDelayed({ poll(id, attempt) }, 650)
                    return@post
                }
                runCatching {
                    checkNotNull(file)
                    failure = "installerFailed"
                    if (Build.VERSION.SDK_INT >= 26 && !activity.packageManager.canRequestPackageInstalls()) {
                        phase = "permission"
                        file.delete()
                        if (!prefs.getBoolean("asked", false)) {
                            prefs.edit().putBoolean("asked", true).apply()
                            activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:"+activity.packageName)))
                        }
                        return@post
                    }
                    val uri = FileProvider.getUriForFile(activity, activity.packageName+".updates", file)
                    val intent = Intent(Intent.ACTION_VIEW)
                        .setDataAndType(uri, "application/vnd.android.package-archive")
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    intent.clipData = android.content.ClipData.newRawUri("Loom", uri)
                    activity.startActivity(intent)
                    phase = "opened"
                    prefs.edit().putLong("opened", id).apply()
                    file.parentFile?.listFiles()?.filter { it != file && it.lastModified() < System.currentTimeMillis()-86400000L }?.forEach { it.delete() }
                }.onFailure {
                    phase = failure
                    file?.delete()
                    Toast.makeText(activity,"Update unavailable. Retry from About Loom.",Toast.LENGTH_LONG).show()
                }
                // Keep the requested download available for an explicit retry.
                // Returning from Settings rechecks permission on resume.
                if (phase == "opened" || phase == "installerFailed") return@post
                prefs.edit().remove("pending").remove("expected").remove("asked").apply()
                runCatching { manager.remove(id) }
            }
        }
    }
}
