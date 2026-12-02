import { api, ApiError } from '../../shell/api';
import { t } from '../../i18n';
import type { WasmSession } from './wasm';

export const EXACT_COMMAND = 'file.snapshot';
const SUMMARY = 'scene.summary';
const MESHES = 'scene.meshes';
const MESH_DATA = 'scene.mesh_data';
const MESH_ROUTE = '/api/engine/mesh/';
const SNAPSHOT_ROUTE = '/api/engine/snapshot';
const ZIP_MAGIC = 0x04034b50;
const MAGIC = 0x4d485346;
const VOLATILE = ['camera', 'cameras', 'selection', 'selection_active', 'selection_level', 'history', 'can_undo', 'can_redo', 'dirty', 'revision'];

type Json = Record<string, unknown>;

const obj = (v: unknown): Json | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Json : null);

function body(v: unknown): Json {
  const o = obj(v) ?? {};
  return obj(o.result) ?? o;
}

interface MeshInfo { key: string; revision: number }

function meshList(listing: Json): MeshInfo[] {
  const list = Array.isArray(listing.meshes) ? listing.meshes : [];
  return list.map(obj).filter((m): m is Json => m !== null)
    .map((m) => ({ key: String(m.key ?? ''), revision: typeof m.revision === 'number' ? m.revision : 0 }))
    .filter((m) => m.key !== '');
}

function signature(summary: Json, listing: Json): string {
  const s: Json = { ...summary };
  for (const k of VOLATILE) delete s[k];
  const doc = obj(s.document);
  if (doc) s.document = { ...doc, dirty: undefined };
  const inst = Array.isArray(listing.instances) ? listing.instances.map((i) => ({ ...(obj(i) ?? {}), selected: undefined })) : [];
  return JSON.stringify([s, listing.meshes, inst]);
}

function bytesOf(b64: unknown): Uint8Array | null {
  if (typeof b64 !== 'string' || !b64) return null;
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function typed<T extends Float32Array | Uint32Array>(b64: unknown, Kind: { new(b: ArrayBuffer): T }): T {
  const b = bytesOf(b64);
  if (!b) return new Kind(new ArrayBuffer(0));
  return new Kind(b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer);
}

function parseBinary(buf: ArrayBuffer): { positions: Float32Array; normals: Float32Array; indices: Uint32Array } {
  const head = new DataView(buf, 0, 16);
  if (buf.byteLength < 16 || head.getUint32(0, true) !== MAGIC) throw new Error(t('The mesh reply is not an FSHM block'));
  const v = head.getUint32(8, true);
  const n = head.getUint32(12, true);
  const need = 16 + v * 24 + n * 4;
  if (buf.byteLength < need) throw new Error(t('The mesh reply is shorter than its header says'));
  return {
    positions: new Float32Array(buf.slice(16, 16 + v * 12)),
    normals: new Float32Array(buf.slice(16 + v * 12, 16 + v * 24)),
    indices: new Uint32Array(buf.slice(16 + v * 24, need)),
  };
}

function contentKey(summary: Json): string | null {
  const c = summary.content_revision;
  return typeof c === 'number' && Number.isFinite(c) ? `content:${c}` : null;
}

export type MirrorMode = 'exact' | 'meshes';

export class ServiceMirror {
  mode: MirrorMode = 'meshes';
  notes: string[] = [];
  bytes = 0;
  private key = '';
  private exact: boolean | null = null;
  private routeMissing = false;
  private snapshotRouteMissing = false;

  constructor(private readonly session: WasmSession) {}

  private async hasExact(): Promise<boolean> {
    if (this.exact !== null) return this.exact;
    try {
      const cat = await api.catalogue({ timeoutMs: 8000 });
      this.exact = cat.commands.some((c) => c.name === EXACT_COMMAND);
    } catch {
      this.exact = false;
    }
    return this.exact;
  }

  private async fetchMesh(info: MeshInfo): Promise<void> {
    if (!this.routeMissing) {
      const res = await fetch(api.url(MESH_ROUTE + encodeURIComponent(info.key)), { cache: 'no-store' });
      if (res.ok) {
        const m = parseBinary(await res.arrayBuffer());
        this.session.mirror_mesh(info.key, info.revision, m.positions, m.normals, m.indices);
        return;
      }
      if (res.status !== 404 && res.status !== 405) throw new ApiError(t('The mesh {key} could not be read ({status})', { key: info.key, status: res.status }), res.status, 'mesh');
      this.routeMissing = true;
    }
    const o = body(await api.dispatch(MESH_DATA, { key: info.key }, { timeoutMs: 30000 }));
    this.session.mirror_mesh(info.key, info.revision, typed(o.positions_b64, Float32Array), typed(o.normals_b64, Float32Array), typed(o.indices_b64, Uint32Array));
  }

  private async snapshot(): Promise<Uint8Array | null> {
    if (!this.snapshotRouteMissing) {
      const res = await fetch(api.url(SNAPSHOT_ROUTE), { cache: 'no-store' });
      if (res.ok) {
        const bytes = new Uint8Array(await res.arrayBuffer());
        if (bytes.byteLength < 4 || new DataView(bytes.buffer, bytes.byteOffset, 4).getUint32(0, true) !== ZIP_MAGIC) {
          throw new Error(t('The project snapshot could not be read ({status})', { status: res.status }));
        }
        return bytes;
      }
      if (res.status !== 404 && res.status !== 405) throw new ApiError(t('The project snapshot could not be read ({status})', { status: res.status }), res.status, 'snapshot');
      this.snapshotRouteMissing = true;
    }
    const o = body(await api.dispatch(EXACT_COMMAND, {}, { timeoutMs: 60000 }));
    return bytesOf(o.fshot_b64);
  }

  private take(bytes: Uint8Array, key: string): boolean {
    this.session.load_project(bytes);
    this.mode = 'exact';
    this.notes = [];
    this.bytes = bytes.byteLength;
    this.key = key;
    return true;
  }

  async sync(force = false): Promise<boolean> {
    const summary = body(await api.dispatch(SUMMARY, {}, { timeoutMs: 15000 }));
    const exact = await this.hasExact();
    const content = exact ? contentKey(summary) : null;
    if (content !== null) {
      if (!force && content === this.key) return false;
      const bytes = await this.snapshot();
      if (bytes) return this.take(bytes, content);
    }
    const listing = body(await api.dispatch(MESHES, {}, { timeoutMs: 15000 }));
    const key = signature(summary, listing);
    if (!force && key === this.key) return false;
    if (exact) {
      const bytes = await this.snapshot();
      if (bytes) return this.take(bytes, key);
    }
    for (const m of meshList(listing)) {
      if (!this.session.mirror_has(m.key, m.revision)) await this.fetchMesh(m);
    }
    const reply = obj(JSON.parse(this.session.mirror_apply(JSON.stringify(listing), JSON.stringify(summary)))) ?? {};
    this.notes = Array.isArray(reply.notes) ? reply.notes.map(String) : [];
    this.mode = 'meshes';
    this.key = key;
    return true;
  }
}
