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
  document.documentElement.dataset.theme = mode;window.dispatchEvent(new Event('loom-theme'));
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) meta.setAttribute('content', mode === 'dark' ? '#212121' : '#3291EC');
}

export function getReduceMotion(): boolean {
  try { return localStorage.getItem(MOTION_KEY) === 'true'; } catch { return false; }
}

export function applyReduceMotion(reduce: boolean): void {
  try { localStorage.setItem(MOTION_KEY, String(reduce)); } catch { /* ignore */ }
  document.body.classList.toggle('no-page-transitions', reduce);
}

export const papers=['linear-gradient(125deg,#d9e8ae,#97cda0 44%,#bee5bb 65%,#e0d79a)','linear-gradient(130deg,#141128,#463666,#182541)','linear-gradient(145deg,#c8e8fd,#a28ada)','linear-gradient(120deg,#ffdabf,#f8a6ab)','linear-gradient(130deg,#13232c,#1c4955)','linear-gradient(145deg,#131313,#242424)'];
export function restoreAppearance(){
  document.body.classList.toggle('solid-ui',localStorage.getItem('loom.flat')==='1');
  const style=document.documentElement.style;
  for(const [key,fallback] of [['font',16],['radius',14],['pattern',11]] as const){
    const value=Number(localStorage.getItem('loom.'+key)??fallback);
    style.setProperty('--chat-'+key,key==='pattern'?String(value/100):value+'px');
  }
  const i=localStorage.getItem('loom.paper');
  if(i===null)style.removeProperty('--custom-paper');else style.setProperty('--custom-paper',papers[Number(i)]||papers[0]);
}
