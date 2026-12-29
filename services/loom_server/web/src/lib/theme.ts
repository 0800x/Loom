import colors from '../../web-a/styles/themes.json';
export type ThemeMode = 'light' | 'dark';
const THEME_KEY = 'loom.web.theme';
const MOTION_KEY = 'loom.web.reduceMotion';

export function getStoredTheme(): ThemeMode {
  try {
    const stored = localStorage.getItem(THEME_KEY);
    if (stored === 'dark' || stored === 'light') return stored;
  } catch {
    /* storage unavailable */
  }
  return typeof matchMedia !== 'undefined' && matchMedia('(prefers-color-scheme: dark)').matches
    ? 'dark'
    : 'light';
}

export function usesSystem() {
  return !localStorage.getItem(THEME_KEY);
}
export function followSystem() {
  localStorage.removeItem(THEME_KEY);
  applyTheme(getStoredTheme(), false);
}
export function applyTheme(mode: ThemeMode, persist = true): void {
  applyChatColors(mode);
  try {
    if (persist) localStorage.setItem(THEME_KEY, mode);
  } catch {
    /* ignore */
  }
  document.body.classList.toggle('theme-dark', mode === 'dark');
  document.documentElement.dataset.theme = mode;
  window.dispatchEvent(new Event('loom-theme'));
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) meta.setAttribute('content', mode === 'dark' ? '#212121' : '#3291EC');
}

export function getReduceMotion(): boolean {
  try {
    return localStorage.getItem(MOTION_KEY) === 'true';
  } catch {
    return false;
  }
}

export function applyReduceMotion(reduce: boolean): void {
  try {
    localStorage.setItem(MOTION_KEY, String(reduce));
  } catch {
    /* ignore */
  }
  document.body.classList.toggle('no-page-transitions', reduce);
}

export const papers = [
  'linear-gradient(125deg,#d9e8ae,#97cda0 44%,#bee5bb 65%,#e0d79a)',
  'linear-gradient(130deg,#141128,#463666,#182541)',
  'linear-gradient(145deg,#c8e8fd,#a28ada)',
  'linear-gradient(120deg,#ffdabf,#f8a6ab)',
  'linear-gradient(130deg,#13232c,#1c4955)',
  'linear-gradient(145deg,#131313,#242424)',
];
export function restoreAppearance() {
  applyChatColors(getStoredTheme());
  document.body.classList.toggle('solid-ui', localStorage.getItem('loom.flat') === '1');
  const style = document.documentElement.style;
  for (const [key, fallback] of [
    ['font', 16],
    ['radius', 14],
    ['pattern', 11],
  ] as const) {
    const value = Number(localStorage.getItem('loom.' + key) ?? fallback);
    style.setProperty('--chat-' + key, key === 'pattern' ? String(value / 100) : value + 'px');
  }
  const i = localStorage.getItem('loom.paper');
  if (i === null) style.removeProperty('--custom-paper');
  else style.setProperty('--custom-paper', papers[Number(i)] || papers[0]);
}

export const chatThemes = [
  ['Classic', '🌙', '#E1FFC7', '#766AC8', -1],
  ['Lagoon', '🐳', '#b2ede5', '#197d82', 4],
  ['Orchid', '🌸', '#f6d5f1', '#98487b', 2],
  ['Dusk', '🌆', '#ded8ff', '#634dbb', 1],
  ['Peach', '🍑', '#ffe4c5', '#a94c33', 3],
  ['Forest', '🌲', '#c9edc8', '#237455', 0],
  ['Graphite', '🪨', '#e3e7ed', '#485068', 5],
  ['Ocean', '🌊', '#c8e6ff', '#225eaf', 2],
] as const;
function applyChatColors(mode: ThemeMode) {
  const dark = mode === 'dark',
    style = document.body.style;
  for (const [key, pair] of Object.entries(colors)) style.setProperty(key, pair[dark ? 1 : 0]);
  const theme = chatThemes.find((t) => t[0] === localStorage.getItem('loom.accent'));
  if (theme && theme[0] !== 'Classic') {
    const color = theme[dark ? 3 : 2];
    style.setProperty('--color-background-own', color);
    style.setProperty('--color-message-meta-own', dark ? '#ffffffcc' : '#354252');
    style.setProperty('--color-accent-own', dark ? 'white' : theme[3]);
    style.setProperty('--color-chat-active', theme[3]);
    style.setProperty('--color-primary', dark ? 'color-mix(in srgb,' + color + ' 56%,white)' : theme[3]);
  }
}
