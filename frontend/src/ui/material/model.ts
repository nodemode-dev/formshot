export type Rgb = [number, number, number];
export type ParamKind = 'float' | 'colour' | 'bool';

export interface FieldSpec {
  field: string;
  kind: ParamKind;
  min: number;
  max: number;
  unit: string;
  slot: boolean;
}

export interface MaterialType {
  id: string;
  name: string;
  category: string;
  needsGraph: boolean;
  params: Record<string, unknown>;
  shown: FieldSpec[];
  graph: unknown;
}

export interface Metal { id: string; name: string; baseColor: Rgb }

export interface GraphInfo { nodes: number; outputs: string[]; raw: Record<string, unknown> }

export interface MaterialDoc {
  key: string;
  name: string;
  typeId: string;
  params: Record<string, unknown>;
  slots: Record<string, Record<string, unknown>>;
  graph: GraphInfo | null;
  textures: string[];
}

export interface TextureInfo { key: string; path: string; colourSpace: string | null }

export interface MaterialRow { key: string; name: string; typeId: string; uses: number }

export const SLOTTABLE = [
  'base_color', 'specular_roughness', 'base_metalness', 'specular_weight', 'coat_weight', 'coat_roughness',
  'emission_color', 'geometry_opacity', 'normal', 'bump', 'displacement', 'subsurface_weight', 'subsurface_color',
  'subsurface_radius_scale', 'fuzz_weight', 'fuzz_color', 'fuzz_roughness',
] as const;

export const GEOMETRY_INPUTS = ['normal', 'bump', 'displacement'] as const;
export const COLOUR_INPUTS: ReadonlySet<string> = new Set([
  'base_color', 'specular_color', 'transmission_color', 'coat_color', 'fuzz_color', 'emission_color', 'subsurface_color', 'subsurface_radius_scale',
]);

interface FieldInfo { label: string; kind: ParamKind; min: number; max: number; unit?: string }

const F = (label: string, min = 0, max = 1, unit = ''): FieldInfo => ({ label, kind: 'float', min, max, unit });
const C = (label: string): FieldInfo => ({ label, kind: 'colour', min: 0, max: 1 });

export const FIELDS: Readonly<Record<string, FieldInfo>> = {
  base_weight: F('Base weight'),
  base_color: C('Base colour'),
  base_metalness: F('Metalness'),
  base_diffuse_roughness: F('Diffuse roughness'),
  specular_weight: F('Specular weight'),
  specular_color: C('Specular colour'),
  specular_roughness: F('Roughness'),
  specular_ior: F('IOR', 1, 4),
  specular_roughness_anisotropy: F('Anisotropy'),
  transmission_weight: F('Transmission'),
  transmission_color: C('Transmission colour'),
  transmission_depth: F('Transmission depth', 0, 1, 'm'),
  transmission_dispersion_scale: F('Dispersion'),
  transmission_dispersion_abbe_number: F('Abbe number', 1, 200),
  subsurface_weight: F('Subsurface'),
  subsurface_color: C('Subsurface colour'),
  subsurface_radius: F('Subsurface radius', 0, 0.1, 'm'),
  subsurface_radius_scale: C('Subsurface radius scale'),
  coat_weight: F('Coat'),
  coat_color: C('Coat colour'),
  coat_roughness: F('Coat roughness'),
  coat_ior: F('Coat IOR', 1, 3),
  coat_darkening: F('Coat darkening'),
  fuzz_weight: F('Fuzz'),
  fuzz_color: C('Fuzz colour'),
  fuzz_roughness: F('Fuzz roughness'),
  thin_film_weight: F('Thin film'),
  thin_film_thickness: F('Film thickness', 0, 10, 'um'),
  thin_film_ior: F('Film IOR', 1, 3),
  emission_luminance: F('Emission', 0, 10000, 'nits'),
  emission_color: C('Emission colour'),
  geometry_opacity: F('Opacity'),
  geometry_thin_walled: { label: 'Thin walled', kind: 'bool', min: 0, max: 1 },
  normal: { label: 'Normal', kind: 'float', min: 0, max: 1 },
  bump: { label: 'Bump', kind: 'float', min: 0, max: 1 },
  displacement: { label: 'Displacement', kind: 'float', min: 0, max: 1 },
  transmission_scatter_anisotropy: F('Scatter anisotropy', -1, 1),
  subsurface_scatter_anisotropy: F('Subsurface anisotropy', -1, 1),
  edge_radius: F('Edge radius', 0, 0.01, 'm'),
  edge_other_parts: { label: 'Round against other parts', kind: 'bool', min: 0, max: 1 },
  fibre_density: F('Fibre density', 0, 2000),
  fibre_length: F('Fibre length', 0, 0.05, 'm'),
  fibre_root_width: F('Root width', 0, 0.001, 'm'),
  fibre_tip_width: F('Tip width', 0, 0.001, 'm'),
  fibre_comb: F('Comb'),
  fibre_randomness: F('Randomness'),
  fibre_curl: F('Curl'),
  fibre_clumping: F('Clumping'),
  fibre_own_color: { label: 'Own fibre colour', kind: 'bool', min: 0, max: 1 },
  fibre_color: C('Fibre colour'),
  fibre_roughness: F('Fibre roughness'),
  fibre_radial_roughness: F('Radial roughness'),
};

