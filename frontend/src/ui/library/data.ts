import { api } from '../../shell/api';
import type { SceneSummary } from '../../engine/types';
import type { Workspace } from '../context';

export const LIST = 'library.list';
export const GET = 'library.get';
export const APPLY = 'library.apply';
export const FAVORITE = 'library.favorite';
export const SAVE = 'library.save';
export const REMOVE = 'library.remove';
export const RECENT = 'library.recent';
export const ASSIGN = 'material.assign';

export const CATEGORIES: readonly string[] = ['Metal', 'Plastic', 'Glass', 'Paint', 'Rubber', 'Fabric', 'Wood', 'Stone', 'Ceramic', 'Liquid', 'Gem', 'Emissive'];

export type Shelf = 'all' | 'favorites' | 'recent' | 'project' | 'user';
export const SHELVES: ReadonlyArray<readonly [Shelf, string]> = [
  ['all', 'All'],
  ['favorites', 'Favorites'],
  ['recent', 'Recent'],
  ['project', 'In project'],
  ['user', 'User'],
];

export type Scope = 'part' | 'group' | 'same_material';

export const TYPE_LABEL: Readonly<Record<string, string>> = {
  generic: 'Generic', plastic: 'Plastic', plastic_clear: 'Clear plastic', metal: 'Metal', metal_brushed: 'Brushed metal',
  paint: 'Paint', paint_metallic: 'Metallic paint', glass: 'Glass', glass_thin: 'Thin glass', liquid: 'Liquid', gem: 'Gem',
  rubber: 'Rubber', fabric: 'Fabric', ceramic: 'Ceramic', diffuse: 'Diffuse', emissive: 'Emissive', wood: 'Wood', stone: 'Stone',
};

export interface Preset {
  readonly id: string;
  readonly name: string;
  readonly category: string;
  readonly type: string;
  readonly tags: readonly string[];
  favorite: boolean;
  readonly user: boolean;
  readonly material: string | null;
  readonly hash: string;
}

export interface PresetDetail {
  id: string;
  name: string;
  category: string;
  type: string;
  tags: string[];
  params: Record<string, unknown>;
  sourceKind: string;
  reference: string;
  notes: string;
  urls: string[];
  authored: string[];
  licence: string;
}

function obj(v: unknown): Record<string, unknown> | null {
  return v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null;
}

function str(v: unknown, fallback = ''): string {
  return typeof v === 'string' ? v : typeof v === 'number' ? String(v) : fallback;
}

