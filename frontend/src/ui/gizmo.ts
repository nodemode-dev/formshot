import { rayAt, type CameraMatrices } from '../engine/raster/renderer';
import {
  add, axisOf, clipOf, decompose, dot, identity, invert, multiply, normalize, quatAxisAngle, rotation, scale as scaled, sub,
  transformPoint, translation, type Mat4,
} from '../engine/raster/math';
import { trsArgs, type Placement } from '../engine/scene-graph';
import type { Vec3 } from '../engine/types';
import type { Mods } from './navigation';
import type { GizmoMode, GizmoSpace } from './view-state';

export const SET_TRANSFORM = 'scene.set_transform';
export const GIZMO_PX = 90;
const HIT_PX = 8;
const RING = 0.8;
const SCALE_AT = 1.15;
const PLANE_A = 0.28, PLANE_B = 0.46;
const ROTATE_SNAP = Math.PI / 12;
const SCALE_SNAP = 0.1;
const AXIS_COLORS = ['rgb(232, 76, 61)', 'rgb(118, 196, 66)', 'rgb(66, 135, 245)'];
const HOT = 'rgb(255, 214, 64)';
const NEUTRAL = 'rgba(240, 240, 240, 0.9)';

type Handle =
  | { kind: 'axis'; axis: 0 | 1 | 2 }
  | { kind: 'plane'; axis: 0 | 1 | 2 }
  | { kind: 'center' }
  | { kind: 'ring'; axis: 0 | 1 | 2 }
  | { kind: 'scale'; axis: 0 | 1 | 2 };

export interface GizmoTarget { id: string; placement: Placement }

export interface GizmoFrame { m: CameraMatrices; width: number; height: number }

interface DragState {
  handle: Handle;
  start: { x: number; y: number };
  origin: Vec3;
  axes: [Vec3, Vec3, Vec3];
  targets: GizmoTarget[];
  startT: number;
  startPoint: Vec3 | null;
  startAngle: number;
  current: Map<string, Mat4>;
  shown: Vec3;
}

const sameHandle = (a: Handle | null, b: Handle | null): boolean => !!a && !!b && a.kind === b.kind && ('axis' in a ? a.axis === (b as { axis?: number }).axis : true);

function project(f: GizmoFrame, p: Vec3): { x: number; y: number; ok: boolean } {
  const c = clipOf(f.m.viewProj, p);
  if (c[3] <= 1e-6) return { x: 0, y: 0, ok: false };
  return { x: ((c[0] / c[3]) + 1) * 0.5 * f.width, y: (1 - (c[1] / c[3])) * 0.5 * f.height, ok: true };
}

function segDistance(px: number, py: number, ax: number, ay: number, bx: number, by: number): number {
  const vx = bx - ax, vy = by - ay;
  const l2 = vx * vx + vy * vy;
  const t = l2 > 0 ? Math.max(0, Math.min(1, ((px - ax) * vx + (py - ay) * vy) / l2)) : 0;
  return Math.hypot(px - (ax + vx * t), py - (ay + vy * t));
}

function pointInPoly(x: number, y: number, pts: { x: number; y: number }[]): boolean {
  let inside = false;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const a = pts[i], b = pts[j];
    if ((a.y > y) !== (b.y > y) && x < ((b.x - a.x) * (y - a.y)) / (b.y - a.y) + a.x) inside = !inside;
  }
  return inside;
}

function snap(v: number, step: number): number { return Math.round(v / step) * step; }

export class Gizmo {
  mode: GizmoMode = 'universal';
  space: GizmoSpace = 'world';
  hot: Handle | null = null;
  private drag: DragState | null = null;
  private active: GizmoTarget | null = null;
  private all: GizmoTarget[] = [];

  get dragging(): boolean { return this.drag !== null; }

  setTargets(active: GizmoTarget | null, all: GizmoTarget[]): void {
    if (this.drag) return;
    this.active = active;
    this.all = all;
  }

  visible(): boolean { return this.active !== null; }

