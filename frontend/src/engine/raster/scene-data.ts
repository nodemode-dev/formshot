import { api, ApiError } from '../../shell/api';
import type { Vec3 } from '../types';
import { fromRowMajor, identity, type Mat4 } from './math';

export const MESHES_COMMAND = 'scene.meshes';
export const MESH_DATA_COMMAND = 'scene.mesh_data';
const MESH_ROUTE = '/api/engine/mesh/';
const MAGIC = 0x4d485346;

export interface MeshInfo { key: string; vertices: number; triangles: number; revision: number }

export interface RasterInstance {
  node: string;
  mesh: string;
  world: Mat4;
  material: string | null;
  color: Vec3;
  visible: boolean;
  selected: boolean;
  tinted: boolean;
  shade: MaterialLook | null;
}

export interface MaterialLook { base: Vec3; metalness: number; roughness: number }

export interface MaterialInfo { key: string; revision: number }

export interface SceneMeshes { meshes: MeshInfo[]; instances: RasterInstance[]; materials: MaterialInfo[] | null; revision: number }

export const FLAG_UV0 = 1;
export const FLAG_TANGENTS = 2;

export interface MeshData {
  key: string;
  revision: number;
  positions: Float32Array;
  normals: Float32Array;
  indices: Uint32Array;
  uv0: Float32Array | null;
  tangents: Float32Array | null;
  min: Vec3;
  max: Vec3;
}

type Dispatch = (name: string, args: Record<string, unknown>) => Promise<unknown>;

const obj = (v: unknown): Record<string, unknown> | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null);
const str = (v: unknown): string | null => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : null);
const num = (v: unknown, d = 0): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);

function rgb(v: unknown, d: Vec3): Vec3 {
  if (Array.isArray(v) && v.length >= 3 && v.slice(0, 3).every((x) => typeof x === 'number' && Number.isFinite(x))) return [v[0], v[1], v[2]];
  if (typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v)) {
    const n = parseInt(v.slice(1), 16);
    return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
  }
  return d;
}

const finite = (v: unknown): v is number => typeof v === 'number' && Number.isFinite(v);

function look(inst: Record<string, unknown>, color: Vec3): MaterialLook | null {
  const o = obj(inst.material_params) ?? obj(inst.look) ?? obj(inst.surface);
  const p = o ? obj(o.params) ?? obj(o.surface) ?? o : null;
  const metal = finite(inst.metalness) ? inst.metalness : p?.metalness ?? p?.metallic;
  const rough = finite(inst.roughness) ? inst.roughness : p?.roughness;
  if (!finite(metal) && !finite(rough)) return null;
  const base = p ? rgb(p.base_color ?? p.base_colour ?? p.color ?? p.colour, color) : color;
  return { base, metalness: Math.min(1, Math.max(0, num(metal, 0))), roughness: Math.min(1, Math.max(0.02, num(rough, 0.5))) };
}

export function parseSceneMeshes(raw: unknown): SceneMeshes | null {
  const top = obj(raw);
  const o = obj(top?.result) ?? top;
  if (!o || !Array.isArray(o.meshes) || !Array.isArray(o.instances)) return null;
  const meshes: MeshInfo[] = [];
  for (const m of o.meshes) {
    const e = obj(m);
    const key = str(e?.key);
    if (!e || !key) continue;
    meshes.push({ key, vertices: num(e.vertices), triangles: num(e.triangles), revision: num(e.revision) });
  }
  const instances: RasterInstance[] = [];
  for (const i of o.instances) {
    const e = obj(i);
    const node = str(e?.node), mesh = str(e?.mesh);
    if (!e || !node || !mesh) continue;
    const color = rgb(e.color, [0.75, 0.75, 0.75]);
    instances.push({
      node,
      mesh,
      world: (Array.isArray(e.world) ? fromRowMajor(e.world as number[]) : null) ?? identity(),
      material: str(e.material),
      color,
      visible: e.visible !== false,
      selected: e.selected === true,
      tinted: e.tinted === true,
      shade: look(e, color),
    });
  }
  let materials: MaterialInfo[] | null = null;
  if (Array.isArray(o.materials)) {
    materials = [];
    for (const m of o.materials) {
      const e = obj(m);
      const key = str(e?.key);
      if (e && key) materials.push({ key, revision: num(e.revision) });
    }
  }
  return { meshes, instances, materials, revision: num(o.revision) };
}

function computeNormals(positions: Float32Array, indices: Uint32Array): Float32Array {
  const n = new Float32Array(positions.length);
  for (let i = 0; i + 2 < indices.length; i += 3) {
    const a = indices[i] * 3, b = indices[i + 1] * 3, c = indices[i + 2] * 3;
    const ux = positions[b] - positions[a], uy = positions[b + 1] - positions[a + 1], uz = positions[b + 2] - positions[a + 2];
    const vx = positions[c] - positions[a], vy = positions[c + 1] - positions[a + 1], vz = positions[c + 2] - positions[a + 2];
    const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
    for (const k of [a, b, c]) { n[k] += nx; n[k + 1] += ny; n[k + 2] += nz; }
  }
  for (let k = 0; k < n.length; k += 3) {
    const l = Math.hypot(n[k], n[k + 1], n[k + 2]) || 1;
    n[k] /= l; n[k + 1] /= l; n[k + 2] /= l;
  }
  return n;
}

interface Extra { uv0: Float32Array | null; tangents: Float32Array | null }

