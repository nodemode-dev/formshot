export type StyleField =
  | 'exposure' | 'temperature' | 'tint'
  | 'highlights' | 'shadows' | 'whites' | 'blacks' | 'contrast' | 'saturation'
  | 'bloom' | 'bloom_threshold' | 'bloom_knee' | 'bloom_size'
  | 'sharpen' | 'sharpen_radius'
  | 'chromatic_aberration' | 'vignette' | 'vignette_roundness';

export interface FieldSpec {
  field: StyleField;
  label: string;
  min: number;
  max: number;
  def: number;
  step: number;
  unit?: string;
  scale?: number;
}

export interface SectionSpec {
  id: string;
  title: string;
  fields: readonly FieldSpec[];
}

export const SECTIONS: readonly SectionSpec[] = [
  {
    id: 'exposure', title: 'Exposure and white balance', fields: [
      { field: 'exposure', label: 'Exposure', min: -20, max: 20, def: 0, step: 0.05, unit: 'EV' },
      { field: 'temperature', label: 'Temperature', min: 1667, max: 25000, def: 6000, step: 25, unit: 'K' },
      { field: 'tint', label: 'Tint', min: -100, max: 100, def: 0, step: 0.5 },
    ],
  },
  {
    id: 'tones', title: 'Tones and colour', fields: [
      { field: 'highlights', label: 'Highlight tones', min: -1, max: 1, def: 0, step: 0.01 },
      { field: 'shadows', label: 'Shadow tones', min: -1, max: 1, def: 0, step: 0.01 },
      { field: 'whites', label: 'Whites', min: -1, max: 1, def: 0, step: 0.01 },
      { field: 'blacks', label: 'Blacks', min: -1, max: 1, def: 0, step: 0.01 },
      { field: 'contrast', label: 'Contrast', min: 0.25, max: 4, def: 1, step: 0.01 },
      { field: 'saturation', label: 'Saturation', min: 0, max: 4, def: 1, step: 0.01 },
    ],
  },
  {
    id: 'bloom', title: 'Bloom', fields: [
      { field: 'bloom', label: 'Bloom', min: 0, max: 1, def: 0, step: 0.01 },
      { field: 'bloom_threshold', label: 'Bloom threshold', min: -4, max: 16, def: 3, step: 0.05, unit: 'EV' },
      { field: 'bloom_knee', label: 'Soft knee', min: 0, max: 1, def: 0.5, step: 0.01 },
      { field: 'bloom_size', label: 'Glow size', min: 0.1, max: 25, def: 3, step: 0.1, unit: '%', scale: 100 },
    ],
  },
  {
    id: 'sharpen', title: 'Sharpening', fields: [
      { field: 'sharpen', label: 'Sharpening', min: 0, max: 4, def: 0, step: 0.01 },
      { field: 'sharpen_radius', label: 'Sharpening radius', min: 0.3, max: 10, def: 1, step: 0.05, unit: 'px' },
    ],
  },
  {
    id: 'lens', title: 'Lens effects', fields: [
      { field: 'chromatic_aberration', label: 'Chromatic aberration', min: -5, max: 5, def: 0, step: 0.01, unit: '%', scale: 100 },
      { field: 'vignette', label: 'Vignette', min: 0, max: 0.95, def: 0, step: 0.01 },
      { field: 'vignette_roundness', label: 'Vignette roundness', min: 0, max: 1, def: 1, step: 0.01 },
    ],
  },
];

export const FIELDS: readonly FieldSpec[] = SECTIONS.flatMap((s) => s.fields);

export interface OcioChoice {
  config: string;
  display: string;
  view: string;
  looks: string[];
}

export type ToneMapValue = string | { ocio: OcioChoice };

export interface Style {
  values: Record<StyleField, number>;
  tone: string;
  ocio: OcioChoice | null;
}

export interface Transform {
  name: string;
  label: string;
  description: string;
}

export interface Transforms {
  list: Transform[];
  ocioAvailable: boolean;
  ocioNote: string;
}

export interface OcioDisplay {
  name: string;
  views: string[];
  defaultView: string | null;
}

export interface OcioInfo {
  path: string;
  displays: OcioDisplay[];
  defaultDisplay: string | null;
  looks: string[];
  sceneLinear: string | null;
  spaces: number;
}

export const toEngine = (spec: FieldSpec, shown: number): number => {
  const v = spec.scale ? shown / spec.scale : shown;
  return +v.toPrecision(7);
};

export const toShown = (spec: FieldSpec, value: number): number => {
  const v = spec.scale ? value * spec.scale : value;
  return +v.toPrecision(7);
};

export function defaultStyle(): Style {
  const values = {} as Record<StyleField, number>;
  for (const f of FIELDS) values[f.field] = toEngine(f, f.def);
  return { values, tone: 'neutral', ocio: null };
}

function obj(v: unknown): Record<string, unknown> | null {
  return v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null;
}

const str = (v: unknown): string => (typeof v === 'string' ? v : '');
const strs = (v: unknown): string[] => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : []);

export function parseOcio(v: unknown): OcioChoice | null {
  const o = obj(obj(v)?.ocio);
  if (!o) return null;
  return { config: str(o.config), display: str(o.display), view: str(o.view), looks: strs(o.looks) };
}

export function parseStyle(raw: unknown): Style {
  const out = defaultStyle();
  const o = obj(raw);
  if (!o) return out;
  for (const f of FIELDS) {
    const v = o[f.field];
    if (typeof v === 'number' && Number.isFinite(v)) out.values[f.field] = v;
  }
  if (typeof o.tone_map === 'string') out.tone = o.tone_map;
  const ocio = parseOcio(o.tone_map);
  if (ocio) { out.tone = 'ocio'; out.ocio = ocio; }
  return out;
}

export function parseTransforms(raw: unknown): { transforms: Transforms; style: Style } {
  const o = obj(raw) ?? {};
  const list = (Array.isArray(o.transforms) ? o.transforms : []).map((t) => {
    const x = obj(t) ?? {};
    return { name: str(x.name), label: str(x.label) || str(x.name), description: str(x.description) };
  }).filter((t) => t.name !== '');
  const ocio = obj(o.ocio) ?? {};
  return {
    transforms: { list, ocioAvailable: ocio.available === true, ocioNote: str(ocio.note) },
    style: parseStyle(o.style),
  };
}

export function parseInfo(raw: unknown): OcioInfo {
  const o = obj(raw) ?? {};
  const displays = (Array.isArray(o.displays) ? o.displays : []).map((d) => {
    const x = obj(d) ?? {};
    const dv = str(x.default_view);
    return { name: str(x.name), views: strs(x.views), defaultView: dv || null };
  }).filter((d) => d.name !== '');
  const dd = str(o.default_display);
  const sl = str(o.scene_linear_ap1);
  return {
    path: str(o.path), displays, defaultDisplay: dd || null, looks: strs(o.looks),
    sceneLinear: sl || null, spaces: Array.isArray(o.colour_spaces) ? o.colour_spaces.length : 0,
  };
}

export function sameOcio(a: OcioChoice | null, b: OcioChoice | null): boolean {
  if (!a || !b) return a === b;
  return a.config === b.config && a.display === b.display && a.view === b.view && a.looks.join('\n') === b.looks.join('\n');
}

export function toneValue(style: Style): ToneMapValue {
  return style.tone === 'ocio' && style.ocio ? { ocio: style.ocio } : style.tone;
}

export function atDefaults(style: Style, fields: readonly FieldSpec[]): boolean {
  return fields.every((f) => Math.abs(style.values[f.field] - toEngine(f, f.def)) < 1e-6);
}
