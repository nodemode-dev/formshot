import type { Workspace } from '../context';
import { CMD, type ImageStore } from './store';

interface Gesture {
  pending: Record<string, unknown> | null;
  inflight: Promise<unknown> | null;
  release: () => void;
  queued: boolean;
}

export class ImageEdits {
  private readonly open = new Map<string, Gesture>();

  constructor(private readonly ws: Workspace, private readonly store: ImageStore) {}

  live(target: string, args: Record<string, unknown>): void {
    const g = this.gesture(target);
    g.pending = args;
    this.queue(g);
  }

  async commit(target: string, args: Record<string, unknown>): Promise<void> {
    const g = this.gesture(target);
    g.pending = args;
    this.open.delete(target);
    await this.drain(g);
    await this.barrier();
    g.release();
  }

  async once(args: Record<string, unknown>): Promise<unknown> {
    const release = this.store.hold();
    try {
      const out = await this.ws.run(CMD.set, args);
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
      g = { pending: null, inflight: null, release: this.store.hold(), queued: false };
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
    g.inflight = this.ws.run(CMD.set, args).finally(() => {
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
      g.inflight = this.ws.run(CMD.set, args).finally(() => { g.inflight = null; });
    }
  }
}
