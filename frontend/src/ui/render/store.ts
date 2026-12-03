import { api, ApiError } from '../../shell/api';
import { events } from '../../shell/events';
import { t } from '../../i18n';

export type PassClass = 'light' | 'data' | 'id' | 'cryptomatte';
export type DenoiserName = 'own' | 'oidn';
export type QualityName = 'fast' | 'balanced' | 'high';

export interface PassInfo {
  name: string;
  cls: PassClass;
  channels: string[];
  description: string;
}

export interface RenderValues {
  width: number;
  height: number;
  samples: number;
  denoise: boolean;
  denoiser: DenoiserName;
  quality: QualityName;
  strength: number;
  passes: string[];
  aoDistance: number;
}

export interface CameraInfo { index: number; name: string; active: boolean }

export function folderOf(path: string): string {
  const i = Math.max(path.lastIndexOf('/'), path.lastIndexOf('\\'));
  return i > 0 ? path.slice(0, i) : '';
}

export function rendersFolder(path: string): string {
  const dir = folderOf(path);
  if (!dir) return '';
  return dir + (dir.includes('\\') && !dir.includes('/') ? '\\' : '/') + 'renders';
}

export const DEFAULTS: RenderValues = {
  width: 1920, height: 1080, samples: 256, denoise: true, denoiser: 'own', quality: 'high', strength: 1, passes: [], aoDistance: 1,
};

export const CHANGE_EVENTS = ['scene.changed', 'document.changed', 'history.changed', 'hello', 'resync', 'ui.workspace.loaded', 'ui.workspace.closed'];

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const num = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);

export function errorText(err: unknown): string {
  if (err instanceof ApiError) {
    if (err.status === 0) return t('The FormShot service is not reachable.');
    if (err.status === 403) return t('The service refused the request from this window.');
    if (err.status === 503) return t('Engine not available');
    return err.message;
  }
  return err instanceof Error ? err.message : String(err);
}

function passesOf(v: unknown): PassInfo[] {
  const list = Array.isArray(obj(v).passes) ? obj(v).passes as unknown[] : [];
  const out: PassInfo[] = [];
  for (const item of list) {
    const o = obj(item);
    if (typeof o.name !== 'string') continue;
    const cls = o.class === 'light' || o.class === 'data' || o.class === 'id' || o.class === 'cryptomatte' ? o.class : 'data';
    out.push({ name: o.name, cls, channels: Array.isArray(o.channels) ? o.channels.map(String) : [], description: typeof o.description === 'string' ? o.description : '' });
  }
  return out;
}

type Listener = () => void;

class RenderStore {
  values: RenderValues = { ...DEFAULTS };
  passes: PassInfo[] = [];
  title = '';
  path = '';
  cameras: CameraInfo[] = [];
  commands = new Set<string>();
  hasDocument = false;
  loaded = false;
  error = '';
  private readonly fns = new Set<Listener>();
  private timer = 0;
  private seq = 0;
  private wired = false;
  private active = false;
  private readonly pending = new Map<string, unknown>();

  onChange(fn: Listener): () => void {
    this.fns.add(fn);
    return () => { this.fns.delete(fn); };
  }

  changed(): void { for (const fn of this.fns) fn(); }

  has(name: string): boolean { return this.commands.has(name); }

  setActive(on: boolean): void {
    this.active = on;
    this.wire();
    if (on) this.schedule(0);
  }

  private wire(): void {
    if (this.wired) return;
    this.wired = true;
    for (const type of CHANGE_EVENTS) events.on(type, () => { if (this.active) this.schedule(type === 'hello' || type === 'resync' ? 0 : 150); });
  }

