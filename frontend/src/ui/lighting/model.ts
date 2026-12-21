import type { NodeId, NodeSummary, SceneSummary } from '../../engine/types';
import { acescgToHex, hexToAcescg } from '../material/model';

export type ShapeKind = 'area_rect' | 'area_disc' | 'point' | 'spot' | 'sun';
export type PowerUnit = 'lumen' | 'candela' | 'nit' | 'lux';
export type LinkList = 'include' | 'exclude' | 'shadow_include' | 'shadow_exclude';
export type Rgb = [number, number, number];

export const SHAPES: readonly ShapeKind[] = ['area_rect', 'area_disc', 'point', 'spot', 'sun'];
export const LINK_LISTS: readonly LinkList[] = ['include', 'exclude', 'shadow_include', 'shadow_exclude'];
export const FULL_SPREAD = 180;

export interface Colour { mode: 'kelvin' | 'rgb'; kelvin: number; hex: string }

export interface IesInfo { texture: string; multiplier: number; rotation: number; intensity: 'power' | 'file' }

export interface LightView {
  key: string;
  id: NodeId;
  name: string;
  visible: boolean;
  locked: boolean;
  shape: ShapeKind;
  width: number;
  height: number;
  radius: number;
  coneAngle: number;
  blend: number;
  angularDiameter: number;
  power: number;
  unit: PowerUnit;
  colour: Colour;
  camera: boolean;
  diffuse: boolean;
  specular: boolean;
  shadows: boolean;
  twoSided: boolean;
  spread: number;
  edgeSoftness: number;
  ies: IesInfo | null;
  links: Record<LinkList, string[]>;
  studio: StudioKind | null;
  grid: boolean;
}

export type StudioKind = 'softbox' | 'key_disk' | 'close_light' | 'flag';
export const STUDIO_KINDS: readonly StudioKind[] = ['softbox', 'key_disk', 'close_light', 'flag'];

export interface FlagView { key: string; id: NodeId; name: string; visible: boolean; locked: boolean; block: string | null }

function tagsOf(n: NodeSummary): Record<string, unknown> {
  return isObj(n.raw.tags) ? n.raw.tags : {};
}

function studioOf(n: NodeSummary): StudioKind | null {
  const k = tagsOf(n)['studio.light'];
  return (STUDIO_KINDS as readonly unknown[]).includes(k) ? k as StudioKind : null;
}

export function flagsOf(s: SceneSummary | null): FlagView[] {
  return (s?.nodes ?? []).filter((n) => n.kind === 'part' && studioOf(n) === 'flag').map((n) => {
    const b = tagsOf(n)['studio.block'];
    return { key: `flag:${String(n.id)}`, id: n.id, name: n.name, visible: n.visible, locked: n.locked, block: typeof b === 'string' && b ? b : null };
  });
}

export const isObj = (v: unknown): v is Record<string, unknown> => !!v && typeof v === 'object' && !Array.isArray(v);
const num = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const bool = (v: unknown, d: boolean): boolean => (typeof v === 'boolean' ? v : d);
const str = (v: unknown, d: string): string => (typeof v === 'string' ? v : d);

export const deg = (rad: number): number => (rad * 180) / Math.PI;
export const rad = (d: number): number => (d * Math.PI) / 180;

export function keyArg(key: string): number | string {
  const n = Number(key);
  return Number.isSafeInteger(n) ? n : key;
}

function rgbOf(v: unknown): Rgb | null {
  if (!Array.isArray(v) || v.length < 3) return null;
  const out = v.slice(0, 3).map(Number);
  return out.every(Number.isFinite) ? [out[0], out[1], out[2]] : null;
}

export function colourOf(v: unknown): Colour {
  const o = isObj(v) ? v : {};
  const rgb = rgbOf(o.rgb);
  if (o.mode === 'rgb' && rgb) return { mode: 'rgb', kelvin: 6500, hex: acescgToHex(rgb) };
  return { mode: 'kelvin', kelvin: num(o.kelvin, 6500), hex: '#ffffff' };
}

export function colourValue(c: { mode: 'kelvin' | 'rgb'; kelvin?: number; hex?: string }): Record<string, unknown> {
  if (c.mode === 'rgb') return { mode: 'rgb', rgb: hexToAcescg(c.hex ?? '#ffffff') ?? [1, 1, 1] };
  return { mode: 'kelvin', kelvin: c.kelvin ?? 6500 };
}

function ids(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x) => typeof x === 'string' || typeof x === 'number').map(String) : [];
}

