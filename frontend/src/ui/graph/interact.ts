import { setClass } from '../../shell/dom';
import { t } from '../../i18n';
import type { GraphEditor } from './editor';
import { TYPE_WORDS } from './labels';
import type { Point } from './links';
import { converts, linkInto, linkKey, OUTPUT_NODE, outputKey, outputType, reaches, type SocketRef, type SocketType } from './model';

const DRAG_SLOP = 4;

interface End { node: number; dir: 'in' | 'out'; name: string; ty: SocketType }

interface LinkDrag {
  kind: 'link';
  pointer: number;
  fixed: End;
  picked: string | null;
  over: End | null;
  reason: string;
}

interface NodeDrag {
  kind: 'nodes';
  pointer: number;
  start: Point;
  ids: number[];
  from: Map<number, Point>;
  moved: boolean;
  clickSelect: number | null;
  insert: string | null;
}

interface BoxDrag { kind: 'box'; pointer: number; start: Point; add: boolean; base: Set<number>; moved: boolean }

type Gesture = LinkDrag | NodeDrag | BoxDrag;

function endOf(sock: HTMLElement): End | null {
  const node = sock.closest<HTMLElement>('.fsh-graph-node');
  if (!node) return null;
  return { node: Number(node.dataset.node), dir: sock.dataset.dir === 'out' ? 'out' : 'in', name: sock.dataset.sock ?? '', ty: (sock.dataset.ty ?? 'float') as SocketType };
}

export class Interaction {
  private g: Gesture | null = null;
  pointer: Point | null = null;

  constructor(private readonly ed: GraphEditor) {
    const host = ed.canvas?.host;
    if (!host) return;
    host.addEventListener('pointerdown', (e) => this.down(e));
    host.addEventListener('pointermove', (e) => this.move(e));
    host.addEventListener('pointerup', (e) => this.up(e, false));
    host.addEventListener('pointercancel', (e) => this.up(e, true));
    host.addEventListener('pointerleave', () => { if (!this.g) this.pointer = null; });
    host.addEventListener('contextmenu', (e) => {
      e.preventDefault();
      if ((e.target as HTMLElement).closest('input, select, textarea')) return;
      this.ed.openAddMenu(e.clientX, e.clientY);
    });
  }

  get active(): boolean { return this.g !== null; }

  private down(e: PointerEvent): void {
    const ed = this.ed, canvas = ed.canvas;
    if (!canvas || e.button !== 0 || this.g) return;
    const target = e.target as HTMLElement;
    const sock = target.closest<HTMLElement>('.fsh-graph-sock');
    if (sock) { this.beginLink(e, sock); return; }
    if (target.closest('input, select, textarea, button, .fsh-graph-num, .fsh-graph-ramp, label')) return;
    const nodeEl = target.closest<HTMLElement>('.fsh-graph-node');
    const at = canvas.toCanvas(e.clientX, e.clientY);
    if (nodeEl) {
      const id = Number(nodeEl.dataset.node);
      let clickSelect: number | null = null;
      if (e.shiftKey || e.ctrlKey || e.metaKey) {
        const next = new Set(ed.selection);
        if (next.has(id)) next.delete(id); else next.add(id);
        ed.select(next);
      } else if (!ed.selection.has(id)) ed.select(new Set([id]));
      else clickSelect = id;
      const ids = [...ed.selection];
      const from = new Map<number, Point>();
      for (const i of ids) { const p = ed.position(i); if (p) from.set(i, p); }
      this.g = { kind: 'nodes', pointer: e.pointerId, start: at, ids, from, moved: false, clickSelect, insert: null };
      nodeEl.focus({ preventScroll: true });
    } else {
      this.g = { kind: 'box', pointer: e.pointerId, start: at, add: e.shiftKey || e.ctrlKey || e.metaKey, base: new Set(ed.selection), moved: false };
      canvas.host.focus({ preventScroll: true });
    }
    canvas.host.setPointerCapture(e.pointerId);
    e.preventDefault();
  }

  private beginLink(e: PointerEvent, sock: HTMLElement): void {
    const ed = this.ed;
    const end = endOf(sock);
    if (!end || !ed.canvas) return;
    let fixed = end, picked: string | null = null;
    if (end.dir === 'in') {
      const existing = end.node === OUTPUT_NODE ? ed.graph.outputs.get(end.name) : linkInto(ed.graph, end.node, end.name)?.from;
      if (existing) {
        const from = ed.graph.nodes.get(existing[0]);
        fixed = { node: existing[0], dir: 'out', name: existing[1], ty: (from && outputType(ed.cat, from, existing[1])) ?? 'float' };
        picked = end.node === OUTPUT_NODE ? outputKey(end.name, existing) : linkKey({ from: existing, to: [end.node, end.name] });
        ed.links?.setClass(picked, 'is-picked', true);
      }
    }
    this.g = { kind: 'link', pointer: e.pointerId, fixed, picked, over: null, reason: '' };
    this.mark(fixed, picked);
    ed.canvas.host.setPointerCapture(e.pointerId);
    e.preventDefault();
    e.stopPropagation();
    this.move(e);
  }

  refusal(a: End, b: End, picked: string | null): string {
    if (a.dir === b.dir) return a.dir === 'out' ? t('Connect an output to an input.') : t('Connect an input to an output.');
    const out = a.dir === 'out' ? a : b, inp = a.dir === 'out' ? b : a;
    if (out.node === inp.node) return t('A node cannot feed itself.');
    if (!converts(out.ty, inp.ty)) return t('A {from} output cannot feed a {to} input.', { from: t(TYPE_WORDS[out.ty]), to: t(TYPE_WORDS[inp.ty]) });
    if (inp.node !== OUTPUT_NODE) {
      const g = this.ed.graph;
      const links = picked ? g.links.filter((l) => linkKey(l) !== picked) : g.links;
      if (reaches({ ...g, links }, inp.node, out.node)) return t('That link would make a loop.');
    }
    return '';
  }

