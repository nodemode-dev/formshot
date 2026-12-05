import { catalogue } from '../import/engine';
import { errorText } from '../render/store';
import {
  COMMANDS, readBatches, readToken, readWorkers, type BatchStatus, type TokenStatus, type WorkerInfo,
} from './service';

export type FarmTopic = 'workers' | 'batches' | 'token' | 'available';
type Listener = (topic: FarmTopic) => void;

const FAST_MS = 1000;
const SLOW_MS = 3000;

export class FarmStore {
  available: boolean | null = null;
  workers: WorkerInfo[] = [];
  batches: BatchStatus[] = [];
  token: TokenStatus | null = null;
  workersLoaded = false;
  batchesLoaded = false;
  workersError = '';
  batchesError = '';
  tokenError = '';
  private readonly fns = new Set<Listener>();
  private readonly endFns = new Set<(b: BatchStatus) => void>();
  private readonly shapes = new Map<FarmTopic, string>();
  private users = 0;
  private timer = 0;
  private ticking = false;
  private seq = 0;

  on(fn: Listener): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }
  onEnded(fn: (b: BatchStatus) => void): () => void { this.endFns.add(fn); return () => { this.endFns.delete(fn); }; }

  worker(address: string): WorkerInfo | undefined { return this.workers.find((w) => w.address === address); }
  batch(id: number): BatchStatus | undefined { return this.batches.find((b) => b.id === id); }
  ready(): WorkerInfo[] { return this.workers.filter((w) => w.state === 'ready' || w.state === 'busy'); }
  running(): boolean { return this.batches.some((b) => b.state === 'running'); }

  use(): () => void {
    this.users += 1;
    if (this.users === 1) this.schedule(0);
    let done = false;
    return () => {
      if (done) return;
      done = true;
      this.users = Math.max(0, this.users - 1);
      if (this.users === 0) { window.clearTimeout(this.timer); this.timer = 0; }
    };
  }

  schedule(delay: number): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.tick(), delay);
  }

  private emit(topic: FarmTopic, shape: unknown): void {
    const key = JSON.stringify(shape);
    if (this.shapes.get(topic) === key) return;
    this.shapes.set(topic, key);
    for (const fn of this.fns) fn(topic);
  }

  async checkAvailable(): Promise<boolean> {
    if (this.available !== null) return this.available;
    if (catalogue.state !== 'ready') await catalogue.load();
    if (catalogue.state !== 'ready') return false;
    this.available = catalogue.has(COMMANDS.workers) && catalogue.has(COMMANDS.submit);
    this.emit('available', this.available);
    return this.available;
  }

  private async tick(): Promise<void> {
    if (this.ticking) return;
    this.ticking = true;
    try {
      if (await this.checkAvailable()) {
        await Promise.all([this.readWorkers(), this.readBatches(), this.token ? Promise.resolve() : this.readToken()]);
      } else if (this.available === false) {
        this.workersLoaded = true;
        this.batchesLoaded = true;
        this.emit('workers', 'off');
        this.emit('batches', 'off');
      }
    } finally {
      this.ticking = false;
      if (this.users > 0) {
        const busy = this.running() || this.workers.some((w) => w.state === 'connecting');
        this.schedule(busy ? FAST_MS : SLOW_MS);
      }
    }
  }

  async readWorkers(): Promise<void> {
    const seq = ++this.seq;
    try {
      const next = await readWorkers();
      if (seq < this.seq && this.workersLoaded) return;
      this.workers = next;
      this.workersError = '';
    } catch (err) {
      this.workersError = errorText(err);
    }
    this.workersLoaded = true;
    this.emit('workers', [this.workers, this.workersError]);
  }

  async readBatches(): Promise<void> {
    try {
      const next = await readBatches();
      const before = new Map(this.batches.map((b) => [b.id, b.state]));
      this.batches = next;
      this.batchesError = '';
      for (const b of next) if (before.get(b.id) === 'running' && b.state !== 'running') for (const fn of this.endFns) fn(b);
    } catch (err) {
      this.batchesError = errorText(err);
    }
    this.batchesLoaded = true;
    this.emit('batches', [this.batches, this.batchesError]);
  }

  async readToken(): Promise<void> {
    try {
      this.token = await readToken();
      this.tokenError = '';
    } catch (err) {
      this.tokenError = errorText(err);
    }
    this.emit('token', [this.token, this.tokenError]);
  }

  setToken(status: TokenStatus | null, error = ''): void {
    if (status) this.token = status;
    this.tokenError = error;
    this.emit('token', [this.token, this.tokenError]);
  }

  putWorker(w: WorkerInfo): void {
    const at = this.workers.findIndex((x) => x.address === w.address);
    this.workers = at < 0 ? [...this.workers, w] : this.workers.map((x, i) => (i === at ? w : x));
    this.emit('workers', [this.workers, this.workersError]);
  }

  dropWorker(address: string): void {
    this.workers = this.workers.filter((w) => w.address !== address);
    this.emit('workers', [this.workers, this.workersError]);
  }
}

export const farm = new FarmStore();
