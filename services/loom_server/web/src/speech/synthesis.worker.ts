import engineUrl from 'espeak-ng/dist/espeak-ng.js?url';
import wasmUrl from 'espeak-ng/dist/espeak-ng.wasm?url';

async function load() {
  const url = new URL(wasmUrl, self.location.origin);
  url.searchParams.set('pack', 'espeak-1.0.2');
  const cache = 'caches' in self ? await caches.open('loom-espeak-1.0.2').catch(() => undefined) : undefined;
  const cached = await cache?.match(url);
  const response = cached || await fetch(url, {credentials: 'omit', redirect: 'error', cache:'no-store'});
  if (!response.ok || !response.body) throw Error();
  const bytes = new Uint8Array(18485010);
  const reader = response.body.getReader();
  let received = 0, percent = -1;
  for (;;) {
    const {value, done} = await reader.read();
    if (done) break;
    bytes.set(value, received);
    received += value.byteLength;
    const next = Math.floor(received * 100 / bytes.length);
    if (!cached && next !== percent) self.postMessage({percent: percent = next});
  }
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
  if (Array.from(digest, b => b.toString(16).padStart(2, '0')).join('') !==
      '10d24bb7e4124e983aa9cd8cd96c52c8ea4b607d81956ec70846684e2827d532' || received !== bytes.length) {
    await cache?.delete(url);
    throw Error();
  }
  if (!cached && cache) await cache.put(url, new Response(bytes)).catch(() => {});
  const {default: run} = await import(/* @vite-ignore */ new URL(engineUrl, self.location.origin).href);
  return {run, bytes};
}
let engine: ReturnType<typeof load> | undefined;
self.onmessage = async ({data}) => {
  try {
    const {run, bytes} = await (engine ??= load());
    const module = await run({wasmBinary: bytes, arguments: ['-v', data.language, ...(data.language === 'fa' ? ['-s', '155'] : []), '-w', 'out.wav', '--', data.text]});
    const wav = module.FS.readFile('out.wav') as Uint8Array;
    if (wav.length <= 44) throw Error();
    self.postMessage(wav.buffer, {transfer: [wav.buffer as ArrayBuffer]});
  } catch { self.postMessage(null); }
};
