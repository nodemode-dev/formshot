import type { Workspace } from '../context';
import { CMD, type Values } from './model';
import type { CameraStore } from './store';

interface Gesture {
  index: number;
  pending: Values | null;
  inflight: Promise<unknown> | null;
  release: () => void;
  queued: boolean;
}

export class CameraEdits {
  private readonly open = new Map<string, Gesture>();

  constructor(private readonly ws: Workspace, private readonly store: CameraStore) {}

  live(target: string, values: Values): void {
    const g = this.gesture(target);
    g.pending = { ...(g.pending ?? {}), ...values };
    this.store.patch(values);
    this.queue(g);
  }

  async commit(target: string, values: Values): Promise<void> {
    const g = this.gesture(target);
    g.pending = { ...(g.pending ?? {}), ...values };
    this.store.patch(values);
    this.open.delete(target);
    await this.drain(g);
    await this.barrier();
    g.release();
  }

  set(values: Values): Promise<unknown> {
    this.store.patch(values);
    return this.once(CMD.set, { index: this.store.active(), values });
  }

  async once(name: string, args: Record<string, unknown>): Promise<unknown> {
    const release = this.store.hold();
    try {
      const out = await this.ws.run(name, args);
      await this.barrier();
      return out;
    } finally {
      release();
    }
  }

  private async barrier(): Promise<void> {
    if (this.ws.canRun(CMD.barrier)) await this.ws.run(CMD.barrier, {});
  }

  private gesture(target: string): Gesture {
    let g = this.open.get(target);
    if (!g) {
      g = { index: this.store.active(), pending: null, inflight: null, release: this.store.hold(), queued: false };
      this.open.set(target, g);
    }
    return g;
  }

  private send(g: Gesture, values: Values): Promise<unknown> {
    return this.ws.run(CMD.set, { index: g.index, values });
  }

  private queue(g: Gesture): void {
    if (g.queued) return;
    g.queued = true;
    requestAnimationFrame(() => { g.queued = false; this.pump(g); });
  }

  private pump(g: Gesture): void {
    if (g.inflight || !g.pending) return;
    const values = g.pending;
    g.pending = null;
    g.inflight = this.send(g, values).finally(() => {
      g.inflight = null;
      if (g.pending) this.queue(g);
    });
  }

  private async drain(g: Gesture): Promise<void> {
    for (;;) {
      if (g.inflight) { await g.inflight; continue; }
      if (!g.pending) return;
      const values = g.pending;
      g.pending = null;
      g.inflight = this.send(g, values).finally(() => { g.inflight = null; });
    }
  }
}
