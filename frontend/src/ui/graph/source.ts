import type { Workspace } from '../context';
import { emptyGraph, parseCatalogue, parseGraph, type Catalogue, type Graph } from './model';

export interface TextureInfo { key: string; path: string; name: string }
export interface MaterialData { graph: Graph; textures: TextureInfo[]; name: string }

const READ_COMMAND = 'material.get';

const obj = (v: unknown): Record<string, unknown> | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null);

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

  constructor(private readonly ws: Workspace) {}

  catalogue(): Promise<Catalogue> {
    if (!this.kinds) {
      this.kinds = this.ws.client.dispatch('material.node_kinds', {}).then(parseCatalogue);
      this.kinds.catch(() => { this.kinds = null; });
    }
    return this.kinds;
  }

  async read(material: string): Promise<MaterialData> {
    if (!this.ws.client.has(READ_COMMAND)) throw new Error(`The engine has no command ${READ_COMMAND}`);
    const o = obj(await this.ws.client.dispatch(READ_COMMAND, { key: material })) ?? {};
    const m = obj(o.material);
    if (!m) throw new Error('missing material');
    return { graph: m.graph ? parseGraph(m.graph) : emptyGraph(), textures: texturesOf(o.textures), name: typeof m.name === 'string' ? m.name : '' };
  }

  async preview(material: string, size: number): Promise<string | null> {
    if (!this.ws.client.has('material.preview_maps')) return null;
    const o = obj(await this.ws.client.dispatch('material.preview_maps', { key: material, size }));
    const png = obj(o?.maps)?.base_color;
    return typeof png === 'string' ? `data:image/png;base64,${png}` : null;
  }
}
