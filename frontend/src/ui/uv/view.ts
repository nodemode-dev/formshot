import { chartAt, cornerEdge, edgeKey, nearestCorner, type Layout } from './model';

export type Background = 'checker' | 'picture' | 'none';
export type DragKind = 'move' | 'rotate' | 'scale';
export interface DragState { kind: DragKind; translate: [number, number]; angle: number; scale: number; pivot: [number, number] }

interface ChartPaths { fill: Path2D; inner: Path2D; seam: Path2D; border: Path2D; heat: Path2D[] | null }

const RULER = 18;
const HANDLE = 7;
const ROTATE_GAP = 22;
const HEAT_BINS = 12;
const PICK_PX = 7;
const MIN_SCALE = 8;
const MAX_SCALE = 200000;
const NICE = [0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000];

function chartColour(id: number): string {
  const h = ((id * 0.618033988749) % 1) * 360;
  return `hsl(${h.toFixed(1)} 48% 62%)`;
}

export function heatColour(s: number): string {
  const stops: [number, [number, number, number]][] = [[1, [64, 132, 222]], [1.5, [236, 200, 72]], [2, [222, 64, 52]]];
  if (s <= 1) return 'rgb(64 132 222)';
  for (let i = 0; i < 2; i++) {
    const [a, ca] = stops[i], [b, cb] = stops[i + 1];
    if (s <= b) {
      const k = (s - a) / (b - a);
      return `rgb(${ca.map((c, j) => Math.round(c + (cb[j] - c) * k)).join(' ')})`;
    }
  }
  return 'rgb(222 64 52)';
}

function binOf(s: number): number {
  return Math.max(0, Math.min(HEAT_BINS - 1, Math.floor((s - 1) / (1.25 / HEAT_BINS))));
}

export class UvCanvas {
  readonly canvas: HTMLCanvasElement;
  private readonly ctx: CanvasRenderingContext2D;
  layout: Layout | null = null;
  selected = new Set<number>();
  heat = false;
  background: Background = 'checker';
  seamMode = false;
  edits = new Map<string, 'cut' | 'join'>();
  picture: HTMLImageElement | null = null;
  pictureFlip = false;
  onSelect: (() => void) | null = null;
  onDrag: ((d: DragState, done: boolean) => void) | null = null;
  onSeam: ((corner: number) => void) | null = null;
  private paths: ChartPaths[] = [];
  private cornersByEdge = new Map<string, number[]>();
  private scale = 300;
  private ox = 40;
  private oy = 340;
  private w = 1;
  private h = 1;
  private dpr = 1;
  private framed = false;
  private queued = false;
  private hover = -1;
  private drag: { mode: string; start: [number, number]; startUv: [number, number]; ox: number; oy: number; state: DragState | null; box: [number, number, number, number] | null; shift: boolean; moved: boolean; pointer: number } | null = null;
  private colours: Record<string, string> = {};
  private checker: CanvasPattern | null = null;
  private space = false;
  private held: DragState | null = null;

  constructor(readonly host: HTMLElement) {
    this.canvas = document.createElement('canvas');
    this.canvas.className = 'fsh-uv-canvas';
    this.canvas.tabIndex = 0;
    const ctx = this.canvas.getContext('2d');
    if (!ctx) throw new Error('no 2d canvas');
    this.ctx = ctx;
    host.appendChild(this.canvas);
    new ResizeObserver(() => this.resize()).observe(host);
    this.listen();
  }

  setLayout(l: Layout | null, keepSelection: boolean): void {
    const sameMesh = this.layout?.mesh === l?.mesh;
    this.layout = l;
    this.held = null;
    if (!keepSelection || !sameMesh) this.selected.clear();
    if (l) for (const c of [...this.selected]) if (c >= l.chartCount) this.selected.delete(c);
    this.build();
    if (!this.framed && l) this.frame();
    this.draw();
  }

  setPicture(img: HTMLImageElement | null, flip: boolean): void {
    this.picture = img;
    this.pictureFlip = flip;
    this.draw();
  }

