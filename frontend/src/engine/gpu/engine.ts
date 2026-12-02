import { events } from '../../shell/events';
import { t } from '../../i18n';
import { viewportEngines, type Regime, type ViewportCamera, type ViewportEngine, type ViewportStatus } from '../viewport-engine';
import { ServiceMirror } from './mirror';
import { maxSide, parseRefusals, preference, refusalText } from './probe';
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

interface RawStatus {
  samples?: number; target?: number; regime?: string; adapter?: string; resolution_scale?: number; frames?: number; error?: string | null;
}

function message(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

export class GpuEngine implements ViewportEngine {
  readonly kind = GPU_KIND;
  fallbackReason = '';
  private session: WasmSession | null = null;
  private mirror: ServiceMirror | null = null;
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
  private info: ViewportStatus;
  private readonly fns = new Set<() => void>();

  constructor(private readonly engine: WasmEngine, private readonly adapterName: string) {
    this.info = this.blank('idle');
    if (new URLSearchParams(window.location.search).has(DEBUG_PARAM)) (window as unknown as Record<string, unknown>)[DEBUG_HANDLE] = this;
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
    return this.viewport ? this.viewport.status() : JSON.stringify({ fallback: this.fallbackReason || null });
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
      && a.resolutionScale === next.resolutionScale && a.message === next.message) return;
    this.info = next;
    this.emit();
  }

  status(): ViewportStatus {
    if (this.fallback) {
      const s = this.fallback.status();
      return { ...s, kind: GPU_KIND, message: s.message || this.fallbackReason };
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
    this.readIndex();
    this.applyCamera();
    if (!this.canvas) throw new Error(t('The viewport gave the GPU engine no canvas'));
    this.fit();
    const viewport = await this.engine.create_viewport(this.canvas, session.scene(), maxSide());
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
    this.schedulePoll(POLL_MS);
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
      resolutionScale: typeof s.resolution_scale === 'number' ? s.resolution_scale : null, converged: null, message: '',
    });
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
      if (await this.mirror.sync()) {
        if (this.fallback || !this.viewport) return;
        this.readIndex();
        this.applyCamera();
        this.viewport.set_scene(this.session.scene());
      }
    } catch (err) {
      const text = message(err);
      if (/refus|lost|GPU/i.test(text)) { this.fallBack(text); return; }
    } finally {
      this.syncing = false;
    }
    if (this.wanted && !this.fallback) this.schedulePoll(POLL_MS);
  }

  private fallBack(reason: string): void {
    if (this.fallback) return;
    this.halt();
    window.clearTimeout(this.stillTimer);
    this.fallbackReason = reason;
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
