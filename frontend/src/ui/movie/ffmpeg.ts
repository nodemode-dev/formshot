import { api } from '../../shell/api';
import { events, type EngineEvent } from '../../shell/events';
import { errorText } from '../render/store';
import type { MovieFormat } from './settings';

export const FFMPEG_ROUTE = '/api/video/ffmpeg';
export const FFMPEG_FETCH_ROUTE = '/api/video/ffmpeg/fetch';
export const FFMPEG_EVENT = 'video.ffmpeg';

export interface FormatPlan { codec: string; encoder: string; fallbacks: string[]; hardware: boolean }

export interface FfmpegEngine {
  found: boolean;
  path: string;
  version: string;
  source: string;
  release: string;
  gpl: boolean;
  licence: string;
  reason: string;
  notes: string[];
  encoders: string[];
  formats: Partial<Record<MovieFormat, FormatPlan>>;
  familyLicence: string;
  familySource: string;
}

export interface FfmpegPublished { release: string; ffmpeg: string; licence: string; available: boolean; reason: string; bytes: number; sourceUrl: string }
export interface FfmpegFetch { state: 'idle' | 'running' | 'done' | 'failed'; stage: string; fraction: number; message: string }

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const str = (v: unknown): string => (typeof v === 'string' ? v : '');

function fetchOf(v: unknown): FfmpegFetch {
  const o = obj(v);
  const state = o.state === 'running' || o.state === 'done' || o.state === 'failed' ? o.state : 'idle';
  const fraction = typeof o.fraction === 'number' && Number.isFinite(o.fraction) ? Math.min(1, Math.max(0, o.fraction)) : 0;
  return { state, stage: str(o.stage), fraction, message: str(o.message) };
}

function engineOf(v: unknown): FfmpegEngine {
  const e = obj(v);
  const enc = obj(e.encoders);
  const fam = obj(e.family);
  const formats: Partial<Record<MovieFormat, FormatPlan>> = {};
  for (const [k, p] of Object.entries(obj(e.formats))) {
    const o = obj(p);
    if (k === 'mp4' || k === 'webm' || k === 'mov' || k === 'gif') {
      formats[k] = { codec: str(o.codec), encoder: str(o.encoder), fallbacks: Array.isArray(o.fallbacks) ? o.fallbacks.map(String) : [], hardware: o.hardware === true };
    }
  }
  return {
    found: e.found === true,
    path: str(e.path),
    version: str(e.version),
    source: str(e.source),
    release: str(e.release),
    gpl: e.gpl === true,
    licence: str(e.licence),
    reason: str(e.reason) || str(e.advice),
    notes: Array.isArray(e.notes) ? e.notes.map(String) : [],
    encoders: Object.entries(enc).filter(([, on]) => on === true).map(([k]) => k).sort(),
    formats,
    familyLicence: str(fam.licence),
    familySource: str(fam.source),
  };
}

class FfmpegStore {
  engine: FfmpegEngine | null = null;
  published: FfmpegPublished | null = null;
  fetch: FfmpegFetch = { state: 'idle', stage: '', fraction: 0, message: '' };
  error = '';
  read = false;
  private loading: Promise<void> | null = null;
  private readonly fns = new Set<() => void>();
  private wired = false;
  private poll = 0;

  onChange(fn: () => void): () => void {
    this.fns.add(fn);
    if (!this.wired) {
      this.wired = true;
      events.on(FFMPEG_EVENT, (e) => this.take(e));
    }
    return () => { this.fns.delete(fn); };
  }

  private changed(): void { for (const fn of this.fns) fn(); }

  get running(): boolean { return this.fetch.state === 'running'; }
  get found(): boolean { return this.engine?.found === true; }

  refresh(): Promise<void> {
    if (this.loading) return this.loading;
    this.loading = api.get<unknown>(FFMPEG_ROUTE, { timeoutMs: 30000 }).then((s) => {
      const o = obj(s);
      this.engine = engineOf(o.engine);
      const p = obj(o.published);
      this.published = {
        release: str(p.release), ffmpeg: str(p.ffmpeg), licence: str(p.licence), available: p.available !== false, reason: str(p.reason),
        bytes: typeof p.bytes === 'number' ? p.bytes : 0, sourceUrl: str(obj(p.source).url),
      };
      const job = fetchOf(o.fetch);
      if (!(this.running && job.state === 'idle')) this.fetch = job;
      this.error = '';
      this.read = true;
    }).catch((err: unknown) => {
      this.error = errorText(err);
      this.read = true;
    }).finally(() => {
      this.loading = null;
      this.follow();
      this.changed();
    });
    return this.loading;
  }

  private follow(): void {
    window.clearTimeout(this.poll);
    if (this.running) this.poll = window.setTimeout(() => void this.refresh(), 1500);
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
      const reply = obj(await api.post<unknown>(FFMPEG_FETCH_ROUTE, {}, { timeoutMs: 60000 }));
      const job = fetchOf(reply.fetch);
      if (job.state !== 'idle' && this.fetch.stage === 'record' && this.fetch.fraction === 0) this.fetch = job;
    } catch (err) {
      this.fetch = { state: 'failed', stage: '', fraction: 0, message: errorText(err) };
    }
    this.follow();
    this.changed();
  }
}

export const ffmpeg = new FfmpegStore();
