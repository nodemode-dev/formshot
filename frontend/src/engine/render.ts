import { api, ApiError } from '../shell/api';
import type { Regime, ViewportCamera, ViewportEngine, ViewportEngineProvider, ViewportStatus } from './viewport-engine';

export type RenderState = 'idle' | 'starting' | 'converging' | 'settled' | 'paused' | 'suspended' | 'unavailable' | 'offline' | 'error';

export interface RenderInfo {
  state: RenderState;
  samples: number;
  target: number;
  width: number;
  height: number;
  message: string;
  regime: Regime | null;
  device: string;
  backend: string;
  resolutionScale: number | null;
  converged: number | null;
  note: string;
}

export const STREAMED_KIND = 'streamed';
const REGIMES: readonly Regime[] = ['moving', 'refining', 'settled'];

export interface PreviewSize { width: number; height: number }

const FAST_MS = 250;
const SLOW_MS = 1000;
const PLAYBACK_SCALE = 0.5;
const PLAYBACK_SAMPLES = 2;
const PLAYBACK_POLL_MS = 40;
const RETRY_MIN_MS = 2000;
const RETRY_MAX_MS = 30000;
const RESIZE_DEBOUNCE_MS = 300;
const SIZE_WAIT_MS = 1000;
const SETTLED = ['converged', 'settled', 'done', 'finished', 'complete'];
const STOPPED = ['idle', 'stopped', 'cancelled'];

function num(...vals: unknown[]): number {
  for (const v of vals) if (typeof v === 'number' && Number.isFinite(v)) return v;
  return 0;
}

function body(raw: unknown): Record<string, unknown> {
  const o = raw && typeof raw === 'object' ? raw as Record<string, unknown> : {};
  for (const k of ['result', 'status']) {
    const inner = o[k];
    if (inner && typeof inner === 'object' && !Array.isArray(inner)) return inner as Record<string, unknown>;
  }
  return o;
}

function text(...vals: unknown[]): string {
  for (const v of vals) if (typeof v === 'string' && v) return v;
  return '';
}

function progressMark(o: Record<string, unknown>): string {
  return typeof o.rays === 'number' && typeof o.seconds === 'number' ? `${String(o.samples)}|${o.rays}|${o.seconds}` : '';
}

function fraction(v: unknown): number | null {
  if (typeof v !== 'number' || !Number.isFinite(v)) return null;
  return Math.min(1, Math.max(0, v > 1 ? v / 100 : v));
}

export class RenderLoop implements ViewportEngine {
  readonly kind = STREAMED_KIND;
  info: RenderInfo = { state: 'idle', samples: 0, target: 0, width: 0, height: 0, message: '', regime: null, device: '', backend: '', resolutionScale: null, converged: null, note: '' };
  frameUrl: string | null = null;
  frameBlob: Blob | null = null;
  options: () => Record<string, unknown> = () => ({});
  private olderUrl: string | null = null;
  private canvas: HTMLCanvasElement | null = null;
  private drawing = 0;
  private suspended = false;
  private wanted = false;
  private paused = false;
  private preview: PreviewSize | null = null;
  private pollTimer: number | undefined;
  private retryTimer: number | undefined;
  private resizeTimer: number | undefined;
  private retryMs = RETRY_MIN_MS;
  private shownSamples = -1;
  private revision = -1;
  private shownRevision = -1;
  private staleMark = '';
  private fetching = false;
  private generation = 0;
  private readonly changeFns = new Set<() => void>();
  private readonly frameFns = new Set<() => void>();

  onChange(fn: () => void): () => void { this.changeFns.add(fn); return () => { this.changeFns.delete(fn); }; }
  onFrame(fn: () => void): () => void { this.frameFns.add(fn); return () => { this.frameFns.delete(fn); }; }

  onStatus(fn: () => void): () => void { return this.onChange(fn); }

  attach(canvas: HTMLCanvasElement): void { this.canvas = canvas; }

  get running(): boolean { return this.wanted && !this.paused && !this.suspended; }
  get isPaused(): boolean { return this.paused; }
  get isSuspended(): boolean { return this.suspended; }
  get active(): boolean {
    const s = this.info.state;
    return this.wanted && (s === 'starting' || s === 'converging' || s === 'settled' || s === 'paused');
  }

  status(): ViewportStatus {
    const i = this.info;
    return {
      kind: this.kind, state: i.state, regime: i.regime, samples: i.samples, target: i.target, device: i.device, backend: i.backend,
      resolutionScale: i.resolutionScale, converged: i.converged, message: i.message, note: i.note,
    };
  }

  setCamera(_camera: ViewportCamera): void { this.kick(); }

  suspend(on: boolean): void {
    if (on === this.suspended) return;
    this.suspended = on;
    if (on) {
      this.halt();
      if (this.wanted && !this.paused) void this.post('/api/render/stop');
      this.set({ state: 'suspended' });
      return;
    }
    if (this.wanted && !this.paused) void this.begin();
    else this.set({ state: this.paused ? 'paused' : 'idle' });
  }

