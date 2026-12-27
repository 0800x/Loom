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

    fun pause() {
        generation++
        handler.removeCallbacksAndMessages(null)
    }

    fun watch(explicit: Boolean) {
        pause()
        val id = prefs.getLong("pending", -1)
        if (id == -1L) return
        if (explicit) prefs.edit().remove("asked").apply()
        val attempt = generation
        handler.postDelayed({ poll(id, attempt) }, 800)
    }

    private fun poll(id: Long, attempt: Int) {
        val manager = activity.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
        val expected = prefs.getString("expected", null) ?: return
        thread {
            val result = runCatching {
                val state = manager.query(DownloadManager.Query().setFilterById(id)).use {
                    check(it.moveToFirst())
                    it.getInt(it.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
                }
                check(state != DownloadManager.STATUS_FAILED)
                if (state != DownloadManager.STATUS_SUCCESSFUL) return@runCatching null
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
                    check(hash.digest().joinToString("") { "%02x".format(it) } == expected)
                    @Suppress("DEPRECATION")
                    val info = activity.packageManager.getPackageArchiveInfo(output.path, 0)
                    check(info?.packageName == activity.packageName)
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
                    handler.postDelayed({ poll(id, attempt) }, 2000)
                    return@post
                }
                runCatching {
                    checkNotNull(file)
                    if (Build.VERSION.SDK_INT >= 26 && !activity.packageManager.canRequestPackageInstalls()) {
                        file.delete()
                        if (!prefs.getBoolean("asked", false)) {
                            prefs.edit().putBoolean("asked", true).apply()
                            activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:"+activity.packageName)))
                        }
                        return@post
                    }
                    val uri = FileProvider.getUriForFile(activity, activity.packageName+".updates", file)
                    activity.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                    file.parentFile?.listFiles()?.filter { it != file && it.lastModified() < System.currentTimeMillis()-86400000L }?.forEach { it.delete() }
                }.onFailure {
                    file?.delete()
                    Toast.makeText(activity,"Update unavailable. Retry from About Loom.",Toast.LENGTH_LONG).show()
                }
                prefs.edit().remove("pending").remove("expected").remove("asked").apply()
                runCatching { manager.remove(id) }
            }
        }
    }
}
