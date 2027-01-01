package app.loom.messenger

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Base64
import android.webkit.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.File

/** Offline WASM runtime. No JS bridge, browser navigation or remote resource loading. */
internal class LoomTinyAsr(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "loom/tinyasr")
    private var clipId: Number? = null
    @Volatile private var view: WebView? = null
    private var pending: MethodChannel.Result? = null

    // View.postDelayed queues work until attachment. This offscreen WebView
    // never joins a window, even when a clip completes successfully.
    private val main = Handler(Looper.getMainLooper())
    private val deadline = Runnable { close("timeout") }

    private fun arm(ms: Long) {
        main.removeCallbacks(deadline)
        main.postDelayed(deadline, ms)
    }

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "cancelClip" -> {
                        val id = call.arguments as? Number
                        if (id != null && id.toLong() == clipId?.toLong()) close()
                        result.success(null)
                    }
                    "cancel" -> {
                        close()
                        result.success(null)
                    }
                    "open" -> {
                        close()
                        clipId = call.argument<Number>("clipId")
                        pending = result
                        open(call.argument<String>("lang") ?: "fa", call.argument<ByteArray>("clip"))
                    }
                    "push", "finish" -> {
                        val browser = checkNotNull(view)
                        check(pending == null)
                        pending = result
                        val arg = if (call.method == "finish") "null" else {
                            val pcm = checkNotNull(call.arguments as? ByteArray)
                            require(pcm.size <= 262144)
                            JSONObject.quote(Base64.encodeToString(pcm, Base64.NO_WRAP))
                        }
                        arm(30000L)
                        browser.evaluateJavascript("pushSpeech($arg)") { receive(browser, it) }
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                if (pending !== result) result.error("asr", "Speech unavailable", null)
                close()
            }
        }
    }

    private fun receive(browser: WebView, data: String?) {
        if (browser !== view) return
        val response = runCatching { JSONObject(data ?: "") }.getOrNull()
        if (response == null || response.opt("text") !is String) {
            close(response?.optString("error", "script") ?: "script")
        } else {
            main.removeCallbacks(deadline)
            val text = response.getString("text")
            pending?.success(text)
            pending = null
        }
    }

    private fun poll(browser: WebView) {
        if (browser !== view) return
        browser.evaluateJavascript("window.response || null") {
            if (browser !== view || pending == null) return@evaluateJavascript
            if (it == "null") main.postDelayed({ poll(browser) }, 100L)
            else receive(browser, it)
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun open(lang: String, clip: ByteArray?) {
        require(lang in setOf("fa", "en") && (clip?.size ?: 0) <= 24 * 1024 * 1024)
        val script = context.assets.open("tinyasr.js").bufferedReader().use { it.readText() }
        val browser = WebView(context)
        view = browser
        arm(if (clip == null || clip.size <= 256 * 1024) 35000L else 115000L)
        browser.settings.apply {
            allowFileAccess = false
            allowContentAccess = false
            blockNetworkLoads = true
            cacheMode = WebSettings.LOAD_NO_CACHE
            javaScriptEnabled = true
        }
        val base = "https://loom.invalid/"
        browser.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(v: WebView, request: WebResourceRequest) = true
            @Deprecated("Older WebView")
            override fun shouldOverrideUrlLoading(v: WebView, url: String) = true
            override fun shouldInterceptRequest(v: WebView, request: WebResourceRequest): WebResourceResponse {
                val url = request.url.toString()
                val stream = when (url) {
                    base + "clip" -> clip?.inputStream()
                    base + "decoded" -> clip?.let { bytes ->
                        runCatching { decodeVoiceAac(bytes) { view !== v }.inputStream() }.getOrNull()
                    }
                    base + "asr.wasm", base + "silero_vad.onnx.gz", base + "en-fa.tzf.gz" ->
                        runCatching { File(context.filesDir, "tinyasr-v1/" + url.removePrefix(base)).inputStream() }.getOrNull()
                    else -> null
                }
                return WebResourceResponse("application/octet-stream", null,
                    if (stream == null) 404 else 200, if (stream == null) "Denied" else "OK",
                    mapOf("Cache-Control" to "no-store"), stream ?: ByteArrayInputStream(byteArrayOf()))
            }
            private var started = false
            override fun onPageFinished(v: WebView, url: String) {
                if (v !== view || started) return
                started = true
                poll(v)
            }
            override fun onRenderProcessGone(v: WebView, detail: RenderProcessGoneDetail): Boolean {
                if (v === view) close("renderer")
                return true
            }
        }
        val html = """<!doctype html><meta charset="utf-8"><meta http-equiv="Content-Security-Policy"
            content="default-src 'none'; script-src 'unsafe-inline' 'wasm-unsafe-eval'; connect-src 'self'; base-uri 'none'">
            <script>$script
            openSpeech('$lang', ${clip == null});</script>"""
        browser.loadDataWithBaseURL(base, html, "text/html", "UTF-8", null)
    }

    private fun close(reason: String = "cancelled") {
        main.removeCallbacksAndMessages(null)
        clipId = null
        pending?.error("asr", "Speech unavailable", reason)
        pending = null
        val old = view
        view = null
        old?.destroy()
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        close()
    }
}
