import { api } from '../../shell/api';
import { events, type EngineEvent } from '../../shell/events';
import { t } from '../../i18n';
import { errorText } from './store';

export interface OidnEngine { found: boolean; version?: string; tag?: string; path?: string; device?: string; reason?: string; code?: string }
export interface OidnPublished { tag?: string; release?: string; triple?: string; available: boolean; reason?: string; archive_bytes?: number; bytes?: number }
export type FetchState = 'idle' | 'running' | 'done' | 'failed';
export interface OidnFetch { state: FetchState; stage: string; fraction: number; message: string }

export const OIDN_ROUTE = '/api/denoise/oidn';
export const OIDN_FETCH_ROUTE = '/api/denoise/oidn/fetch';
export const OIDN_EVENT = 'denoise.oidn';

const STAGES: Record<string, string> = {
  record: 'Reading the published record',
  download: 'Downloading',
  unpack: 'Unpacking',
  verify: 'Checking every file',
  done: 'Installed',
};

export const stageText = (stage: string): string => t(STAGES[stage] ?? 'Starting');

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const str = (v: unknown): string | undefined => (typeof v === 'string' && v ? v : undefined);

function fetchOf(v: unknown): OidnFetch {
  const o = obj(v);
  const state = o.state === 'running' || o.state === 'done' || o.state === 'failed' ? o.state : 'idle';
  const fraction = typeof o.fraction === 'number' && Number.isFinite(o.fraction) ? Math.min(1, Math.max(0, o.fraction)) : 0;
  return { state, stage: typeof o.stage === 'string' ? o.stage : '', fraction, message: typeof o.message === 'string' ? o.message : '' };
}

export function bytesText(n: number | undefined): string {
  if (!n || !Number.isFinite(n) || n <= 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  let v = n, i = 0;
  while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
  return `${v >= 100 || i === 0 ? Math.round(v) : v.toFixed(1)} ${units[i]}`;
}

class OidnStore {
  engine: OidnEngine | null = null;
  published: OidnPublished | null = null;
  fetch: OidnFetch = { state: 'idle', stage: '', fraction: 0, message: '' };
  error = '';
  read = false;
  private loading: Promise<void> | null = null;
  private readonly fns = new Set<() => void>();
  private wired = false;

  onChange(fn: () => void): () => void {
    this.fns.add(fn);
    this.wire();
    return () => { this.fns.delete(fn); };
  }

  private changed(): void { for (const fn of this.fns) fn(); }

  private wire(): void {
    if (this.wired) return;
    this.wired = true;
    events.on(OIDN_EVENT, (e) => this.take(e));
  }

  get installed(): boolean { return this.engine?.found === true; }
  get running(): boolean { return this.fetch.state === 'running'; }

  refresh(): Promise<void> {
    if (this.loading) return this.loading;
    this.loading = api.get<unknown>(OIDN_ROUTE, { timeoutMs: 30000 }).then((s) => {
      const o = obj(s);
      const e = obj(o.engine);
      this.engine = { found: e.found === true, version: str(e.version), tag: str(e.tag), path: str(e.path), device: str(e.device), reason: str(e.reason), code: str(e.code) };
      const p = obj(o.published);
      this.published = {
        tag: str(p.tag), release: str(p.release), triple: str(p.triple), available: p.available === true, reason: str(p.reason),
        archive_bytes: typeof p.archive_bytes === 'number' ? p.archive_bytes : undefined, bytes: typeof p.bytes === 'number' ? p.bytes : undefined,
      };
      const job = fetchOf(o.fetch);
      if (!(this.running && job.state !== 'running')) this.fetch = job;
      this.error = '';
      this.read = true;
    }).catch((err: unknown) => {
      this.error = errorText(err);
      this.read = true;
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
    if (before === 'running' && this.fetch.state !== 'running') void this.refresh();
  }

  async start(): Promise<void> {
    if (this.running) return;
    this.fetch = { state: 'running', stage: 'record', fraction: 0, message: '' };
    this.changed();
    try {
      const reply = obj(await api.post<unknown>(OIDN_FETCH_ROUTE, {}, { timeoutMs: 60000 }));
      const job = fetchOf(reply.fetch);
      if (job.state !== 'idle' && this.fetch.stage === 'record' && this.fetch.fraction === 0) this.fetch = job;
    } catch (err) {
      this.fetch = { state: 'failed', stage: '', fraction: 0, message: errorText(err) };
    }
    this.changed();
  }
}

export const oidn = new OidnStore();