  private frameOf(): { origin: Vec3; axes: [Vec3, Vec3, Vec3] } | null {
    if (this.drag) return { origin: this.drag.shown, axes: this.drag.axes };
    if (!this.active) return null;
    const w = this.active.placement.world;
    const origin: Vec3 = [w[12], w[13], w[14]];
    if (this.space === 'local' || this.mode === 'scale') return { origin, axes: [axisOf(w, 0), axisOf(w, 1), axisOf(w, 2)] };
    return { origin, axes: [[1, 0, 0], [0, 1, 0], [0, 0, 1]] };
  }

  private unit(f: GizmoFrame, origin: Vec3): number {
    if (f.m.ortho) return (2 * f.m.orthoHalfH) / Math.max(f.height, 1);
    const depth = -dot(sub(origin, f.m.eye), f.m.back);
    return (2 * Math.max(depth, 1e-4) * f.m.tanY) / Math.max(f.height, 1);
  }

  private shows(kind: Handle['kind']): boolean {
    switch (this.mode) {
      case 'move': return kind === 'axis' || kind === 'plane' || kind === 'center';
      case 'rotate': return kind === 'ring';
      case 'scale': return kind === 'scale' || kind === 'center';
      default: return kind === 'axis' || kind === 'ring' || kind === 'scale' || kind === 'plane' || kind === 'center';
    }
  }

  private ringPoints(f: GizmoFrame, origin: Vec3, axes: [Vec3, Vec3, Vec3], axis: 0 | 1 | 2, radius: number): { x: number; y: number; front: boolean }[] {
    const u = axes[(axis + 1) % 3], v = axes[(axis + 2) % 3];
    const toEye = f.m.ortho ? f.m.back : normalize(sub(f.m.eye, origin));
    const out: { x: number; y: number; front: boolean }[] = [];
    for (let i = 0; i <= 64; i++) {
      const a = (i / 64) * Math.PI * 2;
      const d = add(scaled(u, Math.cos(a)), scaled(v, Math.sin(a)));
      const s = project(f, add(origin, scaled(d, radius)));
      out.push({ x: s.x, y: s.y, front: dot(d, toEye) > -0.05 });
    }
    return out;
  }

  hit(f: GizmoFrame, x: number, y: number): Handle | null {
    const fr = this.frameOf();
    if (!fr) return null;
    const { origin, axes } = fr;
    const o = project(f, origin);
    if (!o.ok) return null;
    const L = GIZMO_PX * this.unit(f, origin);
    if (this.shows('center') && Math.hypot(x - o.x, y - o.y) < HIT_PX + 2) return { kind: 'center' };
    let best: { h: Handle; d: number } | null = null;
    const consider = (h: Handle, d: number): void => { if (d < HIT_PX && (!best || d < best.d)) best = { h, d }; };
    for (const i of [0, 1, 2] as const) {
      if (this.shows('scale')) {
        const s = project(f, add(origin, scaled(axes[i], L * (this.mode === 'scale' ? 1 : SCALE_AT))));
        consider({ kind: 'scale', axis: i }, Math.max(0, Math.hypot(x - s.x, y - s.y) - 3));
      }
      if (this.shows('axis')) {
        const a = project(f, add(origin, scaled(axes[i], L * 0.18)));
        const b = project(f, add(origin, scaled(axes[i], L)));
        consider({ kind: 'axis', axis: i }, segDistance(x, y, a.x, a.y, b.x, b.y));
      }
      if (this.shows('plane')) {
        const u = axes[(i + 1) % 3], v = axes[(i + 2) % 3];
        const quad = [[PLANE_A, PLANE_A], [PLANE_B, PLANE_A], [PLANE_B, PLANE_B], [PLANE_A, PLANE_B]].map(([p, q]) => project(f, add(origin, add(scaled(u, p * L), scaled(v, q * L)))));
        if (pointInPoly(x, y, quad)) consider({ kind: 'plane', axis: i }, 1);
      }
      if (this.shows('ring')) {
        const pts = this.ringPoints(f, origin, axes, i, L * (this.mode === 'rotate' ? 1 : RING));
        let d = Infinity;
        for (let k = 1; k < pts.length; k++) if (pts[k].front && pts[k - 1].front) d = Math.min(d, segDistance(x, y, pts[k - 1].x, pts[k - 1].y, pts[k].x, pts[k].y));
        consider({ kind: 'ring', axis: i }, d + 0.5);
      }
    }
    return (best as { h: Handle; d: number } | null)?.h ?? null;
  }

