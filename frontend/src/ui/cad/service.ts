import { api, ApiError } from '../../shell/api';
import { events, type EngineEvent } from '../../shell/events';
import { t } from '../../i18n';

export interface WorkerStatus {
  available: boolean;
  path?: string;
  tag?: string;
  origin?: string;
  cache?: string;
  installed?: { tag: string; path: string }[];
  protocol?: number;
  reason?: string;
  code?: string;
  occt?: string;
  worker_protocol?: number;
}

export interface Published {
  tag: string;
  release?: string;
  triple: string;
  source?: string;
  available: boolean;
  reason?: string;
  archive?: string;
  files?: number;
  bytes?: number;
  minimum_os?: string;
}

export type FetchState = 'idle' | 'running' | 'done' | 'failed' | 'cancelled';

export interface FetchJob {
  state: FetchState;
  stage: string;
  fraction: number;
  message: string;
  tag?: string;
  done?: number;
  total?: number;
  cancellable?: boolean;
}

export interface Status {
  worker: WorkerStatus;
  published: Published;
  installed: { tag: string; path: string }[];
  cache: string;
  fetch: FetchJob;
}

export const STATUS_ROUTE = '/api/cad/worker';
export const FETCH_ROUTE = '/api/cad/worker/fetch';
export const WORKER_EVENT = 'cad.worker';

const STAGES: Record<string, string> = {
  record: 'Reading the published record',
  download: 'Downloading',
  unpack: 'Unpacking',
  verify: 'Checking every file',
  done: 'Installed',
};

export function stageText(stage: string): string {
  const known = STAGES[stage];
  if (known) return t(known);
  return stage ? stage.charAt(0).toUpperCase() + stage.slice(1) : t('Starting');
}

export function bytesText(n: number): string {
  if (!Number.isFinite(n) || n <= 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  let v = n, i = 0;
  while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
  return `${v >= 100 || i === 0 ? Math.round(v) : v.toFixed(1)} ${units[i]}`;
}

export function errorText(err: unknown): string {
  if (err instanceof ApiError) {
    if (err.status === 0) return t('The FormShot service is not reachable.');
    if (err.status === 403) return t('The service refused the request from this window.');
    return err.message;
  }
  return err instanceof Error ? err.message : String(err);
}

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const num = (v: unknown): number | undefined => (typeof v === 'number' && Number.isFinite(v) ? v : undefined);

function fetchOf(v: unknown): FetchJob {
  const o = obj(v);
  const state = typeof o.state === 'string' && ['idle', 'running', 'done', 'failed', 'cancelled'].includes(o.state) ? o.state as FetchState : 'idle';
  return {
    state,
    stage: typeof o.stage === 'string' ? o.stage : '',
    fraction: Math.min(1, Math.max(0, num(o.fraction) ?? 0)),
    message: typeof o.message === 'string' ? o.message : '',
    tag: typeof o.tag === 'string' ? o.tag : undefined,
    done: num(o.done) ?? num(o.bytes_done),
    total: num(o.total) ?? num(o.bytes_total),
    cancellable: o.cancellable === true,
  };
}

type Listener = () => void;

class WorkerStore {
  status: Status | null = null;
  error = '';
  fetch: FetchJob = { state: 'idle', stage: '', fraction: 0, message: '' };
  probe: WorkerStatus | null = null;
  probing = false;
  private loading: Promise<void> | null = null;
  private readonly fns = new Set<Listener>();
  private wired = false;

  onChange(fn: Listener): () => void {
    this.fns.add(fn);
    this.wire();
    return () => { this.fns.delete(fn); };
  }

  private changed(): void { for (const fn of this.fns) fn(); }

  private wire(): void {
    if (this.wired) return;
    this.wired = true;
    events.on(WORKER_EVENT, (e) => this.take(e));
    events.on('resync', () => { if (this.status) void this.refresh(); });
  }

  get installed(): boolean { return this.status?.worker.available === true; }
  get running(): boolean { return this.fetch.state === 'running'; }

  refresh(): Promise<void> {
    if (this.loading) return this.loading;
    this.loading = api.get<Status>(STATUS_ROUTE, { timeoutMs: 30000 }).then((s) => {
      this.status = { ...s, worker: obj(s.worker) as unknown as WorkerStatus, published: obj(s.published) as unknown as Published, installed: Array.isArray(s.installed) ? s.installed : [] };
      const job = fetchOf(s.fetch);
      if (!(this.running && job.state !== 'running')) this.fetch = job;
      this.error = '';
    }).catch((err: unknown) => {
      this.error = errorText(err);
    }).finally(() => {
      this.loading = null;
      this.changed();
    });
    return this.loading;
  }

  private take(e: EngineEvent): void {
    const before = this.fetch.state;
    this.fetch = fetchOf(e);
    this.changed();
    if (before === 'running' && this.fetch.state !== 'running') {
      this.probe = null;
      void this.refresh();
    }
  }

  async start(): Promise<void> {
    if (this.running) return;
    this.fetch = { state: 'running', stage: 'record', fraction: 0, message: '' };
    this.changed();
    try {
      const reply = obj(await api.post<unknown>(FETCH_ROUTE, {}, { timeoutMs: 60000 }));
      const job = fetchOf(reply.fetch);
      if (job.state !== 'idle' && this.fetch.state === 'running' && this.fetch.stage === 'record' && this.fetch.fraction === 0) this.fetch = job;
    } catch (err) {
      this.fetch = { state: 'failed', stage: '', fraction: 0, message: errorText(err) };
    }
    this.changed();
  }

  async cancel(): Promise<void> {
    if (!this.running || !this.fetch.cancellable) return;
    try {
      await api.del(FETCH_ROUTE, { timeoutMs: 15000 });
    } catch (err) {
      this.fetch = { ...this.fetch, message: errorText(err) };
      this.changed();
    }
  }

  async check(): Promise<void> {
    if (this.probing) return;
    this.probing = true;
    this.changed();
    try {
      this.probe = obj(await api.dispatch<unknown>('cad.status', { probe: true }, { timeoutMs: 120000 })) as unknown as WorkerStatus;
    } catch (err) {
      this.probe = { available: false, reason: errorText(err) };
    }
    this.probing = false;
    this.changed();
  }
}

export const worker = new WorkerStore();
