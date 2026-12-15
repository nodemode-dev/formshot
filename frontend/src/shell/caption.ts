import { setAttr, setHidden, setTitle } from './dom';
import { t } from '../i18n';

const svg = (body: string): string => `<svg width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="currentColor" stroke-width="1.1" aria-hidden="true">${body}</svg>`;
const GLYPHS = {
  minimize: svg('<path d="M1.5 6.5h9"/>'),
  maximize: svg('<rect x="1.5" y="1.5" width="9" height="9"/>'),
  restore: svg('<rect x="1.5" y="3.5" width="7" height="7"/><path d="M3.5 3.5v-2h7v7h-2"/>'),
  close: svg('<path d="M2 2l8 8M10 2l-8 8"/>'),
};
const EDGES = ['North', 'South', 'East', 'West', 'NorthEast', 'NorthWest', 'SouthEast', 'SouthWest'] as const;

export const titlebarSetting = { linux: false, desktop: false };
const listeners = new Set<() => void>();

export function onTitlebarSetting(fn: () => void): void { listeners.add(fn); }

async function askShell(name: string, args?: Record<string, unknown>): Promise<void> {
  if (!('__TAURI_INTERNALS__' in window)) return;
  try {
    const said = await (await import('@tauri-apps/api/core')).invoke<{ setting?: unknown; desktop?: unknown }>(name, args);
    titlebarSetting.linux = said.setting === true;
    titlebarSetting.desktop = said.desktop === true;
  } catch { return; }
  for (const fn of listeners) fn();
}

export const readTitlebarSetting = (): Promise<void> => askShell('titlebar_get');
export const setDesktopTitlebar = (on: boolean): Promise<void> => askShell('titlebar_set', { desktop: on });

export async function startCaption(): Promise<void> {
  void readTitlebarSetting();
  const root = document.documentElement;
  if (!root.classList.contains('has-own-titlebar')) return;
  const host = document.getElementById('fsh-caption');
  if (!host) return;
  const { getCurrentWindow } = await import('@tauri-apps/api/window');
  const win = getCurrentWindow();
  const make = (cls: string, glyph: string, label: string, run: () => void): HTMLButtonElement => {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = `fsh-caption-btn ${cls}`;
    b.innerHTML = glyph;
    setTitle(b, t(label));
    setAttr(b, 'aria-label', t(label));
    b.addEventListener('click', run);
    return b;
  };
  const max = make('is-max', GLYPHS.maximize, 'Maximize', () => { void win.toggleMaximize(); });
  host.append(
    make('is-min', GLYPHS.minimize, 'Minimize', () => { void win.minimize(); }),
    max,
    make('is-close', GLYPHS.close, 'Close', () => { void win.close(); }),
  );
  for (const edge of EDGES) {
    const grip = document.createElement('div');
    grip.className = 'fsh-resize-edge';
    grip.dataset.edge = edge;
    grip.addEventListener('pointerdown', (e) => {
      if (e.button !== 0) return;
      e.preventDefault();
      void win.startResizeDragging(edge);
    });
    document.body.appendChild(grip);
  }
  let shown = '';
  const paint = async (): Promise<void> => {
    const on = await win.isMaximized().catch(() => false);
    const want = on ? 'restore' : 'maximize';
    root.classList.toggle('is-maximized', on);
    if (want === shown) return;
    shown = want;
    max.innerHTML = GLYPHS[want];
    const label = t(on ? 'Restore' : 'Maximize');
    setTitle(max, label);
    setAttr(max, 'aria-label', label);
  };
  void win.onResized(() => { void paint(); });
  await paint();
  setHidden(host, false);
}
