import { transformPoint } from '../../engine/raster/math';
import { cameraMatrices } from '../../engine/raster/renderer';
import type { Vec3 } from '../../engine/types';
import type { Overlay } from '../overlay';
import type { ViewCamera } from '../view-camera';
import type { Point } from '../viewport-input';
import type { MeasureItem, ToolMode } from './model';

const LINE = 'rgba(255, 255, 255, 0.92)';
const HALO = 'rgba(0, 0, 0, 0.55)';
const PLATE = 'rgba(18, 18, 20, 0.84)';
const INK = '#f4f4f5';
const BOX_DASH = [5, 4];
const TICK = 6;
const NEAR = 1e-4;

export interface MeasureScene {
  items: readonly MeasureItem[];
  pending: readonly Vec3[];
  hover: Point | null;
  mode: ToolMode | null;
  highlight: string | null;
  accent: string;
}

type Screen = [number, number];

interface Projector {
  point(p: Vec3): Screen | null;
  segment(a: Vec3, b: Vec3): [Screen, Screen] | null;
  depth(p: Vec3): number;
}

function projector(cam: ViewCamera, w: number, h: number): Projector {
  const aspect = w / Math.max(h, 1);
  const m = cameraMatrices(cam.raster(), aspect, null);
  const toScreen = (v: Vec3): Screen => {
    let x: number, y: number;
    if (m.ortho) { x = v[0] / (m.orthoHalfH * aspect); y = v[1] / m.orthoHalfH; } else {
      const z = Math.max(-v[2], NEAR);
      x = v[0] / (z * m.tanX);
      y = v[1] / (z * m.tanY);
    }
    return [(x + 1) * 0.5 * w, (1 - y) * 0.5 * h];
  };
  const inFront = (v: Vec3): boolean => m.ortho || -v[2] > NEAR;
  return {
    point(p) { const v = transformPoint(m.view, p); return inFront(v) ? toScreen(v) : null; },
    depth(p) { return -transformPoint(m.view, p)[2]; },
    segment(a, b) {
      let va = transformPoint(m.view, a), vb = transformPoint(m.view, b);
      const fa = inFront(va), fb = inFront(vb);
      if (!fa && !fb) return null;
      if (!fa || !fb) {
        const t = (-NEAR - va[2]) / (vb[2] - va[2]);
        const c: Vec3 = [va[0] + (vb[0] - va[0]) * t, va[1] + (vb[1] - va[1]) * t, -NEAR * 1.0001];
        if (!fa) va = c; else vb = c;
      }
      return [toScreen(va), toScreen(vb)];
    },
  };
}

function stroke(ctx: CanvasRenderingContext2D, segs: [Screen, Screen][], colour: string, width: number, dash: number[] = []): void {
  if (!segs.length) return;
  ctx.setLineDash(dash);
  for (const [c, wd] of [[HALO, width + 2], [colour, width]] as const) {
    ctx.strokeStyle = c;
    ctx.lineWidth = wd;
    ctx.beginPath();
    for (const [a, b] of segs) { ctx.moveTo(a[0], a[1]); ctx.lineTo(b[0], b[1]); }
    ctx.stroke();
  }
  ctx.setLineDash([]);
}

function ticks(a: Screen, b: Screen): [Screen, Screen][] {
  const dx = b[0] - a[0], dy = b[1] - a[1];
  const len = Math.hypot(dx, dy) || 1;
  const nx = (-dy / len) * TICK, ny = (dx / len) * TICK;
  return [a, b].map((e): [Screen, Screen] => [[e[0] - nx, e[1] - ny], [e[0] + nx, e[1] + ny]]);
}

interface Plate { text: string; at: Screen; accent: string | null }

const plates: Plate[] = [];

function label(_ctx: CanvasRenderingContext2D, text: string, at: Screen, accent: string | null): void {
  if (text) plates.push({ text, at, accent });
}

function flushLabels(ctx: CanvasRenderingContext2D): void {
  const placed: [number, number, number, number][] = [];
  ctx.font = '600 11px system-ui, -apple-system, "Segoe UI", sans-serif';
  const lit = plates.filter((p) => p.accent);
  const order = [...plates.filter((p) => !p.accent), ...lit];
  plates.length = 0;
  for (const p of order) {
    const w = Math.ceil(ctx.measureText(p.text).width) + 12;
    let cy = p.at[1];
    for (let i = 0; i < 6; i++) {
      const hit = placed.find((r) => Math.abs(p.at[0] - r[0]) < (w + r[2]) / 2 && Math.abs(cy - r[1]) < 20);
      if (!hit) break;
      cy = hit[1] + 21;
    }
    placed.push([p.at[0], cy, w, 18]);
    drawLabel(ctx, p.text, [p.at[0], cy], w, p.accent);
  }
}

function drawLabel(ctx: CanvasRenderingContext2D, text: string, at: Screen, w: number, accent: string | null): void {
  const h = 18;
  const x = Math.round(at[0] - w / 2), y = Math.round(at[1] - h / 2);
  ctx.fillStyle = PLATE;
  ctx.beginPath();
  ctx.roundRect(x, y, w, h, 4);
  ctx.fill();
  if (accent) { ctx.strokeStyle = accent; ctx.lineWidth = 1; ctx.stroke(); }
  ctx.fillStyle = INK;
  ctx.textBaseline = 'middle';
  ctx.textAlign = 'center';
  ctx.fillText(text, at[0], y + h / 2 + 0.5);
}

