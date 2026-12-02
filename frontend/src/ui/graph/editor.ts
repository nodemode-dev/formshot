import { t } from '../../i18n';
import type { Workspace } from '../context';
import { GraphCanvas, type Rect, type View } from './canvas';
import { Committer, placeError, type CommitResult } from './commit';
import { Interaction } from './interact';
import { groupOf } from './labels';
import { LinkLayer, type Point } from './links';
import { PickMenu, type PickItem } from './menu';
import {
  converts, emptyGraph, graphJson, graphSig, inputSpec, linkKey, materialInputType, MAX_NODES, newNode, nextId, OUTPUT_NODE, outputKey,
  outputType, parseGraph, type Catalogue, type GLink, type GNode, type Graph, type SocketType, type SocketValue,
} from './model';
import { GraphSource, type TextureInfo } from './source';
import { StatusLine } from './status';
import { NodeView, OutputView, shapeOf, type NodeHost } from './views';
import { EditorWindow } from './window';

interface Session { view: View; out: Point }

const PREVIEW_SIZE = 96;

export class GraphEditor implements NodeHost {
  readonly win: EditorWindow;
  readonly source: GraphSource;
  material: string | null = null;
  cat: Catalogue = { kinds: [], byId: new Map(), inputs: [] };
  graph: Graph = emptyGraph();
  canvas: GraphCanvas | null = null;
  links: LinkLayer | null = null;
  out: OutputView | null = null;
  readonly views = new Map<number, NodeView>();
  readonly selection = new Set<number>();
  private textureList: TextureInfo[] = [];
  private outPos: Point = [0, 0];
  private readonly sessions = new Map<string, Session>();
  private opening = 0;
  readonly committer: Committer;
  readonly status: StatusLine;
  readonly menu: PickMenu;
  interaction: Interaction | null = null;
  private good = '';
  private goodSig = '';
  private failed = false;
  private previewToken = 0;

  constructor(readonly ws: Workspace) {
    this.win = new EditorWindow(ws.ctx.slots.overlayRoot);
    this.source = new GraphSource(ws);
    this.status = new StatusLine(this.win.status, () => this.revert());
    this.committer = new Committer(ws, () => this.material);
    this.committer.onResult = (r, live) => this.result(r, live);
    this.menu = new PickMenu(ws.ctx.slots.overlayRoot);
    this.win.root.addEventListener('keydown', (e) => this.key(e));
    this.win.onClose = () => this.remember();
  }

  textures(): TextureInfo[] { return this.textureList; }

  async open(material: string): Promise<void> {
    const token = ++this.opening;
    if (this.win.open && this.material === material) { this.focus(); return; }
    try {
      const cat = await this.source.catalogue();
      const data = await this.source.read(material);
      if (token !== this.opening) return;
      this.remember();
      const fresh = this.material !== material || !this.canvas;
      this.cat = cat;
      this.win.setTitle(data.name ? t('Node editor: {name}', { name: data.name }) : t('Node editor'));
      this.win.show();
      this.ensureCanvas();
      if (fresh) this.reset();
      this.material = material;
      this.textureList = data.textures;
      this.adopt(data.graph);
      if (fresh) this.restore(material);
      this.refreshPreview();
      this.focus();
    } catch (err) {
      this.ws.ctx.toast(t('The node editor could not open: {reason}', { reason: err instanceof Error ? err.message : String(err) }), 'error');
    }
  }

  focus(): void { this.canvas?.host.focus({ preventScroll: true }); }

  private ensureCanvas(): void {
    if (this.canvas) return;
    this.canvas = new GraphCanvas(this.win.body, t('Node canvas'));
    this.links = new LinkLayer(this.canvas.links);
    this.out = new OutputView(this.cat);
    this.canvas.nodes.appendChild(this.out.el);
    this.out.measure();
    this.interaction = new Interaction(this);
    this.canvas.onView = () => this.status.setZoom(this.canvas?.view.z ?? 1);
    this.status.setZoom(1);
  }

