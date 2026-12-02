import { parseEngineView, STATUS_COMMAND, VIEWPORT_COMMAND } from '../engine/devices';
import { closePreview, MaterialSource, PREVIEW_DEFAULT, PREVIEW_SIZES } from '../engine/raster/materials';
import { RasterRenderer, type RasterMode } from '../engine/raster/renderer';
import { MeshSource, type MaterialInfo, type RasterInstance } from '../engine/raster/scene-data';
import { SceneGraph } from '../engine/scene-graph';
import type { Vec3 } from '../engine/types';
import { onTheme } from '../shell/themes';
import type { Workspace } from './context';
import type { ViewCamera } from './view-camera';
import { sceneOutlines } from './scene-outlines';

export type RasterState = 'unsupported' | 'missing' | 'loading' | 'ready' | 'error';

let probe: CanvasRenderingContext2D | null = null;

export function cssColor(host: Element, name: string, fallback: Vec3): Vec3 {
  const value = getComputedStyle(host).getPropertyValue(name).trim();
  if (!value) return fallback;
  probe ??= document.createElement('canvas').getContext('2d');
  if (!probe) return fallback;
  probe.fillStyle = '#000000';
  probe.fillStyle = value;
  const v = String(probe.fillStyle);
  if (v.startsWith('#') && v.length === 7) {
    const n = parseInt(v.slice(1), 16);
    return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
  }
  const m = /rgba?\(([^)]+)\)/.exec(v);
  if (!m) return fallback;
  const p = m[1].split(',').map((x) => parseFloat(x));
  return p.length >= 3 && p.slice(0, 3).every(Number.isFinite) ? [p[0] / 255, p[1] / 255, p[2] / 255] : fallback;
}

const STUDIO_AVERAGE = 0.55;
const SKY_AVERAGE: Vec3 = [0.5, 0.54, 0.6];

export function environmentTint(env: unknown): Vec3 {
  const e = env && typeof env === 'object' ? env as Record<string, unknown> : {};
  const k = typeof e.intensity === 'number' && Number.isFinite(e.intensity) && e.intensity >= 0 ? e.intensity : 1;
  let c: Vec3 = [STUDIO_AVERAGE, STUDIO_AVERAGE, STUDIO_AVERAGE];
  const u = e.uniform_colour;
  if (e.source === 'uniform' && Array.isArray(u) && u.length >= 3 && u.slice(0, 3).every((x) => typeof x === 'number' && Number.isFinite(x))) c = [u[0], u[1], u[2]];
  else if (e.source === 'sky') c = SKY_AVERAGE;
  return c.map((x) => Math.min(4, Math.max(0, (x * k) / STUDIO_AVERAGE))) as Vec3;
}

export class RasterView {
  readonly renderer: RasterRenderer;
  readonly source: MeshSource;
  graph = new SceneGraph(null, []);
  instances: RasterInstance[] = [];
  state: RasterState = 'loading';
  message = '';
  pendingMeshes = 0;
  private loadedRevision = -1;
  private loadedNames = '';
  private loading = false;
  private again = false;
  private holding = false;
  private outlineSig = '';
  lightsMissing = 0;
  readonly materials: MaterialSource;
  pendingMaterials = 0;
  previewSize = PREVIEW_DEFAULT;
  private mode: RasterMode = 'solid';
  private materialList: MaterialInfo[] = [];
  private readonly busyMaterials = new Set<string>();
  private qualityAt = 0;
  private readonly fns = new Set<() => void>();

