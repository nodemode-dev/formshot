const STORE = 'nodemode_ui_settings';
const MOTION_KEY = 'formshot.motion';
const TOKENS = ['--bg', '--surface', '--surface-2', '--border', '--surface-3', '--text', '--text-muted', '--text-faint', '--canvas-bg'] as const;
const OLED: Record<string, true> = { amoled: true, 'form-dark': true };
export const DEFAULT_ACCENT = '#6687ff';
export const DEFAULT_THEME = 'form-dark';

type Theme = readonly [string, string, boolean, readonly string[]];

export const THEMES: ReadonlyArray<Theme> = [
  ['form-dark', 'FORM-DARK', false, ['#000000', '#000000', '#141414', '#262626', '#3a3a3a', '#ededed', '#a6a6a6', '#858585', '#000000']],
  ['studio', 'Studio Dark', false, ['#111111', '#17151b', '#222127', '#2a2a2a', '#34333a', '#f7f7f7', '#a4a4a4', '#717072', '#1c1b1d']],
  ['nodemode-dark', 'NodeMode Dark', false, ['#0a0a0a', '#121218', '#1a1a24', '#2a2a35', '#3a3a48', '#e8e8ee', '#a8a8b8', '#6a6a7a', '#0a0a0a']],
  ['light', 'Light', true, ['#ecebe6', '#f7f6f1', '#e2e0d8', '#d1cdc1', '#beb9aa', '#26241d', '#4c4a40', '#8b887a', '#e7e5dd']],
  ['github-dark', 'GitHub Dark', false, ['#0d1117', '#161b22', '#21262d', '#30363d', '#3d444d', '#e6edf3', '#9198a1', '#656c76', '#0d1117']],
  ['midnight', 'Midnight Blue', false, ['#0b1020', '#101830', '#182242', '#25325c', '#324274', '#e4e9f7', '#9fabd0', '#63709a', '#0b1020']],
  ['forest', 'Forest', false, ['#0c130e', '#121c15', '#1a281e', '#2a4030', '#375441', '#e4efe7', '#a4bdac', '#6a8674', '#0c130e']],
  ['ember', 'Ember', false, ['#140d0a', '#1d1310', '#2a1c16', '#452e22', '#5a3d2e', '#f2e8e2', '#c7ab9c', '#8f7263', '#140d0a']],
  ['violet', 'Violet Haze', false, ['#100b1c', '#171129', '#221a3c', '#382c5e', '#493b78', '#ece6f9', '#b3a6d8', '#7a6da3', '#100b1c']],
  ['slate', 'Slate', false, ['#101418', '#171d23', '#212a32', '#32404c', '#415260', '#e7edf2', '#a3b2bf', '#6b7a87', '#101418']],
  ['mono', 'Mono Ink', false, ['#0e0e0e', '#161616', '#202020', '#333333', '#454545', '#f0f0f0', '#ababab', '#6e6e6e', '#0e0e0e']],
  ['sand', 'Sand (light)', true, ['#efe8da', '#f8f3e9', '#e6dcc8', '#d4c7ab', '#c2b28e', '#2a2418', '#59503c', '#8d8168', '#eae2d1']],
  ['ocean', 'Deep Ocean', false, ['#06131c', '#0a1c29', '#10293c', '#1d425e', '#285578', '#e2eef7', '#96b6cc', '#5b7d94', '#06131c']],
  ['rose', 'Rose Noir', false, ['#170b10', '#211117', '#301a22', '#4d2b38', '#653a49', '#f5e7ec', '#cfa5b3', '#966b7b', '#170b10']],
  ['terminal', 'Terminal Green', false, ['#050d05', '#0a140a', '#102010', '#1f3d1f', '#2b522b', '#d8f5d8', '#8fce8f', '#568a56', '#050d05']],
  ['contrast', 'High Contrast', false, ['#000000', '#0a0a0a', '#161616', '#555555', '#777777', '#ffffff', '#d8d8d8', '#9a9a9a', '#000000']],
  ['amoled', 'AMOLED Black', false, ['#000000', '#000000', '#0d0d0d', '#1f1f1f', '#333333', '#f2f2f2', '#a6a6a6', '#7a7a7a', '#000000']],
  ['paper', 'Paper (light)', true, ['#f4f4f2', '#ffffff', '#ebebe8', '#dadad6', '#c6c6c1', '#1d1d1b', '#46463f', '#85857c', '#efefec']],
  ['mist', 'Mist (light)', true, ['#e6eaef', '#f3f6f9', '#dbe1e8', '#c7d0da', '#b2bcc8', '#1c232b', '#3f4955', '#7a8592', '#e1e6ec']],
  ['sage', 'Sage (light)', true, ['#e5ebe2', '#f3f7f1', '#d9e1d5', '#c4cfbf', '#afbca9', '#1d261b', '#3f4b3c', '#7a8676', '#e0e7dc']],
  ['blossom', 'Blossom (light)', true, ['#f1e6e8', '#fbf4f5', '#e8dadd', '#dbc6cb', '#c9b0b6', '#2a1d21', '#523f44', '#8f7a80', '#ede1e4']],
  ['graphite', 'Graphite', false, ['#16171a', '#1c1d21', '#26282d', '#30333a', '#3d4048', '#eceef1', '#a3a7af', '#71757d', '#1a1b1f']],
  ['dusk', 'Dusk', false, ['#15121c', '#1c1826', '#272236', '#352e4a', '#443b5c', '#f0ecf7', '#aaa2bd', '#776f8c', '#19151f']],
  ['fjord', 'Fjord', false, ['#1b212b', '#222936', '#2c3544', '#384356', '#465268', '#e9eef5', '#a7b2c2', '#76839a', '#1f2531']],
  ['aurora', 'Aurora', false, ['#0a1716', '#0f1f1e', '#172d2b', '#21403d', '#2c524e', '#e7f5f3', '#9dbdb8', '#6a8c87', '#0d1b1a']],
  ['cocoa', 'Cocoa', false, ['#1a1411', '#221a16', '#2e241f', '#3d3029', '#4d3d34', '#f4ece7', '#b9a89e', '#87766c', '#1e1714']],
  ['nineties', '90s', true, ['#c0c0c0', '#d4d0c8', '#b4b0a8', '#808080', '#ffffff', '#000000', '#202020', '#585858', '#008080']],
  ['duck', 'Duck', true, ['#e9e4f7', '#f4f1fc', '#d9d2ef', '#c7bde6', '#b3a6dc', '#2b2540', '#4f4770', '#7a7299', '#e2dcf2']],
  ['pro-dark', 'Pro Dark', false, ['#1f1f1f', '#2b2b2b', '#363636', '#4a4a4a', '#818181', '#ececec', '#bdbdbd', '#a0a0a0', '#181818']],
  ['pro-medium-grey', 'Pro Medium Gray', false, ['#3a3a3a', '#454545', '#505050', '#666666', '#a0a0a0', '#f4f4f4', '#d6d6d6', '#c3c3c3', '#2e2e2e']],
  ['pro-light-grey', 'Pro Light Gray', true, ['#b9b9b9', '#c9c9c9', '#aeaeae', '#8c8c8c', '#5a5a5a', '#121212', '#2a2a2a', '#414141', '#a4a4a4']],
  ['pro-light', 'Pro Light', true, ['#e3e3e3', '#f2f2f2', '#d6d6d6', '#b5b5b5', '#767676', '#1a1a1a', '#383838', '#545454', '#d0d0d0']],
  ['classic', 'Classic', true, ['#d1d4d9', '#e1e4e8', '#c2c6cc', '#9ea4ad', '#666c76', '#14171c', '#2c323a', '#4a515b', '#c0c4ca']],
  ['solarized-dark', 'Solarized Dark', false, ['#002b36', '#073642', '#0d4452', '#1b5563', '#768e97', '#fdf6e3', '#bcc6c6', '#9bb0b3', '#00212b']],
  ['adwaita-light', 'Adwaita Light', true, ['#ebebeb', '#fafafa', '#dedde0', '#c0bfbc', '#77767b', '#241f31', '#3d3846', '#5e5c64', '#f6f5f4']],
  ['adwaita-dark', 'Adwaita Dark', false, ['#242424', '#303030', '#3a3a3a', '#4a4a4a', '#858585', '#ffffff', '#deddda', '#b4b3b0', '#1e1e1e']],
  ['breeze-dark', 'Breeze Dark', false, ['#232629', '#31363b', '#3b4045', '#4d5359', '#828c94', '#eff0f1', '#c5cacd', '#a4adb3', '#1b1e20']],
  ['soft-light', 'Soft Light', true, ['#e8ebef', '#f4f6f8', '#dce0e6', '#c3c9d2', '#777d89', '#2b323c', '#454d59', '#5b6370', '#dfe3e8']],
  ['soft-dark', 'Soft Dark', false, ['#22262b', '#2b3036', '#353b43', '#454c56', '#7c8693', '#e1e6ec', '#b9c1cb', '#9ca6b2', '#1b1e22']],
];

