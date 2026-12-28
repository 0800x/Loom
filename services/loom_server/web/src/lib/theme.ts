export type ThemeMode = 'light' | 'dark';
const THEME_KEY = 'loom.web.theme';
const MOTION_KEY = 'loom.web.reduceMotion';

export function getStoredTheme(): ThemeMode {
  try {
    const stored = localStorage.getItem(THEME_KEY);
    if (stored === 'dark' || stored === 'light') return stored;
  } catch { /* storage unavailable */ }
  return typeof matchMedia !== 'undefined' && matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
}

export function applyTheme(mode: ThemeMode): void {
  try { localStorage.setItem(THEME_KEY, mode); } catch { /* ignore */ }
  document.body.classList.toggle('theme-dark', mode === 'dark');
  document.documentElement.dataset.theme = mode;
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) meta.setAttribute('content', mode === 'dark' ? '#0D1512' : '#0B7D57');
}

export function getReduceMotion(): boolean {
  try { return localStorage.getItem(MOTION_KEY) === 'true'; } catch { return false; }
}

export function applyReduceMotion(reduce: boolean): void {
  try { localStorage.setItem(MOTION_KEY, String(reduce)); } catch { /* ignore */ }
  document.body.classList.toggle('no-page-transitions', reduce);
}
