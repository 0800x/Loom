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
export function registerSlot(present: boolean) {
  const id = currentSlot();
  sessionStorage.setItem(key, String(id));
  if (present) localStorage.setItem(key + '.' + id, '1');
  else localStorage.removeItem(key + '.' + id);
}
