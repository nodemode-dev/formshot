export const CMD = {
  get: 'camera.get',
  kinds: 'camera.lens_kinds',
  set: 'camera.set',
  add: 'camera.add',
  remove: 'camera.remove',
  setActive: 'camera.set_active',
  duplicate: 'camera.duplicate',
  rename: 'camera.rename',
  pickFocus: 'camera.pick_focus',
  barrier: 'history.barrier',
} as const;

export type Values = Record<string, unknown>;

export interface Projection { id: string; lens: boolean; settings: readonly string[] }

export interface LensKinds {
  projections: Projection[];
  mappings: string[];
  crops: string[];
  shapes: string[];
  ranges: Record<string, [number, number]>;
}

export interface CameraRow { index: number; name: string; active: boolean; projection: string }

export interface CameraDoc {
  index: number;
  values: Values;
  lens: boolean;
  dofActive: boolean;
  focusInForce: number;
  aspect: number;
  coverage: [number, number] | null;
}

const SHARED = ['position', 'target', 'up'];
const LENS = ['focal_length_mm', 'sensor_width_mm', 'depth_of_field', 'f_number', 'focus_distance', 'keep_focus', 'aperture_shape', 'aperture_blades', 'aperture_rotation_deg', 'anamorphic_squeeze'];

export const FALLBACK_KINDS: LensKinds = {
  projections: [
    { id: 'perspective', lens: true, settings: [...SHARED, ...LENS] },
    { id: 'orthographic', lens: false, settings: [...SHARED, 'ortho_height'] },
  ],
  mappings: ['equidistant', 'equisolid'],
  crops: ['circular', 'full_frame'],
  shapes: ['round', 'bladed'],
  ranges: {
    focal_length_mm: [1, 5000], sensor_width_mm: [1, 200], f_number: [0.5, 128], shift_x: [-2, 2], shift_y: [-2, 2],
    fisheye_fov_deg: [1, 360], aperture_blades: [3, 16], aperture_rotation_deg: [-360, 360], anamorphic_squeeze: [0.25, 4],
  },
};

export const PROJECTION_LABEL: Record<string, string> = {
  perspective: 'Perspective',
  shifted_perspective: 'Shifted perspective',
  orthographic: 'Orthographic',
  fisheye: 'Fisheye',
  equirectangular: 'Equirectangular panorama',
  cylindrical: 'Cylindrical panorama',
};

export const MAPPING_LABEL: Record<string, string> = { equidistant: 'Equidistant', equisolid: 'Equisolid' };
export const CROP_LABEL: Record<string, string> = { circular: 'Circular image', full_frame: 'Fill the frame' };
export const SHAPE_LABEL: Record<string, string> = { round: 'Round', bladed: 'Bladed' };

export const DEFAULTS: Values = {
  projection: 'perspective', focal_length_mm: 50, sensor_width_mm: 36, depth_of_field: false, f_number: 5.6, focus_distance: 0,
  ortho_height: 2, shift_x: 0, shift_y: 0, fisheye_mapping: 'equidistant', fisheye_fov_deg: 180, fisheye_crop: 'circular',
  aperture_shape: 'round', aperture_blades: 6, aperture_rotation_deg: 0, anamorphic_squeeze: 1, keep_focus: false,
};

export function isObj(v: unknown): v is Record<string, unknown> {
  return typeof v === 'object' && v !== null && !Array.isArray(v);
}

const finite = (v: unknown): number | null => (typeof v === 'number' && Number.isFinite(v) ? v : null);

export function num(values: Values, field: string): number {
  return finite(values[field]) ?? Number(DEFAULTS[field] ?? 0);
}

export function str(values: Values, field: string): string {
  const v = values[field];
  return typeof v === 'string' ? v : String(DEFAULTS[field] ?? '');
}

export function bool(values: Values, field: string): boolean {
  const v = values[field];
  return typeof v === 'boolean' ? v : DEFAULTS[field] === true;
}

const strings = (v: unknown, fallback: string[]): string[] => (Array.isArray(v) && v.every((x) => typeof x === 'string') && v.length ? v as string[] : fallback);

