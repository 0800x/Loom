// Single-threaded TinyASR file API, adapted from dkaraush/tinyasr web/index.html.
import assets from './assets.json';

const cacheName = 'loom-speech-72d3693';
async function asset(cache: Cache, file: keyof typeof assets, install: boolean) {
  const url = self.location.origin + '/web/speech/' + file;
  const response = install ? await fetch(url, {cache:'no-store', credentials:'omit'}) : await cache.match(url);
  if (!response?.ok || response.redirected) throw Error('Speech pack unavailable. Ask your node operator to install it.');
  const bytes = await response.arrayBuffer();
  const hash = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', bytes)),
    n => n.toString(16).padStart(2, '0')).join('');
  if (hash !== assets[file][1]) throw Error('Speech pack integrity check failed');
  if (install) await cache.put(url, new Response(bytes));
  return bytes;
}
async function unpack(input: ArrayBuffer) {
  const stream = new Blob([input]).stream().pipeThrough(new DecompressionStream('gzip'));
  return new Uint8Array(await new Response(stream).arrayBuffer());
}

async function recognize(cache: Cache, pcm: Float32Array, lang: string) {
  const {instance} = await WebAssembly.instantiate(await asset(cache, 'asr.wasm', false),
    {env:{now: () => performance.now() / 1000}});
  const x = instance.exports as unknown as Record<string, (...args: number[]) => number> & {memory: WebAssembly.Memory};
  const mem = () => new Uint8Array(x.memory.buffer);
  function put(bytes: Uint8Array) {
    const ptr = x.tinyasr_alloc(bytes.length);
    mem().set(bytes, ptr);
    return ptr;
  }
  function str(ptr: number) {
    const m = mem();
    const end = m.indexOf(0, ptr);
    if (end < 0) throw Error('Invalid recognition result');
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
  if (!model) throw Error(str(err) || 'Model initialization failed');
  const code = put(new TextEncoder().encode(lang + '\0'));
  const f = x.tinyasr_file_new(model, code, 1, err, 512);
  if (!f) throw Error(str(err) || 'Language unsupported');
  const words: string[] = [];
  function drain() {
    for (let r; (r = x.tinyasr_file_next(f));) {
      for (const word of JSON.parse(str(r))) words.push(word.text);
    }
  }
  for (let i=0; i<pcm.length; i+=80000) {
    const chunk = pcm.subarray(i, i+80000);
    const ptr = x.tinyasr_alloc(chunk.byteLength);
    new Float32Array(x.memory.buffer, ptr, chunk.length).set(chunk);
    x.tinyasr_file_push(f, ptr, chunk.length);
    x.tinyasr_dealloc(ptr, chunk.byteLength);
    drain();
  }
  x.tinyasr_file_finish(f);
  drain();
  x.tinyasr_file_free(f);
  return words.join(' ').trim();
}

self.onmessage = async ({data}) => {
  try {
    if (data.remove) {
      await caches.delete(cacheName);
    } else {
      const cache = await caches.open(cacheName);
      if (data.install) {
        let i = 0;
        for (const name of Object.keys(assets) as (keyof typeof assets)[]) {
          self.postMessage({ progress: 'Downloading file ' + (++i) + ' of 3' });
          await asset(cache, name, true);
        }
      } else {
        const text = await recognize(cache, data.pcm, data.lang);
        self.postMessage({ text });
        return;
      }
    }
    self.postMessage({text:'Done'});
  } catch (e) {
    self.postMessage({error: String(e)});
  }
};
