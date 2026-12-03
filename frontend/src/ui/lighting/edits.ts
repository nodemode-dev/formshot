import type { Workspace } from '../context';

const BARRIER = 'history.barrier';
const HOLD_MS = 1500;

interface Gesture { name: string; pending: Record<string, unknown> | null; inflight: Promise<unknown> | null; queued: boolean }

export class Edits {
  private readonly open = new Map<string, Gesture>();
  private readonly held = new Map<string, { value: unknown; until: number }>();

  constructor(private readonly ws: Workspace) {}

  live(target: string, name: string, args: Record<string, unknown>): void {
    const g = this.gesture(target, name);
    g.pending = args;
    if (g.queued) return;
    g.queued = true;
    requestAnimationFrame(() => { g.queued = false; this.pump(g); });
  }

  async commit(target: string, name: string, args: Record<string, unknown>): Promise<unknown> {
    const g = this.gesture(target, name);
    g.pending = args;
    this.open.delete(target);
    let out: unknown;
    for (;;) {
      if (g.inflight) { out = await g.inflight; continue; }
      if (!g.pending) break;
      const next = g.pending;
      g.pending = null;
      g.inflight = this.ws.run(g.name, next).finally(() => { g.inflight = null; });
    }
    await this.barrier();
    return out;
  }

  async once(name: string, args: Record<string, unknown>): Promise<unknown> {
    const out = await this.ws.run(name, args);
    await this.barrier();
    return out;
  }

  hold(key: string, value: unknown): void { this.held.set(key, { value, until: performance.now() + HOLD_MS }); }

  shown<T>(key: string, engine: T): T {
    const h = this.held.get(key);
    if (!h) return engine;
    if (performance.now() > h.until || JSON.stringify(h.value) === JSON.stringify(engine)) { this.held.delete(key); return engine; }
    return h.value as T;
  }

  busy(target: string): boolean { return this.open.has(target); }

  private async barrier(): Promise<void> {
    if (this.ws.canRun(BARRIER)) await this.ws.client.dispatch(BARRIER, {}).catch(() => undefined);
  }

  private gesture(target: string, name: string): Gesture {
    let g = this.open.get(target);
    if (!g) { g = { name, pending: null, inflight: null, queued: false }; this.open.set(target, g); }
    return g;
  }

  private pump(g: Gesture): void {
    if (g.inflight || !g.pending) return;
    const args = g.pending;
    g.pending = null;
    g.inflight = this.ws.run(g.name, args).finally(() => {
      g.inflight = null;
      if (g.pending && !g.queued) { g.queued = true; requestAnimationFrame(() => { g.queued = false; this.pump(g); }); }
    });
  }
}