export const FIRST_OWN_THEME = 'nineties';

const known = (id: unknown): Theme | undefined => THEMES.find(([key]) => key === id);

export const themeLabel = (id: string): string => known(id)?.[1] ?? '';

export function accentInk(hex: string): '#000000' | '#ffffff' {
  const n = parseInt(hex.replace('#', '').slice(0, 6), 16);
  if (Number.isNaN(n)) return '#ffffff';
  const lin = (c: number): number => { const s = c / 255; return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4; };
  const lum = 0.2126 * lin((n >> 16) & 255) + 0.7152 * lin((n >> 8) & 255) + 0.0722 * lin(n & 255);
  return (lum + 0.05) / 0.05 >= 1.05 / (lum + 0.05) ? '#000000' : '#ffffff';
}

export type Motion = 'system' | 'reduce' | 'full';

interface Choice { theme?: string; accentColor?: string; intensity?: number; appearance?: number }

const themeListeners = new Set<() => void>();
const motionListeners = new Set<(reduced: boolean) => void>();

function read(): Choice {
  try {
    const raw = JSON.parse(localStorage.getItem(STORE) ?? 'null');
    return raw && typeof raw === 'object' ? (raw as Choice) : {};
  } catch {
    return {};
  }
}

function write(patch: Choice): void {
  const choice = { appearance: 3, accentColor: DEFAULT_ACCENT, intensity: 1, ...read(), ...patch };
  try { localStorage.setItem(STORE, JSON.stringify(choice)); } catch { return; }
}

