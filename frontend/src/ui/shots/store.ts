import type { Workspace } from '../context';
import {
  MODEL_CMD, modelSetsOf, SHOT_CMD, setsOf, shotsOf, VARIANT_CMD,
  type ModelSetView, type ShotView, type VariantSetView,
} from './model';

const BARRIER = 'history.barrier';
const HOLD_MS = 2000;
const COUNTS_KEY = 'formshot.shots.counts';

export interface Counts { shots: number; sets: number; models: number }

function readCounts(): Counts {
  try {
    const v = JSON.parse(localStorage.getItem(COUNTS_KEY) ?? 'null') as Partial<Counts> | null;
    const n = (x: unknown): number => (typeof x === 'number' && Number.isFinite(x) ? Math.min(12, Math.max(0, Math.round(x))) : 0);
    return { shots: n(v?.shots), sets: n(v?.sets), models: n(v?.models) };
  } catch {
    return { shots: 0, sets: 0, models: 0 };
  }
}

export class ShotsStore {
  shots: ShotView[] = [];
  sets: VariantSetView[] = [];
  models: ModelSetView[] = [];
  loaded = false;
  error = '';
  readonly remembered: Counts = readCounts();
  private readonly fns = new Set<() => void>();
  private readonly held = new Map<string, { value: unknown; until: number }>();
  private timer = 0;
  private seq = 0;
  private revision = -1;
  private stale = true;

  constructor(private readonly ws: Workspace, private readonly visible: () => boolean) {}

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }
  changed(): void { for (const fn of this.fns) fn(); }

  has(name: string): boolean { return this.ws.canRun(name); }

  follow(): void {
    const rev = this.ws.client.summary?.revision ?? -1;
    if (rev === this.revision && !this.stale) return;
    this.revision = rev;
    this.stale = true;
    if (this.visible()) this.schedule(60);
  }

  wake(): void { if (this.stale && this.visible()) this.schedule(0); }

  schedule(delay = 60): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.reload(), delay);
  }

  async reload(): Promise<void> {
    const client = this.ws.client;
    if (client.state !== 'ready' || !client.catalogue().length || !client.summary) { this.stale = true; return; }
    const seq = ++this.seq;
    this.stale = false;
    const read = (name: string): Promise<unknown> => (client.has(name) ? client.dispatch(name, {}) : Promise.resolve(null));
    try {
      const [shots, sets, models] = await Promise.all([read(SHOT_CMD.list), read(VARIANT_CMD.list), read(MODEL_CMD.list)]);
      if (seq !== this.seq) return;
      this.shots = shotsOf(shots);
      this.sets = setsOf(sets);
      this.models = modelSetsOf(models);
      this.error = '';
      this.loaded = true;
      if (client.has(SHOT_CMD.list)) this.remember();
    } catch (err) {
      if (seq !== this.seq) return;
      this.error = err instanceof Error ? err.message : String(err);
    }
    this.changed();
  }

  async act(name: string, args: Record<string, unknown>): Promise<unknown> {
    const out = await this.ws.run(name, args);
    if (out !== undefined && this.ws.canRun(BARRIER)) await this.ws.client.dispatch(BARRIER, {}).catch(() => undefined);
    await this.reload();
    return out;
  }

  hold(key: string, value: unknown): void {
    this.held.set(key, { value, until: performance.now() + HOLD_MS });
    this.changed();
  }

  drop(key: string): void { if (this.held.delete(key)) this.changed(); }

  shown<T>(key: string, engine: T): T {
    const h = this.held.get(key);
    if (!h) return engine;
    if (performance.now() > h.until || JSON.stringify(h.value) === JSON.stringify(engine)) { this.held.delete(key); return engine; }
    return h.value as T;
  }

  ordered<T extends { id: string }>(key: string, items: T[]): T[] {
    const order = this.shown<string[] | null>(key, items.map((i) => i.id));
    if (!order) return items;
    const byId = new Map(items.map((i) => [i.id, i]));
    const out = order.map((id) => byId.get(id)).filter((i): i is T => i !== undefined);
    for (const i of items) if (!order.includes(i.id)) out.push(i);
    return out;
  }

  dispose(): void { window.clearTimeout(this.timer); this.fns.clear(); }

  private remember(): void {
    const c = { shots: this.shots.length, sets: this.sets.length, models: this.models.length };
    try { localStorage.setItem(COUNTS_KEY, JSON.stringify(c)); } catch { return; }
  }
}
