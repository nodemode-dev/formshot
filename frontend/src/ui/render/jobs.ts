import { api } from '../../shell/api';
import { errorText } from './store';

export type JobState = 'queued' | 'running' | 'writing' | 'done' | 'failed' | 'cancelled';

export interface JobFile { pass: string; path: string; bytes: number }

export interface Job {
  id: number;
  label: string;
  state: JobState;
  cancelling: boolean;
  progress: number;
  samplesDone: number;
  samples: number;
  width: number;
  height: number;
  title: string;
  camera: string;
  format: string;
  folder: string;
  name: string;
  passes: string[];
  device: string;
  drew: string;
  backend: string;
  note: string;
  files: JobFile[];
  error: string;
  seconds: number;
  eta: number | null;
  warnings: string[];
}

export interface QueueList { jobs: Job[]; running: number | null; paused: boolean; revision: number }

export const QUEUE_COMMANDS = ['render.queue_add', 'render.queue_list', 'render.queue_cancel', 'render.queue_remove', 'render.queue_move', 'render.queue_clear', 'render.queue_pause'];

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const num = (v: unknown, d = 0): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const str = (v: unknown): string => (typeof v === 'string' ? v : '');
const STATES: JobState[] = ['queued', 'running', 'writing', 'done', 'failed', 'cancelled'];

function jobOf(v: unknown): Job | null {
  const o = obj(v);
  if (typeof o.id !== 'number') return null;
  const src = obj(o.source), cam = obj(o.camera), err = obj(o.error);
  return {
    id: o.id,
    label: str(o.label),
    state: STATES.includes(o.state as JobState) ? o.state as JobState : 'queued',
    cancelling: o.cancelling === true,
    progress: Math.min(1, Math.max(0, num(o.progress))),
    samplesDone: num(o.samples_done),
    samples: num(o.samples),
    width: num(o.width),
    height: num(o.height),
    title: str(src.title),
    camera: str(cam.name),
    format: str(o.format),
    folder: str(o.folder),
    name: str(o.name),
    passes: Array.isArray(o.passes) ? o.passes.map(String) : [],
    device: str(o.device),
    drew: str(o.drew),
    backend: str(o.backend),
    note: str(o.note),
    files: (Array.isArray(o.files) ? o.files : []).map((f) => { const x = obj(f); return { pass: str(x.pass), path: str(x.path), bytes: num(x.bytes) }; }).filter((f) => f.path),
    error: str(err.message),
    seconds: num(o.seconds),
    eta: typeof o.eta_seconds === 'number' && Number.isFinite(o.eta_seconds) ? o.eta_seconds : null,
    warnings: Array.isArray(o.warnings) ? o.warnings.map(String) : [],
  };
}

function listOf(v: unknown): QueueList {
  const o = obj(v);
  const jobs = (Array.isArray(o.jobs) ? o.jobs : []).map(jobOf).filter((j): j is Job => j !== null);
  return { jobs, running: typeof o.running === 'number' ? o.running : null, paused: o.paused === true, revision: num(o.revision, -1) };
}

export const isActive = (j: Job): boolean => j.state === 'queued' || j.state === 'running' || j.state === 'writing';
export const isFinished = (j: Job): boolean => j.state === 'done' || j.state === 'failed' || j.state === 'cancelled';

type Listener = () => void;

class JobsStore {
  list: QueueList = { jobs: [], running: null, paused: false, revision: -1 };
  error = '';
  available = false;
  visible = false;
  private readonly fns = new Set<Listener>();
  private readonly ended = new Set<(job: Job) => void>();
  private timer = 0;
  private inFlight = false;
  private misses = 0;
  private readonly thumbs = new Map<string, Promise<string | null>>();