function finish(key: string, revision: number, positions: Float32Array, normals: Float32Array | null, indices: Uint32Array, extra: Extra): MeshData {
  const min: Vec3 = [Infinity, Infinity, Infinity], max: Vec3 = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < positions.length; i += 3) {
    for (let a = 0; a < 3; a++) {
      const v = positions[i + a];
      if (v < min[a]) min[a] = v;
      if (v > max[a]) max[a] = v;
    }
  }
  if (!Number.isFinite(min[0])) { min.fill(0); max.fill(0); }
  const usable = normals && normals.length === positions.length && normals.some((v) => v !== 0);
  const vc = positions.length / 3;
  const uv0 = extra.uv0 && extra.uv0.length === vc * 2 && vc > 0 ? extra.uv0 : null;
  const tangents = uv0 && extra.tangents && extra.tangents.length === vc * 4 ? extra.tangents : null;
  return { key, revision, positions, normals: usable ? normals : computeNormals(positions, indices), indices, uv0, tangents, min, max };
}

export function parseMeshBinary(key: string, revision: number, buf: ArrayBuffer): MeshData {
  if (buf.byteLength < 16) throw new Error('The mesh reply is too short');
  const head = new DataView(buf, 0, 16);
  if (head.getUint32(0, true) !== MAGIC) throw new Error('The mesh reply is not an FSHM block');
  const flags = head.getUint32(4, true) >>> 16;
  const vc = head.getUint32(8, true);
  let ic = head.getUint32(12, true);
  const plain = 16 + vc * 24 + ic * 4;
  if (flags === 0 && buf.byteLength !== plain && buf.byteLength === 16 + vc * 24 + ic * 12) ic *= 3;
  const base = 16 + vc * 24 + ic * 4;
  const uvBytes = flags & FLAG_UV0 ? vc * 8 : 0;
  const tanBytes = flags & FLAG_TANGENTS ? vc * 16 : 0;
  if (buf.byteLength < base + uvBytes + tanBytes) throw new Error('The mesh reply is shorter than its header says');
  const copy = buf.slice(16, base + uvBytes + tanBytes);
  const positions = new Float32Array(copy, 0, vc * 3);
  const normals = new Float32Array(copy, vc * 12, vc * 3);
  const indices = new Uint32Array(copy, vc * 24, ic);
  const uv0 = uvBytes ? new Float32Array(copy, base - 16, vc * 2) : null;
  const tangents = tanBytes ? new Float32Array(copy, base - 16 + uvBytes, vc * 4) : null;
  return finish(key, revision, positions, normals, indices, { uv0, tangents });
}

function fromBase64<T extends Float32Array | Uint32Array>(b64: unknown, Kind: { new (b: ArrayBuffer): T }): T {
  if (typeof b64 !== 'string' || !b64) return new Kind(new ArrayBuffer(0));
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length - (bin.length % 4));
  for (let i = 0; i < bytes.length; i++) bytes[i] = bin.charCodeAt(i);
  return new Kind(bytes.buffer);
}

export class MeshSource {
  private readonly cache = new Map<string, MeshData>();
  private readonly inflight = new Map<string, Promise<MeshData>>();
  private routeMissing = false;

  constructor(private readonly dispatch: Dispatch, private readonly has: (name: string) => boolean) {}

  available(): boolean { return this.has(MESHES_COMMAND); }

  async scene(): Promise<SceneMeshes | null> {
    if (!this.has(MESHES_COMMAND)) return null;
    return parseSceneMeshes(await this.dispatch(MESHES_COMMAND, {}));
  }

  cached(key: string, revision: number): MeshData | null {
    const m = this.cache.get(key);
    return m && m.revision === revision ? m : null;
  }

  mesh(info: MeshInfo): Promise<MeshData> {
    const hit = this.cached(info.key, info.revision);
    if (hit) return Promise.resolve(hit);
    const id = `${info.key}@${info.revision}`;
    const running = this.inflight.get(id);
    if (running) return running;
    const job = this.fetchMesh(info).then((m) => { this.cache.set(info.key, m); return m; }).finally(() => this.inflight.delete(id));
    this.inflight.set(id, job);
    return job;
  }

  forget(keep: ReadonlySet<string>): void {
    for (const k of [...this.cache.keys()]) if (!keep.has(k)) this.cache.delete(k);
  }

  private async fetchMesh(info: MeshInfo): Promise<MeshData> {
    if (!this.routeMissing) {
      const res = await fetch(api.url(MESH_ROUTE + encodeURIComponent(info.key)), { cache: 'no-store' });
      if (res.ok) return parseMeshBinary(info.key, info.revision, await res.arrayBuffer());
      if (res.status !== 404 && res.status !== 405) {
        const text = await res.text().catch(() => '');
        throw new ApiError(text || `The mesh ${info.key} could not be read (${res.status})`, res.status, 'mesh');
      }
      if (!this.has(MESH_DATA_COMMAND)) throw new ApiError(`The mesh ${info.key} could not be read (${res.status})`, res.status, 'mesh');
      this.routeMissing = true;
    }
    if (!this.has(MESH_DATA_COMMAND)) throw new Error('The engine cannot send mesh data');
    const top = obj(await this.dispatch(MESH_DATA_COMMAND, { key: info.key }));
    const o = obj(top?.result) ?? top ?? {};
    const uv0 = typeof o.uv0_b64 === 'string' && o.uv0_b64 ? fromBase64(o.uv0_b64, Float32Array) : null;
    const tangents = typeof o.tangents_b64 === 'string' && o.tangents_b64 ? fromBase64(o.tangents_b64, Float32Array) : null;
    return finish(info.key, info.revision, fromBase64(o.positions_b64, Float32Array), fromBase64(o.normals_b64, Float32Array), fromBase64(o.indices_b64, Uint32Array), { uv0, tangents });
  }
}