  frame(): void {
    const l = this.layout;
    let lo = [0, 0], hi = [1, 1];
    if (l && l.chartCount) {
      for (let c = 0; c < l.chartCount; c++) {
        const b = l.bounds;
        lo = [Math.min(lo[0], b[4 * c]), Math.min(lo[1], b[4 * c + 1])];
        hi = [Math.max(hi[0], b[4 * c + 2]), Math.max(hi[1], b[4 * c + 3])];
      }
    }
    const pad = 20;
    const aw = Math.max(1, this.w - RULER - 2 * pad), ah = Math.max(1, this.h - RULER - 2 * pad);
    const s = Math.min(aw / (hi[0] - lo[0]), ah / (hi[1] - lo[1]));
    this.scale = Math.max(MIN_SCALE, Math.min(MAX_SCALE, s));
    this.ox = RULER + pad + (aw - (hi[0] - lo[0]) * this.scale) / 2 - lo[0] * this.scale;
    this.oy = RULER + pad + (ah + (hi[1] - lo[1]) * this.scale) / 2 + lo[1] * this.scale;
    this.framed = this.w > 1;
    this.draw();
  }

  selectAll(): void {
    if (!this.layout) return;
    for (let c = 0; c < this.layout.chartCount; c++) this.selected.add(c);
    this.onSelect?.();
    this.draw();
  }

  draw(): void {
    if (this.queued) return;
    this.queued = true;
    requestAnimationFrame(() => { this.queued = false; this.paint(); });
  }

  private resize(): void {
    const r = this.host.getBoundingClientRect();
    const dpr = window.devicePixelRatio || 1;
    const w = Math.max(1, Math.round(r.width)), h = Math.max(1, Math.round(r.height));
    if (w === this.w && h === this.h && dpr === this.dpr) return;
    this.w = w; this.h = h; this.dpr = dpr;
    this.canvas.width = Math.round(w * dpr);
    this.canvas.height = Math.round(h * dpr);
    this.canvas.style.width = `${w}px`;
    this.canvas.style.height = `${h}px`;
    this.readColours();
    if (!this.framed && this.layout) this.frame();
    else this.paint();
  }

  private readColours(): void {
    const cs = getComputedStyle(this.host);
    const v = (n: string, d: string): string => cs.getPropertyValue(n).trim() || d;
    this.colours = {
      bg: v('--canvas-bg', '#16181d'), ruler: v('--bg-secondary', '#1d2026'), line: v('--line-2', '#3a3f49'),
      text: v('--text-muted', '#9aa0ab'), faint: v('--text-faint', '#6b717c'), accent: v('--accent-color', '#f08a24'),
      ok: v('--ok', '#4cc38a'), warn: v('--warn', '#e5b94a'), seam: '#ff8c28', inner: 'rgba(20,22,28,0.55)', border: '#101216',
      check1: 'rgba(255,255,255,0.10)', check2: 'rgba(255,255,255,0.04)',
    };
    const tile = document.createElement('canvas');
    tile.width = 2; tile.height = 2;
    const t = tile.getContext('2d');
    if (t) {
      t.fillStyle = this.colours.check1; t.fillRect(0, 0, 1, 1); t.fillRect(1, 1, 1, 1);
      t.fillStyle = this.colours.check2; t.fillRect(1, 0, 1, 1); t.fillRect(0, 1, 1, 1);
      this.checker = this.ctx.createPattern(tile, 'repeat');
    }
  }

