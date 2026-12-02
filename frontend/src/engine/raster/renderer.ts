import type { Vec3 } from '../types';
import { maxSamples, Program, Target } from './gl';
import {
  add, identity, invert, length, lookAt, multiply, normalize, normalMatrix, orthographic, perspective, scale, sub, transformPoint, type Mat4,
} from './math';
import { closePreview, MAP_NAMES, type MapName, type PreviewMaps, type PreviewValues } from './materials';
import type { MeshData, RasterInstance } from './scene-data';
import {
  BLUR_FS, FULLSCREEN_VS, GROUND_FS, GROUND_VS, ID_FS, LINE_FS, LINE_VS, MESH_VS, OUTLINE_FS, SHADOW_FS, SHADOW_VS, SURFACE_FS,
} from './shaders';

export type RasterMode = 'solid' | 'wireframe' | 'material' | 'overlay';

export interface RasterCamera {
  eye: Vec3;
  target: Vec3;
  up: Vec3;
  tanX: number;
  orthoHeight: number | null;
}

export interface CameraMatrices {
  view: Mat4;
  proj: Mat4;
  viewProj: Mat4;
  inverse: Mat4;
  eye: Vec3;
  right: Vec3;
  up: Vec3;
  back: Vec3;
  tanX: number;
  tanY: number;
  ortho: boolean;
  orthoHalfH: number;
}

export interface RasterStyle {
  background: Vec3;
  accent: Vec3;
  wire: Vec3;
  ground: Vec3;
  outlinePx: number;
}

export interface Bounds { min: Vec3; max: Vec3 }

interface GpuMesh {
  data: MeshData;
  vao: WebGLVertexArrayObject;
  buffers: WebGLBuffer[];
  count: number;
  hasUv: boolean;
  hasTangent: boolean;
  edges: { vao: WebGLVertexArrayObject; buffer: WebGLBuffer; count: number } | null;
}

interface GpuMaterial {
  revision: number;
  size: number;
  constant: boolean;
  values: PreviewValues;
  textures: Record<MapName, WebGLTexture> | null;
}

const MAP_UNIT: Record<MapName, number> = { base_color: 1, roughness: 2, metalness: 3, normal: 4 };
const MAP_UNIFORM: Record<MapName, string> = { base_color: 'uBaseMap', roughness: 'uRoughMap', metalness: 'uMetalMap', normal: 'uNormalMap' };

function srgbEncode(c: Vec3): Vec3 {
  return c.map((x) => (x <= 0.0031308 ? x * 12.92 : 1.055 * Math.pow(x, 1 / 2.4) - 0.055)) as Vec3;
}

interface LineSet { vao: WebGLVertexArrayObject; buffer: WebGLBuffer; count: number; color: [number, number, number, number] }

const SHADOW_SIZE = 256;

export function cameraMatrices(cam: RasterCamera, aspect: number, bounds: Bounds | null): CameraMatrices {
  const view = lookAt(cam.eye, cam.target, cam.up);
  const right: Vec3 = [view[0], view[4], view[8]];
  const up: Vec3 = [view[1], view[5], view[9]];
  const back: Vec3 = [view[2], view[6], view[10]];
  const dist = Math.max(length(sub(cam.eye, cam.target)), 1e-3);
  let radius = dist;
  let centerDist = dist;
  if (bounds) {
    const c = scale(add(bounds.min, bounds.max), 0.5);
    radius = Math.max(length(sub(bounds.max, bounds.min)) * 0.5, 1e-3) * 4;
    centerDist = length(sub(cam.eye, c));
  }
  const far = Math.max(centerDist + radius * 2, dist * 4, 1);
  const near = Math.max(Math.min(far * 1e-4, 0.01), Math.min(centerDist - radius, dist * 0.05), 1e-4);
  const a = Math.max(aspect, 1e-3);
  const tanX = Math.max(cam.tanX, 1e-4);
  const tanY = tanX / a;
  const ortho = cam.orthoHeight !== null && cam.orthoHeight > 0;
  const orthoHalfH = ortho ? (cam.orthoHeight as number) / 2 : 0;
  const proj = ortho ? orthographic(orthoHalfH * a, orthoHalfH, -far, far) : perspective(tanX, tanY, near, far);
  const viewProj = multiply(proj, view);
  return { view, proj, viewProj, inverse: invert(viewProj) ?? identity(), eye: cam.eye, right, up, back, tanX, tanY, ortho, orthoHalfH };
}

