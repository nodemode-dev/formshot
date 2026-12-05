import type { SceneSummary } from '../../engine/types';
import type { Workspace } from '../context';
import type { Mods } from '../navigation';
import { addOverlayLayer, invalidateOverlays, type Overlay } from '../overlay';
import { addViewportGrab, type Point, type ViewportSession } from '../viewport-input';
import { attachImageDrop } from './drop';
import { labelDrag, labelFocus, labelLive, type LabelFocus } from './focus';
import {
  footprintOf, frameOf, gripAt, metresPerPixel, partsWearing, planeCoords, planePoint, slideTo, snapOrigin, toObject, viewOf,
  type Footprint, type Grip, type Part, type Screen, type View,
} from './footprint';
import type { LabelView, Vec3 } from './model';

const SET = 'material.label_set';
const PICK = 'view.pick';
const BOUNDS = 'view.bounds';
const BARRIER = 'history.barrier';
const UNDO = 'history.undo';
const INTERACTION = 'render.interaction';
const SNAP_PX = 10;
const SNAP_ANGLE = Math.PI / 12;
const MIN_SIZE = 1e-4;
const HALO = 'rgba(0, 0, 0, 0.55)';
const KNOB = '#f4f4f5';

interface Start { origin: Vec3; normal: Vec3; up: Vec3; size: [number, number]; rotation: number }

interface Drag {
  grip: Grip;
  focus: LabelFocus;
  label: LabelView;
  part: Part;
  start: Start;
  at: Point;
  mods: Mods;
  offset: Screen;
  grab: [number, number] | null;
  centre: Vec3 | null;
  ending: boolean;
  cancelled: boolean;
  applied: number;
}

interface Job { args: Record<string, unknown>; drag: Drag }

const cloneStart = (l: LabelView): Start => ({ origin: [...l.origin], normal: [...l.normal], up: [...l.up], size: [l.size[0], l.size[1]], rotation: l.rotation });

function cursorFor(g: Grip, fp: Footprint): string {
  if (g.kind === 'slide') return 'move';
  if (g.kind === 'rotate') return 'grab';
  const c = fp.corners[g.corner];
  const deg = ((Math.atan2(c[1] - fp.centre[1], c[0] - fp.centre[0]) * 180) / Math.PI + 180) % 180;
  return deg < 22.5 || deg >= 157.5 ? 'ew-resize' : deg < 67.5 ? 'nwse-resize' : deg < 112.5 ? 'ns-resize' : 'nesw-resize';
}

class LabelTool {
  private readonly ws: Workspace;
  private drag: Drag | null = null;
  private chain: Promise<unknown> = Promise.resolve();
  private pending: Job | null = null;
  private sending = false;
  private picking: Promise<void> | null = null;
  private wantPick = false;
  private pickQueued = false;
  private accent = '#f97316';
  private cursor = '';
  private hot: { node: string; grip: string } | null = null;
  private cache: { summary: SceneSummary | null; material: string; parts: Part[] } | null = null;

  constructor(private readonly s: ViewportSession) {
    this.ws = s.camera.ws;
    addOverlayLayer((ctx, overlay) => this.paint(ctx, overlay));
    addViewportGrab({ hit: (p, m) => this.hit(p, m), move: (p, m) => this.move(p, m), end: (c) => this.end(c) });
    s.target.addEventListener('pointermove', (e) => { if (!this.drag && e.buttons === 0) this.hover(this.local(e)); });
    s.target.addEventListener('pointerleave', () => { if (!this.drag) this.hover(null); });
    window.addEventListener('keydown', (e) => this.key(e), true);
    window.addEventListener('keyup', (e) => this.key(e), true);
    this.ws.client.onSummary(() => { if (labelFocus()) invalidateOverlays(); });
    attachImageDrop(s);
    this.readAccent();
  }

  private readAccent(): void {
    const v = getComputedStyle(this.s.target).getPropertyValue('--accent-color').trim();
    if (v) this.accent = v;
  }

  private local(e: { clientX: number; clientY: number }): Point {
    const r = this.s.frame();
    return { x: e.clientX - r.left, y: e.clientY - r.top };
  }

  private view(): View | null {
    const r = this.s.frame();
    return viewOf(this.s.camera, r.width, r.height);
  }

  private parts(material: string): Part[] {
    const summary = this.ws.client.summary;
    if (!this.cache || this.cache.summary !== summary || this.cache.material !== material) {
      this.cache = { summary, material, parts: partsWearing(summary, material) };
    }
    return this.cache.parts;
  }