export function lightOf(n: NodeSummary): LightView | null {
  if (n.kind !== 'light') return null;
  const l = isObj(n.raw.light) ? n.raw.light : {};
  const s = isObj(l.shape) ? l.shape : {};
  const kind = (SHAPES as readonly string[]).includes(String(s.kind)) ? s.kind as ShapeKind
    : (SHAPES as readonly string[]).includes(String(n.raw.shape)) ? n.raw.shape as ShapeKind : 'area_rect';
  const ies = isObj(l.ies) ? l.ies : null;
  const links = isObj(l.links) ? l.links : {};
  const disc = kind === 'area_disc';
  return {
    key: String(n.id),
    id: n.id,
    name: n.name,
    visible: n.visible,
    locked: n.locked,
    shape: kind,
    width: num(s.width, 1),
    height: num(s.height, 1),
    radius: num(s.radius, disc ? 0.5 : 0.05),
    coneAngle: num(s.cone_angle, rad(45)),
    blend: num(s.blend, 0.15),
    angularDiameter: num(s.angular_diameter, rad(0.53)),
    power: num(l.power, 1000),
    unit: (['lumen', 'candela', 'nit', 'lux'] as const).find((u) => u === l.unit) ?? 'lumen',
    colour: colourOf(l.colour),
    camera: bool(l.camera, false),
    diffuse: bool(l.diffuse, true),
    specular: bool(l.specular, true),
    shadows: bool(l.shadows, true),
    twoSided: bool(l.two_sided, false),
    spread: num(l.spread, FULL_SPREAD),
    edgeSoftness: num(l.edge_softness, 0),
    ies: ies ? {
      texture: String(ies.texture ?? ''),
      multiplier: num(ies.multiplier, 1),
      rotation: num(ies.rotation, 0),
      intensity: ies.intensity === 'file' ? 'file' : 'power',
    } : null,
    links: { include: ids(links.include), exclude: ids(links.exclude), shadow_include: ids(links.shadow_include), shadow_exclude: ids(links.shadow_exclude) },
    studio: studioOf(n),
    grid: tagsOf(n)['studio.grid'] === 'true',
  };
}

export function lightsOf(s: SceneSummary | null): LightView[] {
  return (s?.nodes ?? []).map(lightOf).filter((l): l is LightView => l !== null);
}

export function shapeValue(kind: ShapeKind, from: LightView | null): Record<string, unknown> {
  const r = from?.radius ?? 0.05;
  switch (kind) {
    case 'area_rect': return { kind, width: from?.width ?? 1, height: from?.height ?? 1 };
    case 'area_disc': return { kind, radius: from && from.shape === 'area_disc' ? r : Math.max(0.01, (from?.width ?? 1) / 2) };
    case 'point': return { kind, radius: from && (from.shape === 'point' || from.shape === 'spot') ? r : 0.05 };
    case 'spot': return { kind, radius: from && (from.shape === 'point' || from.shape === 'spot') ? r : 0.05, cone_angle: from?.coneAngle ?? rad(45), blend: from?.blend ?? 0.15 };
    case 'sun': return { kind, angular_diameter: from?.angularDiameter ?? rad(0.53) };
  }
}

type Vec3 = [number, number, number];
const sub = (a: Vec3, b: Vec3): Vec3 => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const cross = (a: Vec3, b: Vec3): Vec3 => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const norm = (a: Vec3): Vec3 => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };

export function lookAt(eye: Vec3, target: Vec3): [number, number, number, number] {
  const z = norm(sub(eye, target));
  let x = cross([0, 1, 0], z);
  if (Math.hypot(...x) < 1e-6) x = [1, 0, 0];
  x = norm(x);
  const y = cross(z, x);
  const [m00, m01, m02, m10, m11, m12, m20, m21, m22] = [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]];
  const tr = m00 + m11 + m22;
  let q: [number, number, number, number];
  if (tr > 0) {
    const s = Math.sqrt(tr + 1) * 2;
    q = [(m21 - m12) / s, (m02 - m20) / s, (m10 - m01) / s, s / 4];
  } else if (m00 > m11 && m00 > m22) {
    const s = Math.sqrt(1 + m00 - m11 - m22) * 2;
    q = [s / 4, (m01 + m10) / s, (m02 + m20) / s, (m21 - m12) / s];
  } else if (m11 > m22) {
    const s = Math.sqrt(1 + m11 - m00 - m22) * 2;
    q = [(m01 + m10) / s, s / 4, (m12 + m21) / s, (m02 - m20) / s];
  } else {
    const s = Math.sqrt(1 + m22 - m00 - m11) * 2;
    q = [(m02 + m20) / s, (m12 + m21) / s, s / 4, (m10 - m01) / s];
  }
  return q.map((v) => +v.toFixed(6)) as [number, number, number, number];
}

const PLACES: ReadonlyArray<readonly [number, number]> = [[35, 40], [-50, 25], [160, 35], [90, 60], [-120, 15]];