function strings(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

export function parsePreset(raw: unknown, favorites?: ReadonlySet<string>): Preset | null {
  const o = obj(raw);
  const id = o ? str(o.id) : '';
  if (!o || !id) return null;
  return {
    id,
    name: str(o.name, id),
    category: str(o.category),
    type: str(o.type, str(o.type_id)),
    tags: strings(o.tags),
    favorite: o.favorite === true || o.favourite === true || (favorites?.has(id) ?? false),
    user: o.user === true || o.source === 'user' || id.startsWith('user/'),
    material: null,
    hash: str(o.sha256, str(o.hash)),
  };
}

function listOf(o: Record<string, unknown> | null, raw: unknown): unknown[] {
  if (Array.isArray(raw)) return raw;
  for (const k of ['presets', 'items', 'results', 'ids', 'recent']) if (o && Array.isArray(o[k])) return o[k] as unknown[];
  return [];
}

export function parseList(raw: unknown): Preset[] {
  const top = obj(raw);
  const o = obj(top?.result) ?? top;
  const favs = new Set(strings(o?.favorites ?? o?.favourites));
  const out: Preset[] = [];
  const seen = new Set<string>();
  for (const item of listOf(o, obj(raw) ? o : raw)) {
    const p = typeof item === 'string' ? parsePreset({ id: item }, favs) : parsePreset(item, favs);
    if (p && !seen.has(p.id)) { seen.add(p.id); out.push(p); }
  }
  return out;
}

export function parseIds(raw: unknown): string[] {
  const top = obj(raw);
  const o = obj(top?.result) ?? top;
  return listOf(o, obj(raw) ? o : raw).map((x) => typeof x === 'string' ? x : str(obj(x)?.id)).filter(Boolean);
}

export function parseDetail(raw: unknown): PresetDetail | null {
  const top = obj(raw);
  const o = obj(top?.preset) ?? obj(top?.result) ?? top;
  if (!o || !str(o.id)) return null;
  const src = obj(o.source);
  return {
    id: str(o.id),
    name: str(o.name, str(o.id)),
    category: str(o.category),
    type: str(o.type, str(o.type_id)),
    tags: strings(o.tags),
    params: obj(o.params) ?? {},
    sourceKind: str(src?.kind),
    reference: str(src?.reference),
    notes: str(src?.notes),
    urls: strings(src?.urls),
    authored: strings(src?.authored),
    licence: str(o.licence, str(o.license)),
  };
}

export function categoryOfType(type: string): string {
  const base = type.split('_')[0];
  const hit = CATEGORIES.find((c) => c.toLowerCase() === base);
  if (hit) return hit;
  return base === 'diffuse' || base === 'generic' ? 'Plastic' : '';
}

export function projectMaterials(summary: SceneSummary | null): Preset[] {
  if (!summary) return [];
  return summary.materials.map((m) => {
    const key = str(m.key);
    const type = str(m.type_id, 'generic');
    return {
      id: `project/${key}`,
      name: str(m.name, key),
      category: categoryOfType(type),
      type,
      tags: [],
      favorite: false,
      user: false,
      material: key,
      hash: '',
    };
  }).filter((p) => p.material !== '');
}

export function thumbUrl(preset: Pick<Preset, 'id' | 'hash'>, size: number): string {
  const path = preset.id.split('/').map(encodeURIComponent).join('/');
  const h = preset.hash ? `&h=${encodeURIComponent(preset.hash)}` : '';
  return api.url(`/api/library/thumbnail/${path}?size=${size}${h}`);
}

export function partMaterial(summary: SceneSummary | null, node: string): string | null {
  const n = summary?.nodes.find((x) => String(x.id) === node);
  const m = n?.raw.material;
  return typeof m === 'string' || typeof m === 'number' ? String(m) : null;
}

export function selectedParts(summary: SceneSummary | null): string[] {
  return (summary?.selection ?? []).map(String);
}

export function scopeNodes(summary: SceneSummary | null, nodes: readonly string[], scope: Scope): string[] {
  if (!summary || scope === 'part') return [...nodes];
  const byId = new Map(summary.nodes.map((n) => [String(n.id), n]));
  if (scope === 'group') {
    const out = new Set<string>();
    for (const id of nodes) {
      const n = byId.get(id);
      const parent = n?.parent;
      out.add(parent !== null && parent !== undefined && byId.get(String(parent))?.kind === 'group' ? String(parent) : id);
    }
    return [...out];
  }
  const keys = new Set(nodes.map((id) => partMaterial(summary, id)).filter((k): k is string => k !== null));
  if (!keys.size) return [...nodes];
  return summary.nodes.filter((n) => n.kind === 'part' && keys.has(String(n.raw.material ?? ''))).map((n) => String(n.id));
}

export function descendants(summary: SceneSummary | null, ids: readonly string[]): Set<string> {
  const out = new Set<string>(ids);
  if (!summary) return out;
  let grew = true;
  while (grew) {
    grew = false;
    for (const n of summary.nodes) {
      const id = String(n.id);
      if (!out.has(id) && n.parent !== null && out.has(String(n.parent))) { out.add(id); grew = true; }
    }
  }
  return out;
}

export interface ApplyOutcome { ok: boolean; message: string }

export async function applyPreset(ws: Workspace, preset: Preset, nodes: readonly string[], scope: Scope): Promise<ApplyOutcome> {
  if (!nodes.length) return { ok: false, message: 'Select a part first' };
  if (preset.material !== null) {
    if (!ws.canRun(ASSIGN)) return { ok: false, message: ws.why(ASSIGN) };
    const ids = scopeNodes(ws.client.summary, nodes, scope);
    await ws.client.dispatch(ASSIGN, { ids, material: preset.material });
    return { ok: true, message: '' };
  }
  if (!ws.canRun(APPLY)) return { ok: false, message: ws.why(APPLY) };
  await ws.client.dispatch(APPLY, { id: preset.id, nodes: [...nodes], scope });
  return { ok: true, message: '' };
}
