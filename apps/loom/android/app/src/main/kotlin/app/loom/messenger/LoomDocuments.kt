package app.loom.messenger

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Environment
import android.provider.OpenableColumns
import android.widget.Toast
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/** Shares stay as URI grants until the user explicitly imports one inside a chat. */
class LoomDocuments(private val activity: Activity) {
    private var channel: MethodChannel? = null
    private var shared: Uri? = null
    private var pending: MethodChannel.Result? = null
    private var limit = 0L
    @Volatile private var closed = false

    @Suppress("DEPRECATION")
    fun receive(intent: Intent?) {
        if (intent?.action != Intent.ACTION_SEND) return
        val uri = runCatching { intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM) }.getOrNull()
        if (!valid(uri)) return
        shared = uri
        val fa = activity.resources.configuration.locales[0].language == "fa"
        Toast.makeText(activity, if (fa) "گفتگو ← پیوست ← فایل ← فایل اشتراکی"
            else "Open chat → Attach → File → Shared file", Toast.LENGTH_LONG).show()
        channel?.invokeMethod("shared", null)
    }

    private fun valid(uri: Uri?) = uri != null && uri.scheme == "content" &&
        !uri.authority.isNullOrBlank() && !uri.authority.orEmpty().substringAfterLast('@').startsWith(activity.packageName)

    @Suppress("DEPRECATION")
    fun bind(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "loom/documents").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "root" -> result.success(Environment.getExternalStorageDirectory().absolutePath)
                    "available" -> result.success(shared != null)
                    "discard" -> { shared = null; result.success(null) }
                    "import", "browse" -> {
                        if (pending != null) {
                            result.error("busy", null, null)
                            return@setMethodCallHandler
                        }
                        pending = result
                        limit = (call.arguments as? Number)?.toLong()?.coerceIn(1L, 134217728L) ?: 33554432L
                        if (call.method == "import") {
                            val uri = shared
                            shared = null
                            copy(uri)
                        } else {
                            try {
                                activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                    type = "*/*"
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                }, 9074)
                            } catch (_: Exception) {
                                pending = null
                                result.error("unavailable", null, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    fun onResult(code: Int, status: Int, data: Intent?): Boolean {
        if (code != 9074) return false
        if (status == Activity.RESULT_OK) copy(data?.data)
        else { pending?.success(null); pending = null }
        return true
    }

    private fun copy(uri: Uri?) {
        val result = pending ?: return
        if (uri == null || !valid(uri)) {
            pending = null
            result.error("invalid", null, null)
            return
        }
        val cap = limit
        Thread {
            val folder = File(activity.cacheDir, "loom_documents/${UUID.randomUUID()}")
            var error = "unreadable"
            val file = try {
                val resolver = activity.contentResolver
                val label = runCatching {
                    resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                        if (it.moveToFirst()) it.getString(0) else null
                    }
                }.getOrNull()
                val name = label.orEmpty().take(180).map {
                    if (it < ' ' || it in "\\/:*?\"<>|" || it in '\u202a'..'\u202e') '_' else it
                }.joinToString("").trim(' ', '.').ifEmpty { "document" }
                check(folder.mkdirs())
                val target = File(folder, if (name.toByteArray().size <= 240) name else "document")
                requireNotNull(resolver.openInputStream(uri)).use { input ->
                    target.outputStream().use { output ->
                        val buffer = ByteArray(65536)
                        var count = 0L
                        while (!closed) {
                            val n = input.read(buffer)
                            if (n < 0) break
                            check(n > 0)
                            count += n
                            if (count > cap) { error = "too_large"; break }
                            output.write(buffer, 0, n)
                        }
                        check(!closed && count in 1L..cap)
                    }
                }
                target
            } catch (_: Exception) {
                folder.deleteRecursively()
                null
            }
            activity.runOnUiThread {
                if (closed) { folder.deleteRecursively(); return@runOnUiThread }
                pending = null
                if (file == null) result.error(error, null, null) else result.success(file.path)
            }
        }.start()
    }

    fun dispose() {
        closed = true
        pending?.success(null)
        pending = null
        shared = null
        channel?.setMethodCallHandler(null)
        channel = null
    }
}