  private footprints(v: View, f: LabelFocus): Footprint[] {
    const out: Footprint[] = [];
    for (const part of this.parts(f.material)) {
      const fp = footprintOf(v, part, f.label);
      if (fp) out.push(fp);
    }
    return out;
  }

  private usable(f: LabelFocus): boolean {
    return f.editable && this.ws.canRun(SET) && !this.s.target.parentElement?.hasAttribute('data-measuring');
  }

  private gripUnder(p: Point): { fp: Footprint; grip: Grip; f: LabelFocus; v: View } | null {
    const f = labelFocus();
    const v = this.view();
    if (!f || !v || !this.usable(f)) return null;
    const fps = this.footprints(v, f);
    for (const pass of ['handle', 'body'] as const) {
      for (const fp of fps) {
        const grip = gripAt(fp, p.x, p.y);
        if (!grip || (pass === 'handle') === (grip.kind === 'slide')) continue;
        if (grip.kind === 'slide' && !this.ws.canRun(PICK)) continue;
        return { fp, grip, f, v };
      }
    }
    return null;
  }

  private setCursor(c: string): void {
    if (c === this.cursor) return;
    this.cursor = c;
    this.s.target.style.cursor = c;
  }

  private hover(p: Point | null): void {
    const under = p ? this.gripUnder(p) : null;
    this.setCursor(under ? cursorFor(under.grip, under.fp) : '');
    const hot = under && under.grip.kind !== 'slide' ? { node: under.fp.part.node, grip: under.grip.kind === 'scale' ? `c${under.grip.corner}` : 'r' } : null;
    if (hot?.node !== this.hot?.node || hot?.grip !== this.hot?.grip) {
      this.hot = hot;
      invalidateOverlays();
    }
  }

  private hit(p: Point, m: Mods): boolean {
    if (this.drag) return false;
    const under = this.gripUnder(p);
    if (!under) return false;
    const { fp, grip, f, v } = under;
    const l = f.label;
    const fr = frameOf(l);
    if (!fr) return false;
    let grab: [number, number] | null = null;
    if (grip.kind !== 'slide') {
      const q = planePoint(v, fp.part, [p.x, p.y], l.origin, fr.normal);
      if (q) grab = grip.kind === 'scale' ? planeCoords(q, l.origin, fr.right, fr.up) : planeCoords(q, l.origin, fr.right0, fr.up0);
      if (!grab) return false;
    }
    this.readAccent();
    const d: Drag = {
      grip, focus: f, label: l, part: fp.part, start: cloneStart(l), at: p, mods: m,
      offset: [p.x - fp.centre[0], p.y - fp.centre[1]], grab, centre: null, ending: false, cancelled: false, applied: 0,
    };
    this.drag = d;
    labelDrag(true);
    this.setCursor(grip.kind === 'slide' ? 'move' : grip.kind === 'rotate' ? 'grabbing' : this.cursor);
    this.enqueue(() => this.quiet(BARRIER, {}));
    this.enqueue(() => this.quiet(INTERACTION, { active: true }));
    if (grip.kind === 'slide') this.fetchCentre(d, fp.part);
    return true;
  }

  private move(p: Point, m: Mods): void {
    const d = this.drag;
    if (!d || d.ending) return;
    d.at = p;
    d.mods = m;
    this.update(d);
  }

  private key(e: KeyboardEvent): void {
    const d = this.drag;
    if (!d || d.ending) return;
    if (e.type === 'keydown' && e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      d.cancelled = true;
      void this.finish(d);
      return;
    }
    if (e.key !== 'Control' && e.key !== 'Meta' && e.key !== 'Shift') return;
    d.mods = { alt: e.altKey, shift: e.shiftKey, mod: e.ctrlKey || e.metaKey };
    this.update(d);
  }

  private end(cancelled: boolean): void {
    const d = this.drag;
    if (!d || d.ending) return;
    d.cancelled = cancelled;
    void this.finish(d);
  }

