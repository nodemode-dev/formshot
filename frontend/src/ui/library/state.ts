import { CATEGORIES, SHELVES, type Shelf } from './data';

const KEY = 'formshot.library.panel';
const OLD_SHELF_KEY = 'formshot.library.shelf';
const SAVE_DELAY_MS = 250;

export const TILE_SIZES: readonly number[] = [72, 96, 128];

export interface PanelState {
  shelf: Shelf;
  category: string;
  query: string;
  size: number;
  scroll: number;
  view: string;
  active: string;
}

function read(): Record<string, unknown> {
  try {
    const raw = localStorage.getItem(KEY);
    const v: unknown = raw ? JSON.parse(raw) : null;
    if (v && typeof v === 'object' && !Array.isArray(v)) return v as Record<string, unknown>;
    const old = localStorage.getItem(OLD_SHELF_KEY);
    return old ? { shelf: old } : {};
  } catch {
    return {};
  }
}

export function loadState(): PanelState {
  const o = read();
  const shelf = SHELVES.some(([id]) => id === o.shelf) ? o.shelf as Shelf : 'all';
  const category = typeof o.category === 'string' && CATEGORIES.includes(o.category) ? o.category : '';
  const size = typeof o.size === 'number' && o.size >= 0 && o.size < TILE_SIZES.length ? Math.floor(o.size) : 1;
  return {
    shelf,
    category,
    query: typeof o.query === 'string' ? o.query.slice(0, 200) : '',
    size,
    scroll: typeof o.scroll === 'number' && o.scroll > 0 ? o.scroll : 0,
    view: typeof o.view === 'string' ? o.view : '',
    active: typeof o.active === 'string' ? o.active : '',
  };
}

export function viewKey(s: PanelState): string {
  return `${s.shelf}|${s.category}|${s.query.trim().toLowerCase()}|${s.size}`;
}

export function stateSaver(state: PanelState): () => void {
  let timer: number | undefined;
  const write = (): void => {
    timer = undefined;
    try { localStorage.setItem(KEY, JSON.stringify({ ...state, view: viewKey(state) })); } catch { return; }
  };
  window.addEventListener('pagehide', () => { if (timer !== undefined) { window.clearTimeout(timer); write(); } });
  return () => {
    if (timer !== undefined) return;
    timer = window.setTimeout(write, SAVE_DELAY_MS);
  };
}