export interface ParamSection { id: string; title: string; feature: string; fields: readonly string[] }

export const TRANSPORT_SECTIONS: readonly ParamSection[] = [
  { id: 'medium', title: 'Medium inside', feature: 'volume', fields: ['transmission_scatter', 'transmission_scatter_anisotropy', 'medium_priority'] },
  { id: 'subsurface', title: 'Subsurface scattering', feature: 'subsurface', fields: ['subsurface_radius_scale', 'subsurface_scatter_anisotropy'] },
  { id: 'edges', title: 'Rounded edges', feature: 'rounded_edges', fields: ['edge_radius', 'edge_other_parts'] },
  { id: 'fibres', title: 'Fibres', feature: 'fibres', fields: [
    'fibre_density', 'fibre_length', 'fibre_root_width', 'fibre_tip_width', 'fibre_comb', 'fibre_comb_direction', 'fibre_randomness',
    'fibre_curl', 'fibre_clumping', 'fibre_own_color', 'fibre_color', 'fibre_roughness', 'fibre_radial_roughness', 'fibre_seed',
  ] },
];

export const TRANSPORT_LABELS: Readonly<Record<string, string>> = {
  transmission_scatter: 'Scatter colour',
  transmission_scatter_amount: 'Scatter amount',
  medium_priority: 'Medium priority',
  subsurface_radius_scale: 'Radius scale',
  fibre_comb_direction: 'Comb direction',
  fibre_seed: 'Fibre seed',
};

export interface DisplayUnit { unit: string; scale: number; min: number; max: number; integer?: boolean }

export const TRANSPORT_UNITS: Readonly<Record<string, DisplayUnit>> = {
  transmission_scatter_amount: { unit: '', scale: 1, min: 0, max: 10 },
  medium_priority: { unit: '', scale: 1, min: 0, max: 1000, integer: true },
  edge_radius: { unit: 'mm', scale: 1000, min: 0, max: 10 },
  fibre_density: { unit: '/cm²', scale: 1, min: 0, max: 2000 },
  fibre_length: { unit: 'mm', scale: 1000, min: 0, max: 50 },
  fibre_root_width: { unit: 'µm', scale: 1e6, min: 0, max: 1000 },
  fibre_tip_width: { unit: 'µm', scale: 1e6, min: 0, max: 1000 },
  fibre_seed: { unit: '', scale: 1, min: 0, max: 99999, integer: true },
};

export const FIELD_ORDER: readonly string[] = Object.keys(FIELDS).filter((f) => !(GEOMETRY_INPUTS as readonly string[]).includes(f));

export function fieldLabel(field: string): string {
  return FIELDS[field]?.label ?? field.replace(/_/g, ' ');
}