  private update(d: Drag): void {
    if (d.grip.kind === 'slide') { this.wantPick = true; this.schedulePick(); return; }
    const v = this.view();
    const l = d.label;
    const fr = frameOf(l);
    if (!v || !fr || !d.grab) return;
    const q = planePoint(v, d.part, [d.at.x, d.at.y], l.origin, fr.normal);
    if (!q) return;
    const [x0, y0] = d.grab;
    if (d.grip.kind === 'scale') {
      const [x, y] = planeCoords(q, l.origin, fr.right, fr.up);
      const [w0, h0] = d.start.size;
      let w: number, h: number;
      if (d.mods.shift) {
        const k = Math.abs((x * x0 + y * y0) / Math.max(x0 * x0 + y0 * y0, 1e-12));
        w = w0 * k;
        if (d.mods.mod) w = Math.max(0.001, Math.round(w * 1000) / 1000);
        h = (w * h0) / w0;
      } else {
        w = Math.abs(x0) > 1e-9 ? w0 * Math.abs(x / x0) : w0;
        h = Math.abs(y0) > 1e-9 ? h0 * Math.abs(y / y0) : h0;
        if (d.mods.mod) { w = Math.max(0.001, Math.round(w * 1000) / 1000); h = Math.max(0.001, Math.round(h * 1000) / 1000); }
      }
      this.apply(d, { size: [+Math.max(MIN_SIZE, w).toFixed(6), +Math.max(MIN_SIZE, h).toFixed(6)] });
      return;
    }
    const [x, y] = planeCoords(q, l.origin, fr.right0, fr.up0);
    if (Math.hypot(x, y) < 1e-9) return;
    let rot = d.start.rotation + Math.atan2(y, x) - Math.atan2(y0, x0);
    rot = Math.atan2(Math.sin(rot), Math.cos(rot));
    if (d.mods.mod) rot = Math.round(rot / SNAP_ANGLE) * SNAP_ANGLE;
    this.apply(d, { rotation: +rot.toFixed(6) });
  }

  private apply(d: Drag, patch: Partial<Start>): void {
    if (d.cancelled) return;
    Object.assign(d.label, patch);
    const args = { key: d.focus.material, id: d.label.id, label: { ...((this.pending?.args.label as Record<string, unknown> | undefined) ?? {}), ...patch } };
    this.pending = { args, drag: d };
    labelLive();
    this.pump();
  }

  private pump(): void {
    if (this.sending || !this.pending) return;
    const job = this.pending;
    this.pending = null;
    this.sending = true;
    this.enqueue(async () => {
      try {
        await this.ws.client.dispatch(SET, job.args);
        job.drag.applied++;
      } catch (err) {
        this.ws.client.message(err instanceof Error ? err.message : String(err), 'error');
      }
      this.sending = false;
      this.pump();
    });
  }

  private schedulePick(): void {
    if (this.pickQueued) return;
    this.pickQueued = true;
    requestAnimationFrame(() => { this.pickQueued = false; this.firePick(); });
  }

  private firePick(): void {
    const d = this.drag;
    if (!d || d.cancelled || this.picking || !this.wantPick) return;
    this.wantPick = false;
    const r = this.s.frame();
    if (r.width <= 0 || r.height <= 0) return;
    const x = Math.min(r.width - 1, Math.max(0, d.at.x - d.offset[0]));
    const y = Math.min(r.height - 1, Math.max(0, d.at.y - d.offset[1]));
    const mods = d.mods;
    this.picking = this.ws.client.dispatch<Record<string, unknown>>(PICK, { x, y, width: r.width, height: r.height })
      .then((reply) => this.picked(d, reply, mods), () => undefined)
      .finally(() => {
        this.picking = null;
        if (this.wantPick && !d.ending) this.schedulePick();
      });
  }

  private picked(d: Drag, reply: Record<string, unknown> | null, mods: Mods): void {
    if (d.cancelled || !reply) return;
    const node = typeof reply.node === 'string' || typeof reply.node === 'number' ? String(reply.node) : null;
    const part = node === null ? null : this.parts(d.focus.material).find((x) => x.node === node) ?? null;
    const point = reply.point as Vec3 | null, normal = reply.normal as Vec3 | null;
    if (!part || !Array.isArray(point) || !Array.isArray(normal)) return;
    if (part.node !== d.part.node) { d.part = part; d.centre = null; this.fetchCentre(d, part); }
    const placed = slideTo(part, point, normal, d.label);
    if (!placed) return;
    if (mods.mod) {
      const v = this.view();
      const tolerance = v ? (SNAP_PX * metresPerPixel(v, point)) / part.scale : 0;
      placed.origin = snapOrigin(placed.origin, placed.normal, d.centre, tolerance);
    }
    this.apply(d, placed);
  }

  private fetchCentre(d: Drag, part: Part): void {
    if (!this.ws.canRun(BOUNDS)) return;
    this.ws.client.dispatch<{ center?: unknown }>(BOUNDS, { nodes: [Number(part.node)] }).then((b) => {
      const c = b?.center;
      if (d.part === part && Array.isArray(c) && c.length === 3) d.centre = toObject(part, [Number(c[0]), Number(c[1]), Number(c[2])]);
    }, () => undefined);
  }