  start(canvas?: HTMLCanvasElement): void {
    if (canvas) this.canvas = canvas;
    this.wanted = true;
    this.paused = false;
    this.retryMs = RETRY_MIN_MS;
    if (this.suspended) { this.set({ state: 'suspended' }); return; }
    if (this.preview) { void this.begin(); return; }
    this.halt();
    this.set({ state: 'starting', message: '' });
    this.resizeTimer = window.setTimeout(() => { if (this.running) void this.begin(); }, SIZE_WAIT_MS);
  }

  stop(): void {
    this.wanted = false;
    this.paused = false;
    this.halt();
    this.set({ state: 'idle', message: '' });
    void this.post('/api/render/stop');
  }

  pause(): void {
    if (!this.wanted || this.paused) return;
    this.paused = true;
    this.halt();
    this.set({ state: 'paused' });
    void this.post('/api/render/stop');
  }

  togglePause(): void {
    if (this.paused) this.start();
    else if (this.wanted) this.pause();
    else this.start();
  }

  retryNow(): void {
    if (!this.running) return;
    if (this.info.state === 'unavailable' || this.info.state === 'offline' || this.info.state === 'error') {
      this.retryMs = RETRY_MIN_MS;
      void this.begin();
    } else this.kick();
  }

  kick(): void {
    if (!this.running) return;
    if (this.info.state === 'error' || this.info.state === 'idle') { void this.begin(); return; }
    if (this.pollTimer === undefined) return;
    if (this.playback) this.generation++;
    this.schedulePoll(0);
  }

  setPreviewSize(size: PreviewSize): void {
    if (this.preview && this.preview.width === size.width && this.preview.height === size.height) return;
    const first = this.preview === null;
    this.preview = size;
    if (!this.running) return;
    window.clearTimeout(this.resizeTimer);
    if (first) { void this.begin(); return; }
    this.resizeTimer = window.setTimeout(() => { if (this.running) void this.begin(); }, RESIZE_DEBOUNCE_MS);
  }

  private halt(): void {
    this.generation++;
    window.clearTimeout(this.pollTimer);
    window.clearTimeout(this.retryTimer);
    window.clearTimeout(this.resizeTimer);
    this.pollTimer = undefined;
    this.retryTimer = undefined;
  }

  private playback = false;
  private target = 0;

  /**
   * While an animation plays: a cheaper picture, half the preview size in each direction (a quarter of the pixels),
   * a PLAYBACK_SAMPLES target and polls every PLAYBACK_POLL_MS; frames still in flight when a new time is shown are
   * dropped. render.start keeps a sample target it was given for the rest of the session, so from the first playback
   * on the loop sends the document's samples itself (`documentSamples`, kept current through followSamples).
   */
  setPlayback(on: boolean, documentSamples = 0): void {
    if (documentSamples > 0) this.target = documentSamples;
    if (on === this.playback) return;
    this.playback = on;
    if (this.running && this.preview) void this.begin();
  }

  followSamples(documentSamples: number): void {
    if (this.target === 0 || documentSamples <= 0 || documentSamples === this.target) return;
    this.target = documentSamples;
    if (this.running && this.preview && !this.playback) void this.begin();
  }

  private async begin(): Promise<void> {
    this.halt();
    const gen = this.generation;
    this.set({ state: 'starting', message: '' });
    const args: Record<string, unknown> = { ...this.options(), preview: true };
    const k = this.playback ? PLAYBACK_SCALE : 1;
    if (this.preview) { args.width = Math.max(1, Math.round(this.preview.width * k)); args.height = Math.max(1, Math.round(this.preview.height * k)); }
    if (this.playback) args.samples = PLAYBACK_SAMPLES;
    else if (this.target > 0) args.samples = this.target;
    try {
      const reply = await api.post<unknown>('/api/render/start', args, { timeoutMs: 15000 });
      if (gen !== this.generation) return;
      this.retryMs = RETRY_MIN_MS;
      this.shownSamples = -1;
      this.staleMark = progressMark(body(reply));
      this.apply(reply, 'converging');
      this.schedulePoll(FAST_MS);
    } catch (err) {
      if (gen !== this.generation) return;
      this.failed(err);
    }
  }

  private schedulePoll(ms: number): void {
    window.clearTimeout(this.pollTimer);
    const gen = this.generation;
    this.pollTimer = window.setTimeout(() => { void this.poll(gen); }, ms);
  }

  private async poll(gen: number): Promise<void> {
    try {
      const reply = await api.get<unknown>('/api/render/status', { timeoutMs: 8000 });
      if (gen !== this.generation) return;
      this.apply(reply, this.info.state === 'starting' ? 'converging' : this.info.state);
      if (this.info.samples > 0 && (this.info.samples !== this.shownSamples || this.revision !== this.shownRevision)) void this.fetchFrame(gen);
      this.schedulePoll(this.info.state !== 'converging' ? SLOW_MS : this.playback ? PLAYBACK_POLL_MS : FAST_MS);
    } catch (err) {
      if (gen !== this.generation) return;
      this.failed(err);
    }
  }