  hover(f: GizmoFrame | null, x: number, y: number): boolean {
    const next = f && !this.drag ? this.hit(f, x, y) : this.hot;
    const changed = !sameHandle(next, this.hot) && !(next === null && this.hot === null);
    if (!this.drag) this.hot = next;
    return changed;
  }

  draw(ctx: CanvasRenderingContext2D, f: GizmoFrame, dpr: number): void {
    const fr = this.frameOf();
    if (!fr) return;
    const { origin, axes } = fr;
    const o = project(f, origin);
    if (!o.ok) return;
    const L = GIZMO_PX * this.unit(f, origin);
    const hot = this.drag?.handle ?? this.hot;
    const isHot = (h: Handle): boolean => sameHandle(h, hot);
    ctx.save();
    ctx.scale(dpr, dpr);
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    if (this.shows('ring')) {
      for (const i of [0, 1, 2] as const) {
        const pts = this.ringPoints(f, origin, axes, i, L * (this.mode === 'rotate' ? 1 : RING));
        const hotRing = isHot({ kind: 'ring', axis: i });
        for (const front of [false, true]) {
          ctx.beginPath();
          let pen = false;
          for (const p of pts) {
            if (p.front !== front) { pen = false; continue; }
            if (pen) ctx.lineTo(p.x, p.y); else ctx.moveTo(p.x, p.y);
            pen = true;
          }
          ctx.strokeStyle = hotRing ? HOT : AXIS_COLORS[i];
          ctx.globalAlpha = front ? 1 : 0.22;
          ctx.lineWidth = hotRing ? 3 : 2;
          ctx.stroke();
        }
      }
      ctx.globalAlpha = 1;
    }
    const order = ([0, 1, 2] as const).slice().sort((a, b) => dot(axes[a], f.m.back) - dot(axes[b], f.m.back));
    for (const i of order) {
      const color = AXIS_COLORS[i];
      if (this.shows('plane')) {
        const u = axes[(i + 1) % 3], v = axes[(i + 2) % 3];
        const q = [[PLANE_A, PLANE_A], [PLANE_B, PLANE_A], [PLANE_B, PLANE_B], [PLANE_A, PLANE_B]].map(([p, r]) => project(f, add(origin, add(scaled(u, p * L), scaled(v, r * L)))));
        ctx.beginPath();
        q.forEach((p, k) => (k ? ctx.lineTo(p.x, p.y) : ctx.moveTo(p.x, p.y)));
        ctx.closePath();
        ctx.fillStyle = isHot({ kind: 'plane', axis: i }) ? HOT : color;
        ctx.globalAlpha = isHot({ kind: 'plane', axis: i }) ? 0.55 : 0.3;
        ctx.fill();
        ctx.globalAlpha = 1;
      }
      if (this.shows('axis')) {
        const a = project(f, add(origin, scaled(axes[i], L * 0.18)));
        const b = project(f, add(origin, scaled(axes[i], L)));
        const c = isHot({ kind: 'axis', axis: i }) ? HOT : color;
        ctx.strokeStyle = c;
        ctx.fillStyle = c;
        ctx.lineWidth = isHot({ kind: 'axis', axis: i }) ? 3.5 : 2.5;
        ctx.beginPath(); ctx.moveTo(a.x, a.y); ctx.lineTo(b.x, b.y); ctx.stroke();
        const dx = b.x - a.x, dy = b.y - a.y, len = Math.hypot(dx, dy) || 1;
        const ux = dx / len, uy = dy / len;
        ctx.beginPath();
        ctx.moveTo(b.x + ux * 12, b.y + uy * 12);
        ctx.lineTo(b.x - uy * 5, b.y + ux * 5);
        ctx.lineTo(b.x + uy * 5, b.y - ux * 5);
        ctx.closePath();
        ctx.fill();
      }
      if (this.shows('scale')) {
        const s = project(f, add(origin, scaled(axes[i], L * (this.mode === 'scale' ? 1 : SCALE_AT))));
        const c = isHot({ kind: 'scale', axis: i }) ? HOT : color;
        if (this.mode === 'scale') {
          ctx.strokeStyle = c; ctx.lineWidth = 2.5;
          ctx.beginPath(); ctx.moveTo(o.x, o.y); ctx.lineTo(s.x, s.y); ctx.stroke();
        }
        ctx.fillStyle = c;
        ctx.fillRect(s.x - 5, s.y - 5, 10, 10);
      }
    }
    if (this.shows('center')) {
      ctx.beginPath();
      ctx.arc(o.x, o.y, 6, 0, Math.PI * 2);
      ctx.fillStyle = isHot({ kind: 'center' }) ? HOT : NEUTRAL;
      ctx.globalAlpha = 0.9;
      ctx.fill();
      ctx.globalAlpha = 1;
    }
    ctx.restore();
  }