  private build(): void {
    this.paths = [];
    this.cornersByEdge.clear();
    const l = this.layout;
    if (!l || !l.uvs.length) return;
    const x = l.uvs, idx = l.indices;
    for (let c = 0; c < l.chartCount; c++) {
      const p: ChartPaths = { fill: new Path2D(), inner: new Path2D(), seam: new Path2D(), border: new Path2D(), heat: null };
      for (const t of l.chartTris[c]) {
        const a = idx[3 * t], b = idx[3 * t + 1], d = idx[3 * t + 2];
        p.fill.moveTo(x[2 * a], x[2 * a + 1]); p.fill.lineTo(x[2 * b], x[2 * b + 1]); p.fill.lineTo(x[2 * d], x[2 * d + 1]); p.fill.closePath();
        for (let k = 0; k < 3; k++) {
          const cn = 3 * t + k;
          const v0 = idx[cn], v1 = idx[3 * t + ((k + 1) % 3)];
          const kind = l.edges[cn];
          const path = kind === 1 ? p.seam : kind === 2 ? p.border : p.inner;
          path.moveTo(x[2 * v0], x[2 * v0 + 1]);
          path.lineTo(x[2 * v1], x[2 * v1 + 1]);
          const key = edgeKey(l.geo[v0], l.geo[v1]);
          const list = this.cornersByEdge.get(key);
          if (list) list.push(cn); else this.cornersByEdge.set(key, [cn]);
        }
      }
      this.paths.push(p);
    }
  }

  private heatPaths(c: number): Path2D[] {
    const p = this.paths[c];
    if (p.heat) return p.heat;
    const l = this.layout as Layout;
    const bins = Array.from({ length: HEAT_BINS }, () => new Path2D());
    const x = l.uvs, idx = l.indices;
    for (const t of l.chartTris[c]) {
      const a = idx[3 * t], b = idx[3 * t + 1], d = idx[3 * t + 2];
      const path = bins[binOf(l.stretch[t] ?? 1)];
      path.moveTo(x[2 * a], x[2 * a + 1]); path.lineTo(x[2 * b], x[2 * b + 1]); path.lineTo(x[2 * d], x[2 * d + 1]); path.closePath();
    }
    p.heat = bins;
    return bins;
  }

  toUv(px: number, py: number): [number, number] {
    return [(px - this.ox) / this.scale, (this.oy - py) / this.scale];
  }

  private toPx(u: number, v: number): [number, number] {
    return [this.ox + u * this.scale, this.oy - v * this.scale];
  }

  selectionBounds(): [number, number, number, number] | null {
    const l = this.layout;
    if (!l || !this.selected.size) return null;
    const b = [Infinity, Infinity, -Infinity, -Infinity];
    for (const c of this.selected) {
      b[0] = Math.min(b[0], l.bounds[4 * c]); b[1] = Math.min(b[1], l.bounds[4 * c + 1]);
      b[2] = Math.max(b[2], l.bounds[4 * c + 2]); b[3] = Math.max(b[3], l.bounds[4 * c + 3]);
    }
    return Number.isFinite(b[0]) ? [b[0], b[1], b[2], b[3]] : null;
  }

  private affine(d: DragState): [number, number, number, number, number, number] {
    const cs = Math.cos(d.angle) * d.scale, sn = Math.sin(d.angle) * d.scale;
    const [px, py] = d.pivot;
    return [cs, sn, -sn, cs, px - cs * px + sn * py + d.translate[0], py - sn * px - cs * py + d.translate[1]];
  }

