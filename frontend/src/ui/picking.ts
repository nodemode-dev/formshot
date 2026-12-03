import { t } from '../i18n';
import type { Workspace } from './context';
import type { Mods } from './navigation';
import type { RasterView } from './raster-view';

export const PICK = 'view.pick';
export const SELECT = 'selection.set';
export const CLEAR = 'selection.clear';

export type SelectMode = 'replace' | 'add' | 'toggle' | 'remove';

export function selectMode(m: Mods): SelectMode {
  if (m.mod && m.shift) return 'remove';
  if (m.mod) return 'toggle';
  if (m.shift) return 'add';
  return 'replace';
}

export interface PickHit {
  node: string | null;
  point: [number, number, number] | null;
  normal: [number, number, number] | null;
  distance: number | null;
  locked: boolean;
}

const vec = (v: unknown): [number, number, number] | null =>
  Array.isArray(v) && v.length >= 3 && v.slice(0, 3).every((n) => typeof n === 'number' && Number.isFinite(n)) ? [v[0], v[1], v[2]] : null;

export interface Picker {
  available(): boolean;
  hit(x: number, y: number, width: number, height: number): Promise<PickHit | null>;
  click(x: number, y: number, width: number, height: number, m: Mods, double: boolean): Promise<void>;
  box(x0: number, y0: number, x1: number, y1: number, m: Mods): void;
  clear(): Promise<void>;
}

export function createPicker(ws: Workspace, raster: () => RasterView | null, dpr: () => number): Picker {
  const client = ws.client;

  const apply = async (ids: string[], mode: SelectMode, group: boolean): Promise<void> => {
    if (!ws.canRun(SELECT)) { client.message(ws.why(SELECT), 'error'); return; }
    if (!ids.length && mode !== 'replace') return;
    try {
      if (!ids.length && client.has(CLEAR)) await client.dispatch(CLEAR, {});
      else await client.dispatch(SELECT, { ids, mode, level: group ? 'group' : 'part' });
    } catch (err) {
      client.message(err instanceof Error ? err.message : String(err), 'error');
    }
    client.scheduleRefresh(0);
  };

  const rasterPick = (x: number, y: number): string | null | undefined => {
    const r = raster();
    if (!r || !r.usable) return undefined;
    const k = dpr();
    return r.renderer.pick(x * k, y * k);
  };

  return {
    available: () => ws.canRun(PICK) || (raster()?.usable ?? false),
    clear: () => apply([], 'replace', false),
    async hit(x, y, width, height) {
      if (ws.canRun(PICK)) {
        try {
          const r = await client.dispatch<Record<string, unknown>>(PICK, { x, y, width, height });
          const n = r && typeof r === 'object' ? r.node : null;
          return {
            node: typeof n === 'string' || typeof n === 'number' ? String(n) : null,
            point: vec(r?.point), normal: vec(r?.normal),
            distance: typeof r?.distance === 'number' ? r.distance : null, locked: r?.locked === true,
          };
        } catch (err) {
          client.message(err instanceof Error ? err.message : String(err), 'error');
        }
      }
      const node = rasterPick(x, y);
      return node === undefined ? null : { node, point: null, normal: null, distance: null, locked: false };
    },
    async click(x, y, width, height, m, double) {
      let node: string | null | undefined;
      if (ws.canRun(PICK)) {
        try {
          const reply = await client.dispatch<Record<string, unknown>>(PICK, { x, y, width, height });
          const n = reply && typeof reply === 'object' ? reply.node : null;
          node = typeof n === 'string' || typeof n === 'number' ? String(n) : null;
        } catch (err) {
          client.message(err instanceof Error ? err.message : String(err), 'error');
          node = rasterPick(x, y);
        }
      } else node = rasterPick(x, y);
      if (node === undefined) { client.message(t('Picking needs view.pick or the raster scene'), 'error'); return; }
      await apply(node ? [node] : [], selectMode(m), m.alt || double);
    },
    box(x0, y0, x1, y1, m) {
      const r = raster();
      if (!r || !r.usable) { client.message(t('Box selection needs the raster scene from scene.meshes'), 'error'); return; }
      const k = dpr();
      const ids = [...r.renderer.pickRect(x0 * k, y0 * k, x1 * k, y1 * k)];
      const mode = selectMode(m);
      void apply(ids, mode === 'replace' && !ids.length ? 'replace' : mode, m.alt);
    },
  };
}