  begin(f: GizmoFrame, handle: Handle, x: number, y: number): boolean {
    const fr = this.frameOf();
    if (!fr || !this.active) return false;
    const targets = this.all.length ? this.all : [this.active];
    const d: DragState = {
      handle, start: { x, y }, origin: fr.origin, axes: fr.axes, targets, startT: 0, startPoint: null, startAngle: 0,
      current: new Map(targets.map((tg) => [tg.id, tg.placement.world])), shown: fr.origin,
    };
    const ray = rayAt(f.m, (x / f.width) * 2 - 1, 1 - (y / f.height) * 2);
    if (handle.kind === 'axis') d.startT = this.axisParam(ray, fr.origin, fr.axes[handle.axis]);
    if (handle.kind === 'plane' || handle.kind === 'center') d.startPoint = this.planePoint(ray, fr.origin, handle.kind === 'plane' ? fr.axes[handle.axis] : f.m.back);
    const o = project(f, fr.origin);
    d.startAngle = Math.atan2(y - o.y, x - o.x);
    this.drag = d;
    this.hot = handle;
    return true;
  }

  move(f: GizmoFrame, x: number, y: number, m: Mods): Map<string, Mat4> | null {
    const d = this.drag;
    if (!d) return null;
    const L = GIZMO_PX * this.unit(f, d.origin);
    const step = Math.pow(10, Math.floor(Math.log10(Math.max(L, 1e-6))));
    const ray = rayAt(f.m, (x / f.width) * 2 - 1, 1 - (y / f.height) * 2);
    let delta: Mat4 | null = null;
    const h = d.handle;
    if (h.kind === 'axis') {
      let tv = this.axisParam(ray, d.origin, d.axes[h.axis]) - d.startT;
      if (m.mod) tv = snap(tv, step / 10);
      delta = translation(scaled(d.axes[h.axis], tv));
    } else if ((h.kind === 'plane' || (h.kind === 'center' && this.mode !== 'scale')) && d.startPoint) {
      const p = this.planePoint(ray, d.origin, h.kind === 'plane' ? d.axes[h.axis] : f.m.back);
      if (p) {
        let mv = sub(p, d.startPoint);
        if (m.mod) mv = [snap(mv[0], step / 10), snap(mv[1], step / 10), snap(mv[2], step / 10)];
        delta = translation(mv);
      }
    } else if (h.kind === 'ring') {
      const o = project(f, d.origin);
      let ang = Math.atan2(y - o.y, x - o.x) - d.startAngle;
      const facing = f.m.ortho ? f.m.back : normalize(sub(f.m.eye, d.origin));
      ang *= dot(d.axes[h.axis], facing) >= 0 ? -1 : 1;
      if (m.mod) ang = snap(ang, ROTATE_SNAP);
      delta = multiply(translation(d.origin), multiply(rotation(quatAxisAngle(d.axes[h.axis], ang)), translation(scaled(d.origin, -1))));
    } else if (h.kind === 'scale' || h.kind === 'center') {
      const o = project(f, d.origin);
      let factors: Vec3 = [1, 1, 1];
      if (h.kind === 'center') {
        let s = Math.hypot(x - o.x, y - o.y) / Math.max(Math.hypot(d.start.x - o.x, d.start.y - o.y), 4);
        if (m.mod) s = Math.max(SCALE_SNAP, snap(s, SCALE_SNAP));
        factors = [s, s, s];
      } else {
        const tip = project(f, add(d.origin, scaled(d.axes[h.axis], L)));
        const ax = tip.x - o.x, ay = tip.y - o.y;
        const len = Math.hypot(ax, ay) || 1;
        let s = 1 + ((x - d.start.x) * ax + (y - d.start.y) * ay) / (len * len);
        if (m.mod) s = snap(s, SCALE_SNAP);
        if (Math.abs(s) < 1e-3) s = 1e-3;
        factors[h.axis] = s;
      }
      const frameM = identity();
      for (let a = 0; a < 3; a++) { frameM[a * 4] = d.axes[a][0]; frameM[a * 4 + 1] = d.axes[a][1]; frameM[a * 4 + 2] = d.axes[a][2]; }
      const inv = invert(frameM) ?? identity();
      const sm = identity();
      sm[0] = factors[0]; sm[5] = factors[1]; sm[10] = factors[2];
      delta = multiply(translation(d.origin), multiply(frameM, multiply(sm, multiply(inv, translation(scaled(d.origin, -1))))));
    }
    if (!delta) return null;
    for (const tg of d.targets) d.current.set(tg.id, multiply(delta, tg.placement.world));
    d.shown = transformPoint(delta, d.origin);
    return d.current;
  }

