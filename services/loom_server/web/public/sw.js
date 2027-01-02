// Keep private API responses, downloads, credentials and HTML out of Cache Storage.
const cacheName = 'loom-static-v1';
const offline = '/web/offline.html';
const retry = '/web/offline-retry.js';
self.addEventListener('install', (event) =>
  event.waitUntil(caches.open(cacheName).then((cache) => cache.addAll([offline, retry]))),
);
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));
self.addEventListener('fetch', (event) => {
  const request = event.request,
    url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== location.origin || !url.pathname.startsWith('/web/')) return;
  if (request.mode === 'navigate') {
    event.respondWith(fetch(request).catch(() => caches.match(offline)));
  } else if (url.pathname === retry && !url.search && request.destination === 'script') {
    event.respondWith(caches.open(cacheName).then(async cache => (await cache.match(retry)) || fetch(request)));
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
            const keys = (await cache.keys()).filter((k) => k.url !== location.origin + offline && k.url !== location.origin + retry);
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

function validTarget(data) {
  return [0, 1, 2, 3].includes(data?.slot) && typeof data.chat === 'string'
    && data.chat.length > 0 && data.chat.length <= 200;
}

self.addEventListener('push', event => {
  let data;
  try { data = event.data?.json(); } catch { return; }
  if (!validTarget(data)) return;
  event.waitUntil(self.registration.showNotification('Loom', {
    tag: 'loom-inbox-' + data.slot, body: 'New messages', icon: '/web/brand/icon-192.png',
    data: { chat: data.chat, slot: data.slot },
    actions: [{ action: 'open', title: 'Open chat' }, { action: 'dismiss', title: 'Dismiss' }],
  }));
});

// A locked, loading or old tab cannot receive a chat link. Probe without
// sending a conversation identifier and keep the click activation short.
function requestReply(client, message) {
  return new Promise(resolve => {
    const { port1, port2 } = new MessageChannel();
    const finish = slot => {
      clearTimeout(timer);
      port1.close();
      resolve(slot);
    };
    const timer = setTimeout(() => finish(null), 350);
    port1.onmessage = event => finish(event.data);
    try {
      client.postMessage(message, [port2]);
    } catch { finish(null); }
  });
}

async function openInbox(data) {
  const windows = (await self.clients.matchAll({ type: 'window' }))
    .filter(client => new URL(client.url).pathname.startsWith('/web/'));
  if (!validTarget(data)) {
    if (windows.length) {
      try { return await windows[0].focus(); } catch { /* tab closed */ }
    }
    return self.clients.openWindow('/web/');
  }
  const hash = '#' + new URLSearchParams({ chat: data.chat, slot: String(data.slot) });
  const slots = await Promise.all(windows.map(client =>
    requestReply(client, { kind: 'loom-inbox-probe-v2' })));
  for (const [index, client] of windows.entries()) {
    if (slots[index] !== data.slot) continue;
    try {
      await client.focus();
      // A tab can lock or switch accounts while focus is pending. A
      // successful postMessage alone does not mean the link was accepted.
      if (await requestReply(client, { kind: 'open-chat', hash }) === true) return;
    } catch { /* try another tab or launch the app */ }
  }
  return self.clients.openWindow('/web/' + hash);
}

self.addEventListener('notificationclick', event => {
  event.notification.close();
  if (event.action !== 'dismiss') event.waitUntil(openInbox(event.notification.data));
});