  private reset(): void {
    for (const v of this.views.values()) v.el.remove();
    this.views.clear();
    for (const k of this.links?.keys() ?? []) this.links?.remove(k);
    this.selection.clear();
    this.graph = emptyGraph();
  }

  private remember(): void {
    if (this.material && this.canvas) this.sessions.set(this.material, { view: { ...this.canvas.view }, out: [...this.outPos] });
  }

  private restore(material: string): void {
    const s = this.sessions.get(material);
    if (s) {
      this.outPos = [...s.out];
      this.placeOutput();
      this.canvas?.setView(s.view);
      return;
    }
    const b = this.bounds(false);
    this.outPos = b ? [Math.round(b.x + b.w + 96), Math.round(b.y)] : [240, -120];
    this.placeOutput();
    this.frameAll();
  }

  private adopt(g: Graph): void {
    this.good = JSON.stringify(graphJson(g));
    this.goodSig = graphSig(g);
    this.apply(g);
    this.showError(null);
  }

  apply(next: Graph): void {
    const g = next;
    for (const [id, v] of [...this.views]) {
      const n = g.nodes.get(id);
      if (!n || v.shape !== shapeOf(n)) { v.el.remove(); this.views.delete(id); this.selection.delete(id); }
    }
    for (const n of g.nodes.values()) {
      let v = this.views.get(n.id);
      if (!v) {
        v = new NodeView(this, n);
        this.canvas?.nodes.insertBefore(v.el, this.out?.el ?? null);
        v.place(n.position[0], n.position[1]);
        v.measure();
        this.views.set(n.id, v);
      } else {
        v.update(n);
        v.place(n.position[0], n.position[1]);
      }
      v.setSelected(this.selection.has(n.id));
    }
    this.graph = g;
    this.relinkAll();
  }

  private placeOutput(): void {
    if (this.out?.place(this.outPos[0], this.outPos[1])) this.relinkAll();
  }

  socketPos(node: number, dir: 'in' | 'out', name: string): Point | null {
    const v = node === OUTPUT_NODE ? this.out : this.views.get(node);
    return v?.socketAt(dir, name) ?? null;
  }

  private nodeName(id: number): string {
    const n = this.graph.nodes.get(id);
    return n ? t(this.cat.byId.get(n.kind)?.label ?? n.kind) : '';
  }

  private drawLink(l: GLink): void {
    const a = this.socketPos(l.from[0], 'out', l.from[1]);
    const b = this.socketPos(l.to[0], 'in', l.to[1]);
    const from = this.graph.nodes.get(l.from[0]);
    if (!a || !b || !from) { this.links?.remove(linkKey(l)); return; }
    this.links?.set(linkKey(l), a, b, outputType(this.cat, from, l.from[1]) ?? 'float');
  }

  private drawOutput(input: string, r: [number, string]): void {
    const key = outputKey(input, r);
    const a = this.socketPos(r[0], 'out', r[1]);
    const b = this.socketPos(OUTPUT_NODE, 'in', input);
    if (!a || !b) { this.links?.remove(key); return; }
    this.links?.set(key, a, b, materialInputType(this.cat, input));
  }

  relinkAll(): void {
    const want = new Set<string>();
    for (const l of this.graph.links) { want.add(linkKey(l)); this.drawLink(l); }
    for (const [input, r] of this.graph.outputs) { want.add(outputKey(input, r)); this.drawOutput(input, r); }
    for (const k of this.links?.keys() ?? []) if (!want.has(k)) this.links?.remove(k);
    this.markLinked();
  }

  relinkNodes(ids: ReadonlySet<number>): void {
    for (const l of this.graph.links) if (ids.has(l.from[0]) || ids.has(l.to[0])) this.drawLink(l);
    for (const [input, r] of this.graph.outputs) if (ids.has(r[0]) || ids.has(OUTPUT_NODE)) this.drawOutput(input, r);
  }