export function newLight(kind: ShapeKind, s: SceneSummary | null, count: number, name: string): Record<string, unknown> {
  const b = s?.bounds;
  const c: Vec3 = b ? [(b.min[0] + b.max[0]) / 2, (b.min[1] + b.max[1]) / 2, (b.min[2] + b.max[2]) / 2] : [0, 0.5, 0];
  const r = b ? Math.max(0.05, Math.hypot(b.max[0] - b.min[0], b.max[1] - b.min[1], b.max[2] - b.min[2]) / 2) : 0.5;
  const [az, el] = PLACES[count % PLACES.length];
  const d = r * 3;
  const eye: Vec3 = [c[0] + d * Math.cos(rad(el)) * Math.sin(rad(az)), c[1] + d * Math.sin(rad(el)), c[2] + d * Math.cos(rad(el)) * Math.cos(rad(az))];
  const light: Record<string, unknown> = { power: 1000, unit: 'lumen', colour: { mode: 'kelvin', kelvin: 5600 } };
  if (kind === 'area_rect') light.shape = { kind, width: +(r * 1.2).toFixed(3), height: +(r * 1.2).toFixed(3) };
  else if (kind === 'area_disc') light.shape = { kind, radius: +(r * 0.6).toFixed(3) };
  else if (kind === 'point') light.shape = { kind, radius: +(r * 0.05).toFixed(4) };
  else if (kind === 'spot') light.shape = { kind, radius: +(r * 0.05).toFixed(4), cone_angle: rad(40), blend: 0.2 };
  else { light.shape = { kind, angular_diameter: rad(0.53) }; light.unit = 'lux'; light.power = 3; }
  return { name, light, transform: { translation: eye.map((v) => +v.toFixed(4)), rotation: lookAt(eye, c) } };
}

export function createdId(reply: unknown): string | null {
  const created = isObj(reply) && Array.isArray(reply.created) ? reply.created : [];
  const k = created[0];
  return typeof k === 'string' || typeof k === 'number' ? String(k) : null;
}

export interface PinView {
  key: string;
  id: number;
  name: string;
  enabled: boolean;
  mode: 'lat_long' | 'world';
  latitude: number;
  longitude: number;
  vector: Vec3;
  shape: 'disc' | 'rect';
  diameter: number;
  width: number;
  height: number;
  roll: number;
  softness: number;
  intensity: number;
  colour: Colour;
  camera: boolean;
}

export interface DomeView { radius: number; height: number; ground: boolean }
export interface PictureView { texture: string; name: string; fit: 'fill' | 'fit' | 'stretch'; intensity: number; enabled: boolean; rotation: number; reflections: boolean }

export function pinOf(v: unknown): PinView | null {
  if (!isObj(v)) return null;
  const id = num(v.id, 0);
  if (!id) return null;
  const d = isObj(v.direction) ? v.direction : {};
  const sh = isObj(v.shape) ? v.shape : {};
  const vec = rgbOf(d.vector) ?? [0, 1, 0];
  return {
    key: String(id),
    id,
    name: str(v.name, 'Pin'),
    enabled: bool(v.enabled, true),
    mode: d.mode === 'world' ? 'world' : 'lat_long',
    latitude: num(d.latitude, 0.6),
    longitude: num(d.longitude, 0),
    vector: vec,
    shape: sh.kind === 'disc' ? 'disc' : 'rect',
    diameter: num(sh.diameter, 0.4),
    width: num(sh.width, 0.5),
    height: num(sh.height, 0.35),
    roll: num(v.roll, 0),
    softness: num(v.softness, 0.2),
    intensity: num(v.intensity, 1000),
    colour: colourOf(v.colour),
    camera: bool(v.camera, true),
  };
}

export function domeOf(v: unknown): DomeView | null {
  if (!isObj(v)) return null;
  return { radius: num(v.radius, 20), height: num(v.height, 1.7), ground: bool(v.ground, true) };
}

export function pictureOf(v: unknown): PictureView | null {
  if (!isObj(v)) return null;
  const texture = v.texture;
  const path = str(v.path, str(v.name, ''));
  return {
    texture: typeof texture === 'string' || typeof texture === 'number' ? String(texture) : '',
    name: path,
    fit: v.fit === 'fit' || v.fit === 'stretch' ? v.fit : 'fill',
    intensity: num(v.intensity, 1),
    enabled: bool(v.enabled, true),
    rotation: num(v.rotation, 0),
    reflections: bool(v.reflections, false),
  };
}

export function worldToLatLong(w: Vec3, envRotation: number): { latitude: number; longitude: number } {
  const [x, y, z] = norm(w);
  const c = Math.cos(envRotation), s = Math.sin(envRotation);
  const ex = c * x - s * z, ez = s * x + c * z;
  const latitude = Math.asin(Math.max(-1, Math.min(1, y)));
  const longitude = Math.atan2(ex, -ez);
  return { latitude: +latitude.toFixed(5), longitude: +longitude.toFixed(5) };
}

export function reflect(view: Vec3, normal: Vec3): Vec3 {
  const n = norm(normal), d = norm(view);
  const k = 2 * (d[0] * n[0] + d[1] * n[1] + d[2] * n[2]);
  return [d[0] - k * n[0], d[1] - k * n[1], d[2] - k * n[2]];
}

export function fileName(path: string): string {
  const clean = path.startsWith('fshot:') ? path.slice(6) : path;
  return clean.split(/[\\/]/).pop() ?? clean;
}