  private apply(raw: unknown, fallback: RenderState): void {
    const o = body(raw);
    if (typeof o.revision === 'number') this.revision = o.revision;
    const stale = this.staleMark !== '' && progressMark(o) === this.staleMark;
    if (!stale) this.staleMark = '';
    const samples = stale ? 0 : num(o.samples, o.samples_done, o.spp, o.pass);
    const target = num(o.target, o.target_samples, o.max_samples, o.samples_target, this.info.target);
    const width = num(o.width, this.preview?.width, this.info.width);
    const height = num(o.height, this.preview?.height, this.info.height);
    const state = typeof o.state === 'string' ? o.state : '';
    let next: RenderState = fallback === 'settled' || fallback === 'converging' ? 'converging' : fallback;
    if (state === 'paused') next = 'paused';
    else if (SETTLED.includes(state) || (target > 0 && samples >= target)) next = 'settled';
    else if (STOPPED.includes(state) || o.running === false) next = samples > 0 ? 'settled' : 'idle';
    const r = typeof o.regime === 'string' && (REGIMES as readonly string[]).includes(o.regime) ? o.regime as Regime : null;
    const scale = typeof o.resolution_scale === 'number' && Number.isFinite(o.resolution_scale) ? o.resolution_scale : null;
    this.set({
      state: next, samples, target, width, height, message: '', regime: r,
      device: text(o.device_name, o.device), backend: text(o.backend), resolutionScale: scale,
      converged: fraction(o.converged ?? o.converged_fraction ?? o.convergence), note: text(o.note),
    });
  }

  private draw(blob: Blob): void {
    const canvas = this.canvas;
    if (!canvas || typeof createImageBitmap !== 'function') return;
    const ticket = ++this.drawing;
    void createImageBitmap(blob).then((bitmap) => {
      if (ticket !== this.drawing) { bitmap.close(); return; }
      if (canvas.width !== bitmap.width || canvas.height !== bitmap.height) { canvas.width = bitmap.width; canvas.height = bitmap.height; }
      canvas.getContext('2d')?.drawImage(bitmap, 0, 0);
      bitmap.close();
      for (const fn of this.frameFns) fn();
    }).catch(() => undefined);
  }

  private async fetchFrame(gen: number): Promise<void> {
    if (this.fetching) return;
    this.fetching = true;
    const want = this.info.samples;
    const rev = this.revision;
    try {
      const res = await fetch(api.url('/api/render/frame'));
      if (gen !== this.generation) return;
      if (res.status === 204) return;
      if (!res.ok) {
        if (res.status === 503) this.set({ state: 'unavailable', message: await res.text().catch(() => '') });
        return;
      }
      const blob = await res.blob();
      if (gen !== this.generation) return;
      if (this.olderUrl) URL.revokeObjectURL(this.olderUrl);
      this.olderUrl = this.frameUrl;
      this.frameBlob = blob;
      this.frameUrl = URL.createObjectURL(blob);
      this.shownSamples = want;
      this.shownRevision = rev;
      if (this.canvas) this.draw(blob);
      else for (const fn of this.frameFns) fn();
    } catch {
      return;
    } finally {
      this.fetching = false;
    }
  }

  private failed(err: unknown): void {
    const e = err instanceof ApiError ? err : null;
    const message = err instanceof Error ? err.message : String(err);
    if (e && e.status === 0 && e.code === 'aborted') return;
    if (e && e.status === 503) this.set({ state: 'unavailable', message });
    else if (e && e.status === 0) this.set({ state: 'offline', message });
    else { this.set({ state: 'error', message }); return; }
    window.clearTimeout(this.retryTimer);
    this.retryTimer = window.setTimeout(() => { if (this.running) void this.begin(); }, this.retryMs);
    this.retryMs = Math.min(RETRY_MAX_MS, this.retryMs * 2);
  }

  private async post(path: string): Promise<void> {
    try { await api.post(path, {}, { timeoutMs: 8000 }); } catch { return; }
  }

  private set(patch: Partial<RenderInfo>): void {
    const next = { ...this.info, ...patch };
    const a = this.info;
    if (a.state === next.state && a.samples === next.samples && a.target === next.target && a.width === next.width && a.height === next.height && a.message === next.message
      && a.regime === next.regime && a.device === next.device && a.backend === next.backend && a.resolutionScale === next.resolutionScale && a.converged === next.converged && a.note === next.note) return;
    this.info = next;
    for (const fn of this.changeFns) fn();
  }
}

export function streamedProvider(loop: RenderLoop): ViewportEngineProvider {
  return { kind: STREAMED_KIND, label: 'Streamed frames', priority: 0, available: () => true, create: () => loop };
}