function instanceBounds(inst: RasterInstance, mesh: MeshData): Bounds {
  const min: Vec3 = [Infinity, Infinity, Infinity], max: Vec3 = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < 8; i++) {
    const p = transformPoint(inst.world, [i & 1 ? mesh.max[0] : mesh.min[0], i & 2 ? mesh.max[1] : mesh.min[1], i & 4 ? mesh.max[2] : mesh.min[2]]);
    for (let a = 0; a < 3; a++) { min[a] = Math.min(min[a], p[a]); max[a] = Math.max(max[a], p[a]); }
  }
  return { min, max };
}

function edgeIndices(indices: Uint32Array): Uint32Array {
  const seen = new Set<number>();
  const out: number[] = [];
  const n = 4294967296;
  for (let i = 0; i + 2 < indices.length; i += 3) {
    for (let k = 0; k < 3; k++) {
      const a = indices[i + k], b = indices[i + ((k + 1) % 3)];
      const lo = Math.min(a, b), hi = Math.max(a, b);
      const key = lo * n + hi;
      if (seen.has(key)) continue;
      seen.add(key);
      out.push(lo, hi);
    }
  }
  return new Uint32Array(out);
}

export class RasterRenderer {
  readonly gl: WebGL2RenderingContext | null;
  error = '';
  samples = 1;
  private mode: RasterMode = 'solid';
  private width = 1;
  private height = 1;
  private camera: RasterCamera | null = null;
  private style: RasterStyle = { background: [0.16, 0.16, 0.17], accent: [0.98, 0.45, 0.09], wire: [0.85, 0.86, 0.88], ground: [0, 0, 0], outlinePx: 2 };
  private instances: RasterInstance[] = [];
  private worldOverride = new Map<string, Mat4>();
  private selected = new Set<string>();
  private readonly meshes = new Map<string, GpuMesh>();
  private readonly meshData = new Map<string, MeshData>();
  private readonly materials = new Map<string, GpuMaterial>();
  private envTint: Vec3 = [1, 1, 1];
  private anisotropy: { ext: EXT_texture_filter_anisotropic; max: number } | null = null;
  private lines: LineSet[] = [];
  private lineSource: { segments: Float32Array; color: [number, number, number, number] }[] = [];
  private programs: Record<'surface' | 'id' | 'line' | 'shadow' | 'blur' | 'ground' | 'outline', Program> | null = null;
  private scene: Target | null = null;
  private ids: Target | null = null;
  private shadowA: Target | null = null;
  private shadowB: Target | null = null;
  private groundVao: WebGLVertexArrayObject | null = null;
  private emptyVao: WebGLVertexArrayObject | null = null;
  private shadowDirty = true;
  private shadowRect: [number, number, number, number] = [0, 0, 1, 1];
  private idsDirty = true;
  private frame = 0;
  private lost = false;
  private readonly drawFns = new Set<() => void>();
  private readonly restoreFns = new Set<() => void>();

  constructor(readonly canvas: HTMLCanvasElement) {
    let gl: WebGL2RenderingContext | null = null;
    try {
      gl = canvas.getContext('webgl2', { antialias: false, alpha: true, premultipliedAlpha: true, depth: false, stencil: false, preserveDrawingBuffer: false, powerPreference: 'high-performance' });
    } catch (err) {
      this.error = err instanceof Error ? err.message : String(err);
    }
    this.gl = gl;
    if (!gl) { this.error ||= 'WebGL2 is not available in this window'; return; }
    canvas.addEventListener('webglcontextlost', (e) => { e.preventDefault(); this.lost = true; this.programs = null; });
    canvas.addEventListener('webglcontextrestored', () => { this.lost = false; this.init(); this.invalidate(); for (const fn of this.restoreFns) fn(); });
    this.init();
  }

  get ready(): boolean { return this.gl !== null && this.programs !== null && !this.lost; }
  get triangles(): number {
    let n = 0;
    for (const i of this.instances) if (i.visible) n += (this.meshes.get(i.mesh)?.count ?? 0) / 3;
    return n;
  }

  onDraw(fn: () => void): () => void { this.drawFns.add(fn); return () => { this.drawFns.delete(fn); }; }

  onRestore(fn: () => void): () => void { this.restoreFns.add(fn); return () => { this.restoreFns.delete(fn); }; }

