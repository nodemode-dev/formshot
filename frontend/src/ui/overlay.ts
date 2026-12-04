import type { ViewState } from './view-state';

const LINE = 'rgba(255, 255, 255, 0.55)';
const SHADOW = 'rgba(0, 0, 0, 0.35)';
const ACTION_SAFE = 0.9;
const TITLE_SAFE = 0.8;

export class Overlay {
  private readonly ctx: CanvasRenderingContext2D | null;
  width = 0;
  height = 0;
  dpr = 1;
  private frame = 0;
  private readonly painters: ((ctx: CanvasRenderingContext2D) => void)[] = [];

  constructor(readonly canvas: HTMLCanvasElement, private readonly view: ViewState) {
    this.ctx = canvas.getContext('2d');
  }

  add(painter: (ctx: CanvasRenderingContext2D) => void): void { this.painters.push(painter); }

  setSize(width: number, height: number, dpr: number): void {
    if (width === this.width && height === this.height && dpr === this.dpr) return;
    this.width = width;
    this.height = height;
    this.dpr = dpr;
    this.canvas.width = Math.max(1, Math.round(width * dpr));
    this.canvas.height = Math.max(1, Math.round(height * dpr));
    this.invalidate();
  }

  invalidate(): void {
    if (this.frame) return;
    this.frame = requestAnimationFrame(() => { this.frame = 0; this.paint(); });
  }

  paint(): void {
    const ctx = this.ctx;
    if (!ctx) return;
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, this.canvas.width, this.canvas.height);
    this.guides(ctx);
    for (const p of this.painters) p(ctx);
    paintLayers(ctx, this);
  }

  private guides(ctx: CanvasRenderingContext2D): void {
    const w = this.width, h = this.height;
    if (w <= 0 || h <= 0) return;
    const lines: [number, number, number, number][] = [];
    if (this.view.guide('thirds')) {
      for (const k of [1 / 3, 2 / 3]) { lines.push([w * k, 0, w * k, h]); lines.push([0, h * k, w, h * k]); }
    }
    if (this.view.guide('center')) {
      lines.push([w / 2, 0, w / 2, h]);
      lines.push([0, h / 2, w, h / 2]);
    }
    const rects: [number, number, number, number, number[]][] = [];
    if (this.view.guide('safe')) {
      for (const [k, dash] of [[ACTION_SAFE, []], [TITLE_SAFE, [6, 4]]] as const) {
        rects.push([w * (1 - k) / 2, h * (1 - k) / 2, w * k, h * k, [...dash]]);
      }
    }
    if (!lines.length && !rects.length) return;
    ctx.save();
    ctx.scale(this.dpr, this.dpr);
    for (const [color, offset, width] of [[SHADOW, 1, 2], [LINE, 0, 1]] as const) {
      ctx.strokeStyle = color;
      ctx.lineWidth = width;
      ctx.setLineDash([]);
      ctx.beginPath();
      for (const [x0, y0, x1, y1] of lines) { ctx.moveTo(Math.round(x0) + 0.5 + offset, Math.round(y0) + 0.5 + offset); ctx.lineTo(Math.round(x1) + 0.5 + offset, Math.round(y1) + 0.5 + offset); }
      ctx.stroke();
      for (const [x, y, rw, rh, dash] of rects) {
        ctx.setLineDash(dash);
        ctx.strokeRect(Math.round(x) + 0.5 + offset, Math.round(y) + 0.5 + offset, Math.round(rw), Math.round(rh));
      }
    }
    ctx.restore();
  }
}

export type OverlayLayer = (ctx: CanvasRenderingContext2D, overlay: Overlay) => void;

const layers = new Set<OverlayLayer>();
const painted = new Set<Overlay>();

function paintLayers(ctx: CanvasRenderingContext2D, overlay: Overlay): void {
  painted.add(overlay);
  for (const layer of layers) {
    ctx.save();
    try { layer(ctx, overlay); } finally { ctx.restore(); }
  }
}

export function addOverlayLayer(layer: OverlayLayer): () => void {
  layers.add(layer);
  invalidateOverlays();
  return () => { layers.delete(layer); invalidateOverlays(); };
}

export function invalidateOverlays(): void {
  for (const o of painted) o.invalidate();
}