export function unitText(unit: string): string {
  return unit === 'um' ? 'µm' : unit;
}

export function specFor(field: string, type: MaterialType | null): FieldSpec {
  const shown = type?.shown.find((s) => s.field === field);
  if (shown) return shown;
  const info = FIELDS[field];
  return {
    field,
    kind: info?.kind ?? 'float',
    min: info?.min ?? 0,
    max: info?.max ?? 1,
    unit: info?.unit ?? '',
    slot: (SLOTTABLE as readonly string[]).includes(field),
  };
}

export function stepFor(spec: FieldSpec): number {
  const span = Math.max(1e-6, spec.max - spec.min);
  const raw = span / 200;
  const p = Math.pow(10, Math.floor(Math.log10(raw)));
  const n = raw / p;
  return +(n < 2 ? p : n < 5 ? 2 * p : 5 * p).toPrecision(6);
}

export const isObj = (v: unknown): v is Record<string, unknown> => !!v && typeof v === 'object' && !Array.isArray(v);
const str = (v: unknown, d = ''): string => typeof v === 'string' ? v : typeof v === 'number' ? String(v) : d;
const num = (v: unknown, d = 0): number => typeof v === 'number' && Number.isFinite(v) ? v : d;

export function rgbOf(v: unknown): Rgb | null {
  if (!Array.isArray(v) || v.length < 3) return null;
  const out = v.slice(0, 3).map(Number);
  return out.every(Number.isFinite) ? [out[0], out[1], out[2]] : null;
}

function kindOf(v: unknown): ParamKind {
  return v === 'colour' || v === 'color' ? 'colour' : v === 'bool' ? 'bool' : 'float';
}

export function parseTypes(raw: unknown): { types: MaterialType[]; metals: Metal[] } {
  const o = isObj(raw) ? (isObj(raw.result) ? raw.result : raw) : {};
  const types: MaterialType[] = (Array.isArray(o.types) ? o.types : []).filter(isObj).map((t) => ({
    id: str(t.id),
    name: str(t.name, str(t.id)),
    category: str(t.category, 'Generic'),
    needsGraph: t.needs_graph === true,
    params: isObj(t.params) ? t.params : {},
    shown: (Array.isArray(t.shown) ? t.shown : []).filter(isObj).map((s) => ({
      field: str(s.field), kind: kindOf(s.kind), min: num(s.min), max: num(s.max, 1), unit: str(s.unit), slot: s.slot === true,
    })).filter((s) => s.field !== ''),
    graph: t.graph ?? null,
  })).filter((t) => t.id !== '');
  const metals: Metal[] = (Array.isArray(o.metals) ? o.metals : []).filter(isObj).map((m) => ({
    id: str(m.id), name: str(m.name, str(m.id)), baseColor: rgbOf(m.base_color) ?? [0.9, 0.9, 0.9],
  })).filter((m) => m.id !== '');
  return { types, metals };
}

function graphInfo(v: unknown): GraphInfo | null {
  if (!isObj(v)) return null;
  const nodes = isObj(v.nodes) ? Object.keys(v.nodes).length : Array.isArray(v.nodes) ? v.nodes.length : 0;
  const outputs = isObj(v.outputs) ? Object.keys(v.outputs) : [];
  return { nodes, outputs, raw: v };
}

export function parseMaterial(key: string, raw: unknown): MaterialDoc | null {
  if (!isObj(raw)) return null;
  const m = isObj(raw.material) ? raw.material : raw;
  const slots: Record<string, Record<string, unknown>> = {};
  if (isObj(m.slots)) for (const [k, v] of Object.entries(m.slots)) if (isObj(v)) slots[k] = v;
  return {
    key,
    name: str(m.name, 'Material'),
    typeId: str(m.type_id, 'generic'),
    params: isObj(m.params) ? { ...m.params } : {},
    slots,
    graph: graphInfo(m.graph),
    textures: Array.isArray(m.textures) ? m.textures.map((k) => str(k)) : [],
  };
}