  private mark(fixed: End, picked: string | null): void {
    const ed = this.ed;
    setClass(ed.canvas?.host ?? null, 'is-linking', true);
    const all = [...ed.views.values(), ...(ed.out ? [ed.out] : [])];
    for (const v of all) {
      for (const s of v.sockets.values()) {
        const ok = this.refusal(fixed, { node: v.id, dir: s.dir, name: s.name, ty: s.ty }, picked) === '';
        setClass(s.el, 'is-ok', ok);
      }
    }
  }

  private unmark(): void {
    const ed = this.ed;
    setClass(ed.canvas?.host ?? null, 'is-linking', false);
    for (const v of [...ed.views.values(), ...(ed.out ? [ed.out] : [])]) for (const s of v.sockets.values()) setClass(s.el, 'is-ok', false);
  }

  private move(e: PointerEvent): void {
    const ed = this.ed, canvas = ed.canvas;
    if (!canvas) return;
    const at = canvas.toCanvas(e.clientX, e.clientY);
    this.pointer = [e.clientX, e.clientY];
    const g = this.g;
    if (!g || e.pointerId !== g.pointer) return;
    if (g.kind === 'link') {
      const hit = document.elementFromPoint(e.clientX, e.clientY)?.closest<HTMLElement>('.fsh-graph-sock') ?? null;
      const over = hit ? endOf(hit) : null;
      g.over = over;
      g.reason = over ? this.refusal(g.fixed, over, g.picked) : '';
      const fixedPos = ed.socketPos(g.fixed.node, g.fixed.dir, g.fixed.name) ?? at;
      const overPos = over && !g.reason ? ed.socketPos(over.node, over.dir, over.name) ?? at : at;
      if (g.fixed.dir === 'out') ed.links?.showTemp(fixedPos, overPos, g.fixed.ty, g.reason !== '');
      else ed.links?.showTemp(overPos, fixedPos, g.fixed.ty, g.reason !== '');
      ed.status.note(g.reason);
      return;
    }
    if (g.kind === 'nodes') {
      const dx = at[0] - g.start[0], dy = at[1] - g.start[1];
      if (!g.moved && Math.hypot(dx, dy) * canvas.view.z < DRAG_SLOP) return;
      g.moved = true;
      for (const id of g.ids) {
        const p = g.from.get(id);
        if (p) ed.moveTo(id, [Math.round(p[0] + dx), Math.round(p[1] + dy)]);
      }
      ed.relinkNodes(new Set(g.ids));
      g.insert = g.ids.length === 1 ? ed.insertCandidate(g.ids[0], e.clientX, e.clientY) : null;
      ed.markInsert(g.insert);
      return;
    }
    const x0 = Math.min(g.start[0], at[0]), y0 = Math.min(g.start[1], at[1]);
    const x1 = Math.max(g.start[0], at[0]), y1 = Math.max(g.start[1], at[1]);
    if (!g.moved && (x1 - x0) * canvas.view.z < DRAG_SLOP && (y1 - y0) * canvas.view.z < DRAG_SLOP) return;
    g.moved = true;
    const z = canvas.view.z, v = canvas.view;
    const band = canvas.band;
    band.hidden = false;
    band.style.transform = `translate(${x0 * z + v.x}px, ${y0 * z + v.y}px)`;
    band.style.width = `${(x1 - x0) * z}px`;
    band.style.height = `${(y1 - y0) * z}px`;
    const next = new Set(g.add ? g.base : []);
    for (const [id, view] of ed.views) {
      if (view.x < x1 && view.x + view.w > x0 && view.y < y1 && view.y + view.h > y0) next.add(id);
    }
    ed.select(next);
  }

  private up(e: PointerEvent, cancel: boolean): void {
    const g = this.g, ed = this.ed;
    if (!g || e.pointerId !== g.pointer) return;
    this.g = null;
    if (g.kind === 'link') {
      ed.links?.hideTemp();
      if (g.picked) ed.links?.setClass(g.picked, 'is-picked', false);
      this.unmark();
      ed.status.note('');
      if (cancel) return;
      if (g.over && g.reason) { ed.ws.ctx.toast(g.reason, 'error'); return; }
      if (g.over) {
        const out = g.fixed.dir === 'out' ? g.fixed : g.over, inp = g.fixed.dir === 'out' ? g.over : g.fixed;
        ed.connect([out.node, out.name] as SocketRef, inp.node, inp.name, g.picked);
      } else if (g.picked) ed.disconnect(g.picked);
      else if (!document.elementFromPoint(e.clientX, e.clientY)?.closest('.fsh-graph-node')) ed.openWireMenu(g.fixed, e.clientX, e.clientY);
      return;
    }
    if (g.kind === 'nodes') {
      ed.markInsert(null);
      if (g.moved && !cancel && g.insert) ed.insertMoved(g.ids[0], g.insert);
      if (g.moved && !cancel) ed.finishMove(g.ids);
      else if (g.moved) for (const id of g.ids) { const p = g.from.get(id); if (p) ed.moveTo(id, p); }
      else if (g.clickSelect !== null) ed.select(new Set([g.clickSelect]));
      if (cancel) ed.relinkNodes(new Set(g.ids));
      return;
    }
    if (ed.canvas) ed.canvas.band.hidden = true;
    if (!g.moved && !g.add) ed.select(new Set());
  }
}
