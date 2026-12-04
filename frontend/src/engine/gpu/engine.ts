import { events } from '../../shell/events';
import { t } from '../../i18n';
import { viewportEngines, type Regime, type ViewportCamera, type ViewportEngine, type ViewportStatus } from '../viewport-engine';
import { ServiceMirror } from './mirror';
import { ocioFeed } from './ocio';
import { TextureFeed, type TextureReport } from './textures';
import { guardMs, maxSide, parseRefusals, preference, refusalText, rememberFailure } from './probe';
import { needsCheck, runCheck, type CheckOutcome } from './selfcheck';
import { SET_DEVICE_COMMAND } from '../devices';
import type { WasmEngine, WasmSession, WasmViewport } from './wasm';

export const GPU_KIND = 'webgpu';
const STREAMED = 'streamed';
const POLL_MS = 600;
const STILL_MS = 200;
const STATUS_MS = 150;
const MAX_DPR = 2;
const DEBUG_PARAM = 'gpuview-debug';
const DEBUG_HANDLE = '__formshotGpuview';

const REGIMES: readonly Regime[] = ['moving', 'refining', 'settled'];

const FIRST_PASS_POLL_MS = 100;
const TEXTURE_CHECK_MS = 5000;

function textureNote(r: TextureReport): string {
  if (!r.failed.length) return '';
  if (r.failed.length > 1) return t('{count} textures could not be used; their materials show the fallback', { count: r.failed.length });
  const f = r.failed[0];
  const name = f.path.split(/[\\/]/).pop() || f.path;
  return t('Texture {name} could not be used ({reason}); its material shows the fallback', { name, reason: f.reason });
}

interface RawStatus {
  samples?: number; target?: number; regime?: string; adapter?: string; resolution_scale?: number; frames?: number; error?: string | null;
  passes?: number; in_flight?: number; last_pass_ms?: number;
}

