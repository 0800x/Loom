package app.loom.messenger

import android.annotation.SuppressLint
import android.app.Activity
import android.view.View
import android.view.ViewGroup
import android.content.pm.ApplicationInfo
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
internal class LoomTinyAsr(private val context: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "loom/tinyasr")
    private var clipId: Number? = null
    @Volatile private var view: WebView? = null
    private var pending: MethodChannel.Result? = null

    // Never depend on view attachment to schedule retries or deadlines.
    private val debug = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
    private var stage = ""
    private fun trace(value: String) {
        if (debug && stage != value) {
            stage = value
            android.util.Log.i("LoomSpeech", "stage=$value")
        }
    }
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
        browser.evaluateJavascript("window.response || {waiting: window.stage || 'page'}") {
            if (browser !== view || pending == null) return@evaluateJavascript
            val state = runCatching { JSONObject(it).optString("waiting") }.getOrNull()
            if (state.isNullOrEmpty()) {
                receive(browser, it)
            } else {
                // Never forward text, URLs or exception strings to diagnostics.
                if (state in setOf("page", "webview", "model", "pack", "decode", "inference")) trace(state)
                main.postDelayed({ poll(browser) }, 150L)
            }
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun open(lang: String, clip: ByteArray?) {
        require(lang in setOf("fa", "en") && (clip?.size ?: 0) <= 24 * 1024 * 1024)
        val script = context.assets.open("tinyasr.js").bufferedReader().use { it.readText() }
        trace("creating")
        arm(if (clip == null || clip.size <= 256 * 1024) 60000L else 115000L)
        val browser = WebView(context)
        view = browser
        // Give Chromium a foreground lifecycle. Detached renderers can be
        // throttled or discarded while the first model is still loading.
        browser.isFocusable = false
        browser.isClickable = false
        browser.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        browser.alpha = 0f
        browser.translationX = -2f
        context.addContentView(browser, ViewGroup.LayoutParams(1, 1))
        trace("attached")
        browser.settings.apply {
            allowFileAccess = false
            allowContentAccess = false
            blockNetworkLoads = true
            cacheMode = WebSettings.LOAD_NO_CACHE
            javaScriptEnabled = true
        }
        val base = "https://loom.invalid/"
        // Serve a single in-memory page at the same origin as the local assets.
        // No data URL, network fallback, iframe or cross-origin navigation.
        val html = """<!doctype html><html data-loom-asr="1"><head><meta charset="utf-8">
            <meta http-equiv="Content-Security-Policy"
            content="default-src 'none'; script-src 'wasm-unsafe-eval'; connect-src 'self'; base-uri 'none'">
            </head><body></body></html>"""
        browser.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(v: WebView, request: WebResourceRequest) = true
            @Deprecated("Older WebView")
            override fun shouldOverrideUrlLoading(v: WebView, url: String) = true
            override fun shouldInterceptRequest(v: WebView, request: WebResourceRequest): WebResourceResponse {
                val url = request.url.toString()
                if (request.isForMainFrame && url == base && request.method == "GET") {
                    if (debug) android.util.Log.i("LoomSpeech", "stage=shell")
                    return WebResourceResponse("text/html", "UTF-8", 200, "OK",
                        mapOf("Cache-Control" to "no-store"), html.byteInputStream())
                }
                val stream = if (request.isForMainFrame || request.method != "GET" || v !== view) null else when (url) {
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
            override fun onReceivedError(v: WebView, request: WebResourceRequest, error: WebResourceError) {
                if (v === view && request.isForMainFrame) {
                    if (debug) trace("load-error-" + error.errorCode)
                    close("document")
                }
            }
            private var started = false
            override fun onPageFinished(v: WebView, url: String) {
                if (v !== view || started || url != base) return
                started = true
                // Keep bundled code out of the HTML parser. A missing document,
                // parse error or failed start must not look like slow inference.
                trace("bootstrap")
                val start = """(() => {
                    if (document.baseURI !== '$base') return 'origin';
                    if (document.documentElement.getAttribute('data-loom-asr') !== '1') return 'document';
                    $script
                    window.pushSpeech = pushSpeech;
                    void openSpeech('$lang', ${clip == null});
                    return window.stage ? 'started' : 'script';
                })()"""
                v.evaluateJavascript(start) { reply ->
                    if (v !== view || pending == null) return@evaluateJavascript
                    when (reply) {
                        "\"started\"" -> poll(v)
                        "\"document\"" -> close("document")
                        "\"origin\"" -> close("origin")
                        else -> close("bootstrap")
                    }
                }
            }
            override fun onRenderProcessGone(v: WebView, detail: RenderProcessGoneDetail): Boolean {
                if (v === view) close("renderer")
                return true
            }
        }
        trace("loading")
        browser.loadUrl(base)
    }

    private fun close(reason: String = "cancelled") {
        main.removeCallbacksAndMessages(null)
        clipId = null
        pending?.error("asr", "Speech unavailable", reason)
        pending = null
        val old = view
        view = null
        if (old != null) {
            (old.parent as? ViewGroup)?.removeView(old)
            old.destroy()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        close()
    }
}
