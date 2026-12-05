import { fromRowMajor, invert, transformPoint, transformVector, type Mat4 } from '../../engine/raster/math';
import { cameraMatrices, rayAt, type CameraMatrices } from '../../engine/raster/renderer';
import type { SceneSummary } from '../../engine/types';
import type { ViewCamera } from '../view-camera';
import { normalize, type LabelView, type Placement, type Vec3 } from './model';

export type Screen = [number, number];

export interface Part { node: string; world: Mat4; inverse: Mat4; scale: number }

export interface View { m: CameraMatrices; width: number; height: number }

export interface Footprint {
  part: Part;
  corners: [Screen, Screen, Screen, Screen];
  centre: Screen;
  top: Screen;
  handle: Screen | null;
  facing: boolean;
}

export type Grip = { kind: 'slide' } | { kind: 'scale'; corner: number } | { kind: 'rotate' };

const NEAR = 1e-4;
const HANDLE_GAP = 26;
const CORNER_HIT = 8;
const ROTATE_HIT = 9;

const dot = (a: Vec3, b: Vec3): number => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const add = (a: Vec3, b: Vec3): Vec3 => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const sub = (a: Vec3, b: Vec3): Vec3 => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const mul = (a: Vec3, s: number): Vec3 => [a[0] * s, a[1] * s, a[2] * s];
const cross = (a: Vec3, b: Vec3): Vec3 => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];

export function partsWearing(summary: SceneSummary | null, material: string): Part[] {
  const out: Part[] = [];
  for (const n of summary?.nodes ?? []) {
    if (n.kind !== 'part' || n.raw.shown === false || !n.visible || String(n.raw.material ?? '') !== material) continue;
    const world = Array.isArray(n.raw.world) ? fromRowMajor(n.raw.world as number[]) : null;
    const inverse = world ? invert(world) : null;
    if (!world || !inverse) continue;
    const scale = (Math.hypot(world[0], world[1], world[2]) + Math.hypot(world[4], world[5], world[6]) + Math.hypot(world[8], world[9], world[10])) / 3;
    out.push({ node: String(n.id), world, inverse, scale: scale > 1e-9 ? scale : 1 });
  }
  return out;
}

export function viewOf(camera: ViewCamera, width: number, height: number): View | null {
  if (width <= 0 || height <= 0) return null;
  return { m: cameraMatrices(camera.raster(), width / height, null), width, height };
}

export function project(v: View, p: Vec3): Screen | null {
  const q = transformPoint(v.m.view, p);
  let x: number, y: number;
  if (v.m.ortho) {
    x = q[0] / (v.m.orthoHalfH * (v.width / v.height));
    y = q[1] / v.m.orthoHalfH;
  } else {
    if (-q[2] <= NEAR) return null;
    x = q[0] / (-q[2] * v.m.tanX);
    y = q[1] / (-q[2] * v.m.tanY);
  }
  return [(x + 1) * 0.5 * v.width, (1 - y) * 0.5 * v.height];
}

export function metresPerPixel(v: View, p: Vec3): number {
  if (v.m.ortho) return (2 * v.m.orthoHalfH) / v.height;
  const z = Math.max(-transformPoint(v.m.view, p)[2], NEAR);
  return (2 * z * v.m.tanY) / v.height;
}

export interface Frame { right: Vec3; up: Vec3; normal: Vec3; right0: Vec3; up0: Vec3 }

export function frameOf(l: Pick<LabelView, 'normal' | 'up' | 'rotation'>): Frame | null {
  const n = normalize(l.normal);
  if (!n) return null;
  const u0 = normalize(sub(l.up, mul(n, dot(n, l.up))));
  if (!u0) return null;
  const r0 = cross(u0, n);
  const s = Math.sin(l.rotation), c = Math.cos(l.rotation);
  return { right: add(mul(r0, c), mul(u0, s)), up: sub(mul(u0, c), mul(r0, s)), normal: n, right0: r0, up0: u0 };
}

export function footprintOf(v: View, part: Part, l: LabelView): Footprint | null {
  const f = frameOf(l);
  if (!f) return null;
  const hw = l.size[0] / 2, hh = l.size[1] / 2;
  const at = (x: number, y: number): Vec3 => transformPoint(part.world, add(l.origin, add(mul(f.right, x), mul(f.up, y))));
  const pts = [at(-hw, hh), at(hw, hh), at(hw, -hh), at(-hw, -hh), at(0, 0), at(0, hh)].map((p) => project(v, p));
  if (pts.some((p) => p === null)) return null;
  const [tl, tr, br, bl, centre, top] = pts as Screen[];
  const dx = top[0] - centre[0], dy = top[1] - centre[1];
  const len = Math.hypot(dx, dy);
  const handle: Screen | null = len > 2 ? [top[0] + (dx / len) * HANDLE_GAP, top[1] + (dy / len) * HANDLE_GAP] : null;
  const worldOrigin = transformPoint(part.world, l.origin);
  const worldNormal = normalize(transformVector(transposeLinear(part.inverse), f.normal));
  const toEye = v.m.ortho ? v.m.back : sub(v.m.eye, worldOrigin);
  const facing = worldNormal !== null && dot(worldNormal, toEye) > 0;
  return { part, corners: [tl, tr, br, bl], centre, top, handle, facing };
}

