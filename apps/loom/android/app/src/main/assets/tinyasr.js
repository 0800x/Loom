// Android copy of web/src/speech/worker.ts, adapted from dkaraush/tinyasr.
const assets = {
  "asr.wasm": [
    "https://raw.githubusercontent.com/dkaraush/tinyasr/ded454fb883c967cbb970a866170ada4b7f85fc9/web/tinyasr.wasm",
    "feaf674f85b66ff80243397f3c10f103d5eef92ffae277490601ea45af2eb0e7"
  ],
  "silero_vad.onnx.gz": [
    "https://huggingface.co/TelegramMessenger/TinyASR/resolve/72d3693c9cebc8e41cdcf687e4d3c7f7dab0c92e/models/silero_vad.onnx.gz",
    "4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13"
  ],
  "en-fa.tzf.gz": [
    "https://huggingface.co/TelegramMessenger/TinyASR/resolve/72d3693c9cebc8e41cdcf687e4d3c7f7dab0c92e/models/en-fa.tzf.gz",
    "026ec5da9f9eede7619f2c18e1fe2766a389dd6368f998572d2edc7cb9e36411"
  ]
};
async function asset(cache, file, install) {
    window.stage = 'pack';
    const url = new URL(file, document.baseURI);
    const response = await fetch(url, { cache: "no-store" });
    if (!response?.ok || response.redirected)
        throw Error('Speech pack unavailable. Ask your node operator to install it.');
    const bytes = await response.arrayBuffer();
    const hash = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', bytes)), n => n.toString(16).padStart(2, '0')).join('');
    if (hash !== assets[file][1])
        throw Error('Speech pack integrity check failed');
    window.stage = 'model';
    return bytes;
}
async function unpack(input) {
    const stream = new Blob([input]).stream().pipeThrough(new DecompressionStream('gzip'));
    return new Uint8Array(await new Response(stream).arrayBuffer());
}
async function initialize(cache, lang, live) {
    const { instance } = await WebAssembly.instantiate(await asset(cache, 'asr.wasm', false), { env: { now: () => performance.now() / 1000 } });
    const x = instance.exports;
    const mem = () => new Uint8Array(x.memory.buffer);
    function put(bytes) {
        const ptr = x.tinyasr_alloc(bytes.length);
        mem().set(bytes, ptr);
        return ptr;
    }
    function str(ptr) {
        const m = mem();
        const end = m.indexOf(0, ptr);
        if (end < 0)
            throw Error('Invalid recognition result');
        return new TextDecoder().decode(m.subarray(ptr, end));
    }
    const weights = await unpack(await asset(cache, 'en-fa.tzf.gz', false));
    const vad = await unpack(await asset(cache, 'silero_vad.onnx.gz', false));
    const err = x.tinyasr_alloc(512);
    mem()[err] = 0;
    const a = put(weights), v = put(vad);
    const model = x.tinyasr_load(a, weights.length, v, vad.length, err, 512);
    x.tinyasr_dealloc(a, weights.length);
    x.tinyasr_dealloc(v, vad.length);
    if (!model)
        throw Error(str(err) || 'Model initialization failed');
    const code = put(new TextEncoder().encode(lang + '\0'));
    const render = (words) => words.map(w => (w.join ? '' : ' ') + w.text).join('').trim();
    if (live) {
        const session = x.tinyasr_session_new(model, code, x.tinyasr_clock(), 1, 0, err, 512);
        if (!session)
            throw Error(str(err) || 'Language unsupported');
        const words = [];
        let pending = [];
        return (pcm) => {
            let result;
            if (pcm) {
                const ptr = x.tinyasr_alloc(pcm.byteLength);
                new Float32Array(x.memory.buffer, ptr, pcm.length).set(pcm);
                result = x.tinyasr_session_push(session, ptr, pcm.length);
                x.tinyasr_dealloc(ptr, pcm.byteLength);
            }
            else {
                result = x.tinyasr_session_finish(session);
            }
            for (const event of JSON.parse(str(result))) {
                if (event.type === 'partial')
                    pending = [...event.open, ...event.tail];
                if (event.type === 'replace' || event.type === 'commit') {
                    if (event.type === 'replace')
                        words.length = 0;
                    words.push(...event.words);
                    pending = [];
                }
            }
            if (!pcm)
                x.tinyasr_session_free(session);
            return render([...words, ...pending]);
        };
    }
    return (pcm) => {
        if (!pcm)
            throw Error('Missing audio');
        const f = x.tinyasr_file_new(model, code, 1, err, 512);
        if (!f)
            throw Error(str(err) || 'Language unsupported');
        const words = [];
        function drain() {
            for (let r; (r = x.tinyasr_file_next(f));) {
                for (const word of JSON.parse(str(r)))
                    words.push(word);
            }
        }
        for (let i = 0; i < pcm.length; i += 80000) {
            const chunk = pcm.subarray(i, i + 80000);
            const ptr = x.tinyasr_alloc(chunk.byteLength);
            new Float32Array(x.memory.buffer, ptr, chunk.length).set(chunk);
            x.tinyasr_file_push(f, ptr, chunk.length);
            x.tinyasr_dealloc(ptr, chunk.byteLength);
            drain();
        }
        x.tinyasr_file_finish(f);
        drain();
        x.tinyasr_file_free(f);
        return render(words);
    };
}
let engine;
async function openSpeech(lang, live) {
    try {
        window.stage = 'webview';
        if (!window.isSecureContext || !crypto.subtle || !window.WebAssembly ||
            !window.DecompressionStream) throw Error('Unsupported runtime');
        engine = await initialize(null, lang, live);
        if (live) {
            window.response = { text:'' };
            return;
        }
        window.stage = 'decode';
        const response = await fetch(new URL('clip', document.baseURI), {cache:'no-store'});
        if (!response.ok) throw Error('Missing clip');
        const audio = await response.arrayBuffer();
        const decode = bytes => new OfflineAudioContext(1,1,16000).decodeAudioData(bytes);
        const withDeadline = async bytes => {
            let timer;
            try {
                return await Promise.race([decode(bytes), new Promise((_, reject) => {
                    timer = setTimeout(() => reject(Error('Audio decode timeout')), 8000);
                })]);
            } finally {
                clearTimeout(timer);
            }
        };
        const decoded = await withDeadline(audio).catch(async () => {
            const local = await fetch(new URL('decoded', document.baseURI), {cache:'no-store'});
            if (!local.ok) throw Error('Unsupported audio');
            return withDeadline(await local.arrayBuffer());
        });
        if (decoded.duration > 300) throw Error('Clip too long');
        window.stage = 'inference';
        const samples = decoded.getChannelData(0);
        let text = engine(samples);
        // Short utterances ending at the recording boundary can miss VAD
        // finalization. Retry only empty results with quiet leading/trailing PCM.
        if (!text && decoded.duration <= 10) {
            const padded = new Float32Array(samples.length + 24000);
            padded.set(samples, 8000);
            text = engine(padded);
        }
        window.response = {text};
    } catch (_) {
        window.response = {error:window.stage};
    }
}
function pushSpeech(chunk) {
    try {
        if (chunk === null) return {text:engine()};
        const bytes = Uint8Array.from(atob(chunk), c => c.charCodeAt(0));
        return {text:engine(Float32Array.from(new Int16Array(bytes.buffer), n => n / 32768))};
    } catch (_) {
        return {error:'inference'};
    }
}
