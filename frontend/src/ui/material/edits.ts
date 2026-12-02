import type { Workspace } from '../context';
import { CMD, type MaterialStore } from './store';

interface Gesture {
  name: string;
  pending: Record<string, unknown> | null;
  inflight: Promise<unknown> | null;
  release: () => void;
  queued: boolean;
}

export class Edits {
  private readonly open = new Map<string, Gesture>();

  constructor(private readonly ws: Workspace, private readonly store: MaterialStore) {}

  live(target: string, name: string, args: Record<string, unknown>): void {
    const g = this.gesture(target, name);
    g.pending = args;
    this.queue(g);
  }

  async commit(target: string, name: string, args: Record<string, unknown>): Promise<void> {
    const g = this.gesture(target, name);
    g.pending = args;
    this.open.delete(target);
    await this.drain(g);
    if (this.ws.canRun(CMD.barrier)) await this.ws.run(CMD.barrier, {});
    g.release();
  }

  async once(name: string, args: Record<string, unknown>): Promise<unknown> {
    const release = this.store.hold();
    try {
      const out = await this.ws.run(name, args);
      if (this.ws.canRun(CMD.barrier)) await this.ws.run(CMD.barrier, {});
      return out;
    } finally {
      release();
    }
  }

  active(target: string): boolean { return this.open.has(target); }

  private gesture(target: string, name: string): Gesture {
    let g = this.open.get(target);
    if (!g) {
      g = { name, pending: null, inflight: null, release: this.store.hold(), queued: false };
      this.open.set(target, g);
    }
    return g;
  }

  private queue(g: Gesture): void {
    if (g.queued) return;
    g.queued = true;
    requestAnimationFrame(() => { g.queued = false; this.pump(g); });
  }

  private pump(g: Gesture): void {
    if (g.inflight || !g.pending) return;
    const args = g.pending;
    g.pending = null;
    g.inflight = this.ws.run(g.name, args).finally(() => {
      g.inflight = null;
      if (g.pending) this.queue(g);
    });
  }

  private async drain(g: Gesture): Promise<void> {
    for (;;) {
      if (g.inflight) { await g.inflight; continue; }
      if (!g.pending) return;
      const args = g.pending;
      g.pending = null;
      g.inflight = this.ws.run(g.name, args).finally(() => { g.inflight = null; });
    }
  }
}