function transposeLinear(m: Mat4): Mat4 {
  const t = new Float32Array(16) as unknown as Mat4;
  for (let r = 0; r < 4; r++) for (let c = 0; c < 4; c++) t[c * 4 + r] = m[r * 4 + c];
  t[3] = 0; t[7] = 0; t[11] = 0; t[12] = 0; t[13] = 0; t[14] = 0; t[15] = 1;
  return t;
}

function inside(quad: Screen[], x: number, y: number): boolean {
  let sign = 0;
  for (let i = 0; i < 4; i++) {
    const a = quad[i], b = quad[(i + 1) % 4];
    const c = (b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0]);
    if (Math.abs(c) < 1e-9) continue;
    const s = Math.sign(c);
    if (sign === 0) sign = s;
    else if (s !== sign) return false;
  }
  return sign !== 0;
}

export function gripAt(fp: Footprint, x: number, y: number): Grip | null {
  if (!fp.facing) return null;
  if (fp.handle && Math.hypot(fp.handle[0] - x, fp.handle[1] - y) <= ROTATE_HIT) return { kind: 'rotate' };
  for (let i = 0; i < 4; i++) {
    const c = fp.corners[i];
    if (Math.hypot(c[0] - x, c[1] - y) <= CORNER_HIT) return { kind: 'scale', corner: i };
  }
  return inside(fp.corners, x, y) ? { kind: 'slide' } : null;
}

export function rayThrough(v: View, s: Screen): { origin: Vec3; dir: Vec3 } {
  return rayAt(v.m, (s[0] / v.width) * 2 - 1, 1 - (s[1] / v.height) * 2);
}

export function planePoint(v: View, part: Part, s: Screen, origin: Vec3, normal: Vec3): Vec3 | null {
  const ray = rayThrough(v, s);
  const o = transformPoint(part.inverse, ray.origin);
  const d = transformVector(part.inverse, ray.dir);
  const denom = dot(d, normal);
  if (Math.abs(denom) < 1e-9) return null;
  const t = dot(sub(origin, o), normal) / denom;
  return Number.isFinite(t) ? add(o, mul(d, t)) : null;
}

export function planeCoords(p: Vec3, origin: Vec3, right: Vec3, up: Vec3): [number, number] {
  const d = sub(p, origin);
  return [dot(d, right), dot(d, up)];
}

function carry(v: Vec3, from: Vec3, to: Vec3): Vec3 | null {
  const k = cross(from, to);
  const c = dot(from, to);
  if (c <= -0.999) return null;
  return add(add(mul(v, c), cross(k, v)), mul(k, dot(k, v) / (1 + c)));
}

export function slideTo(part: Part, point: Vec3, worldNormal: Vec3, prev: Pick<LabelView, 'normal' | 'up'>): Placement | null {
  const origin = transformPoint(part.inverse, point);
  const n = normalize(transformVector(transposeLinear(part.world), worldNormal));
  const was = normalize(prev.normal);
  if (!n || !was) return null;
  const carried = carry(prev.up, was, n) ?? prev.up;
  let up = normalize(sub(carried, mul(n, dot(carried, n))));
  if (!up) up = normalize(sub(prev.up, mul(n, dot(prev.up, n))));
  if (!up) return null;
  const round = (a: Vec3): Vec3 => [+a[0].toFixed(6), +a[1].toFixed(6), +a[2].toFixed(6)];
  return { origin: round(origin), normal: round(n), up: round(up) };
}

export function snapOrigin(o: Vec3, n: Vec3, centre: Vec3 | null, tolerance: number): Vec3 {
  let keep = 0;
  for (let k = 1; k < 3; k++) if (Math.abs(n[k]) > Math.abs(n[keep])) keep = k;
  return o.map((x, k) => {
    if (k === keep) return x;
    if (centre && Math.abs(x - centre[k]) <= tolerance) return centre[k];
    return Math.round(x * 1000) / 1000;
  }) as Vec3;
}

export function toObject(part: Part, p: Vec3): Vec3 {
  return transformPoint(part.inverse, p);
}
