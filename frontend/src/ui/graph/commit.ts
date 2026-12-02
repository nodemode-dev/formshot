import type { Workspace } from '../context';
import { frameLater } from '../context';

export interface CommitResult { ok: boolean; error: string; graph: string }

const SET = 'material.set_graph';
const BARRIER = 'history.barrier';
const IDLE_MS = 2000;

export class Committer {
  private chain: Promise<void> = Promise.resolve();
  private merging = false;
  private pendingLive: Record<string, unknown> | null = null;
  private queued = 0;
  private sent = 0;
  readonly own = new WeakSet<object>();
  onResult: ((r: CommitResult, live: boolean) => void) | null = null;
  onIdle: (() => void) | null = null;
  private idleTimer: number | undefined;
  private readonly flushLive = frameLater(() => {
    const g = this.pendingLive;
    if (!g || this.queued > 0) { if (g) this.flushLive(); return; }
    this.pendingLive = null;
    this.send(g, true);
  });

  constructor(private readonly ws: Workspace, private readonly material: () => string | null) {}

  get busy(): boolean { return this.queued > 0 || this.pendingLive !== null || this.merging; }
  get open(): boolean { return this.merging; }
  get count(): number { return this.sent; }

  live(graph: Record<string, unknown>): void {
    this.merging = true;
    this.pendingLive = graph;
    this.flushLive();
    window.clearTimeout(this.idleTimer);
    this.idleTimer = window.setTimeout(() => { if (this.merging) this.onIdle?.(); }, IDLE_MS);
  }

  commit(graph: Record<string, unknown>): void {
    window.clearTimeout(this.idleTimer);
    this.pendingLive = null;
    const merged = this.merging;
    this.send(graph, false, merged);
    if (merged) {
      this.merging = false;
      this.enqueue(BARRIER, {});
    }
  }

  private send(graph: Record<string, unknown>, live: boolean, merge = live): void {
    const key = this.material();
    if (!key) return;
    const text = JSON.stringify(graph);
    this.sent++;
    const args: Record<string, unknown> = merge ? { key, graph, merge: true } : { key, graph };
    this.enqueue(SET, args, (ok, error) => this.onResult?.({ ok, error, graph: text }, live));
  }

  private enqueue(name: string, args: Record<string, unknown>, done?: (ok: boolean, error: string) => void): void {
    this.queued++;
    this.own.add(args);
    this.chain = this.chain.then(async () => {
      try {
        await this.ws.client.dispatch(name, args);
        done?.(true, '');
      } catch (err) {
        done?.(false, err instanceof Error ? err.message : String(err));
      } finally {
        this.queued--;
      }
    });
  }

  run(name: string, args: Record<string, unknown>): Promise<unknown> {
    return new Promise((resolve, reject) => {
      this.queued++;
      this.own.add(args);
      this.chain = this.chain.then(async () => {
        try { resolve(await this.ws.client.dispatch(name, args)); } catch (err) { reject(err); } finally { this.queued--; }
      });
    });
  }

  idle(): Promise<void> { return this.chain; }
}

export interface ErrorPlace { nodes: Set<number>; links: Array<[number, string, number, string]>; inputs: Array<[number, string]> }

export function placeError(message: string): ErrorPlace {
  const place: ErrorPlace = { nodes: new Set(), links: [], inputs: [] };
  const link = /(\d+) (\w+) -> (\d+) (\w+)/.exec(message) ?? /output (\d+) (\w+) cannot feed \w+ input (\d+) (\w+)/.exec(message);
  if (link) place.links.push([Number(link[1]), link[2], Number(link[3]), link[4]]);
  const fed = /input (\d+) (\w+) has more than one link/.exec(message);
  if (fed) place.inputs.push([Number(fed[1]), fed[2]]);
  for (const m of message.matchAll(/(?:node|nodes\.|cycle through node) ?(\d+)/g)) place.nodes.add(Number(m[1]));
  const out = /output (\d+) \w+ cannot drive/.exec(message);
  if (out) place.nodes.add(Number(out[1]));
  return place;
}
