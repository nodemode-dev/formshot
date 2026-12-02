import { RasterRenderer, type RasterMode } from '../engine/raster/renderer';
import { MeshSource, type MaterialLook, type RasterInstance } from '../engine/raster/scene-data';
import { SceneGraph } from '../engine/scene-graph';
import type { Vec3 } from '../engine/types';
import { onTheme } from '../shell/themes';
import type { Workspace } from './context';
import type { ViewCamera } from './view-camera';
import { sceneOutlines } from './scene-outlines';

export type RasterState = 'unsupported' | 'missing' | 'loading' | 'ready' | 'error';

let probe: CanvasRenderingContext2D | null = null;

const TYPE_LOOK: Record<string, [number, number]> = {
  metal: [1, 0.22], glass: [0, 0.04], gem: [0, 0.03], liquid: [0, 0.04], plastic: [0, 0.38], paint: [0, 0.28],
  ceramic: [0, 0.18], rubber: [0, 0.75], fabric: [0, 0.9], wood: [0, 0.55], stone: [0, 0.65], emissive: [0, 0.5],
};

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
  private readonly fns = new Set<() => void>();

  constructor(private readonly ws: Workspace, readonly canvas: HTMLCanvasElement, private readonly camera: ViewCamera) {
    this.renderer = new RasterRenderer(canvas);
    this.source = new MeshSource((name, args) => ws.client.dispatch(name, args), (name) => ws.client.has(name));
    if (!this.renderer.gl || this.renderer.error) { this.state = 'unsupported'; this.message = this.renderer.error; }
    camera.onChange(() => this.renderer.setCamera(camera.raster()));
    this.renderer.setCamera(camera.raster());
    this.applyStyle();
    onTheme(() => this.applyStyle());
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  get usable(): boolean { return this.state === 'ready' || (this.state === 'loading' && this.instances.length > 0); }

  setMode(mode: RasterMode): void { this.renderer.setMode(mode); }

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
      this.instances = scene.instances.map((i) => (i.shade ? i : { ...i, shade: this.typeLook(i.material, i.color) }));
      this.graph = new SceneGraph(this.ws.client.summary, this.instances);
      this.renderer.setInstances(this.instances);
      this.renderer.keepMeshes(new Set(scene.meshes.map((m) => m.key)));
      this.source.forget(new Set(scene.meshes.map((m) => m.key)));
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

  private typeLook(material: string | null, color: Vec3): MaterialLook | null {
    if (material === null) return null;
    const entry = this.ws.client.summary?.materials.find((m) => String(m.key) === material);
    const look = typeof entry?.type_id === 'string' ? TYPE_LOOK[entry.type_id] : undefined;
    return look ? { base: color, metalness: look[0], roughness: look[1] } : null;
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
