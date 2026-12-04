import { toastError } from '../../shell/toast';
import type { Workspace } from '../context';
import { CMD } from './model';

interface Gesture { name: string; pending: Record<string, unknown> | null; inflight: Promise<unknown> | null; queued: boolean }

export class TimelineEdits {
  private readonly open = new Map<string, Gesture>();

  constructor(private readonly ws: Workspace) {}

  live(gesture: string, name: string, args: Record<string, unknown>): void {
    const g = this.gesture(gesture, name);
    g.name = name;
    g.pending = args;
    if (g.queued) return;
    g.queued = true;
    requestAnimationFrame(() => { g.queued = false; this.pump(g); });
  }

  async commit(gesture: string, name: string, args: Record<string, unknown> | null): Promise<boolean> {
    const g = this.gesture(gesture, name);
    if (args) { g.name = name; g.pending = args; }
    this.open.delete(gesture);
    let ok = true;
    for (;;) {
      if (g.inflight) { await g.inflight; continue; }
      if (!g.pending) break;
      const next = g.pending;
      g.pending = null;
      g.inflight = this.send(g.name, next, false).then((r) => { ok = r; }).finally(() => { g.inflight = null; });
    }
    await this.barrier();
    return ok;
  }

  cancel(gesture: string): void {
    const g = this.open.get(gesture);
    if (g) g.pending = null;
    this.open.delete(gesture);
  }

  async once(name: string, args: Record<string, unknown>): Promise<unknown> {
    let out: unknown;
    try {
      out = await this.ws.client.dispatch(name, args);
    } catch (err) {
      toastError(err);
      return undefined;
    }
    await this.barrier();
    return out;
  }

  async group(calls: ReadonlyArray<readonly [string, Record<string, unknown>]>): Promise<number> {
    if (!calls.length) return 0;
    const grouped = calls.length > 1 && this.ws.canRun(CMD.begin) && this.ws.canRun(CMD.end);
    if (grouped) await this.ws.client.dispatch(CMD.begin, {}).catch(() => undefined);
    let done = 0;
    let failure: unknown = null;
    for (const [name, args] of calls) {
      try {
        await this.ws.client.dispatch(name, args);
        done++;
      } catch (err) {
        failure ??= err;
      }
    }
    if (grouped) await this.ws.client.dispatch(CMD.end, {}).catch(() => undefined);
    else await this.barrier();
    if (failure) toastError(failure);
    return done;
  }

  private async send(name: string, args: Record<string, unknown>, quiet: boolean): Promise<boolean> {
    try {
      await this.ws.client.dispatch(name, args);
      return true;
    } catch (err) {
      if (!quiet) toastError(err);
      return false;
    }
  }

  private async barrier(): Promise<void> {
    if (this.ws.canRun(CMD.barrier)) await this.ws.client.dispatch(CMD.barrier, {}).catch(() => undefined);
  }

  private gesture(key: string, name: string): Gesture {
    let g = this.open.get(key);
    if (!g) { g = { name, pending: null, inflight: null, queued: false }; this.open.set(key, g); }
    return g;
  }

  private pump(g: Gesture): void {
    if (g.inflight || !g.pending) return;
    const args = g.pending;
    g.pending = null;
    g.inflight = this.send(g.name, args, true).finally(() => {
      g.inflight = null;
      if (g.pending && !g.queued) { g.queued = true; requestAnimationFrame(() => { g.queued = false; this.pump(g); }); }
    });
  }
}