  commands(): { id: string; transform: ReturnType<typeof trsArgs> }[] {
    const d = this.drag;
    if (!d) return [];
    const out: { id: string; transform: ReturnType<typeof trsArgs> }[] = [];
    for (const tg of d.targets) {
      const w = d.current.get(tg.id);
      const inv = invert(tg.placement.parentWorld);
      if (!w || !inv) continue;
      const local = decompose(multiply(inv, w));
      if (local.scale.some((s) => !Number.isFinite(s) || Math.abs(s) < 1e-6)) continue;
      out.push({ id: tg.id, transform: trsArgs(local) });
    }
    return out;
  }

  deltaFor(id: string): Mat4 | null {
    const d = this.drag;
    const tg = d?.targets.find((x) => x.id === id);
    const w = d?.current.get(id);
    const inv = tg ? invert(tg.placement.world) : null;
    return w && inv ? multiply(w, inv) : null;
  }

  targets(): GizmoTarget[] { return this.drag?.targets ?? []; }

  end(): void { this.drag = null; this.hot = null; }

  private axisParam(ray: { origin: Vec3; dir: Vec3 }, origin: Vec3, axis: Vec3): number {
    const w = sub(origin, ray.origin);
    const b = dot(axis, ray.dir);
    const denom = 1 - b * b;
    if (Math.abs(denom) < 1e-6) return 0;
    return (b * dot(ray.dir, w) - dot(axis, w)) / denom;
  }

  private planePoint(ray: { origin: Vec3; dir: Vec3 }, origin: Vec3, normal: Vec3): Vec3 | null {
    const denom = dot(ray.dir, normal);
    if (Math.abs(denom) < 1e-6) return null;
    const s = dot(sub(origin, ray.origin), normal) / denom;
    return add(ray.origin, scaled(ray.dir, s));
  }
}
