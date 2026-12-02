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

function lightShape(out: number[], m: Mat4, light: Record<string, unknown>): void {
  const shape = light.shape && typeof light.shape === 'object' ? light.shape as Record<string, unknown> : {};
  const X: Vec3 = [1, 0, 0], Y: Vec3 = [0, 1, 0], Z: Vec3 = [0, 0, 1], O: Vec3 = [0, 0, 0];
  switch (shape.kind) {
    case 'area_disc': {
      const r = num(shape.radius, 0.25);
      circle(out, m, O, X, Y, r);
      line(out, m, O, [0, 0, -r]);
      break;
    }
    case 'point': {
      const r = Math.max(num(shape.radius, 0), 0.03);
      circle(out, m, O, X, Y, r); circle(out, m, O, X, Z, r); circle(out, m, O, Y, Z, r);
      break;
    }
    case 'spot': {
      const d = 0.4;
      const r = d * Math.tan(Math.min(num(shape.cone_angle, 0.8), 3) / 2);
      circle(out, m, [0, 0, -d], X, Y, r);
      for (const [x, y] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) line(out, m, O, [x * r, y * r, -d]);
      break;
    }
    case 'sun': {
      circle(out, m, O, X, Y, 0.08);
      line(out, m, O, [0, 0, -0.5]);
      line(out, m, [0, 0, -0.5], [0.04, 0, -0.42]);
      line(out, m, [0, 0, -0.5], [-0.04, 0, -0.42]);
      break;
    }
    default: {
      const w = num(shape.width, 1) / 2, h = num(shape.height, 1) / 2;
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
  const tanX = num(cam.sensor_width_mm, 36) / (2 * Math.max(num(cam.focal_length_mm, 50), 1e-3));
  const hw = depth * tanX, hh = hw / 1.5;
  const c = add(p, scale(fwd, depth));
  const corners: Vec3[] = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, y]) => add(c, add(scale(right, x * hw), scale(u, y * hh))));
  const I = new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
  for (let i = 0; i < 4; i++) { line(out, I, p, corners[i]); line(out, I, corners[i], corners[(i + 1) % 4]); }
  const top = add(c, scale(u, hh * 1.5));
  line(out, I, add(c, add(scale(right, -hw * 0.4), scale(u, hh * 1.1))), top);
  line(out, I, add(c, add(scale(right, hw * 0.4), scale(u, hh * 1.1))), top);
}

export function sceneOutlines(summary: SceneSummary | null, graph: SceneGraph): { sets: LineSet[]; lights: number; missing: number } {
  const lights: number[] = [];
  const cams: number[] = [];
  let shown = 0, missing = 0;
  for (const n of summary?.nodes ?? []) {
    if (n.kind !== 'light' || !n.visible) continue;
    const light = n.raw.light && typeof n.raw.light === 'object' ? n.raw.light as Record<string, unknown> : {};
    const w = graph.world(String(n.id));
    if (!w) { missing++; continue; }
    lightShape(lights, w, light);
    shown++;
  }
  for (const c of summary?.cameras ?? []) if (c.active !== true) cameraFrustum(cams, c);
  const sets: LineSet[] = [];
  if (lights.length) sets.push({ segments: new Float32Array(lights), color: LIGHT_COLOR });
  if (cams.length) sets.push({ segments: new Float32Array(cams), color: CAMERA_COLOR });
  return { sets, lights: shown, missing };
}