  constructor(private readonly ws: Workspace, readonly canvas: HTMLCanvasElement, private readonly camera: ViewCamera) {
    this.renderer = new RasterRenderer(canvas);
    this.source = new MeshSource((name, args) => ws.client.dispatch(name, args), (name) => ws.client.has(name));
    this.materials = new MaterialSource((name, args) => ws.client.dispatch(name, args), (name) => ws.client.has(name));
    this.renderer.onRestore(() => { void this.syncMaterials(); });
    ws.client.onDispatch((n) => {
      if (n.name !== VIEWPORT_COMMAND) return;
      const q = parseEngineView(n.result).quality;
      if (!q) return;
      this.qualityAt = performance.now();
      this.setPreviewSize(PREVIEW_SIZES[q]);
    });
    if (new URLSearchParams(window.location.search).has('raster-debug')) (window as unknown as Record<string, unknown>).__formshotRaster = this;
    if (!this.renderer.gl || this.renderer.error) { this.state = 'unsupported'; this.message = this.renderer.error; }
    camera.onChange(() => this.renderer.setCamera(camera.raster()));
    this.renderer.setCamera(camera.raster());
    this.applyStyle();
    onTheme(() => this.applyStyle());
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  get usable(): boolean { return this.state === 'ready' || (this.state === 'loading' && this.instances.length > 0); }

  setMode(mode: RasterMode): void {
    this.mode = mode;
    this.renderer.setMode(mode);
    if (mode === 'material') void this.syncMaterials();
  }

  setPreviewSize(size: number): void {
    const s = Math.min(512, Math.max(16, Math.round(size)));
    if (s === this.previewSize) return;
    this.previewSize = s;
    if (this.mode === 'material') void this.syncMaterials();
  }

  private async refreshQuality(): Promise<void> {
    const client = this.ws.client;
    if (!client.has(STATUS_COMMAND) || performance.now() - this.qualityAt < 5000) return;
    this.qualityAt = performance.now();
    try {
      const q = parseEngineView(await client.dispatch(STATUS_COMMAND, {})).quality;
      this.previewSize = q ? PREVIEW_SIZES[q] : PREVIEW_DEFAULT;
    } catch {
      this.previewSize = PREVIEW_DEFAULT;
    }
  }

  private async syncMaterials(): Promise<void> {
    if (this.mode !== 'material' || !this.materials.available() || !this.renderer.ready) return;
    this.renderer.setEnvironmentTint(environmentTint(this.ws.client.summary?.environment));
    await this.refreshQuality();
    const used = new Set(this.instances.filter((i) => i.visible).map((i) => i.material).filter((k): k is string => k !== null));
    const size = this.previewSize;
    const wanted = this.materialList.filter((m) => used.has(m.key) && !this.busyMaterials.has(m.key)
      && !this.renderer.hasMaterial(m.key, m.revision, size) && !this.materials.failure(m.key, m.revision, size));
    if (!wanted.length) return;
    for (const m of wanted) this.busyMaterials.add(m.key);
    this.pendingMaterials += wanted.length;
    this.emit();
    await Promise.all(wanted.map(async (m) => {
      try {
        const maps = await this.materials.maps(m.key, m.revision, size);
        if (this.materialList.some((x) => x.key === m.key)) this.renderer.setMaterial(maps);
        else closePreview(maps);
      } catch {
        this.renderer.invalidate();
      } finally {
        this.busyMaterials.delete(m.key);
        this.pendingMaterials--;
        this.emit();
      }
    }));
    void this.syncMaterials();
  }

  setSize(width: number, height: number, dpr: number): void {
    this.renderer.setSize(width * dpr, height * dpr);
    this.renderer.setStyle({ outlinePx: Math.max(1, Math.round(1.5 * dpr)) });
  }

  applyStyle(): void {
    this.renderer.setStyle({
      background: cssColor(this.canvas, '--canvas-bg', [0.12, 0.12, 0.13]),
      accent: cssColor(this.canvas, '--accent-color', [0.98, 0.45, 0.09]),
      wire: cssColor(this.canvas, '--text-secondary', [0.8, 0.8, 0.82]),
    });
  }

  hold(on: boolean): void {
    this.holding = on;
    if (!on) this.sync();
  }

  sync(): void {
    if (this.state === 'unsupported') return;
    if (this.holding) return;
    const client = this.ws.client;
    const names = client.has('scene.meshes') ? 'yes' : 'no';
    if (!this.source.available()) {
      if (client.state === 'ready') this.set('missing', '');
      return;
    }
    const rev = client.summary?.revision ?? 0;
    if (rev === this.loadedRevision && names === this.loadedNames && this.state !== 'error') { this.select(); return; }
    void this.load(rev, names);
  }

  private async load(rev: number, names: string): Promise<void> {
    if (this.loading) { this.again = true; return; }
    this.loading = true;
    try {
      const scene = await this.source.scene();
      if (!scene) { this.set('error', 'The engine sent scene meshes in an unknown shape'); return; }
      this.loadedRevision = rev;
      this.loadedNames = names;
      this.instances = scene.instances;
      this.graph = new SceneGraph(this.ws.client.summary, this.instances);
      this.renderer.setInstances(this.instances);
      this.renderer.keepMeshes(new Set(scene.meshes.map((m) => m.key)));
      this.source.forget(new Set(scene.meshes.map((m) => m.key)));
      this.materialList = scene.materials ?? [];
      const materialKeys = new Set(this.materialList.map((m) => m.key));
      this.renderer.keepMaterials(materialKeys);
      this.materials.forget(materialKeys);
      void this.syncMaterials();
      this.select();
      const wanted = scene.meshes.filter((m) => !this.renderer.hasMesh(m.key, m.revision));
      this.pendingMeshes = wanted.length;
      this.set(wanted.length ? 'loading' : 'ready', '');
      const failures: string[] = [];
      await Promise.all(wanted.map(async (info) => {
        try { this.renderer.setMesh(await this.source.mesh(info)); } catch (err) { failures.push(err instanceof Error ? err.message : String(err)); }
        this.pendingMeshes--;
        this.emit();
      }));
      this.set(failures.length ? 'error' : 'ready', failures[0] ?? '');
    } catch (err) {
      this.set('error', err instanceof Error ? err.message : String(err));
    } finally {
      this.loading = false;
      if (this.again) { this.again = false; this.sync(); }
    }
  }

  selectedNodes(): Set<string> {
    const ids = (this.ws.client.summary?.selection ?? []).map(String);
    const out = this.graph.withDescendants(ids);
    for (const i of this.instances) if (i.selected) out.add(i.node);
    return out;
  }

  select(): void {
    this.graph = new SceneGraph(this.ws.client.summary, this.instances);
    this.renderer.setSelected(this.selectedNodes());
    const outlines = sceneOutlines(this.ws.client.summary, this.graph);
    const sig = outlines.sets.map((s) => s.segments.join(',')).join('|');
    if (sig !== this.outlineSig) { this.outlineSig = sig; this.renderer.setLines(outlines.sets); }
    this.lightsMissing = outlines.missing;
    this.emit();
  }

  private set(state: RasterState, message: string): void {
    this.state = state;
    this.message = message;
    this.emit();
  }

  private emit(): void { for (const fn of this.fns) fn(); }
}