function notifyTheme(): void { for (const fn of themeListeners) fn(); }

export function currentTheme(): string {
  const id = read().theme;
  return known(id) ? (id as string) : DEFAULT_THEME;
}

export function isLightTheme(): boolean { return document.documentElement.classList.contains('theme-light'); }

export function applyTheme(id: string): void {
  const entry = known(id) ?? THEMES[0];
  const root = document.documentElement;
  const base = entry[0] === 'studio';
  TOKENS.forEach((name, i) => {
    if (base) root.style.removeProperty(name);
    else if (root.style.getPropertyValue(name) !== entry[3][i]) root.style.setProperty(name, entry[3][i]);
  });
  root.style.colorScheme = base ? '' : entry[2] ? 'light' : 'dark';
  root.style.background = base ? '' : entry[3][0];
  if (root.classList.contains('theme-light') !== entry[2]) root.classList.toggle('theme-light', entry[2]);
  const oled = OLED[entry[0]] === true;
  if (oled !== root.hasAttribute('data-oled')) root.toggleAttribute('data-oled', oled);
}

export function setTheme(id: string): void {
  write({ theme: id });
  applyTheme(id);
  notifyTheme();
}

export function currentAccent(): string {
  const c = read().accentColor;
  return typeof c === 'string' && /^#[0-9a-fA-F]{6}$/.test(c) ? c : DEFAULT_ACCENT;
}

export function setAccent(color: string): void {
  if (!/^#[0-9a-fA-F]{6}$/.test(color)) return;
  write({ accentColor: color });
  const root = document.documentElement;
  if (color.toLowerCase() === DEFAULT_ACCENT) {
    root.style.removeProperty('--accent');
    root.style.removeProperty('--accent-contrast');
  } else {
    root.style.setProperty('--accent', color);
    root.style.setProperty('--accent-contrast', accentInk(color));
  }
  notifyTheme();
}

export function setAccentIntensity(value: number): void {
  const v = Math.min(1.5, Math.max(0, value));
  write({ intensity: v });
  document.documentElement.style.setProperty('--accent-intensity', String(v));
  notifyTheme();
}

export function onTheme(fn: () => void): () => void {
  themeListeners.add(fn);
  return () => { themeListeners.delete(fn); };
}

const systemReduce = typeof window !== 'undefined' ? window.matchMedia('(prefers-reduced-motion: reduce)') : null;

export function motionPref(): Motion {
  try {
    const v = localStorage.getItem(MOTION_KEY);
    return v === 'reduce' || v === 'full' ? v : 'system';
  } catch {
    return 'system';
  }
}

export function reducedMotion(): boolean {
  const pref = motionPref();
  if (pref === 'reduce') return true;
  if (pref === 'full') return false;
  return systemReduce?.matches === true;
}

export function setMotion(pref: Motion): void {
  try {
    if (pref === 'system') localStorage.removeItem(MOTION_KEY);
    else localStorage.setItem(MOTION_KEY, pref);
  } catch { return; }
  const root = document.documentElement;
  if (pref === 'system') root.removeAttribute('data-motion');
  else if (root.getAttribute('data-motion') !== pref) root.setAttribute('data-motion', pref);
  const reduced = reducedMotion();
  for (const fn of motionListeners) fn(reduced);
}

export function onMotion(fn: (reduced: boolean) => void): () => void {
  motionListeners.add(fn);
  return () => { motionListeners.delete(fn); };
}

systemReduce?.addEventListener('change', () => {
  if (motionPref() !== 'system') return;
  const reduced = reducedMotion();
  for (const fn of motionListeners) fn(reduced);
});