  schedule(delay = 150): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.reload(), delay);
  }

  async reload(): Promise<void> {
    const seq = ++this.seq;
    try {
      const [cat, summary] = await Promise.all([
        this.commands.size ? Promise.resolve(null) : api.catalogue({ timeoutMs: 8000 }),
        api.dispatch<Record<string, unknown>>('scene.summary', {}, { timeoutMs: 15000 }),
      ]);
      if (cat) for (const c of cat.commands) if (typeof c.name === 'string') this.commands.add(c.name);
      const [passes, denoise] = await Promise.all([
        this.has('render.passes') ? api.dispatch<unknown>('render.passes', {}, { timeoutMs: 15000 }) : Promise.resolve(null),
        this.has('denoise.status') ? api.dispatch<unknown>('denoise.status', {}, { timeoutMs: 15000 }) : Promise.resolve(null),
      ]);
      if (seq !== this.seq) return;
      const s = obj(summary);
      const r = obj(s.render);
      const d = obj(denoise);
      const p = obj(passes);
      this.hasDocument = s.document !== null && s.document !== undefined ? true : Object.keys(r).length > 0;
      const doc = obj(s.document);
      this.title = typeof doc.title === 'string' ? doc.title : '';
      this.path = typeof doc.path === 'string' ? doc.path : '';
      this.cameras = (Array.isArray(s.cameras) ? s.cameras : []).map((c, i) => {
        const o = obj(c);
        return { index: num(o.index, i), name: typeof o.name === 'string' && o.name ? o.name : `${i + 1}`, active: o.active === true };
      });
      const next: RenderValues = {
        width: num(r.width, DEFAULTS.width),
        height: num(r.height, DEFAULTS.height),
        samples: num(r.samples, DEFAULTS.samples),
        denoise: typeof r.denoise === 'boolean' ? r.denoise : typeof d.denoise === 'boolean' ? d.denoise : DEFAULTS.denoise,
        denoiser: d.denoiser === 'oidn' ? 'oidn' : 'own',
        quality: d.quality === 'fast' || d.quality === 'balanced' || d.quality === 'high' ? d.quality : DEFAULTS.quality,
        strength: Math.min(1, Math.max(0, num(d.strength, DEFAULTS.strength))),
        passes: Array.isArray(p.asked) ? p.asked.map(String) : [],
        aoDistance: num(p.ao_distance, DEFAULTS.aoDistance),
      };
      for (const [k, v] of this.pending) (next as unknown as Record<string, unknown>)[k] = v;
      this.values = next;
      this.passes = passesOf(passes);
      this.error = '';
      this.loaded = true;
    } catch (err) {
      if (seq !== this.seq) return;
      this.error = errorText(err);
    }
    this.changed();
  }

  async set(patch: Partial<RenderValues>): Promise<boolean> {
    const values: Record<string, unknown> = {};
    if (patch.width !== undefined) values.width = patch.width;
    if (patch.height !== undefined) values.height = patch.height;
    if (patch.samples !== undefined) values.samples = patch.samples;
    if (patch.denoise !== undefined) values.denoise = patch.denoise;
    if (patch.passes !== undefined) values.passes = patch.passes;
    if (patch.aoDistance !== undefined) values.ao_distance = patch.aoDistance;
    const denoising: Record<string, unknown> = {};
    if (patch.denoiser !== undefined) denoising.denoiser = patch.denoiser;
    if (patch.quality !== undefined) denoising.quality_final = patch.quality;
    if (patch.strength !== undefined) denoising.strength = patch.strength;
    if (Object.keys(denoising).length) values.denoising = denoising;
    const before = this.values;
    this.values = { ...this.values, ...patch };
    for (const [k, v] of Object.entries(patch)) this.pending.set(k, v);
    this.changed();
    try {
      await api.dispatch('render.set_settings', { values }, { timeoutMs: 20000 });
      events.emit({ type: 'document.changed', source: 'render' });
      return true;
    } catch (err) {
      this.values = before;
      this.error = errorText(err);
      this.changed();
      return false;
    } finally {
      for (const k of Object.keys(patch)) this.pending.delete(k);
      this.schedule(60);
    }
  }
}

export const store = new RenderStore();