function dot(ctx: CanvasRenderingContext2D, p: Screen, colour: string): void {
  ctx.fillStyle = HALO;
  ctx.beginPath();
  ctx.arc(p[0], p[1], 5, 0, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = colour;
  ctx.beginPath();
  ctx.arc(p[0], p[1], 3.5, 0, Math.PI * 2);
  ctx.fill();
}

const mid = (a: Screen, b: Screen): Screen => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];

function arcSegments(v: Screen, a: Screen, b: Screen): { segs: [Screen, Screen][]; at: Screen } {
  const la = Math.hypot(a[0] - v[0], a[1] - v[1]), lb = Math.hypot(b[0] - v[0], b[1] - v[1]);
  const r = Math.min(56, Math.max(12, 0.3 * Math.min(la, lb)));
  const t0 = Math.atan2(a[1] - v[1], a[0] - v[0]);
  let t1 = Math.atan2(b[1] - v[1], b[0] - v[0]);
  while (t1 - t0 > Math.PI) t1 -= Math.PI * 2;
  while (t0 - t1 > Math.PI) t1 += Math.PI * 2;
  const n = Math.max(4, Math.ceil(Math.abs(t1 - t0) * r / 4));
  const at = (t: number): Screen => [v[0] + r * Math.cos(t), v[1] + r * Math.sin(t)];
  const segs: [Screen, Screen][] = [];
  for (let i = 0; i < n; i++) segs.push([at(t0 + (t1 - t0) * i / n), at(t0 + (t1 - t0) * (i + 1) / n)]);
  const m = (t0 + t1) / 2;
  return { segs, at: [v[0] + (r + 16) * Math.cos(m), v[1] + (r + 16) * Math.sin(m)] };
}

function paintItem(ctx: CanvasRenderingContext2D, pr: Projector, it: MeasureItem, accent: string, lit: boolean): void {
  const colour = lit ? accent : LINE;
  const ring = lit ? accent : null;
  const pts = it.points;
  if (it.kind === 'distance' && pts.length === 2) {
    const s = pr.segment(pts[0], pts[1]);
    if (!s) return;
    stroke(ctx, [s, ...ticks(s[0], s[1])], colour, 1.5);
    if (!it.labelHidden) label(ctx, it.text, mid(s[0], s[1]), ring);
    return;
  }
  if (it.kind === 'angle' && pts.length === 3) {
    const v = pr.point(pts[0]), a = pr.point(pts[1]), b = pr.point(pts[2]);
    if (!v || !a || !b) return;
    const arc = arcSegments(v, a, b);
    stroke(ctx, [[v, a], [v, b], ...arc.segs], colour, 1.5);
    if (!it.labelHidden) label(ctx, it.text, arc.at, ring);
    return;
  }
  if (it.kind === 'size' && pts.length === 8) {
    const segs: [Screen, Screen][] = [];
    const best: (Screen | null)[] = [null, null, null];
    for (let axis = 0; axis < 3; axis++) {
      let near = -Infinity;
      for (let c = 0; c < 8; c++) {
        if (c & (1 << axis)) continue;
        const s = pr.segment(pts[c], pts[c | (1 << axis)]);
        if (!s) continue;
        segs.push(s);
        const d = -(pr.depth(pts[c]) + pr.depth(pts[c | (1 << axis)]));
        if (d > near) { near = d; best[axis] = mid(s[0], s[1]); }
      }
    }
    stroke(ctx, segs, colour, 1, BOX_DASH);
    if (it.labelHidden || !it.size) return;
    const texts = [it.size.width, it.size.height, it.size.depth];
    best.forEach((at, i) => { if (at) label(ctx, texts[i], at, ring); });
  }
}

export function paintMeasurements(ctx: CanvasRenderingContext2D, overlay: Overlay, cam: ViewCamera, scene: MeasureScene): void {
  const w = overlay.width, h = overlay.height;
  if (w <= 0 || h <= 0) return;
  ctx.scale(overlay.dpr, overlay.dpr);
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  const pr = projector(cam, w, h);
  for (const it of scene.items) {
    if (!it.visible || it.id === scene.highlight) continue;
    paintItem(ctx, pr, it, scene.accent, false);
  }
  const lit = scene.items.find((it) => it.id === scene.highlight && it.visible);
  if (lit) paintItem(ctx, pr, lit, scene.accent, true);
  flushLabels(ctx);
  if (!scene.mode) return;
  const pend = scene.pending.map((p) => pr.point(p)).filter((p): p is Screen => p !== null);
  const segs: [Screen, Screen][] = [];
  if (scene.mode === 'angle' && pend.length >= 2) segs.push([pend[0], pend[1]]);
  const last = scene.mode === 'angle' ? pend[0] : pend[pend.length - 1];
  if (last && scene.hover) segs.push([last, [scene.hover.x, scene.hover.y]]);
  stroke(ctx, segs, scene.accent, 1.5, [4, 3]);
  for (const p of pend) dot(ctx, p, scene.accent);
}