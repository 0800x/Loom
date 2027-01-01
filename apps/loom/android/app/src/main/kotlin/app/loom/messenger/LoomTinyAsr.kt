package app.loom.messenger

import android.annotation.SuppressLint
import android.content.Context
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
    private var view: WebView? = null
    private var pending: MethodChannel.Result? = null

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
        val text = runCatching { JSONObject(data ?: "").getString("text") }.getOrNull()
        if (text == null) close() else {
            pending?.success(text)
            pending = null
        }
    }

    private fun poll(browser: WebView) {
        if (browser !== view) return
        browser.evaluateJavascript("window.response || null") {
            if (it == "null") browser.postDelayed({ poll(browser) }, 100)
            else receive(browser, it)
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun open(lang: String, clip: ByteArray?) {
        require(lang in setOf("fa", "en") && (clip?.size ?: 0) <= 24 * 1024 * 1024)
        val script = context.assets.open("tinyasr.js").bufferedReader().use { it.readText() }
        val browser = WebView(context)
        view = browser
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
                    base + "asr.wasm", base + "silero_vad.onnx.gz", base + "en-fa.tzf.gz" ->
                        runCatching { File(context.filesDir, "tinyasr-v1/" + url.removePrefix(base)).inputStream() }.getOrNull()
                    else -> null
                }
                return WebResourceResponse("application/octet-stream", null,
                    if (stream == null) 404 else 200, if (stream == null) "Denied" else "OK",
                    mapOf("Cache-Control" to "no-store"), stream ?: ByteArrayInputStream(byteArrayOf()))
            }
            override fun onPageFinished(v: WebView, url: String) {
                if (v === view && url == base) poll(v)
            }
        }
        val html = """<!doctype html><meta charset="utf-8"><meta http-equiv="Content-Security-Policy"
            content="default-src 'none'; script-src 'unsafe-inline' 'wasm-unsafe-eval'; connect-src 'self'; base-uri 'none'">
            <script>$script
            openSpeech('$lang', ${clip == null});</script>"""
        browser.loadDataWithBaseURL(base, html, "text/html", "UTF-8", null)
    }

    private fun close() {
        clipId = null
        pending?.error("asr", "Speech unavailable", null)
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
