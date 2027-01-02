// Keep the original database untouched. Only opaque slot numbers are public.
const key = 'loom.web.account';
export const slots = [0, 1, 2, 3] as const;
export type Slot = (typeof slots)[number];
export function currentSlot(): Slot {
  if (typeof window === 'undefined') return 0;
  const id = Number(sessionStorage.getItem(key) ?? localStorage.getItem(key));
  const slot = slots.find((s) => s === id) ?? 0;
  sessionStorage.setItem(key, String(slot));
  return slot;
}
export function selectSlot(id: Slot) {
  if (
    document.querySelector('.call-panel,.group-room[data-active=true]') &&
    !confirm('Leave the call and switch account?')
  )
    return;
  sessionStorage.setItem(key, String(id));
  localStorage.setItem(key, String(id));
  location.reload();
}
export function registered(id: Slot) {
  return localStorage.getItem(key + '.' + id) === '1';
}
export function onSlotRemoved(callback: () => void) {
  const marker = key + '.' + currentSlot();
  const removed = (event: StorageEvent) => {
    if (event.storageArea === localStorage && event.key === marker && event.newValue === null &&
        localStorage.getItem(marker) === null) callback();
  };
  window.addEventListener('storage', removed);
  return () => window.removeEventListener('storage', removed);
}

export function registerSlot(present: boolean) {
  const id = currentSlot();
  sessionStorage.setItem(key, String(id));
  if (present) localStorage.setItem(key + '.' + id, '1');
  else localStorage.removeItem(key + '.' + id);
}

// A notification may start in a fresh window with a different default account.
// Select only for this tab, before constructing the account's IndexedDB store.
export function notificationSlot(hash: string): Slot | undefined {
  const params = new URLSearchParams(hash.slice(1));
  const chat = params.get('chat');
  if (!chat || chat.length > 200 || params.getAll('chat').length !== 1 ||
      params.getAll('slot').length !== 1) return;
  return slots.find(slot => String(slot) === params.get('slot'));
}

export function acceptNotificationSlot(slot: Slot) {
  if (notificationSlot(location.hash) !== slot || !registered(slot)) return false;
  sessionStorage.setItem(key, String(slot));
  return true;
}

// A registration is shared by all four accounts. Close only alerts for the
// departing slot, without unsubscribing another account's browser endpoint.
export async function dismissAlerts(slot: Slot, kind?: 'inbox' | 'unread') {
  if (typeof navigator === 'undefined' || !navigator.serviceWorker) return;
  try {
    const registration = await navigator.serviceWorker.getRegistration('/web/');
    if (!registration?.getNotifications) return;
    const tags = (kind ? [kind] : ['inbox', 'unread']).map(name => 'loom-' + name + '-' + slot);
    for (const notification of await registration.getNotifications()) {
      if (tags.includes(notification.tag)) notification.close();
    }
  } catch {
    // A denied notification permission must not interrupt local key deletion.
  }
}
