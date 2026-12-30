// Keep private API responses, downloads, credentials and HTML out of Cache Storage.
const cacheName = 'loom-static-v1';
const offline = '/web/offline.html';
self.addEventListener('install', (event) =>
  event.waitUntil(caches.open(cacheName).then((cache) => cache.add(offline))),
);
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));
self.addEventListener('fetch', (event) => {
  const request = event.request,
    url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== location.origin || !url.pathname.startsWith('/web/')) return;
  if (request.mode === 'navigate') {
    event.respondWith(fetch(request).catch(() => caches.match(offline)));
  } else if (url.pathname.startsWith('/web/assets/') && !url.search && !request.headers.has('authorization')) {
    event.respondWith(
      (async () => {
        const cache = await caches.open(cacheName);
        const hit = await cache.match(request);
        if (hit) return hit;
        const response = await fetch(request);
        if (response.ok && !response.redirected && response.headers.get('cache-control')?.includes('immutable')) {
          try {
            await cache.put(request, response.clone());
            const keys = (await cache.keys()).filter((k) => k.url !== location.origin + offline);
            for (const k of keys.slice(0, Math.max(0, keys.length - 48))) await cache.delete(k);
          } catch {
            /* Quota pressure should never block startup. */
          }
        }
        return response;
      })(),
    );
  }
});

self.addEventListener('push', event => {
  let data;
  try { data = event.data?.json(); } catch { /* malformed push */ }
  if (![0,1,2,3].includes(data?.slot) || typeof data.chat !== 'string' || data.chat.length > 200) return;
  event.waitUntil(self.registration.showNotification('Loom', {
    tag: 'loom-inbox', body:'New messages', icon:'/web/brand/icon-192.png',
    data:{chat:data.chat,slot:data.slot},
  }));
});
self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil((async () => {
    const data=event.notification.data;
    const hash=data?.chat ? '#'+new URLSearchParams({chat:data.chat,slot:String(data.slot)}) : '';
    const windows = await self.clients.matchAll({ type: 'window' });
    const app = windows.find(client => new URL(client.url).pathname.startsWith('/web/'));
    if (!app) return self.clients.openWindow('/web/'+hash);
    if (hash) app.postMessage({kind:'open-chat',hash});
    return app.focus();
  })());
});