export function parseKinds(raw: unknown): LensKinds {
  if (!isObj(raw)) return FALLBACK_KINDS;
  const projections: Projection[] = Array.isArray(raw.projections) ? raw.projections.flatMap((p) => {
    if (!isObj(p) || typeof p.id !== 'string') return [];
    return [{ id: p.id, lens: p.lens === true, settings: strings(p.settings, []) }];
  }) : [];
  const ranges: Record<string, [number, number]> = { ...FALLBACK_KINDS.ranges };
  if (isObj(raw.ranges)) {
    for (const [k, v] of Object.entries(raw.ranges)) {
      if (Array.isArray(v) && v.length === 2 && finite(v[0]) !== null && finite(v[1]) !== null) ranges[k] = [v[0] as number, v[1] as number];
    }
  }
  return {
    projections: projections.length ? projections : FALLBACK_KINDS.projections,
    mappings: strings(raw.fisheye_mappings, FALLBACK_KINDS.mappings),
    crops: strings(raw.fisheye_crops, FALLBACK_KINDS.crops),
    shapes: strings(raw.aperture_shapes, FALLBACK_KINDS.shapes),
    ranges,
  };
}

export function parseRows(cameras: readonly Record<string, unknown>[]): CameraRow[] {
  return cameras.map((c, i) => ({
    index: finite(c.index) ?? i,
    name: typeof c.name === 'string' ? c.name : '',
    active: c.active === true,
    projection: typeof c.projection === 'string' ? c.projection : 'perspective',
  }));
}

export function fromSummary(entry: Record<string, unknown>): Values {
  const out: Values = {};
  for (const k of ['projection', 'focal_length_mm', 'sensor_width_mm', 'f_number', 'depth_of_field', 'ortho_height']) {
    if (entry[k] !== undefined) out[k] = entry[k];
  }
  return out;
}

export function parseDoc(raw: unknown): CameraDoc | null {
  if (!isObj(raw) || !isObj(raw.camera)) return null;
  const cov = raw.coverage_deg;
  const coverage: [number, number] | null = Array.isArray(cov) && cov.length === 2 && finite(cov[0]) !== null && finite(cov[1]) !== null
    ? [cov[0] as number, cov[1] as number] : null;
  return {
    index: finite(raw.index) ?? 0,
    values: { ...raw.camera },
    lens: raw.lens === true,
    dofActive: raw.depth_of_field_active === true,
    focusInForce: finite(raw.focus_distance_m) ?? 0,
    aspect: finite(raw.aspect) ?? 16 / 9,
    coverage,
  };
}

export function signature(d: CameraDoc | null): string {
  if (!d) return '';
  const v = { ...d.values };
  return JSON.stringify([d.index, d.lens, d.dofActive, d.focusInForce, d.aspect, d.coverage, Object.keys(v).sort().map((k) => [k, v[k]])]);
}

export function projectionOf(kinds: LensKinds, id: string): Projection {
  return kinds.projections.find((p) => p.id === id) ?? kinds.projections[0] ?? FALLBACK_KINDS.projections[0];
}

export function uses(kinds: LensKinds, projection: string, field: string): boolean {
  return projectionOf(kinds, projection).settings.includes(field);
}

const DEG = 180 / Math.PI;

export function fovFromFocal(sensor: number, focal: number): number {
  return 2 * Math.atan(sensor / (2 * Math.max(focal, 1e-3))) * DEG;
}

function fisheyeAngle(mapping: string, fovDeg: number, rho: number): number {
  const half = fovDeg / (2 * DEG);
  const theta = mapping === 'equisolid' ? 2 * Math.asin(Math.min(1, Math.max(-1, rho * Math.sin(half / 2)))) : rho * half;
  return 2 * theta * DEG;
}

export function coverageOf(v: Values, aspect: number): [number, number] | null {
  const p = str(v, 'projection');
  const s = num(v, 'sensor_width_mm'), f = num(v, 'focal_length_mm');
  if (p === 'perspective' || p === 'shifted_perspective') return [fovFromFocal(s, f), fovFromFocal(s / aspect, f)];
  if (p === 'equirectangular') return [360, 180];
  if (p === 'cylindrical') return [360, fovFromFocal(s / aspect, f)];
  if (p === 'fisheye') {
    const mapping = str(v, 'fisheye_mapping'), fov = num(v, 'fisheye_fov_deg');
    if (str(v, 'fisheye_crop') === 'full_frame') {
      const edge = Math.sqrt(aspect * aspect + 1);
      return [fisheyeAngle(mapping, fov, aspect / edge), fisheyeAngle(mapping, fov, 1 / edge)];
    }
    return [fisheyeAngle(mapping, fov, Math.min(aspect, 1)), fov];
  }
  return null;
}

export function focalFromFov(sensor: number, fovDeg: number): number {
  return sensor / (2 * Math.tan(Math.min(Math.max(fovDeg, 0.01), 179.99) / (2 * DEG)));
}