export function parseTextures(raw: unknown): Map<string, TextureInfo> {
  const out = new Map<string, TextureInfo>();
  const add = (key: string, v: unknown): void => {
    if (!isObj(v)) return;
    const path = str(v.path);
    if (path) out.set(key, { key, path, colourSpace: typeof v.colour_space === 'string' ? v.colour_space : null });
  };
  if (isObj(raw)) for (const [k, v] of Object.entries(raw)) add(k, v);
  else if (Array.isArray(raw)) {
    for (const item of raw) {
      if (Array.isArray(item) && item.length >= 2) add(str(item[0]), item[1]);
      else if (isObj(item)) add(str(item.key), isObj(item.texture) ? item.texture : item);
    }
  }
  return out;
}

export function signature(m: MaterialDoc): string {
  const text = JSON.stringify([m.typeId, m.params, m.slots, m.graph?.raw ?? null]);
  let h = 0x811c9dc5;
  for (let i = 0; i < text.length; i++) h = Math.imul(h ^ text.charCodeAt(i), 0x01000193);
  return `${(h >>> 0).toString(36)}.${text.length.toString(36)}`;
}

export function deepMerge(base: Record<string, unknown>, patch: Record<string, unknown>): Record<string, unknown> {
  const out: Record<string, unknown> = { ...base };
  for (const [k, v] of Object.entries(patch)) {
    const cur = out[k];
    if (isObj(cur) && isObj(v) && !['kind', 'mode', 'type'].some((t) => t in cur && t in v && cur[t] !== v[t])) out[k] = deepMerge(cur, v);
    else out[k] = v;
  }
  return out;
}

const TO_SRGB = [
  [1.705051, -0.6217921, -0.08325887],
  [-0.13025642, 1.1408047, -0.010548319],
  [-0.024003357, -0.12896898, 1.1529723],
];
const TO_ACESCG = [
  [0.6130974, 0.33952315, 0.04737945],
  [0.07019372, 0.9163539, 0.0134524],
  [0.020615593, 0.10956977, 0.8698146],
];

const mul = (m: number[][], c: Rgb): Rgb => [
  m[0][0] * c[0] + m[0][1] * c[1] + m[0][2] * c[2],
  m[1][0] * c[0] + m[1][1] * c[1] + m[1][2] * c[2],
  m[2][0] * c[0] + m[2][1] * c[1] + m[2][2] * c[2],
];
const clamp01 = (x: number): number => Math.min(1, Math.max(0, x));
const encode = (x: number): number => x <= 0.0031308 ? 12.92 * x : 1.055 * Math.pow(x, 1 / 2.4) - 0.055;
const decode = (x: number): number => x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);

export const acescgToLinearSrgb = (c: Rgb): Rgb => mul(TO_SRGB, c);

export function linearToHex(c: Rgb): string {
  return '#' + c.map((x) => Math.round(clamp01(encode(clamp01(x))) * 255).toString(16).padStart(2, '0')).join('');
}

export function acescgToHex(c: Rgb): string {
  return linearToHex(mul(TO_SRGB, c));
}

export function hexToAcescg(hex: string): Rgb | null {
  const m = /^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(hex.trim());
  if (!m) return null;
  const lin: Rgb = [decode(parseInt(m[1], 16) / 255), decode(parseInt(m[2], 16) / 255), decode(parseInt(m[3], 16) / 255)];
  return mul(TO_ACESCG, lin).map((x) => +clamp01(x).toFixed(6)) as Rgb;
}

export function uses(nodes: ReadonlyArray<{ kind: string; raw: Record<string, unknown> }>): Map<string, number> {
  const out = new Map<string, number>();
  for (const n of nodes) {
    if (n.kind !== 'part') continue;
    const k = n.raw.material;
    if (typeof k === 'string' || typeof k === 'number') out.set(String(k), (out.get(String(k)) ?? 0) + 1);
  }
  return out;
}

export function keyArg(key: string): number | string {
  const n = Number(key);
  return Number.isSafeInteger(n) ? n : key;
}