  private markLinked(): void {
    const fed = new Map<string, string>();
    for (const l of this.graph.links) fed.set(`${l.to[0]}:${l.to[1]}`, this.nodeName(l.from[0]));
    for (const [id, v] of this.views) {
      for (const s of v.sockets.values()) if (s.dir === 'in') v.setLinked(s.name, fed.has(`${id}:${s.name}`), fed.get(`${id}:${s.name}`) ?? '');
    }
    for (const i of this.cat.inputs) {
      const r = this.graph.outputs.get(i.name);
      this.out?.setLinked(i.name, r !== undefined, r ? this.nodeName(r[0]) : '');
    }
  }

  bounds(withOutput = true): Rect | null {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    const add = (x: number, y: number, w: number, h: number): void => { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x + w); y1 = Math.max(y1, y + h); };
    for (const v of this.views.values()) add(v.x, v.y, v.w, v.h);
    if (withOutput && this.out) add(this.out.x, this.out.y, this.out.w, this.out.h);
    return Number.isFinite(x0) ? { x: x0, y: y0, w: x1 - x0, h: y1 - y0 } : null;
  }

  frameAll(): void { this.canvas?.frame(this.bounds(true)); }

  editInput(node: number, socket: string, value: SocketValue, live: boolean): void {
    const n = this.graph.nodes.get(node);
    if (!n) return;
    n.inputs[socket] = value;
    this.changed(live, t('Change a node value'));
  }

  editSetting(node: number, name: string, value: unknown, live: boolean): void {
    const n: GNode | undefined = this.graph.nodes.get(node);
    if (!n) return;
    const shape = shapeOf(n);
    n.settings[name] = value;
    if (name === 'stops' && Array.isArray(value)) value.sort((a, b) => Number((a as { position: number }).position) - Number((b as { position: number }).position));
    if (shapeOf(n) !== shape) {
      const ty = outputType(this.cat, n, 'value');
      this.graph.links = this.graph.links.filter((l) => l.from[0] !== node || !ty || converts(ty, this.inputType(l.to[0], l.to[1])));
      for (const [k, r] of [...this.graph.outputs]) if (r[0] === node && ty && !converts(ty, materialInputType(this.cat, k))) this.graph.outputs.delete(k);
      this.apply(this.graph);
    } else if (name === 'interpolation') this.views.get(node)?.update(n);
    this.changed(live, t('Change a node setting'));
  }

  inputType(node: number, socket: string): SocketType {
    if (node === OUTPUT_NODE) return materialInputType(this.cat, socket);
    const n = this.graph.nodes.get(node);
    return (n && inputSpec(this.cat, n, socket)?.ty) ?? 'float';
  }

  addImage(node: number): void { void node; }

  select(ids: ReadonlySet<number>): void {
    for (const [id, v] of this.views) v.setSelected(ids.has(id));
    this.out?.setSelected(ids.has(OUTPUT_NODE));
    this.selection.clear();
    for (const id of ids) this.selection.add(id);
  }

  position(id: number): Point | null {
    if (id === OUTPUT_NODE) return [...this.outPos];
    const n = this.graph.nodes.get(id);
    return n ? [n.position[0], n.position[1]] : null;
  }

  moveTo(id: number, p: Point): void {
    if (id === OUTPUT_NODE) { this.outPos = [p[0], p[1]]; this.out?.place(p[0], p[1]); return; }
    const n = this.graph.nodes.get(id);
    if (!n) return;
    n.position = [p[0], p[1]];
    this.views.get(id)?.place(p[0], p[1]);
  }

  finishMove(ids: number[]): void {
    this.relinkNodes(new Set(ids));
    if (ids.some((id) => id !== OUTPUT_NODE)) this.finish();
  }

  connect(from: [number, string], toNode: number, toName: string, picked: string | null): void {
    if (picked) this.dropLink(picked);
    if (toNode === OUTPUT_NODE) this.graph.outputs.set(toName, [from[0], from[1]]);
    else {
      this.graph.links = this.graph.links.filter((l) => !(l.to[0] === toNode && l.to[1] === toName));
      this.graph.links.push({ from: [from[0], from[1]], to: [toNode, toName] });
    }
    this.relinkAll();
    this.finish();
  }

  disconnect(key: string): void {
    this.dropLink(key);
    this.relinkAll();
    this.finish();
  }

  private dropLink(key: string): void {
    this.graph.links = this.graph.links.filter((l) => linkKey(l) !== key);
    for (const [k, r] of [...this.graph.outputs]) if (outputKey(k, r) === key) this.graph.outputs.delete(k);
  }

  addNode(kind: string, at: Point): number | null {
    const spec = this.cat.byId.get(kind);
    if (!spec) return null;
    if (this.graph.nodes.size >= MAX_NODES) { this.ws.ctx.toast(t('A graph holds at most {n} nodes.', { n: MAX_NODES }), 'error'); return null; }
    const id = nextId(this.graph);
    this.graph.nodes.set(id, newNode(spec, id, [Math.round(at[0]), Math.round(at[1])]));
    this.apply(this.graph);
    this.select(new Set([id]));
    this.views.get(id)?.el.focus({ preventScroll: true });
    this.finish();
    return id;
  }

  openAddMenu(clientX: number, clientY: number): void {
    const canvas = this.canvas;
    if (!canvas) return;
    const at = canvas.toCanvas(clientX, clientY);
    const items: PickItem[] = this.cat.kinds.map((k) => ({ id: k.id, label: t(k.label), group: t(groupOf(k)) }));
    this.menu.show(t('Add a node'), items, clientX, clientY, (item) => { this.addNode(item.id, at); });
  }

  changed(live: boolean, label: string): void {
    if (live) { this.committer.live(graphJson(this.graph), label); return; }
    this.finish();
  }

  finish(): void {
    if (!this.material) return;
    if (graphSig(this.graph) === this.goodSig && !this.failed) return;
    this.committer.commit(graphJson(this.graph));
  }

  private result(r: CommitResult, live: boolean): void {
    if (r.ok) {
      if (live) return;
      this.good = r.graph;
      this.goodSig = graphSig(parseGraph(JSON.parse(r.graph)));
      this.showError(null);
      this.refreshPreview();
      return;
    }
    this.showError(r.error);
  }

  private showError(message: string | null): void {
    const place = message ? placeError(message) : { nodes: new Set<number>(), links: [], inputs: [] };
    this.failed = message !== null;
    for (const [id, v] of this.views) v.setError(place.nodes.has(id) ? message : null);
    for (const k of this.links?.keys() ?? []) this.links?.setClass(k, 'is-error', false);
    for (const [a, as, b, bs] of place.links) this.links?.setClass(linkKey({ from: [a, as], to: [b, bs] }), 'is-error', true);
    for (const [b, bs] of place.inputs) for (const l of this.graph.links) if (l.to[0] === b && l.to[1] === bs) this.links?.setClass(linkKey(l), 'is-error', true);
    this.status.error(message ? t('Not applied: {reason}. The material keeps its last working graph.', { reason: message }) : '');
  }

  revert(): void {
    if (!this.good) return;
    this.apply(parseGraph(JSON.parse(this.good)));
    this.showError(null);
  }

  refreshPreview(): void {
    const material = this.material;
    if (!material || !this.out) return;
    const token = ++this.previewToken;
    void this.source.preview(material, PREVIEW_SIZE).then((src) => {
      if (token === this.previewToken && this.material === material) void this.out?.setPreview(src);
    }).catch(() => undefined);
  }

  private key(e: KeyboardEvent): void {
    if (e.key === 'Escape' && !e.defaultPrevented) {
      e.preventDefault();
      e.stopPropagation();
      this.win.close();
    }
  }
}
