import type { Workspace } from '../context';
import { CMD, type ImageStore } from './store';

interface Gesture {
  pending: Record<string, unknown> | null;
  busy: boolean;
  release: () => void;
  queued: boolean;
}

export class ImageEdits {
  private readonly open = new Map<string, Gesture>();
  private chain: Promise<unknown> = Promise.resolve();

  constructor(private readonly ws: Workspace, private readonly store: ImageStore) {}

  live(target: string, args: Record<string, unknown>): void {
    const g = this.gesture(target);
    g.pending = args;
    this.queue(g);
  }

  async commit(target: string, args: Record<string, unknown>): Promise<void> {
    const g = this.gesture(target);
    g.pending = null;
    this.open.delete(target);
    try {
      await this.enqueue(async () => { await this.ws.run(CMD.set, args); await this.barrier(); });
    } finally {
      g.release();
    }
  }

  async once(args: Record<string, unknown>): Promise<unknown> {
    const release = this.store.hold();
    try {
      return await this.enqueue(async () => {
        const out = await this.ws.run(CMD.set, args);
        await this.barrier();
        return out;
      });
    } finally {
      release();
    }
  }

  private enqueue<T>(fn: () => Promise<T>): Promise<T> {
    const next = this.chain.then(fn, fn);
    this.chain = next.catch(() => undefined);
    return next;
  }

  private async barrier(): Promise<void> {
    if (this.ws.canRun(CMD.barrier)) await this.ws.run(CMD.barrier, {});
  }

  private gesture(target: string): Gesture {
    let g = this.open.get(target);
    if (!g) {
      g = { pending: null, busy: false, release: this.store.hold(), queued: false };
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
    if (g.busy || !g.pending) return;
    const args = g.pending;
    g.pending = null;
    g.busy = true;
    void this.enqueue(() => this.ws.run(CMD.set, args)).finally(() => {
      g.busy = false;
      if (g.pending) this.queue(g);
    });
  }
}
