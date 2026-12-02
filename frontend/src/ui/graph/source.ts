import { api } from '../../shell/api';
import type { Workspace } from '../context';
import { emptyGraph, parseCatalogue, parseGraph, type Catalogue, type Graph } from './model';
import { memberJson, zipMembers } from './zip';

export interface TextureInfo { key: string; path: string; name: string }
export interface MaterialData { graph: Graph; textures: TextureInfo[]; name: string }

const READ_COMMAND = 'material.get';
const SNAPSHOT_ROUTE = '/api/engine/snapshot';
const SNAPSHOT_COMMAND = 'file.snapshot';

const obj = (v: unknown): Record<string, unknown> | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null);

function base64Bytes(s: string): Uint8Array {
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

export function baseName(path: string): string {
  const clean = path.replace(/^fshot:/, '');
  const i = Math.max(clean.lastIndexOf('/'), clean.lastIndexOf('\\'));
  return i >= 0 ? clean.slice(i + 1) : clean;
}

function texturesOf(raw: unknown): TextureInfo[] {
  const out: TextureInfo[] = [];
  const add = (key: unknown, t: unknown): void => {
    const o = obj(t);
    const k = key ?? o?.key;
    if (!o || k === undefined || k === null || typeof o.path !== 'string') return;
    out.push({ key: String(k), path: o.path, name: baseName(o.path) });
  };
  if (Array.isArray(raw)) for (const t of raw) add(obj(t)?.key, t);
  else for (const [k, t] of Object.entries(obj(raw) ?? {})) add(k, t);
  return out.sort((a, b) => Number(a.key) - Number(b.key));
}

export class GraphSource {
  private kinds: Promise<Catalogue> | null = null;
  private snapshotRoute = true;

  constructor(private readonly ws: Workspace) {}

  catalogue(): Promise<Catalogue> {
    if (!this.kinds) {
      this.kinds = this.ws.client.dispatch('material.node_kinds', {}).then(parseCatalogue);
      this.kinds.catch(() => { this.kinds = null; });
    }
    return this.kinds;
  }

  async read(material: string): Promise<MaterialData> {
    if (this.ws.client.has(READ_COMMAND)) {
      const o = obj(await this.ws.client.dispatch(READ_COMMAND, { key: material })) ?? {};
      const m = obj(o.material) ?? o;
      return { graph: m.graph ? parseGraph(m.graph) : emptyGraph(), textures: texturesOf(o.textures), name: typeof m.name === 'string' ? m.name : '' };
    }
    const members = zipMembers(await this.snapshot(), (n) => n === 'scene.json' || n === `materials/${material}.json`);
    const scene = obj(memberJson(members, 'scene.json')) ?? {};
    const m = obj(memberJson(members, `materials/${material}.json`));
    if (!m) throw new Error('missing material');
    return { graph: m.graph ? parseGraph(m.graph) : emptyGraph(), textures: texturesOf(scene.textures), name: typeof m.name === 'string' ? m.name : '' };
  }

  async preview(material: string, size: number): Promise<string | null> {
    if (!this.ws.client.has('material.preview_maps')) return null;
    const o = obj(await this.ws.client.dispatch('material.preview_maps', { key: material, size }));
    const png = obj(o?.maps)?.base_color;
    return typeof png === 'string' ? `data:image/png;base64,${png}` : null;
  }

  private async snapshot(): Promise<Uint8Array> {
    if (this.snapshotRoute) {
      const res = await fetch(api.url(SNAPSHOT_ROUTE), { cache: 'no-store' });
      if (res.ok) return new Uint8Array(await res.arrayBuffer());
      if (res.status === 404 || res.status === 405) this.snapshotRoute = false;
      else throw new Error(res.statusText || String(res.status));
    }
    const o = obj(await this.ws.client.dispatch(SNAPSHOT_COMMAND, {})) ?? {};
    if (typeof o.fshot_b64 !== 'string') throw new Error('no snapshot');
    return base64Bytes(o.fshot_b64);
  }
}
