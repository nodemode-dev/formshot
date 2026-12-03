export const SHOT_CMD = {
  list: 'shot.list',
  add: 'shot.add',
  update: 'shot.update',
  set: 'shot.set',
  remove: 'shot.remove',
  move: 'shot.move',
  duplicate: 'shot.duplicate',
  apply: 'shot.apply',
  render: 'shot.render',
} as const;

export const VARIANT_CMD = {
  list: 'variant.list',
  diff: 'variant.diff',
  addSet: 'variant.add_set',
  setSet: 'variant.set_set',
  removeSet: 'variant.remove_set',
  capture: 'variant.capture',
  set: 'variant.set',
  remove: 'variant.remove',
  move: 'variant.move',
  select: 'variant.select',
} as const;

export const MODEL_CMD = {
  list: 'model_set.list',
  add: 'model_set.add',
  set: 'model_set.set',
  remove: 'model_set.remove',
  move: 'model_set.move',
  select: 'model_set.select',
} as const;

export const INCLUDE_KEYS = ['camera', 'image', 'environment', 'render', 'lights', 'visibility', 'variants'] as const;
export type IncludeKey = typeof INCLUDE_KEYS[number];
export type Include = Record<IncludeKey, boolean>;

export const INCLUDE_LABELS: Record<IncludeKey, string> = {
  camera: 'Camera and lens',
  image: 'Image style',
  environment: 'Environment and ground',
  render: 'Render settings',
  lights: 'Lights on, power and colour',
  visibility: 'Shown and hidden nodes',
  variants: 'Chosen variants and model set',
};

export interface ShotView {
  id: string;
  name: string;
  summary: string;
  camera: string;
  include: Include;
  matches: boolean;
  missing: string[];
}

export interface VariantView {
  id: string;
  name: string;
  active: boolean;
  applied: boolean;
  swatch: string;
  swatches: string[];
  skipped: number;
}

export interface VariantSetView {
  id: string;
  name: string;
  active: string | null;
  parts: number;
  covered: number;
  variants: VariantView[];
}

export interface ModelSetView {
  id: string;
  name: string;
  active: boolean;
  applied: boolean;
  nodes: number;
  shown: number;
  missing: number;
}

export interface DiffView {
  changes: Array<{ part: string; from: string; to: string }>;
  unchanged: number;
  skipped: number;
}

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const arr = (v: unknown): unknown[] => (Array.isArray(v) ? v : []);
const str = (v: unknown): string => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : '');
const HEX = /^#[0-9a-f]{6}$/i;

function includeOf(v: unknown): Include {
  const o = obj(v);
  const out = {} as Include;
  for (const k of INCLUDE_KEYS) out[k] = o[k] !== false;
  return out;
}

export function shotsOf(reply: unknown): ShotView[] {
  const out: ShotView[] = [];
  for (const raw of arr(obj(reply).shots)) {
    const o = obj(raw);
    const id = str(o.id);
    if (!id) continue;
    out.push({
      id,
      name: str(o.name) || id,
      summary: str(o.summary),
      camera: str(o.camera),
      include: includeOf(o.include),
      matches: o.matches === true,
      missing: arr(o.missing).map(str).filter(Boolean),
    });
  }
  return out;
}

function variantOf(raw: unknown): VariantView | null {
  const o = obj(raw);
  const id = str(o.id);
  if (!id) return null;
  const swatch = str(o.swatch);
  return {
    id,
    name: str(o.name) || id,
    active: o.active === true,
    applied: o.applied === true,
    swatch: HEX.test(swatch) ? swatch : '',
    swatches: arr(o.swatches).map(str).filter((s) => HEX.test(s)),
    skipped: typeof o.skipped === 'number' ? o.skipped : 0,
  };
}

export function setsOf(reply: unknown): VariantSetView[] {
  const out: VariantSetView[] = [];
  for (const raw of arr(obj(reply).sets)) {
    const o = obj(raw);
    const id = str(o.id);
    if (!id) continue;
    const active = str(o.active);
    out.push({
      id,
      name: str(o.name) || id,
      active: active || null,
      parts: arr(o.parts).length,
      covered: arr(o.covered).length,
      variants: arr(o.variants).map(variantOf).filter((v): v is VariantView => v !== null),
    });
  }
  return out;
}

export function modelSetsOf(reply: unknown): ModelSetView[] {
  const out: ModelSetView[] = [];
  for (const raw of arr(obj(reply).model_sets)) {
    const o = obj(raw);
    const id = str(o.id);
    if (!id) continue;
    const nodes = arr(o.nodes).map(obj);
    out.push({
      id,
      name: str(o.name) || id,
      active: o.active === true,
      applied: o.applied === true,
      nodes: nodes.length,
      shown: nodes.filter((n) => n.visible === true && n.missing !== true).length,
      missing: nodes.filter((n) => n.missing === true).length,
    });
  }
  return out;
}

export function diffOf(reply: unknown): DiffView {
  const o = obj(reply);
  const side = (v: unknown): string => {
    const s = obj(v);
    return str(s.material_name) || (s.material === null || s.material === undefined ? '' : str(s.material));
  };
  return {
    changes: arr(o.changes).map((c) => {
      const x = obj(c);
      return { part: str(x.name) || str(x.part), from: side(x.from), to: side(x.to) };
    }),
    unchanged: arr(o.unchanged).length,
    skipped: arr(o.skipped).length,
  };
}

export function createdString(reply: unknown): string {
  const o = obj(reply);
  return str(o.id);
}

export function sameJson(a: unknown, b: unknown): boolean { return JSON.stringify(a) === JSON.stringify(b); }