  private init(): void {
    const gl = this.gl;
    if (!gl) return;
    try {
      this.programs = {
        surface: new Program(gl, MESH_VS, SURFACE_FS),
        id: new Program(gl, MESH_VS, ID_FS),
        line: new Program(gl, LINE_VS, LINE_FS),
        shadow: new Program(gl, SHADOW_VS, SHADOW_FS),
        blur: new Program(gl, FULLSCREEN_VS, BLUR_FS),
        ground: new Program(gl, GROUND_VS, GROUND_FS),
        outline: new Program(gl, FULLSCREEN_VS, OUTLINE_FS),
      };
    } catch (err) {
      this.error = err instanceof Error ? err.message : String(err);
      this.programs = null;
      return;
    }
    this.samples = maxSamples(gl, 4);
    this.scene = new Target(gl, this.samples, true);
    this.ids = new Target(gl, 1, true);
    this.shadowA = new Target(gl, 1, false, true);
    this.shadowB = new Target(gl, 1, false, true);
    this.shadowA.resize(SHADOW_SIZE, SHADOW_SIZE);
    this.shadowB.resize(SHADOW_SIZE, SHADOW_SIZE);
    this.groundVao = gl.createVertexArray();
    gl.bindVertexArray(this.groundVao);
    const gb = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, gb);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    this.emptyVao = gl.createVertexArray();
    gl.bindVertexArray(null);
    const aniso = gl.getExtension('EXT_texture_filter_anisotropic');
    this.anisotropy = aniso ? { ext: aniso, max: Math.min(4, Number(gl.getParameter(aniso.MAX_TEXTURE_MAX_ANISOTROPY_EXT)) || 1) } : null;
    const sp = this.programs.surface.use();
    for (const n of MAP_NAMES) sp.int(MAP_UNIFORM[n], MAP_UNIT[n]);
    this.materials.clear();
    this.meshes.clear();
    for (const m of this.meshData.values()) this.upload(m);
    this.setLines(this.lineSource);
    this.shadowDirty = true;
    this.idsDirty = true;
  }

  setMode(mode: RasterMode): void {
    if (mode === this.mode) return;
    this.mode = mode;
    this.idsDirty = true;
    this.invalidate();
  }

  setSize(width: number, height: number): void {
    const w = Math.max(1, Math.round(width)), h = Math.max(1, Math.round(height));
    if (w === this.width && h === this.height) return;
    this.width = w;
    this.height = h;
    this.canvas.width = w;
    this.canvas.height = h;
    this.idsDirty = true;
    this.invalidate();
  }

  setCamera(cam: RasterCamera): void {
    const c = this.camera;
    if (c && c.tanX === cam.tanX && c.orthoHeight === cam.orthoHeight && c.eye.every((v, i) => v === cam.eye[i]) && c.target.every((v, i) => v === cam.target[i]) && c.up.every((v, i) => v === cam.up[i])) return;
    this.camera = { eye: [...cam.eye], target: [...cam.target], up: [...cam.up], tanX: cam.tanX, orthoHeight: cam.orthoHeight };
    this.idsDirty = true;
    this.invalidate();
  }

  setStyle(style: Partial<RasterStyle>): void {
    this.style = { ...this.style, ...style };
    this.invalidate();
  }

  setInstances(list: RasterInstance[]): void {
    this.instances = list;
    this.worldOverride.clear();
    this.shadowDirty = true;
    this.idsDirty = true;
    this.invalidate();
  }

  setSelected(nodes: Iterable<string>): void {
    const next = new Set(nodes);
    if (next.size === this.selected.size && [...next].every((n) => this.selected.has(n))) return;
    this.selected = next;
    this.idsDirty = true;
    this.invalidate();
  }

  setWorld(node: string, world: Mat4 | null): void {
    if (world) this.worldOverride.set(node, world);
    else this.worldOverride.delete(node);
    this.shadowDirty = true;
    this.idsDirty = true;
    this.invalidate();
  }

  hasMesh(key: string, revision: number): boolean {
    const m = this.meshes.get(key);
    return !!m && m.data.revision === revision;
  }

  setMesh(data: MeshData): void {
    this.meshData.set(data.key, data);
    if (this.ready) this.upload(data);
    this.shadowDirty = true;
    this.idsDirty = true;
    this.invalidate();
  }

  keepMeshes(keys: ReadonlySet<string>): void {
    for (const k of [...this.meshes.keys()]) {
      if (keys.has(k)) continue;
      this.freeMesh(k);
      this.meshData.delete(k);
    }
  }

  hasMaterial(key: string, revision: number, size: number): boolean {
    const m = this.materials.get(key);
    return !!m && m.revision === revision && (m.constant || m.size === size);
  }

  setMaterial(maps: PreviewMaps): void {
    const gl = this.gl;
    if (!gl || !this.ready) { closePreview(maps); return; }
    let textures: GpuMaterial['textures'] = null;
    if (!maps.constant && maps.images) {
      const made: Partial<Record<MapName, WebGLTexture>> = {};
      for (const n of MAP_NAMES) {
        const t = this.mapTexture(maps.images[n], n === 'base_color');
        if (t) made[n] = t;
      }
      if (MAP_NAMES.every((n) => made[n])) textures = made as Record<MapName, WebGLTexture>;
      else for (const t of Object.values(made)) gl.deleteTexture(t);
    }
    closePreview(maps);
    const old = this.materials.get(maps.key);
    this.materials.set(maps.key, { revision: maps.revision, size: maps.size, constant: maps.constant || !textures, values: maps.values, textures });
    if (old) this.freeTextures(old);
    if (this.mode === 'material') this.invalidate();
  }

  keepMaterials(keys: ReadonlySet<string>): void {
    for (const [k, m] of [...this.materials]) {
      if (keys.has(k)) continue;
      this.freeTextures(m);
      this.materials.delete(k);
    }
  }

  get materialBytes(): number {
    let n = 0;
    for (const m of this.materials.values()) if (m.textures) n += Math.round(m.size * m.size * 4 * 4 * 4 / 3);
    return n;
  }

  setEnvironmentTint(tint: Vec3): void {
    if (tint.every((v, i) => v === this.envTint[i])) return;
    this.envTint = [...tint];
    if (this.mode === 'material') this.invalidate();
  }

  setLines(sets: { segments: Float32Array; color: [number, number, number, number] }[]): void {
    this.lineSource = sets;
    const gl = this.gl;
    if (!gl) return;
    for (const l of this.lines) { gl.deleteVertexArray(l.vao); gl.deleteBuffer(l.buffer); }
    this.lines = [];
    if (!this.ready) return;
    for (const s of sets) {
      if (s.segments.length < 6) continue;
      const vao = gl.createVertexArray();
      const buffer = gl.createBuffer();
      if (!vao || !buffer) continue;
      gl.bindVertexArray(vao);
      gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
      gl.bufferData(gl.ARRAY_BUFFER, s.segments, gl.STATIC_DRAW);
      gl.enableVertexAttribArray(0);
      gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 0, 0);
      this.lines.push({ vao, buffer, count: s.segments.length / 3, color: s.color });
    }
    gl.bindVertexArray(null);
    this.invalidate();
  }

  worldOf(node: string): Mat4 | null {
    const o = this.worldOverride.get(node);
    if (o) return o;
    return this.instances.find((i) => i.node === node)?.world ?? null;
  }

  bounds(nodes?: ReadonlySet<string>): Bounds | null {
    let min: Vec3 | null = null, max: Vec3 | null = null;
    for (const inst of this.instances) {
      if (!inst.visible || (nodes && !nodes.has(inst.node))) continue;
      const mesh = this.meshData.get(inst.mesh);
      if (!mesh) continue;
      const b = instanceBounds({ ...inst, world: this.worldOf(inst.node) ?? inst.world }, mesh);
      if (!min || !max) { min = b.min; max = b.max; continue; }
      for (let a = 0; a < 3; a++) { min[a] = Math.min(min[a], b.min[a]); max[a] = Math.max(max[a], b.max[a]); }
    }
    return min && max ? { min, max } : null;
  }

  matrices(): CameraMatrices | null {
    if (!this.camera) return null;
    return cameraMatrices(this.camera, this.width / this.height, this.bounds());
  }

  invalidate(): void {
    if (this.frame || !this.gl) return;
    this.frame = requestAnimationFrame(() => { this.frame = 0; this.render(); });
  }

  render(): void {
    const gl = this.gl;
    const p = this.programs;
    if (!gl || !p || this.lost || !this.scene) return;
    const m = this.matrices();
    if (this.shadowDirty) this.buildShadow();
    const bg = this.style.background;
    if (this.mode === 'overlay') {
      gl.bindFramebuffer(gl.FRAMEBUFFER, null);
      gl.viewport(0, 0, this.width, this.height);
      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT);
      if (m && this.selected.size) { this.renderIds(m); this.drawOutline(); }
      for (const fn of this.drawFns) fn();
      return;
    }
    const msaa = this.samples > 1;
    if (msaa) { this.scene.resize(this.width, this.height); gl.bindFramebuffer(gl.FRAMEBUFFER, this.scene.framebuffer); }
    else gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(0, 0, this.width, this.height);
    gl.clearColor(bg[0], bg[1], bg[2], 1);
    gl.clearDepth(1);
    gl.depthMask(true);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    if (m) {
      if (this.mode === 'wireframe') this.drawWire(m);
      else { this.drawGround(m); this.drawSurfaces(m); }
      this.drawLines(m);
    }
    if (msaa) {
      gl.bindFramebuffer(gl.READ_FRAMEBUFFER, this.scene.framebuffer);
      gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, null);
      gl.blitFramebuffer(0, 0, this.width, this.height, 0, 0, this.width, this.height, gl.COLOR_BUFFER_BIT, gl.NEAREST);
      gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    }
    if (m && this.selected.size) { this.renderIds(m); this.drawOutline(); }
    for (const fn of this.drawFns) fn();
  }

  pick(x: number, y: number): string | null {
    const m = this.matrices();
    const gl = this.gl;
    if (!gl || !m || !this.ready || !this.ids) return null;
    if (this.idsDirty) this.renderIds(m);
    const px = Math.floor(x), py = this.height - 1 - Math.floor(y);
    if (px < 0 || py < 0 || px >= this.width || py >= this.height) return null;
    const out = new Uint8Array(4);
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.ids.framebuffer);
    gl.readPixels(px, py, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, out);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    return this.nodeOfPixel(out, 0);
  }

  pickRect(x0: number, y0: number, x1: number, y1: number): Set<string> {
    const found = new Set<string>();
    const m = this.matrices();
    const gl = this.gl;
    if (!gl || !m || !this.ready || !this.ids) return found;
    if (this.idsDirty) this.renderIds(m);
    const left = Math.max(0, Math.floor(Math.min(x0, x1))), right = Math.min(this.width, Math.ceil(Math.max(x0, x1)));
    const top = Math.max(0, Math.floor(Math.min(y0, y1))), bottom = Math.min(this.height, Math.ceil(Math.max(y0, y1)));
    const w = right - left, h = bottom - top;
    if (w <= 0 || h <= 0) return found;
    const out = new Uint8Array(w * h * 4);
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.ids.framebuffer);
    gl.readPixels(left, this.height - bottom, w, h, gl.RGBA, gl.UNSIGNED_BYTE, out);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    for (let i = 0; i < out.length; i += 4) {
      const n = this.nodeOfPixel(out, i);
      if (n) found.add(n);
    }
    return found;
  }

  destroy(): void {
    if (this.frame) cancelAnimationFrame(this.frame);
    this.frame = 0;
    for (const k of [...this.meshes.keys()]) this.freeMesh(k);
    this.keepMaterials(new Set());
    this.setLines([]);
    this.scene?.release();
    this.ids?.release();
    this.shadowA?.release();
    this.shadowB?.release();
  }

  private nodeOfPixel(px: Uint8Array, i: number): string | null {
    if (px[i + 3] === 0) return null;
    const index = (px[i] | (px[i + 1] << 8) | (px[i + 2] << 16)) - 1;
    return this.instances[index]?.node ?? null;
  }

  private upload(data: MeshData): void {
    const gl = this.gl;
    if (!gl) return;
    this.freeMesh(data.key);
    const vao = gl.createVertexArray();
    const pos = gl.createBuffer(), nor = gl.createBuffer(), idx = gl.createBuffer();
    if (!vao || !pos || !nor || !idx) return;
    gl.bindVertexArray(vao);
    gl.bindBuffer(gl.ARRAY_BUFFER, pos);
    gl.bufferData(gl.ARRAY_BUFFER, data.positions, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 0, 0);
    gl.bindBuffer(gl.ARRAY_BUFFER, nor);
    gl.bufferData(gl.ARRAY_BUFFER, data.normals, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 3, gl.FLOAT, false, 0, 0);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, idx);
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, data.indices, gl.STATIC_DRAW);
    const buffers = [pos, nor, idx];
    const extra = (location: number, values: Float32Array | null, width: number): boolean => {
      const b = values ? gl.createBuffer() : null;
      if (!values || !b) { gl.disableVertexAttribArray(location); return false; }
      gl.bindBuffer(gl.ARRAY_BUFFER, b);
      gl.bufferData(gl.ARRAY_BUFFER, values, gl.STATIC_DRAW);
      gl.enableVertexAttribArray(location);
      gl.vertexAttribPointer(location, width, gl.FLOAT, false, 0, 0);
      buffers.push(b);
      return true;
    };
    const hasUv = extra(2, data.uv0, 2);
    const hasTangent = hasUv && extra(3, data.tangents, 4);
    gl.bindVertexArray(null);
    this.meshes.set(data.key, { data, vao, buffers, count: data.indices.length, hasUv, hasTangent, edges: null });
  }

  private mapTexture(image: ImageBitmap, srgb: boolean): WebGLTexture | null {
    const gl = this.gl as WebGL2RenderingContext;
    const t = gl.createTexture();
    if (!t) return null;
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, t);
    gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
    gl.texImage2D(gl.TEXTURE_2D, 0, srgb ? gl.SRGB8_ALPHA8 : gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, image);
    gl.generateMipmap(gl.TEXTURE_2D);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.REPEAT);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.REPEAT);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    if (this.anisotropy) gl.texParameterf(gl.TEXTURE_2D, this.anisotropy.ext.TEXTURE_MAX_ANISOTROPY_EXT, this.anisotropy.max);
    gl.bindTexture(gl.TEXTURE_2D, null);
    return t;
  }

  private freeTextures(m: GpuMaterial): void {
    const gl = this.gl;
    if (!gl || !m.textures) return;
    for (const n of MAP_NAMES) gl.deleteTexture(m.textures[n]);
    m.textures = null;
  }

  private edgesOf(mesh: GpuMesh): GpuMesh['edges'] {
    const gl = this.gl;
    if (mesh.edges || !gl) return mesh.edges;
    const lines = edgeIndices(mesh.data.indices);
    const vao = gl.createVertexArray();
    const buffer = gl.createBuffer();
    if (!vao || !buffer) return null;
    gl.bindVertexArray(vao);
    gl.bindBuffer(gl.ARRAY_BUFFER, mesh.buffers[0]);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 0, 0);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, buffer);
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, lines, gl.STATIC_DRAW);
    gl.bindVertexArray(null);
    mesh.edges = { vao, buffer, count: lines.length };
    return mesh.edges;
  }

  private freeMesh(key: string): void {
    const gl = this.gl;
    const m = this.meshes.get(key);
    if (!gl || !m) return;
    gl.deleteVertexArray(m.vao);
    for (const b of m.buffers) gl.deleteBuffer(b);
    if (m.edges) { gl.deleteVertexArray(m.edges.vao); gl.deleteBuffer(m.edges.buffer); }
    this.meshes.delete(key);
  }

  private visible(): { inst: RasterInstance; mesh: GpuMesh; world: Mat4; index: number }[] {
    const out: { inst: RasterInstance; mesh: GpuMesh; world: Mat4; index: number }[] = [];
    this.instances.forEach((inst, index) => {
      if (!inst.visible) return;
      const mesh = this.meshes.get(inst.mesh);
      if (mesh) out.push({ inst, mesh, world: this.worldOf(inst.node) ?? inst.world, index });
    });
    return out;
  }

  private drawSurfaces(m: CameraMatrices): void {
    const gl = this.gl as WebGL2RenderingContext;
    const p = (this.programs as NonNullable<RasterRenderer['programs']>).surface.use();
    gl.enable(gl.DEPTH_TEST);
    gl.depthFunc(gl.LEQUAL);
    gl.disable(gl.BLEND);
    gl.disable(gl.CULL_FACE);
    p.mat4('uViewProj', m.viewProj).vec3('uEye', m.eye).vec3('uCamRight', m.right).vec3('uCamUp', m.up).vec3('uCamBack', m.back);
    const material = this.mode === 'material';
    p.int('uMode', material ? 1 : 0).vec3('uEnvTint', this.envTint);
    let bound: GpuMaterial | null = null;
    for (const { inst, mesh, world } of this.visible()) {
      let look = material ? inst.shade : null;
      const mat = material && inst.material ? this.materials.get(inst.material) ?? null : null;
      if (mat && (mat.constant || !mesh.hasUv)) {
        const v = mat.values;
        look = { base: inst.tinted ? inst.color : srgbEncode(v.base), metalness: v.metalness, roughness: Math.max(0.02, v.roughness) };
      }
      const maps = mat && !mat.constant && mat.textures && mesh.hasUv ? mat : null;
      p.mat4('uModel', world).mat3('uNormalMat', normalMatrix(world));
      p.vec3('uColor', look ? look.base : inst.color).float('uMetal', look ? look.metalness : 0).float('uRough', look ? look.roughness : 0.5);
      p.int('uMaps', maps ? 1 : 0).int('uHasTangent', maps && mesh.hasTangent ? 1 : 0).int('uTint', inst.tinted ? 1 : 0);
      if (maps && maps !== bound && maps.textures) {
        for (const n of MAP_NAMES) {
          gl.activeTexture(gl.TEXTURE0 + MAP_UNIT[n]);
          gl.bindTexture(gl.TEXTURE_2D, maps.textures[n]);
        }
        gl.activeTexture(gl.TEXTURE0);
        bound = maps;
      }
      gl.bindVertexArray(mesh.vao);
      gl.drawElements(gl.TRIANGLES, mesh.count, gl.UNSIGNED_INT, 0);
    }
    gl.bindVertexArray(null);
  }

  private drawWire(m: CameraMatrices): void {
    const gl = this.gl as WebGL2RenderingContext;
    const progs = this.programs as NonNullable<RasterRenderer['programs']>;
    const list = this.visible();
    gl.enable(gl.DEPTH_TEST);
    gl.depthFunc(gl.LEQUAL);
    gl.disable(gl.CULL_FACE);
    gl.colorMask(false, false, false, false);
    gl.enable(gl.POLYGON_OFFSET_FILL);
    gl.polygonOffset(1, 1);
    const idp = progs.id.use();
    idp.mat4('uViewProj', m.viewProj).vec4('uId', [0, 0, 0, 0]);
    for (const { mesh, world } of list) {
      idp.mat4('uModel', world).mat3('uNormalMat', normalMatrix(world));
      gl.bindVertexArray(mesh.vao);
      gl.drawElements(gl.TRIANGLES, mesh.count, gl.UNSIGNED_INT, 0);
    }
    gl.disable(gl.POLYGON_OFFSET_FILL);
    gl.colorMask(true, true, true, true);
    const lp = progs.line.use();
    lp.mat4('uViewProj', m.viewProj);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(false);
    const w = this.style.wire, a = this.style.accent;
    for (const pass of [{ fn: gl.GREATER, alpha: 0.12 }, { fn: gl.LEQUAL, alpha: 0.9 }]) {
      gl.depthFunc(pass.fn);
      for (const { inst, mesh, world } of list) {
        const edges = this.edgesOf(mesh);
        if (!edges) continue;
        const c = this.selected.has(inst.node) ? a : w;
        lp.mat4('uModel', world).vec4('uColor', [c[0], c[1], c[2], pass.alpha]);
        gl.bindVertexArray(edges.vao);
        gl.drawElements(gl.LINES, edges.count, gl.UNSIGNED_INT, 0);
      }
    }
    gl.depthFunc(gl.LEQUAL);
    gl.depthMask(true);
    gl.disable(gl.BLEND);
    gl.bindVertexArray(null);
  }

  private drawLines(m: CameraMatrices): void {
    if (!this.lines.length) return;
    const gl = this.gl as WebGL2RenderingContext;
    const lp = (this.programs as NonNullable<RasterRenderer['programs']>).line.use();
    lp.mat4('uViewProj', m.viewProj).mat4('uModel', identity());
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.enable(gl.DEPTH_TEST);
    gl.depthMask(false);
    for (const pass of [{ fn: gl.GREATER, k: 0.3 }, { fn: gl.LEQUAL, k: 1 }]) {
      gl.depthFunc(pass.fn);
      for (const l of this.lines) {
        lp.vec4('uColor', [l.color[0], l.color[1], l.color[2], l.color[3] * pass.k]);
        gl.bindVertexArray(l.vao);
        gl.drawArrays(gl.LINES, 0, l.count);
      }
    }
    gl.depthFunc(gl.LEQUAL);
    gl.depthMask(true);
    gl.disable(gl.BLEND);
    gl.bindVertexArray(null);
  }

  private buildShadow(): void {
    this.shadowDirty = false;
    const gl = this.gl as WebGL2RenderingContext;
    const progs = this.programs as NonNullable<RasterRenderer['programs']>;
    const a = this.shadowA as Target, b = this.shadowB as Target;
    const box = this.bounds();
    gl.bindFramebuffer(gl.FRAMEBUFFER, a.framebuffer);
    gl.viewport(0, 0, SHADOW_SIZE, SHADOW_SIZE);
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT);
    if (!box) { gl.bindFramebuffer(gl.FRAMEBUFFER, null); return; }
    const cx = (box.min[0] + box.max[0]) / 2, cz = (box.min[2] + box.max[2]) / 2;
    const span = Math.max(box.max[0] - box.min[0], box.max[2] - box.min[2], 1e-3) * 1.6;
    const height = Math.max(box.max[1] - box.min[1], 1e-3);
    this.shadowRect = [cx - span / 2, cz - span / 2, span, span];
    const view = lookAt([cx, box.max[1] + 1, cz], [cx, box.min[1], cz], [0, 0, -1]);
    const proj = orthographic(span / 2, span / 2, 0.001, height + 2);
    const sp = progs.shadow.use();
    sp.mat4('uViewProj', multiply(proj, view)).float('uGround', box.min[1]).float('uFade', Math.max(height * 0.35, span * 0.06));
    gl.disable(gl.DEPTH_TEST);
    gl.disable(gl.CULL_FACE);
    gl.enable(gl.BLEND);
    gl.blendEquation(gl.MAX);
    for (const { mesh, world } of this.visible()) {
      sp.mat4('uModel', world);
      gl.bindVertexArray(mesh.vao);
      gl.drawElements(gl.TRIANGLES, mesh.count, gl.UNSIGNED_INT, 0);
    }
    gl.blendEquation(gl.FUNC_ADD);
    gl.disable(gl.BLEND);
    const bp = progs.blur.use();
    gl.bindVertexArray(this.emptyVao);
    gl.activeTexture(gl.TEXTURE0);
    bp.int('uTex', 0);
    for (let i = 0; i < 2; i++) {
      gl.bindFramebuffer(gl.FRAMEBUFFER, b.framebuffer);
      gl.bindTexture(gl.TEXTURE_2D, a.color);
      bp.vec2('uStep', 2.2 / SHADOW_SIZE, 0);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      gl.bindFramebuffer(gl.FRAMEBUFFER, a.framebuffer);
      gl.bindTexture(gl.TEXTURE_2D, b.color);
      bp.vec2('uStep', 0, 2.2 / SHADOW_SIZE);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    }
    gl.bindVertexArray(null);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  }

  private drawGround(m: CameraMatrices): void {
    const box = this.bounds();
    if (!box) return;
    const gl = this.gl as WebGL2RenderingContext;
    const gp = (this.programs as NonNullable<RasterRenderer['programs']>).ground.use();
    const c: Vec3 = [(box.min[0] + box.max[0]) / 2, box.min[1], (box.min[2] + box.max[2]) / 2];
    const radius = Math.max(box.max[0] - box.min[0], box.max[2] - box.min[2], 1e-3) * 1.6;
    gp.mat4('uViewProj', m.viewProj).vec3('uCenter', c).float('uRadius', radius).float('uGround', box.min[1]);
    gp.vec4('uShadowRect', this.shadowRect).vec3('uTint', this.style.ground).float('uStrength', 0.9).float('uHasShadow', 1);
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, (this.shadowA as Target).color);
    gp.int('uShadow', 0);
    gl.enable(gl.DEPTH_TEST);
    gl.depthMask(false);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.bindVertexArray(this.groundVao);
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
    gl.bindVertexArray(null);
    gl.disable(gl.BLEND);
    gl.depthMask(true);
  }

  private renderIds(m: CameraMatrices): void {
    const gl = this.gl as WebGL2RenderingContext;
    const ids = this.ids as Target;
    ids.resize(this.width, this.height);
    gl.bindFramebuffer(gl.FRAMEBUFFER, ids.framebuffer);
    gl.viewport(0, 0, this.width, this.height);
    gl.clearColor(0, 0, 0, 0);
    gl.clearDepth(1);
    gl.depthMask(true);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    gl.enable(gl.DEPTH_TEST);
    gl.depthFunc(gl.LEQUAL);
    gl.disable(gl.BLEND);
    gl.disable(gl.CULL_FACE);
    const p = (this.programs as NonNullable<RasterRenderer['programs']>).id.use();
    p.mat4('uViewProj', m.viewProj);
    for (const { inst, mesh, world, index } of this.visible()) {
      const n = index + 1;
      const sel = this.selected.has(inst.node) ? 1 : 0.5;
      p.mat4('uModel', world).mat3('uNormalMat', normalMatrix(world)).vec4('uId', [(n & 255) / 255, ((n >> 8) & 255) / 255, ((n >> 16) & 255) / 255, sel]);
      gl.bindVertexArray(mesh.vao);
      gl.drawElements(gl.TRIANGLES, mesh.count, gl.UNSIGNED_INT, 0);
    }
    gl.bindVertexArray(null);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    this.idsDirty = false;
  }

  private drawOutline(): void {
    const gl = this.gl as WebGL2RenderingContext;
    const p = (this.programs as NonNullable<RasterRenderer['programs']>).outline.use();
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(0, 0, this.width, this.height);
    gl.disable(gl.DEPTH_TEST);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, (this.ids as Target).color);
    const a = this.style.accent;
    p.int('uIds', 0).vec2('uTexel', 1 / this.width, 1 / this.height).float('uWidth', Math.min(3, Math.max(1, this.style.outlinePx))).vec4('uColor', [a[0], a[1], a[2], 1]);
    gl.bindVertexArray(this.emptyVao);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    gl.bindVertexArray(null);
    gl.disable(gl.BLEND);
  }
}

export function rayAt(m: CameraMatrices, ndcX: number, ndcY: number): { origin: Vec3; dir: Vec3 } {
  const near = transformPoint(m.inverse, [ndcX, ndcY, -1]);
  const far = transformPoint(m.inverse, [ndcX, ndcY, 1]);
  return { origin: near, dir: normalize(sub(far, near)) };
}