  private paint(): void {
    const g = this.ctx, c = this.colours, dpr = this.dpr;
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
    g.fillStyle = c.bg;
    g.fillRect(0, 0, this.w, this.h);
    const s = this.scale;
    const base = (): void => g.setTransform(dpr * s, 0, 0, -dpr * s, dpr * this.ox, dpr * this.oy);
    base();
    if (this.background === 'picture' && this.picture?.complete && this.picture.naturalWidth) {
      g.save();
      if (this.pictureFlip) g.transform(1, 0, 0, -1, 0, 1);
      g.transform(1, 0, 0, -1, 0, 1);
      g.imageSmoothingEnabled = true;
      g.drawImage(this.picture, 0, 0, 1, 1);
      g.restore();
    } else if (this.background !== 'none' && this.checker) {
      g.save();
      g.imageSmoothingEnabled = false;
      g.scale(1 / 16, 1 / 16);
      g.fillStyle = this.checker;
      g.fillRect(0, 0, 16, 16);
      g.restore();
    }
    g.lineWidth = 1 / s;
    g.strokeStyle = c.line;
    g.beginPath();
    for (let i = 1; i < 8; i++) { g.moveTo(i / 8, 0); g.lineTo(i / 8, 1); g.moveTo(0, i / 8); g.lineTo(1, i / 8); }
    g.globalAlpha = 0.45;
    g.stroke();
    g.globalAlpha = 1;
    g.strokeRect(0, 0, 1, 1);
    const l = this.layout;
    const d = this.preview();
    if (l && this.paths.length) {
      for (const pass of [false, true]) {
        for (let k = 0; k < this.paths.length; k++) {
          const sel = this.selected.has(k);
          if (sel !== pass) continue;
          const p = this.paths[k];
          g.save();
          if (sel && d) g.transform(...this.affine(d));
          if (this.heat) {
            const bins = this.heatPaths(k);
            for (let b = 0; b < HEAT_BINS; b++) { g.fillStyle = heatColour(1 + (b + 0.5) * (1.25 / HEAT_BINS)); g.fill(bins[b]); }
          } else {
            g.globalAlpha = this.background === 'picture' ? 0.25 : 0.55;
            g.fillStyle = chartColour(k);
            g.fill(p.fill);
            g.globalAlpha = 1;
          }
          if (sel) { g.globalAlpha = 0.22; g.fillStyle = c.accent; g.fill(p.fill); g.globalAlpha = 1; }
          g.lineWidth = 0.75 / s; g.strokeStyle = c.inner; g.stroke(p.inner);
          g.lineWidth = 1.6 / s; g.strokeStyle = sel ? c.accent : c.seam; g.stroke(p.seam);
          g.strokeStyle = sel ? c.accent : c.border; g.stroke(p.border);
          g.restore();
        }
      }
      this.paintEdits();
    }
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
    this.paintSelection();
    if (this.drag?.box) {
      const [x0, y0, x1, y1] = this.drag.box;
      g.fillStyle = c.accent; g.globalAlpha = 0.12; g.fillRect(Math.min(x0, x1), Math.min(y0, y1), Math.abs(x1 - x0), Math.abs(y1 - y0));
      g.globalAlpha = 1; g.strokeStyle = c.accent; g.lineWidth = 1; g.strokeRect(Math.min(x0, x1) + 0.5, Math.min(y0, y1) + 0.5, Math.abs(x1 - x0), Math.abs(y1 - y0));
    }
    this.paintRulers();
  }

  private paintEdits(): void {
    const l = this.layout as Layout, g = this.ctx, s = this.scale;
    const segs = (keys: Iterable<string>, colour: string, dash: number[]): void => {
      const p = new Path2D();
      let any = false;
      for (const key of keys) {
        for (const cn of this.cornersByEdge.get(key) ?? []) {
          const n = cn % 3 === 2 ? cn - 2 : cn + 1;
          const a = l.indices[cn], b = l.indices[n];
          p.moveTo(l.uvs[2 * a], l.uvs[2 * a + 1]); p.lineTo(l.uvs[2 * b], l.uvs[2 * b + 1]);
          any = true;
        }
      }
      if (!any) return;
      g.setLineDash(dash.map((x) => x / s)); g.lineWidth = 2.4 / s; g.strokeStyle = colour; g.stroke(p); g.setLineDash([]);
    };
    const cuts: string[] = [], joins: string[] = [];
    for (const [k, v] of this.edits) (v === 'cut' ? cuts : joins).push(k);
    segs(cuts, this.colours.accent, [5, 3]);
    segs(joins, this.colours.ok, [2, 3]);
    if (this.seamMode && this.hover >= 0) {
      const [a, b] = cornerEdge(l, this.hover);
      segs([edgeKey(a, b)], this.colours.warn, []);
    }
  }

