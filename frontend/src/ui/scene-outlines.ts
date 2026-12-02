import { add, cross, length, normalize, scale, sub, transformPoint, type Mat4 } from '../engine/raster/math';
import type { SceneGraph } from '../engine/scene-graph';
import { vec3, type SceneSummary, type Vec3 } from '../engine/types';

type Rgba = [number, number, number, number];
export interface LineSet { segments: Float32Array; color: Rgba }

const LIGHT_COLOR: Rgba = [1, 0.82, 0.35, 0.95];
const CAMERA_COLOR: Rgba = [0.75, 0.8, 0.88, 0.9];
const CIRCLE_STEPS = 32;

const num = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);

function circle(out: number[], m: Mat4, c: Vec3, u: Vec3, v: Vec3, r: number): void {
  for (let i = 0; i < CIRCLE_STEPS; i++) {
    const a0 = (i / CIRCLE_STEPS) * Math.PI * 2, a1 = ((i + 1) / CIRCLE_STEPS) * Math.PI * 2;
    line(out, m, add(c, add(scale(u, Math.cos(a0) * r), scale(v, Math.sin(a0) * r))), add(c, add(scale(u, Math.cos(a1) * r), scale(v, Math.sin(a1) * r))));
  }
}

function line(out: number[], m: Mat4, a: Vec3, b: Vec3): void {
  out.push(...transformPoint(m, a), ...transformPoint(m, b));
}

const obj = (v: unknown): Record<string, unknown> | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null);

export interface LightOutline { kind: string; size: Record<string, unknown> }

export function lightOutline(raw: Record<string, unknown>): LightOutline {
  const nested = obj(obj(raw.light)?.shape) ?? {};
  const kind = typeof raw.shape === 'string' ? raw.shape : typeof nested.kind === 'string' ? nested.kind : 'area_rect';
  return { kind, size: obj(raw.size) ?? nested };
}

function lightShape(out: number[], m: Mat4, { kind, size }: LightOutline): void {
  const X: Vec3 = [1, 0, 0], Y: Vec3 = [0, 1, 0], Z: Vec3 = [0, 0, 1], O: Vec3 = [0, 0, 0];
  switch (kind) {
    case 'area_disc': {
      const r = num(size.radius, num(size.width, 0.5) / 2);
      circle(out, m, O, X, Y, r);
      line(out, m, O, [0, 0, -Math.max(r, 0.05)]);
      break;
    }
    case 'point': {
      const r = Math.max(num(size.radius, 0), 0.03);
      circle(out, m, O, X, Y, r); circle(out, m, O, X, Z, r); circle(out, m, O, Y, Z, r);
      break;
    }
    case 'spot': {
      const r0 = Math.max(num(size.radius, 0), 0.02);
      const d = Math.max(0.4, r0 * 4);
      const half = Math.min(num(size.cone_angle, 0.8), 3) / 2;
      const r = r0 + d * Math.tan(half);
      circle(out, m, O, X, Y, r0);
      circle(out, m, [0, 0, -d], X, Y, r);
      const blend = Math.min(Math.max(num(size.blend, 0), 0), 1);
      if (blend > 0.01) circle(out, m, [0, 0, -d], X, Y, r0 + d * Math.tan(half * (1 - blend)));
      for (const [x, y] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) line(out, m, [x * r0, y * r0, 0], [x * r, y * r, -d]);
      break;
    }
    case 'sun': {
      const len = 0.5;
      const spread = len * Math.tan(Math.max(num(size.angular_diameter, 0.01), 0.01) / 2);
      circle(out, m, O, X, Y, 0.08);
      circle(out, m, [0, 0, -len], X, Y, Math.max(spread, 0.005));
      line(out, m, O, [0, 0, -len]);
      line(out, m, [0, 0, -len], [0.04, 0, -len + 0.08]);
      line(out, m, [0, 0, -len], [-0.04, 0, -len + 0.08]);
      break;
    }
    default: {
      const w = num(size.width, 1) / 2, h = num(size.height, 1) / 2;
      const c: Vec3[] = [[-w, -h, 0], [w, -h, 0], [w, h, 0], [-w, h, 0]];
      for (let i = 0; i < 4; i++) line(out, m, c[i], c[(i + 1) % 4]);
      line(out, m, c[0], c[2]);
      line(out, m, O, [0, 0, -Math.max(w, h) * 0.6]);
    }
  }
}

function cameraFrustum(out: number[], cam: Record<string, unknown>): void {
  const p = vec3(cam.position), tg = vec3(cam.target);
  if (!p || !tg) return;
  const up = vec3(cam.up) ?? [0, 1, 0];
  const fwd = normalize(sub(tg, p));
  if (length(fwd) < 1e-6) return;
  let right = normalize(cross(fwd, up));
  if (length(right) < 1e-6) right = [1, 0, 0];
  const u = cross(right, fwd);
  const depth = Math.min(Math.max(length(sub(tg, p)) * 0.12, 0.08), 0.6);
  const aspect = Math.max(num(cam.aspect, 1.5), 1e-3);
  const tanX = typeof cam.fov_x === 'number' && cam.fov_x > 0 ? Math.tan(cam.fov_x / 2) : num(cam.sensor_width_mm, 36) / (2 * Math.max(num(cam.focal_length_mm, 50), 1e-3));
  const tanY = typeof cam.fov_y === 'number' && cam.fov_y > 0 ? Math.tan(cam.fov_y / 2) : tanX / aspect;
  const ortho = cam.projection === 'orthographic';
  const ow = num(cam.ortho_width, num(cam.ortho_height, 2) * aspect) / 2, oh = num(cam.ortho_height, 2) / 2;
  const hw = ortho ? ow : depth * tanX, hh = ortho ? oh : depth * tanY;
  const c = add(p, scale(fwd, depth));
  const corners: Vec3[] = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, y]) => add(c, add(scale(right, x * hw), scale(u, y * hh))));
  const I = new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
  for (let i = 0; i < 4; i++) {
    const from = ortho ? sub(corners[i], scale(fwd, depth)) : p;
    line(out, I, from, corners[i]);
    line(out, I, corners[i], corners[(i + 1) % 4]);
    if (ortho) line(out, I, from, sub(corners[(i + 1) % 4], scale(fwd, depth)));
  }
  const top = add(c, scale(u, hh * 1.5));
  line(out, I, add(c, add(scale(right, -hw * 0.4), scale(u, hh * 1.1))), top);
  line(out, I, add(c, add(scale(right, hw * 0.4), scale(u, hh * 1.1))), top);
}

export function sceneOutlines(summary: SceneSummary | null, graph: SceneGraph): { sets: LineSet[]; lights: number; missing: number } {
  const lights: number[] = [];
  const cams: number[] = [];
  let shown = 0, missing = 0;
  for (const n of summary?.nodes ?? []) {
    if (n.kind !== 'light' || !n.visible || n.raw.shown === false) continue;
    const w = graph.world(String(n.id));
    if (!w) { missing++; continue; }
    lightShape(lights, w, lightOutline(n.raw));
    shown++;
  }
  for (const c of summary?.cameras ?? []) if (c.active !== true) cameraFrustum(cams, c);
  const sets: LineSet[] = [];
  if (lights.length) sets.push({ segments: new Float32Array(lights), color: LIGHT_COLOR });
  if (cams.length) sets.push({ segments: new Float32Array(cams), color: CAMERA_COLOR });
  return { sets, lights: shown, missing };
}