  onChange(fn: Listener): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }
  onEnded(fn: (job: Job) => void): void { this.ended.add(fn); }
  private changed(): void { for (const fn of this.fns) fn(); }

  setAvailable(on: boolean): void {
    if (this.available === on) return;
    this.available = on;
    if (on) this.poll(0);
    this.changed();
  }

  setVisible(on: boolean): void {
    this.visible = on;
    if (on) this.poll(0);
  }

  get busy(): boolean { return this.list.jobs.some(isActive); }

  poll(delay: number): void {
    window.clearTimeout(this.timer);
    if (!this.available) return;
    this.timer = window.setTimeout(() => void this.read(), delay);
  }

  private next(): void {
    if (this.busy) this.poll(this.visible ? 400 : 1200);
    else this.poll(this.visible ? 2500 : 5000);
  }

  async read(): Promise<void> {
    if (this.inFlight) return;
    this.inFlight = true;
    try {
      const reply = await api.dispatch<unknown>('render.queue_list', {}, { timeoutMs: 10000 });
      const had = this.error !== '';
      this.error = '';
      this.misses = 0;
      this.take(reply);
      if (had) this.changed();
    } catch (err) {
      const msg = errorText(err);
      if (++this.misses >= 2 && msg !== this.error) { this.error = msg; this.changed(); }
    } finally {
      this.inFlight = false;
      this.next();
    }
  }

  private take(v: unknown): void {
    const next = listOf(v);
    if (next.revision === this.list.revision && next.revision !== -1) return;
    const before = new Map(this.list.jobs.map((j) => [j.id, j.state]));
    this.list = next;
    for (const j of next.jobs) {
      const was = before.get(j.id);
      if (was && !isFinished({ state: was } as Job) && isFinished(j)) for (const fn of this.ended) fn(j);
    }
    this.changed();
  }

  private async act(name: string, args: Record<string, unknown>): Promise<unknown> {
    try {
      const reply = await api.dispatch<unknown>(name, args, { timeoutMs: 20000 });
      const o = obj(reply);
      if (Array.isArray(o.jobs) && typeof o.revision === 'number') this.take(o);
      else if (o.queue) this.take(o.queue);
      else this.poll(0);
      this.error = '';
      this.next();
      return reply;
    } catch (err) {
      this.error = errorText(err);
      this.changed();
      throw err;
    }
  }

  async add(args: Record<string, unknown>): Promise<number[]> {
    const reply = obj(await this.act('render.queue_add', args));
    return Array.isArray(reply.ids) ? reply.ids.filter((x): x is number => typeof x === 'number') : [];
  }

  cancel(id: number): Promise<unknown> { return this.act('render.queue_cancel', { id }); }
  remove(id: number): Promise<unknown> { return this.act('render.queue_remove', { id }); }
  move(id: number, index: number): Promise<unknown> { return this.act('render.queue_move', { id, index }); }
  clear(): Promise<unknown> { return this.act('render.queue_clear', {}); }
  pause(paused: boolean): Promise<unknown> { return this.act('render.queue_pause', { paused }); }

  async openFolder(folder: string): Promise<void> {
    try {
      await api.post('/api/output/open', { folder }, { timeoutMs: 15000 });
    } catch (err) {
      this.error = errorText(err);
      this.changed();
      throw err;
    }
  }

  thumbnail(path: string, size = 160): Promise<string | null> {
    const key = `${path}|${size}`;
    let p = this.thumbs.get(key);
    if (!p) {
      const viaEngine = (): Promise<string | null> => api.dispatch<unknown>('render.output_thumbnail', { path, size }, { timeoutMs: 30000 })
        .then((r) => { const b = obj(r).png_base64; return typeof b === 'string' && b ? `data:image/png;base64,${b}` : null; })
        .catch(() => null);
      p = fetch(api.url(`/api/output/thumbnail?path=${encodeURIComponent(path)}&size=${size}`))
        .then((r) => (r.ok && (r.headers.get('content-type') ?? '').startsWith('image/') ? r.blob() : null))
        .then((b) => (b ? URL.createObjectURL(b) : viaEngine()))
        .catch(() => viaEngine());
      p.then((u) => { if (!u) this.thumbs.delete(key); });
      this.thumbs.set(key, p);
    }
    return p;
  }
}

export const jobs = new JobsStore();