  private handles(): { box: [number, number, number, number]; corners: [number, number][]; rot: [number, number] } | null {
    const b = this.selectionBounds();
    if (!b) return null;
    let corners: [number, number][] = [[b[0], b[1]], [b[2], b[1]], [b[2], b[3]], [b[0], b[3]]];
    const d = this.preview();
    if (d) {
      const m = this.affine(d);
      corners = corners.map(([u, v]) => [m[0] * u + m[2] * v + m[4], m[1] * u + m[3] * v + m[5]]);
    }
    const px = corners.map(([u, v]) => this.toPx(u, v));
    const top: [number, number] = [(px[2][0] + px[3][0]) / 2, (px[2][1] + px[3][1]) / 2];
    const mid: [number, number] = [(px[0][0] + px[2][0]) / 2, (px[0][1] + px[2][1]) / 2];
    const dx = top[0] - mid[0], dy = top[1] - mid[1];
    const len = Math.hypot(dx, dy) || 1;
    return { box: [px[0][0], px[0][1], px[2][0], px[2][1]], corners: px, rot: [top[0] + (dx / len) * ROTATE_GAP, top[1] + (dy / len) * ROTATE_GAP] };
  }

  private paintSelection(): void {
    if (this.seamMode) return;
    const h = this.handles();
    if (!h) return;
    const g = this.ctx, c = this.colours;
    g.strokeStyle = c.accent; g.lineWidth = 1;
    g.setLineDash([4, 3]);
    g.beginPath();
    h.corners.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y)));
    g.closePath(); g.stroke(); g.setLineDash([]);
    const top: [number, number] = [(h.corners[2][0] + h.corners[3][0]) / 2, (h.corners[2][1] + h.corners[3][1]) / 2];
    g.beginPath(); g.moveTo(top[0], top[1]); g.lineTo(h.rot[0], h.rot[1]); g.stroke();
    g.fillStyle = c.bg;
    for (const [x, y] of h.corners) { g.fillRect(x - HANDLE / 2, y - HANDLE / 2, HANDLE, HANDLE); g.strokeRect(x - HANDLE / 2 + 0.5, y - HANDLE / 2 + 0.5, HANDLE - 1, HANDLE - 1); }
    g.beginPath(); g.arc(h.rot[0], h.rot[1], HANDLE / 2 + 1, 0, Math.PI * 2); g.fill(); g.stroke();
  }

  private paintRulers(): void {
    const g = this.ctx, c = this.colours;
    const l = this.layout;
    const mmPer = l && l.stats.mmPerUv > 0 ? l.stats.mmPerUv : 0;
    const unit = mmPer > 0 ? mmPer : 1;
    const pxPer = this.scale / unit;
    const step = NICE.find((n) => n * pxPer >= 64) ?? NICE[NICE.length - 1];
    g.fillStyle = c.ruler;
    g.fillRect(0, 0, this.w, RULER);
    g.fillRect(0, 0, RULER, this.h);
    g.strokeStyle = c.line; g.lineWidth = 1;
    g.beginPath(); g.moveTo(0, RULER - 0.5); g.lineTo(this.w, RULER - 0.5); g.moveTo(RULER - 0.5, 0); g.lineTo(RULER - 0.5, this.h); g.stroke();
    g.fillStyle = c.text; g.font = '10px system-ui, sans-serif'; g.textBaseline = 'middle';
    const fmt = (x: number): string => (Math.abs(x) < 1e-9 ? '0' : Number(x.toPrecision(6)).toString());
    const minor = step / 5;
    g.beginPath();
    const u0 = Math.floor(((RULER - this.ox) / this.scale) * unit / minor) * minor;
    for (let m = u0; this.ox + (m / unit) * this.scale < this.w; m += minor) {
      const x = Math.round(this.ox + (m / unit) * this.scale) + 0.5;
      if (x < RULER) continue;
      const major = Math.abs(m / step - Math.round(m / step)) < 1e-6;
      g.moveTo(x, major ? 2 : RULER - 5); g.lineTo(x, RULER);
      if (major) g.fillText(fmt(m), x + 3, 7);
    }
    const v0 = Math.floor(((this.oy - this.h) / this.scale) * unit / minor) * minor;
    g.save();
    for (let m = v0; this.oy - (m / unit) * this.scale > RULER; m += minor) {
      const y = Math.round(this.oy - (m / unit) * this.scale) + 0.5;
      if (y > this.h) continue;
      const major = Math.abs(m / step - Math.round(m / step)) < 1e-6;
      g.moveTo(major ? 2 : RULER - 5, y); g.lineTo(RULER, y);
      if (major) { g.save(); g.translate(7, y - 3); g.rotate(-Math.PI / 2); g.fillText(fmt(m), 0, 0); g.restore(); }
    }
    g.restore();
    g.stroke();
    g.fillStyle = c.ruler;
    g.fillRect(0, 0, RULER, RULER);
    g.fillStyle = c.faint;
    g.fillText(mmPer > 0 ? 'mm' : 'uv', 2, 9);
  }

  private hit(px: number, py: number): 'rotate' | 'scale' | null {
    if (this.seamMode) return null;
    const h = this.handles();
    if (!h) return null;
    if (Math.hypot(px - h.rot[0], py - h.rot[1]) <= HANDLE) return 'rotate';
    if (h.corners.some(([x, y]) => Math.abs(px - x) <= HANDLE && Math.abs(py - y) <= HANDLE)) return 'scale';
    return null;
  }

  private local(e: PointerEvent | WheelEvent | MouseEvent): [number, number] {
    const r = this.canvas.getBoundingClientRect();
    return [e.clientX - r.left, e.clientY - r.top];
  }

  private listen(): void {
    const cv = this.canvas;
    cv.addEventListener('contextmenu', (e) => e.preventDefault());
    cv.addEventListener('wheel', (e) => {
      e.preventDefault();
      const [x, y] = this.local(e);
      const [u, v] = this.toUv(x, y);
      const f = Math.exp(-e.deltaY * (e.deltaMode === 1 ? 0.05 : 0.0015));
      this.scale = Math.max(MIN_SCALE, Math.min(MAX_SCALE, this.scale * f));
      this.ox = x - u * this.scale;
      this.oy = y + v * this.scale;
      this.draw();
    }, { passive: false });
    cv.addEventListener('keydown', (e) => { if (e.key === ' ') { this.space = true; e.preventDefault(); } });
    cv.addEventListener('keyup', (e) => { if (e.key === ' ') this.space = false; });
    cv.addEventListener('dblclick', () => this.frame());
    cv.addEventListener('pointerdown', (e) => this.down(e));
    cv.addEventListener('pointermove', (e) => this.move(e));
    cv.addEventListener('pointerup', (e) => this.up(e));
    cv.addEventListener('pointercancel', (e) => this.up(e));
  }

  private down(e: PointerEvent): void {
    this.canvas.focus({ preventScroll: true });
    const [x, y] = this.local(e);
    const uv = this.toUv(x, y);
    const base = { start: [x, y] as [number, number], startUv: uv, ox: this.ox, oy: this.oy, state: null, box: null, shift: e.shiftKey, moved: false, pointer: e.pointerId };
    this.canvas.setPointerCapture(e.pointerId);
    if (e.button === 1 || e.button === 2 || (e.button === 0 && (this.space || e.altKey))) {
      this.drag = { ...base, mode: 'pan' };
      return;
    }
    if (e.button !== 0) return;
    const l = this.layout;
    if (!l || !l.uvs.length) { this.drag = { ...base, mode: 'pan' }; return; }
    if (this.seamMode) {
      const c = nearestCorner(l, uv[0], uv[1], PICK_PX / this.scale);
      if (c >= 0) this.onSeam?.(c);
      this.drag = null;
      return;
    }
    const handle = this.hit(x, y);
    if (handle) { this.drag = { ...base, mode: handle }; return; }
    const chart = chartAt(l, uv[0], uv[1]);
    if (chart >= 0) {
      if (e.shiftKey && this.selected.has(chart)) {
        this.selected.delete(chart);
        this.onSelect?.();
        this.draw();
        this.drag = null;
        return;
      }
      if (!this.selected.has(chart)) {
        if (!e.shiftKey) this.selected.clear();
        this.selected.add(chart);
        this.onSelect?.();
        this.draw();
      }
      this.drag = { ...base, mode: 'move' };
      return;
    }
    this.drag = { ...base, mode: 'box', box: [x, y, x, y] };
  }

  private move(e: PointerEvent): void {
    const [x, y] = this.local(e);
    const d = this.drag;
    if (!d || d.pointer !== e.pointerId) {
      if (this.seamMode && this.layout?.uvs.length) {
        const [u, v] = this.toUv(x, y);
        const c = nearestCorner(this.layout, u, v, PICK_PX / this.scale);
        if (c !== this.hover) { this.hover = c; this.draw(); }
      }
      if (!this.seamMode) {
        const h = this.hit(x, y);
        const cursor = h === 'rotate' ? 'grab' : h === 'scale' ? 'nwse-resize' : '';
        if (this.canvas.style.cursor !== cursor) this.canvas.style.cursor = cursor;
      }
      return;
    }
    if (!d.moved && Math.hypot(x - d.start[0], y - d.start[1]) < 3) return;
    d.moved = true;
    if (d.mode === 'pan') {
      this.ox = d.ox + x - d.start[0];
      this.oy = d.oy + y - d.start[1];
      this.draw();
      return;
    }
    if (d.mode === 'box') {
      d.box = [d.start[0], d.start[1], x, y];
      this.draw();
      return;
    }
    const uv = this.toUv(x, y);
    const b = this.selectionBounds();
    if (!b) return;
    const pivot: [number, number] = [(b[0] + b[2]) / 2, (b[1] + b[3]) / 2];
    const st: DragState = { kind: d.mode as DragKind, translate: [0, 0], angle: 0, scale: 1, pivot };
    if (d.mode === 'move') {
      st.translate = [uv[0] - d.startUv[0], uv[1] - d.startUv[1]];
    } else if (d.mode === 'rotate') {
      let a = Math.atan2(uv[1] - pivot[1], uv[0] - pivot[0]) - Math.atan2(d.startUv[1] - pivot[1], d.startUv[0] - pivot[0]);
      if (e.shiftKey) a = Math.round(a / (Math.PI / 12)) * (Math.PI / 12);
      st.angle = a;
    } else {
      const r0 = Math.hypot(d.startUv[0] - pivot[0], d.startUv[1] - pivot[1]);
      const r1 = Math.hypot(uv[0] - pivot[0], uv[1] - pivot[1]);
      st.scale = r0 > 0 ? Math.max(0.01, r1 / r0) : 1;
    }
    d.state = st;
    this.onDrag?.(st, false);
    this.draw();
  }

  private up(e: PointerEvent): void {
    const d = this.drag;
    if (!d || d.pointer !== e.pointerId) return;
    this.drag = null;
    if (this.canvas.hasPointerCapture(e.pointerId)) this.canvas.releasePointerCapture(e.pointerId);
    if (d.mode === 'box') {
      const l = this.layout;
      if (!d.moved) {
        if (!d.shift && this.selected.size) { this.selected.clear(); this.onSelect?.(); }
      } else if (l && d.box) {
        const [a, b] = [this.toUv(d.box[0], d.box[1]), this.toUv(d.box[2], d.box[3])];
        const lo = [Math.min(a[0], b[0]), Math.min(a[1], b[1])], hi = [Math.max(a[0], b[0]), Math.max(a[1], b[1])];
        if (!d.shift) this.selected.clear();
        for (let c = 0; c < l.chartCount; c++) {
          const bb = l.bounds;
          if (bb[4 * c] <= hi[0] && bb[4 * c + 2] >= lo[0] && bb[4 * c + 1] <= hi[1] && bb[4 * c + 3] >= lo[1]) this.selected.add(c);
        }
        this.onSelect?.();
      }
    } else if (d.state) {
      this.held = d.state;
      this.onDrag?.(d.state, true);
    }
    this.draw();
  }

  dropPreview(): void {
    if (!this.held) return;
    this.held = null;
    this.draw();
  }

  private preview(): DragState | null {
    return this.drag?.state ?? this.held;
  }
}