function message(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

class Late extends Error {}

function within<T>(work: Promise<T>, ms: number, late: () => string, abandon: (value: T) => void): Promise<T> {
  return new Promise<T>((resolve, reject) => {
    let done = false;
    const timer = window.setTimeout(() => { done = true; reject(new Late(late())); }, Math.max(0, ms));
    work.then((v) => {
      if (done) { abandon(v); return; }
      done = true;
      window.clearTimeout(timer);
      resolve(v);
    }, (err: unknown) => {
      if (done) return;
      done = true;
      window.clearTimeout(timer);
      reject(err instanceof Error ? err : new Error(String(err)));
    });
  });
}

export class GpuEngine implements ViewportEngine {
  readonly kind = GPU_KIND;
  fallbackReason = '';
  private session: WasmSession | null = null;
  private mirror: ServiceMirror | null = null;
  private textures: TextureFeed | null = null;
  private textureNote = '';
  private textureChecked = 0;
  private viewport: WasmViewport | null = null;
  private canvas: HTMLCanvasElement | null = null;
  private sizer: ResizeObserver | null = null;
  private camera: ViewportCamera | null = null;
  private cameraIndex = 0;
  private wanted = false;
  private starting: Promise<void> | null = null;
  private raf = 0;
  private pollTimer: number | undefined;
  private stillTimer: number | undefined;
  private moving = false;
  private syncing = false;
  private fallback: ViewportEngine | null = null;
  private lastPaint = 0;
  private startup: { createMs: number; firstPassMs: number } | null = null;
  private gpuStarted = false;
  private checking = false;
  private checkResult: CheckOutcome | null = null;
  private info: ViewportStatus;
  private readonly fns = new Set<() => void>();

  constructor(private readonly engine: WasmEngine, private readonly adapterName: string) {
    this.info = this.blank('idle');
    if (new URLSearchParams(window.location.search).has(DEBUG_PARAM)) (window as unknown as Record<string, unknown>)[DEBUG_HANDLE] = this;
    events.on('ui.dispatched', (e) => {
      if (e.name === SET_DEVICE_COMMAND && !this.fallback && (this.viewport || this.starting)) {
        this.fallBack(t('The render device was chosen in the Device and Quality menu; the window shows streamed frames'), false);
      }
    });
  }

  async picture(): Promise<ImageData | null> {
    const v = this.viewport;
    if (!v) return null;
    const [w, h] = v.picture_size();
    if (!w || !h) return null;
    const bytes = await v.read_picture();
    return new ImageData(new Uint8ClampedArray(bytes.buffer as ArrayBuffer, bytes.byteOffset, bytes.byteLength), w, h);
  }

  rawStatus(): string {
    const extra = {
      startup_ms: this.startup,
      mirror: this.mirror ? { mode: this.mirror.mode, bytes: this.mirror.bytes, notes: this.mirror.notes } : null,
      texture_feed: this.textures ? { ...this.textures.report, note: this.textureNote } : null,
      self_check: this.checkResult,
    };
    if (!this.viewport) return JSON.stringify({ fallback: this.fallbackReason || null, ...extra });
    let s: Record<string, unknown> = {};
    try { s = JSON.parse(this.viewport.status()) as Record<string, unknown>; } catch { s = {}; }
    return JSON.stringify({ ...s, ...extra });
  }

  private blank(state: ViewportStatus['state'], msg = ''): ViewportStatus {
    return { kind: GPU_KIND, state, regime: null, samples: 0, target: 0, device: this.adapterName, backend: 'WebGPU', resolutionScale: null, converged: null, message: msg };
  }

  get label(): string {
    return this.fallback ? 'Streamed frames (WebGPU off)' : 'WebGPU in the window';
  }

  onStatus(fn: () => void): () => void {
    this.fns.add(fn);
    return () => { this.fns.delete(fn); };
  }

  private emit(): void {
    for (const fn of this.fns) fn();
  }

  private set(next: ViewportStatus): void {
    const a = this.info;
    if (a.state === next.state && a.samples === next.samples && a.target === next.target && a.regime === next.regime && a.device === next.device
      && a.resolutionScale === next.resolutionScale && a.message === next.message && a.note === next.note) return;
    this.info = next;
    this.emit();
  }

  status(): ViewportStatus {
    if (this.fallback) {
      const s = this.fallback.status();
      return { ...s, kind: GPU_KIND, message: s.message || this.fallbackReason, note: s.note || this.fallbackReason };
    }
    return this.info;
  }

  start(canvas?: HTMLCanvasElement): void {
    this.wanted = true;
    if (this.fallback) { this.fallback.start(); return; }
    if (canvas && canvas !== this.canvas) this.attach(canvas);
    if (this.viewport) {
      this.viewport.resume();
      this.loop();
      this.schedulePoll(0);
      return;
    }
    if (!this.starting) this.starting = this.init().catch((err) => this.fallBack(message(err))).finally(() => { this.starting = null; });
  }

  stop(): void {
    this.wanted = false;
    if (this.fallback) { this.fallback.stop(); return; }
    this.halt();
    this.viewport?.stop();
    this.set({ ...this.info, state: 'suspended', regime: null });
  }

  suspend(on: boolean): void {
    if (on) this.stop();
    else this.start();
  }

  setCamera(camera: ViewportCamera): void {
    this.camera = camera;
    if (this.fallback) { this.fallback.setCamera(camera); return; }
    if (!this.session || !this.viewport) return;
    try {
      this.applyCamera();
      const scene = this.session.scene();
      this.viewport.set_camera(scene);
      this.moved();
    } catch (err) {
      this.fallBack(message(err));
    }
  }

  setInteraction(active: boolean): void {
    if (this.fallback) { this.fallback.setInteraction?.(active); return; }
    if (!this.viewport || active === this.moving) return;
    this.moving = active;
    try { this.viewport.interaction(active); } catch (err) { this.fallBack(message(err)); }
  }

  private moved(): void {
    window.clearTimeout(this.stillTimer);
    this.setInteraction(true);
    this.stillTimer = window.setTimeout(() => this.setInteraction(false), STILL_MS);
  }

  private attach(canvas: HTMLCanvasElement): void {
    this.sizer?.disconnect();
    this.canvas = canvas;
    this.fit();
    this.sizer = new ResizeObserver(() => this.fit());
    this.sizer.observe(canvas);
  }

  private fit(): void {
    const c = this.canvas;
    if (!c) return;
    const dpr = Math.min(window.devicePixelRatio || 1, MAX_DPR);
    const w = Math.max(1, Math.round(c.clientWidth * dpr));
    const h = Math.max(1, Math.round(c.clientHeight * dpr));
    if (c.width !== w) c.width = w;
    if (c.height !== h) c.height = h;
    if (this.viewport) {
      try { this.viewport.resize(w, h); } catch (err) { this.fallBack(message(err)); }
    }
  }

  private applyCamera(): void {
    const c = this.camera;
    if (!c || !this.session) return;
    const values: Record<string, unknown> = { position: c.position, target: c.target, up: c.up, focal_length_mm: c.focalLengthMm, sensor_width_mm: c.sensorWidthMm };
    if (c.orthoHeight !== null && Number.isFinite(c.orthoHeight)) values.ortho_height = c.orthoHeight;
    this.session.dispatch('camera.set', JSON.stringify({ index: this.cameraIndex, values }));
    this.applyTime();
  }

  private static shownTime: number | null = null;
  private static readonly live = new Set<GpuEngine>();
  private static readonly timeFeed = events.on('ui.anim.time', (e) => {
    const time = typeof e.time === 'number' && Number.isFinite(e.time) ? e.time : null;
    GpuEngine.shownTime = time;
    for (const g of GpuEngine.live) g.setTime(time);
  });
  private time: number | null = GpuEngine.shownTime;
  private appliedTime: number | null | undefined = undefined;
  private readonly joined = GpuEngine.live.add(this);

  setTime(time: number | null): void {
    this.time = time;
    if (this.fallback || !this.session || !this.viewport || time === this.appliedTime) return;
    try {
      this.applyTime();
      this.viewport.set_scene(this.session.scene());
      this.moved();
    } catch (err) {
      this.fallBack(message(err));
    }
  }

  private applyTime(): void {
    if (!this.session || (this.time === null && this.appliedTime === undefined)) return;
    try {
      this.session.dispatch('anim.seek', JSON.stringify({ time: this.time }));
      this.appliedTime = this.time;
    } catch (err) {
      console.warn(`WebGPU viewport: the animation time was not applied: ${message(err)}`);
    }
  }

  private readIndex(): void {
    if (!this.session) return;
    try {
      const s = JSON.parse(this.session.dispatch('scene.summary', '{}')) as { camera?: { index?: number } };
      this.cameraIndex = typeof s.camera?.index === 'number' ? s.camera.index : 0;
    } catch {
      this.cameraIndex = 0;
    }
  }

  private async init(): Promise<void> {
    this.set(this.blank('starting'));
    const session = new this.engine.Session();
    this.session = session;
    this.mirror = new ServiceMirror(session);
    await this.mirror.sync(true);
    this.textures = new TextureFeed(session, this.engine);
    await this.loadTextures();
    this.readIndex();
    this.applyCamera();
    if (!this.canvas) throw new Error(t('The viewport gave the GPU engine no canvas'));
    this.fit();
    const limit = guardMs();
    const begun = performance.now();
    this.gpuStarted = true;
    const late = (): string => t('The GPU path tracer did not start within {seconds} s; the window shows streamed frames', { seconds: Math.round(limit / 1000) });
    let viewport: WasmViewport;
    try {
      viewport = await within(this.engine.create_viewport(this.canvas, session.scene(), maxSide()), limit, late, (v) => { try { v.free(); } catch { return; } });
    } catch (err) {
      if (err instanceof Late) throw err;
      throw new Error(t('The GPU path tracer could not start: {reason}', { reason: message(err) }));
    }
    const created = performance.now();
    if (this.fallback) { viewport.free(); return; }
    this.viewport = viewport;
    const refusals = parseRefusals(viewport.refusals());
    if (refusals.length && preference() !== 'force') {
      this.fallBack(t('The GPU engine refuses this work: {reason}', { reason: refusalText(refusals) }));
      return;
    }
    this.fit();
    if (!this.wanted) { viewport.stop(); this.set(this.blank('suspended')); return; }
    this.loop();
    await within(this.firstPass(), limit - (created - begun), late, () => undefined);
    if (this.fallback) return;
    this.startup = { createMs: Math.round(created - begun), firstPassMs: Math.round(performance.now() - created) };
    this.schedulePoll(POLL_MS);
    this.selfCheck();
  }

  private selfCheck(): void {
    const v = this.viewport;
    const session = this.session;
    if (this.checking || this.fallback || !v || !session) return;
    const scene = session.scene();
    const version = this.engine.version();
    const cls = needsCheck(this.engine, v, scene, version, this.adapterName);
    if (!cls) { scene.free(); return; }
    this.checking = true;
    void runCheck(this.engine, v, scene, cls, version, this.adapterName).then((o) => {
      this.checkResult = o;
      if (o.ran && !o.ok) console.warn(`WebGPU viewport self-check failed (${cls}): ${o.reason}`, o.verdict);
      if (o.ran && !o.ok && preference() !== 'force' && this.viewport === v) this.fallBack(o.reason);
    }, (err: unknown) => {
      console.warn(`WebGPU viewport self-check could not run: ${message(err)}`);
    }).finally(() => {
      scene.free();
      this.checking = false;
    });
  }

  private firstPass(): Promise<void> {
    return new Promise<void>((resolve, reject) => {
      const check = (): void => {
        if (this.fallback || !this.viewport) { reject(new Error(this.fallbackReason || t('WebGPU in the window is not available'))); return; }
        let s: RawStatus = {};
        try { s = JSON.parse(this.viewport.status()) as RawStatus; } catch { s = {}; }
        if (s.error) { reject(new Error(s.error)); return; }
        if ((s.passes ?? 0) >= 1 && (s.last_pass_ms ?? 0) > 0) { resolve(); return; }
        window.setTimeout(check, FIRST_PASS_POLL_MS);
      };
      check();
    });
  }

  private halt(): void {
    cancelAnimationFrame(this.raf);
    this.raf = 0;
    window.clearTimeout(this.pollTimer);
    this.pollTimer = undefined;
  }

  private loop(): void {
    if (this.raf) return;
    const tick = (): void => {
      this.raf = 0;
      if (!this.wanted || !this.viewport || this.fallback) return;
      try {
        this.viewport.frame();
      } catch (err) {
        this.fallBack(message(err));
        return;
      }
      const now = performance.now();
      if (now - this.lastPaint >= STATUS_MS) { this.lastPaint = now; this.readStatus(); }
      this.raf = requestAnimationFrame(tick);
    };
    this.raf = requestAnimationFrame(tick);
  }

  private readStatus(): void {
    if (!this.viewport) return;
    let s: RawStatus;
    try { s = JSON.parse(this.viewport.status()) as RawStatus; } catch { return; }
    const regime = typeof s.regime === 'string' && (REGIMES as readonly string[]).includes(s.regime) ? s.regime as Regime : null;
    const samples = s.samples ?? 0;
    const target = s.target ?? 0;
    const started = (s.frames ?? 0) > 0;
    const state: ViewportStatus['state'] = !started ? 'starting' : regime === 'settled' ? 'settled' : 'converging';
    this.set({
      kind: GPU_KIND, state, regime, samples, target, device: s.adapter || this.adapterName, backend: 'WebGPU',
      resolutionScale: typeof s.resolution_scale === 'number' ? s.resolution_scale : null, converged: null, message: '', note: this.textureNote,
    });
  }

  private async loadTextures(): Promise<boolean> {
    const feed = this.textures;
    if (!feed) return false;
    let changed = false;
    try {
      changed = await feed.load();
    } catch (err) {
      console.warn(`WebGPU viewport textures: ${message(err)}`);
    }
    this.textureChecked = performance.now();
    const note = textureNote(feed.report);
    if (note !== this.textureNote) {
      this.textureNote = note;
      if (note) console.warn(`WebGPU viewport: ${note}`);
      this.set({ ...this.info, note });
    }
    return changed;
  }

  private schedulePoll(ms: number): void {
    window.clearTimeout(this.pollTimer);
    this.pollTimer = window.setTimeout(() => { void this.poll(); }, ms);
  }

  private async poll(): Promise<void> {
    if (!this.wanted || this.fallback || !this.mirror || !this.session) return;
    if (this.syncing) { this.schedulePoll(POLL_MS); return; }
    this.syncing = true;
    try {
      const synced = await this.mirror.sync();
      const due = synced || performance.now() - this.textureChecked >= TEXTURE_CHECK_MS;
      const loaded = due ? await this.loadTextures() : false;
      const handed = await ocioFeed(this.session).load();
      if ((synced || loaded || handed) && !this.fallback && this.viewport) {
        this.readIndex();
        this.applyCamera();
        this.viewport.set_scene(this.session.scene());
        this.selfCheck();
      }
    } catch (err) {
      const text = message(err);
      if (/refus|lost|GPU/i.test(text)) { this.fallBack(text); return; }
    } finally {
      this.syncing = false;
    }
    if (this.wanted && !this.fallback) this.schedulePoll(POLL_MS);
  }

  private fallBack(reason: string, remember = true): void {
    if (this.fallback) return;
    this.halt();
    window.clearTimeout(this.stillTimer);
    this.fallbackReason = reason;
    if (this.gpuStarted && remember) rememberFailure(reason);
    this.textures?.close();
    try { this.viewport?.free(); } catch { this.viewport = null; }
    this.viewport = null;
    const provider = viewportEngines().find((p) => p.kind === STREAMED);
    console.warn(`WebGPU viewport fell back to streamed frames: ${reason}`);
    events.emit({ type: 'ui.gpuview.fallback', reason });
    if (!provider) { this.set(this.blank('error', reason)); return; }
    const fb = provider.create();
    this.fallback = fb;
    fb.onStatus?.(() => this.emit());
    fb.suspend?.(false);
    if (this.camera) fb.setCamera(this.camera);
    if (this.wanted) void fb.start();
    else fb.stop();
    this.emit();
  }
}