  private async finish(d: Drag): Promise<void> {
    d.ending = true;
    while (!d.cancelled && (this.picking || this.wantPick)) {
      if (this.picking) await this.picking;
      else this.firePick();
    }
    while (this.sending || this.pending) {
      if (d.cancelled) this.pending = null;
      this.pump();
      await this.chain;
    }
    if (d.cancelled) {
      Object.assign(d.label, d.start);
      if (d.applied > 0) {
        if (this.ws.canRun(UNDO)) await this.quiet(UNDO, {});
        else await this.quiet(SET, { key: d.focus.material, id: d.label.id, label: { ...d.start } });
      }
    }
    await this.quiet(BARRIER, {});
    await this.quiet(INTERACTION, { active: false });
    this.wantPick = false;
    if (this.drag === d) this.drag = null;
    this.setCursor('');
    labelLive();
    labelDrag(false);
  }

  private enqueue(fn: () => Promise<unknown>): void {
    this.chain = this.chain.then(fn, fn);
  }

  private async quiet(name: string, args: Record<string, unknown>): Promise<void> {
    if (!this.ws.canRun(name)) return;
    try { await this.ws.client.dispatch(name, args); } catch { return; }
  }

  private paint(ctx: CanvasRenderingContext2D, overlay: Overlay): void {
    const f = labelFocus();
    if (!f) return;
    const v = viewOf(this.s.camera, overlay.width, overlay.height);
    if (!v) return;
    const fps = this.footprints(v, f);
    if (!fps.length) return;
    ctx.scale(overlay.dpr, overlay.dpr);
    const live = this.usable(f);
    for (const fp of fps) this.draw(ctx, fp, live);
  }

  private draw(ctx: CanvasRenderingContext2D, fp: Footprint, live: boolean): void {
    const [tl, tr, br, bl] = fp.corners;
    const outline = (): void => {
      ctx.beginPath();
      ctx.moveTo(tl[0], tl[1]);
      ctx.lineTo(tr[0], tr[1]);
      ctx.lineTo(br[0], br[1]);
      ctx.lineTo(bl[0], bl[1]);
      ctx.closePath();
    };
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    if (fp.facing) {
      outline();
      ctx.globalAlpha = 0.12;
      ctx.fillStyle = this.accent;
      ctx.fill();
    }
    ctx.globalAlpha = fp.facing ? 1 : 0.5;
    ctx.setLineDash(fp.facing ? [] : [4, 4]);
    const dx = fp.top[0] - fp.centre[0], dy = fp.top[1] - fp.centre[1];
    const len = Math.hypot(dx, dy);
    const arrow = (): void => {
      ctx.beginPath();
      ctx.moveTo(fp.centre[0], fp.centre[1]);
      ctx.lineTo(fp.top[0], fp.top[1]);
      if (len > 6) {
        const ux = dx / len, uy = dy / len, s = Math.min(7, len / 2);
        ctx.moveTo(fp.top[0] - ux * s - uy * s * 0.6, fp.top[1] - uy * s + ux * s * 0.6);
        ctx.lineTo(fp.top[0], fp.top[1]);
        ctx.lineTo(fp.top[0] - ux * s + uy * s * 0.6, fp.top[1] - uy * s - ux * s * 0.6);
      }
      if (live && fp.facing && fp.handle) {
        ctx.moveTo(fp.top[0], fp.top[1]);
        ctx.lineTo(fp.handle[0], fp.handle[1]);
      }
    };
    for (const [colour, width] of [[HALO, 3.5], [this.accent, 1.5]] as const) {
      ctx.strokeStyle = colour;
      ctx.lineWidth = width;
      outline();
      ctx.stroke();
      arrow();
      ctx.stroke();
    }
    ctx.setLineDash([]);
    if (!live || !fp.facing) { ctx.globalAlpha = 1; return; }
    const hot = this.drag ? null : this.hot?.node === fp.part.node ? this.hot.grip : null;
    const knob = (at: Screen, round: boolean, on: boolean): void => {
      ctx.beginPath();
      if (round) ctx.arc(at[0], at[1], 5, 0, Math.PI * 2);
      else ctx.rect(at[0] - 4, at[1] - 4, 8, 8);
      ctx.fillStyle = on ? this.accent : KNOB;
      ctx.fill();
      ctx.lineWidth = 1.5;
      ctx.strokeStyle = on ? KNOB : this.accent;
      ctx.stroke();
    };
    fp.corners.forEach((c, i) => knob(c, false, hot === `c${i}` || (this.drag?.grip.kind === 'scale' && this.drag.grip.corner === i)));
    if (fp.handle) knob(fp.handle, true, hot === 'r' || this.drag?.grip.kind === 'rotate');
    ctx.globalAlpha = 1;
  }
}

export function mountLabelTool(s: ViewportSession): void {
  new LabelTool(s);
}
