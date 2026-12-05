import { t } from '../../i18n';
import type { Workspace } from '../context';
import { GraphCanvas, type Rect, type View } from './canvas';
import { el } from '../../shell/dom';
import { icon, type IconName } from '../../shell/icons';
import { comboOf } from '../../shell/registry';
import { Committer, placeError, type CommitResult } from './commit';
import { HelpPopover } from './help';
import { Interaction } from './interact';
import { actionFor, type ActionId } from './keys';
import { words } from './labels';
import { LinkLayer, type Point } from './links';
import { PickMenu, type PickItem } from './menu';
import {
  cloneNode, converts, emptyGraph, graphJson, graphSig, inputSpec, linkKey, materialInputType, MAX_NODES, newNode, nextId, nodeJson, OUTPUT_NODE, outputKey,
  outputType, parseGraph, removeNodes, type Catalogue, type GLink, type GNode, type Graph, type KindSpec, type SocketRef, type SocketType, type SocketValue,
} from './model';
import { pickImage } from './images';
import { NodeBrowser, type BrowserHost, type Payload, type Setup } from './browser';
import { tidyIcon } from './icons';
import { layout, unarranged } from './layout';
import { LivePreview } from './preview';
import { addEntries, ioFor, socketFor, wireEntries, type AddEntry } from './search';
import { baseName, GraphSource, type MaterialData, type TextureInfo } from './source';
import { StatusLine } from './status';
import { NODE_W, NodeView, OutputView, shapeOf, type NodeHost } from './views';
import { EditorWindow } from './window';

interface Session { view: View; out: Point }

export interface WireEnd { node: number; dir: 'in' | 'out'; name: string; ty: SocketType }

const PREVIEW_SIZE = 96;
const FOLLOW_DELAY_MS = 120;
const SIDE_W = 248;
const RAIL_W = 36;
const INSERT_TOLERANCE = 10;
const QUIET = /^(scene\.(summary|meshes|mesh_data)|material\.(preview_maps|node_kinds|types|program|get|labels)|graph\.|render\.|view\.|camera\.|selection\.|app\.|file\.snapshot|history\.(barrier|begin_group|end_group))/;
const OUTSIDE_EVENTS = ['agent.activity', 'scene.changed', 'document.changed', 'history.changed', 'resync', 'hello'];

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
  readonly help: HelpPopover;
  interaction: Interaction | null = null;
  private good = '';
  private goodSig = '';
  private failed = false;
  private previewToken = 0;
  private readTimer: number | undefined;
  private reading = false;
  private entryList: AddEntry[] = [];
  private setupList: Setup[] = [];
  private setupsLoaded = false;
  private insertKey: string | null = null;
  readonly split: HTMLElement;
  readonly stage: HTMLElement;
  readonly browser: NodeBrowser;
  readonly live: LivePreview;

  constructor(readonly ws: Workspace) {
    this.win = new EditorWindow(ws.ctx.slots.overlayRoot);
    this.split = el('<div class="fsh-graph-split"><div class="fsh-graph-stage"></div></div>');
    this.stage = this.split.firstElementChild as HTMLElement;
    this.browser = new NodeBrowser(this.browserHost(), this.win.root);
    this.live = new LivePreview(ws, () => this.material);
    this.browser.body.insertBefore(this.live.el, this.browser.body.firstChild);
    this.split.insertBefore(this.browser.el, this.stage);
    this.split.classList.toggle('is-rail', !this.browser.open);
    this.win.body.appendChild(this.split);
    this.source = new GraphSource(ws);
    this.status = new StatusLine(this.win.status, () => this.revert());
    this.committer = new Committer(ws, () => this.material);
    this.committer.onResult = (r, live) => this.result(r, live);
    this.committer.onIdle = () => this.finish();
    this.menu = new PickMenu(ws.ctx.slots.overlayRoot);
    this.help = new HelpPopover(this.win.root);
    this.tools();
    this.win.root.addEventListener('keydown', (e) => this.key(e));
    this.win.root.addEventListener('keyup', (e) => { if (e.key === ' ') this.space(false); });
    window.addEventListener('blur', () => this.space(false));
    this.win.onClose = () => {
      this.space(false);
      this.menu.close(false);
      this.help.close(false);
      this.live.stop();
      if (this.committer.open) this.finish();
      this.remember();
    };
    ws.client.onDispatch((n) => {
      if (this.committer.own.has(n.args) || QUIET.test(n.name)) return;
      this.dirty();
    });
    for (const type of OUTSIDE_EVENTS) ws.ctx.events.on(type, () => this.dirty());
  }

  private tools(): void {
    const button = (name: IconName, label: string, keys: string, run: () => void): void => {
      const b = el<HTMLButtonElement>(`<button type="button" class="fsh-icon-btn">${icon(name, 16)}</button>`);
      b.setAttribute('aria-label', t(label));
      b.title = `${t(label)} (${keys})`;
      b.addEventListener('click', run);
      this.win.tools.appendChild(b);
    };
    button('plus', 'Add a node', 'Tab', () => {
      const r = this.canvas?.host.getBoundingClientRect();
      if (r) this.openAddMenu(r.left + r.width / 2 - 130, r.top + 24);
    });
    button('fit', 'Frame all nodes', 'F', () => this.frameAll());
    const tidy = el<HTMLButtonElement>(`<button type="button" class="fsh-icon-btn">${tidyIcon(16)}</button>`);
    tidy.setAttribute('aria-label', t('Tidy the graph'));
    tidy.title = `${t('Tidy the graph')} (Shift+T)`;
    tidy.addEventListener('click', () => this.tidy());
    this.win.tools.appendChild(tidy);
    button('help', 'Show these keys', '?', () => this.help.toggle());
  }

  private browserHost(): BrowserHost {
    return {
      entries: () => this.entryList,
      setups: () => this.setupList,
      selectionSize: () => [...this.selection].filter((id) => this.graph.nodes.has(id)).length,
      addAtCentre: (p) => {
        const c = this.canvas;
        if (!c) return;
        const r = c.host.getBoundingClientRect();
        let x = r.left + r.width / 2;
        const y = r.top + r.height / 2;
        const under = document.elementFromPoint(x, y)?.closest<HTMLElement>('.fsh-graph-node');
        if (under && c.host.contains(under)) x = under.getBoundingClientRect().left - (NODE_W / 2 + 24) * c.view.z;
        this.dropPayload(p, x, y, false);
      },
      dragOver: (x, y, p) => this.markInsert(p.kind === 'entry' ? this.insertAt(x, y, p.entry) : null),
      drop: (x, y, p) => this.dropPayload(p, x, y, true),
      dragEnd: () => this.markInsert(null),
      saveSelection: (name) => { void this.saveSetup(name); },
      removeSetup: (id) => { void this.removeSetup(id); },
      toggled: (open) => {
        const c = this.canvas;
        const delta = open ? SIDE_W - RAIL_W : RAIL_W - SIDE_W;
        this.split.classList.toggle('is-rail', !open);
        if (c) c.setView({ x: c.view.x - delta, y: c.view.y, z: c.view.z });
        if (open) this.live.schedule(0);
      },
    };
  }

  private space(on: boolean): void {
    if (!this.canvas || this.canvas.spaceHeld === on) return;
    this.canvas.spaceHeld = on;
    this.canvas.host.classList.toggle('is-space', on);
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
      if (this.cat !== cat) this.entryList = addEntries(cat);
      this.cat = cat;
      this.win.setTitle(data.name ? t('Node editor: {name}', { name: data.name }) : t('Node editor'));
      this.win.show();
      this.ensureCanvas();
      if (fresh) this.reset();
      this.material = material;
      this.textureList = data.textures;
      this.adopt(data.graph);
      const auto = unarranged(this.graph);
      if (fresh) this.restore(material, auto);
      else if (auto) this.arrange();
      this.browser.refresh();
      void this.loadSetups();
      this.refreshPreview();
      this.live.schedule(0);
      this.focus();
    } catch (err) {
      this.ws.ctx.toast(t('The node editor could not open: {reason}', { reason: err instanceof Error ? err.message : String(err) }), 'error');
    }
  }

  focus(): void { this.canvas?.host.focus({ preventScroll: true }); }

  private ensureCanvas(): void {
    if (this.canvas) return;
    this.canvas = new GraphCanvas(this.stage, t('Node canvas'));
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

  private restore(material: string, auto: boolean): void {
    const s = this.sessions.get(material);
    if (s) {
      this.outPos = [...s.out];
      this.placeOutput();
      if (auto) this.arrange();
      this.canvas?.setView(s.view);
      return;
    }
    if (auto) {
      this.outPos = [0, 0];
      this.placeOutput();
      this.arrange();
      this.frameAll();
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
    const from = this.graph.nodes.get(r[0]);
    if (!a || !b || !from) { this.links?.remove(key); return; }
    this.links?.set(key, a, b, outputType(this.cat, from, r[1]) ?? materialInputType(this.cat, input));
  }

  relinkAll(): void {
    const want = new Set<string>();
    for (const l of this.graph.links) { want.add(linkKey(l)); this.drawLink(l); }
    for (const [input, r] of this.graph.outputs) { want.add(outputKey(input, r)); this.drawOutput(input, r); }
    for (const k of this.links?.keys() ?? []) if (!want.has(k)) this.links?.remove(k);
    this.markLinked();
    this.status.setCount(this.graph.nodes.size, want.size);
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
    this.changed(live);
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
    this.changed(live);
  }

  inputType(node: number, socket: string): SocketType {
    if (node === OUTPUT_NODE) return materialInputType(this.cat, socket);
    const n = this.graph.nodes.get(node);
    return (n && inputSpec(this.cat, n, socket)?.ty) ?? 'float';
  }

  addImage(node: number): void { void this.addImageTo(node); }

  private async addImageTo(node: number): Promise<void> {
    let path: string | null;
    try { path = await pickImage(); } catch (err) { this.ws.ctx.toast(err instanceof Error ? err.message : String(err), 'error'); return; }
    if (!path || !this.graph.nodes.has(node)) return;
    const label = t('Add an image to a node');
    try {
      if (this.ws.client.has('history.begin_group')) void this.committer.run('history.begin_group', { label }).catch(() => undefined);
      const reply = await this.committer.run('texture.add', { texture: { path, role: 'other', uv_set: 0, colour_space: null } }) as { created?: unknown[] } | null;
      const key = Array.isArray(reply?.created) ? reply?.created[0] : undefined;
      const n = this.graph.nodes.get(node);
      if (key === undefined || !n) throw new Error(t('The engine did not add the image.'));
      this.textureList = [...this.textureList.filter((x) => x.key !== String(key)), { key: String(key), path, name: baseName(path) }].sort((a, b) => Number(a.key) - Number(b.key));
      for (const v of this.views.values()) v.refreshTextures();
      n.settings.texture = Number(key);
      this.views.get(node)?.update(n);
      this.finish();
    } catch (err) {
      this.ws.ctx.toast(err instanceof Error ? err.message : String(err), 'error');
    } finally {
      if (this.ws.client.has('history.end_group')) void this.committer.run('history.end_group', {}).catch(() => undefined);
    }
  }

  private dirty(): void {
    if (!this.win.open || !this.material) return;
    window.clearTimeout(this.readTimer);
    this.readTimer = window.setTimeout(() => { void this.follow(); }, FOLLOW_DELAY_MS);
  }

  private async follow(): Promise<void> {
    const material = this.material;
    if (!material || !this.win.open) return;
    if (this.reading || this.committer.busy || this.interaction?.active) { this.dirty(); return; }
    this.reading = true;
    const before = this.committer.count;
    let data: MaterialData;
    try {
      data = await this.source.read(material);
    } catch (err) {
      this.reading = false;
      if (this.material !== material) return;
      const gone = !(this.ws.client.summary?.materials ?? []).some((m) => String(m.key) === material);
      if (gone) { this.win.close(); this.ws.ctx.toast(t('The material was removed, so the node editor closed.')); }
      else this.ws.client.message(err instanceof Error ? err.message : String(err), 'error');
      return;
    }
    this.reading = false;
    if (this.material !== material) return;
    if (this.committer.count !== before || this.committer.busy || this.interaction?.active) { this.dirty(); return; }
    if (data.name) this.win.setTitle(t('Node editor: {name}', { name: data.name }));
    const texSig = (l: TextureInfo[]): string => l.map((x) => `${x.key}=${x.path}`).join('|');
    if (texSig(data.textures) !== texSig(this.textureList)) {
      this.textureList = data.textures;
      for (const v of this.views.values()) v.refreshTextures();
    }
    const sig = graphSig(data.graph);
    if (sig === this.goodSig) return;
    const keep = new Set([...this.selection].filter((id) => id === OUTPUT_NODE || data.graph.nodes.has(id)));
    this.adopt(data.graph);
    if (unarranged(this.graph)) this.arrange();
    this.select(keep);
    this.refreshPreview();
    this.live.schedule();
  }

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
    const entry = this.entryList.find((e) => e.id === kind);
    return entry ? this.addEntry(entry, at, null, null) : null;
  }

  private placeEntry(entry: AddEntry, at: Point): number | null {
    const spec = this.cat.byId.get(entry.kind);
    if (!spec) return null;
    if (this.graph.nodes.size >= MAX_NODES) { this.ws.ctx.toast(t('A graph holds at most {n} nodes.', { n: MAX_NODES }), 'error'); return null; }
    const id = nextId(this.graph);
    const n = newNode(spec, id, [Math.round(at[0]), Math.round(at[1])]);
    Object.assign(n.settings, JSON.parse(JSON.stringify(entry.preset)) as Record<string, unknown>);
    this.graph.nodes.set(id, n);
    return id;
  }

  addEntry(entry: AddEntry, at: Point, wire: WireEnd | null, insert: string | null): number | null {
    const left: Point = wire?.dir === 'in' ? [at[0] - NODE_W - 24, at[1] - 13] : wire ? [at[0] + 24, at[1] - 13] : at;
    const id = this.placeEntry(entry, left);
    if (id === null) return null;
    if (wire) {
      const sock = socketFor(this.cat, entry, wire);
      if (sock && wire.dir === 'out') this.link([wire.node, wire.name], id, sock);
      else if (sock) this.link([id, sock], wire.node, wire.name);
    } else if (insert) this.insertInto(id, insert);
    this.apply(this.graph);
    this.select(new Set([id]));
    this.views.get(id)?.el.focus({ preventScroll: true });
    this.finish();
    return id;
  }

  private link(from: [number, string], toNode: number, toName: string): void {
    if (toNode === OUTPUT_NODE) { this.graph.outputs.set(toName, [from[0], from[1]]); return; }
    this.graph.links = this.graph.links.filter((l) => !(l.to[0] === toNode && l.to[1] === toName));
    this.graph.links.push({ from: [from[0], from[1]], to: [toNode, toName] });
  }

  private menuItems(list: AddEntry[]): PickItem[] {
    return list.map((e) => ({ id: e.id, label: e.label, group: e.group, hint: e.hint, deep: e.deep }));
  }

  openAddMenu(clientX: number, clientY: number): void {
    const canvas = this.canvas;
    if (!canvas) return;
    const at = canvas.toCanvas(clientX, clientY);
    const byId = new Map(this.entryList.map((e) => [e.id, e]));
    this.menu.show(t('Add a node'), this.menuItems(this.entryList), clientX, clientY, (item) => {
      const e = byId.get(item.id);
      if (e) this.addEntry(e, at, null, null);
    });
  }

  openWireMenu(wire: WireEnd, clientX: number, clientY: number): void {
    const canvas = this.canvas;
    if (!canvas) return;
    const at = canvas.toCanvas(clientX, clientY);
    const list = wireEntries(this.cat, this.entryList, { dir: wire.dir, ty: wire.ty });
    const byId = new Map(list.map((e) => [e.id, e]));
    this.menu.show(t('Add a node that connects here'), this.menuItems(list), clientX, clientY, (item) => {
      const e = byId.get(item.id);
      if (e) this.addEntry(e, at, wire, null);
    });
  }

  private linkEnds(key: string): { from: SocketRef; to: SocketRef; output: string | null } | null {
    const l = this.graph.links.find((x) => linkKey(x) === key);
    if (l) return { from: l.from, to: l.to, output: null };
    for (const [input, r] of this.graph.outputs) if (outputKey(input, r) === key) return { from: r, to: [OUTPUT_NODE, input], output: input };
    return null;
  }

  private insertPlan(kind: string, settings: Record<string, unknown>, key: string): [string, string] | null {
    const ends = this.linkEnds(key);
    const fromNode = ends ? this.graph.nodes.get(ends.from[0]) : undefined;
    if (!ends || !fromNode) return null;
    const fromTy = outputType(this.cat, fromNode, ends.from[1]) ?? 'float';
    return ioFor(this.cat, kind, settings, fromTy, this.inputType(ends.to[0], ends.to[1]));
  }

  private insertInto(id: number, key: string): boolean {
    const n = this.graph.nodes.get(id);
    const ends = this.linkEnds(key);
    const plan = n ? this.insertPlan(n.kind, n.settings, key) : null;
    if (!n || !ends || !plan) return false;
    this.dropLink(key);
    this.graph.links.push({ from: [ends.from[0], ends.from[1]], to: [id, plan[0]] });
    this.link([id, plan[1]], ends.to[0], ends.to[1]);
    return true;
  }

  private free(id: number): boolean {
    return !this.graph.links.some((l) => l.from[0] === id || l.to[0] === id) && ![...this.graph.outputs.values()].some((r) => r[0] === id);
  }

  insertCandidate(id: number, clientX: number, clientY: number): string | null {
    const n = this.graph.nodes.get(id);
    if (!n || !this.canvas || !this.free(id)) return null;
    const key = this.links?.nearest(this.canvas.toCanvas(clientX, clientY), INSERT_TOLERANCE / this.canvas.view.z, () => false) ?? null;
    return key && this.insertPlan(n.kind, n.settings, key) ? key : null;
  }

  private insertAt(clientX: number, clientY: number, entry: AddEntry): string | null {
    const c = this.canvas;
    if (!c || !this.overCanvas(clientX, clientY)) return null;
    const key = this.links?.nearest(c.toCanvas(clientX, clientY), INSERT_TOLERANCE / c.view.z, () => false) ?? null;
    return key && this.insertPlan(entry.kind, entry.preset, key) ? key : null;
  }

  markInsert(key: string | null): void {
    if (key === this.insertKey) return;
    if (this.insertKey) this.links?.setClass(this.insertKey, 'is-insert', false);
    this.insertKey = key;
    if (key) this.links?.setClass(key, 'is-insert', true);
  }

  insertMoved(id: number, key: string): void {
    if (this.insertInto(id, key)) this.relinkAll();
  }

  private overCanvas(clientX: number, clientY: number): boolean {
    const r = this.canvas?.host.getBoundingClientRect();
    return !!r && clientX >= r.left && clientX <= r.right && clientY >= r.top && clientY <= r.bottom;
  }

  private dropPayload(p: Payload, clientX: number, clientY: number, needCanvas: boolean): void {
    const c = this.canvas;
    if (!c || (needCanvas && !this.overCanvas(clientX, clientY))) return;
    const at = c.toCanvas(clientX, clientY);
    const corner: Point = [at[0] - NODE_W / 2, at[1] - 13];
    if (p.kind === 'entry') this.addEntry(p.entry, corner, null, needCanvas ? this.insertAt(clientX, clientY, p.entry) : null);
    else this.addSetup(p.setup, corner);
    this.markInsert(null);
    this.focus();
  }

  addSetup(setup: Setup, at: Point): void {
    const frag = parseGraph(setup.graph);
    const nodes = [...frag.nodes.values()].filter((n) => this.cat.byId.has(n.kind));
    if (!nodes.length) return;
    if (this.graph.nodes.size + nodes.length > MAX_NODES) { this.ws.ctx.toast(t('A graph holds at most {n} nodes.', { n: MAX_NODES }), 'error'); return; }
    const x0 = Math.min(...nodes.map((n) => n.position[0])), y0 = Math.min(...nodes.map((n) => n.position[1]));
    const ids = new Map<number, number>();
    let next = nextId(this.graph);
    for (const n of nodes) {
      const id = next++;
      ids.set(n.id, id);
      const made = newNode(this.cat.byId.get(n.kind) as KindSpec, id, [Math.round(at[0] + n.position[0] - x0), Math.round(at[1] + n.position[1] - y0)]);
      Object.assign(made.settings, JSON.parse(JSON.stringify(n.settings)) as Record<string, unknown>);
      Object.assign(made.inputs, JSON.parse(JSON.stringify(n.inputs)) as Record<string, SocketValue>);
      made.label = n.label;
      if (made.kind === 'texture' && made.settings.texture !== null && !this.textureList.some((x) => x.key === String(made.settings.texture))) made.settings.texture = null;
      this.graph.nodes.set(id, made);
    }
    for (const l of frag.links) {
      const a = ids.get(l.from[0]), b = ids.get(l.to[0]);
      if (a !== undefined && b !== undefined) this.link([a, l.from[1]], b, l.to[1]);
    }
    for (const [input, r] of frag.outputs) {
      const a = ids.get(r[0]);
      if (a !== undefined && !this.graph.outputs.has(input) && this.cat.inputs.some((i) => i.name === input && i.graph)) this.graph.outputs.set(input, [a, r[1]]);
    }
    this.apply(this.graph);
    this.select(new Set(ids.values()));
    this.finish();
  }

  private async loadSetups(): Promise<void> {
    if (this.setupsLoaded || !this.ws.client.has('graph.setups')) return;
    try {
      const r = await this.ws.client.dispatch('graph.setups', {}) as { setups?: Setup[] } | null;
      this.setupList = Array.isArray(r?.setups) ? r.setups : [];
      this.setupsLoaded = true;
      this.browser.refresh();
    } catch (err) {
      this.status.note(err instanceof Error ? err.message : String(err), true);
    }
  }

  private async saveSetup(name: string): Promise<void> {
    const c = this.grab();
    if (!c) return;
    const set = new Set(c.nodes.map((n) => n.id));
    const nodes: Record<string, unknown> = {};
    for (const n of c.nodes) nodes[String(n.id)] = nodeJson(n);
    const outputs: Record<string, unknown> = {};
    for (const [input, r] of this.graph.outputs) if (set.has(r[0])) outputs[input] = [...r];
    try {
      const r = await this.ws.client.dispatch('graph.setup_save', { name, graph: { nodes, links: c.links.map((l) => ({ from: [...l.from], to: [...l.to] })), outputs } }) as { setups?: Setup[] } | null;
      if (Array.isArray(r?.setups)) this.setupList = r.setups;
      this.browser.refresh();
      this.status.note(t('Saved the setup {name}.', { name }), true);
    } catch (err) {
      this.ws.ctx.toast(err instanceof Error ? err.message : String(err), 'error');
    }
  }

  private async removeSetup(id: string): Promise<void> {
    try {
      const r = await this.ws.client.dispatch('graph.setup_remove', { id }) as { setups?: Setup[] } | null;
      if (Array.isArray(r?.setups)) this.setupList = r.setups;
      this.browser.refresh();
    } catch (err) {
      this.ws.ctx.toast(err instanceof Error ? err.message : String(err), 'error');
    }
  }

  private arrange(): void {
    const out = this.out;
    if (!out) return;
    const placed = layout(this.graph, (id) => { const v = this.views.get(id); return { w: v?.w ?? NODE_W, h: v?.h ?? 80 }; }, { x: this.outPos[0], y: this.outPos[1], h: out.h }, this.cat.inputs.map((i) => i.name));
    for (const [id, p] of placed) this.moveTo(id, p);
    this.relinkAll();
  }

  tidy(): void {
    if (!this.graph.nodes.size) return;
    this.arrange();
    this.finish();
    this.frameAll();
  }

  changed(live: boolean): void {
    if (live) { this.committer.live(graphJson(this.graph)); return; }
    this.finish();
  }

  finish(): void {
    if (!this.material) return;
    if (graphSig(this.graph) === this.goodSig && !this.failed && !this.committer.open) return;
    this.committer.commit(graphJson(this.graph));
  }

  private result(r: CommitResult, live: boolean): void {
    if (r.ok) {
      if (live) return;
      this.good = r.graph;
      this.goodSig = graphSig(parseGraph(JSON.parse(r.graph)));
      this.showError(null);
      this.refreshPreview();
      this.live.schedule();
      return;
    }
    this.showError(r.error);
  }

  private showError(message: string | null): void {
    const place = message ? placeError(message) : { nodes: new Set<number>(), links: [], inputs: [] };
    this.failed = message !== null;
    for (const [a, , b] of place.links) { place.nodes.add(a); place.nodes.add(b); }
    for (const [b] of place.inputs) place.nodes.add(b);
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
    if (e.defaultPrevented || e.isComposing) return;
    const target = e.target as HTMLElement;
    const node = target.closest<HTMLElement>('.fsh-graph-node');
    const onSurface = target === this.canvas?.host || target === node;
    if (e.key === 'Escape') {
      if (node && target !== node) node.focus({ preventScroll: true });
      else if (node) this.focus();
      else if (this.selection.size && target === this.canvas?.host) this.select(new Set());
      else this.win.close();
      e.preventDefault();
      e.stopPropagation();
      return;
    }
    if (e.key === ' ' && onSurface) { this.space(true); e.preventDefault(); e.stopPropagation(); return; }
    if (!onSurface) return;
    const combo = comboOf(e);
    const action = e.key === '?' ? 'help' : actionFor(combo);
    if (!action || !this.run(action, combo, node)) return;
    e.preventDefault();
    e.stopPropagation();
  }

  private run(action: ActionId, combo: string, node: HTMLElement | null): boolean {
    const focused = node ? Number(node.dataset.node) : null;
    switch (action) {
      case 'add': {
        const p = this.interaction?.pointer;
        const r = this.canvas?.host.getBoundingClientRect();
        if (p) this.openAddMenu(p[0], p[1]);
        else if (r) this.openAddMenu(r.left + r.width / 2, r.top + r.height / 2);
        return true;
      }
      case 'links': if (focused !== null) this.openLinksMenu(focused); return focused !== null;
      case 'delete': this.deleteSelection(); return true;
      case 'duplicate': this.duplicate(); return true;
      case 'copy': this.copy(); return true;
      case 'cut': this.copy(); this.deleteSelection(); return true;
      case 'paste': this.paste(); return true;
      case 'selectAll': this.select(new Set(this.views.keys())); return true;
      case 'frame': this.frameAll(); return true;
      case 'zoomIn': this.canvas?.zoomCentre(1.25); return true;
      case 'zoomOut': this.canvas?.zoomCentre(0.8); return true;
      case 'zoomReset': { const v = this.canvas?.view; if (v) this.canvas?.zoomCentre(1 / v.z); return true; }
      case 'next': this.focusNext(focused, combo); return true;
      case 'nudge': this.nudge(combo); return true;
      case 'enter': {
        const first = node?.querySelector<HTMLElement>('select, input, .fsh-ws-num[tabindex="0"], .fsh-graph-ramp-stop[tabindex="0"], button:not(.fsh-graph-sock)');
        first?.focus();
        return first !== null && first !== undefined;
      }
      case 'help': this.help.toggle(); return true;
      case 'tidy': this.tidy(); return true;
      case 'browser': this.browser.setOpen(!this.browser.open); return true;
      case 'search': this.browser.focusSearch(); return true;
      default: return false;
    }
  }

  private focusNext(from: number | null, combo: string): void {
    const all: Array<[number, number, number]> = [...this.views.values()].map((v) => [v.id, v.x + v.w / 2, v.y + v.h / 2]);
    if (this.out) all.push([OUTPUT_NODE, this.out.x + this.out.w / 2, this.out.y + this.out.h / 2]);
    if (!all.length) return;
    const cur = all.find((a) => a[0] === from);
    let pick: [number, number, number] | undefined;
    if (!cur) pick = all.sort((a, b) => a[1] - b[1] || a[2] - b[2])[0];
    else {
      const dir = combo === 'Left' ? [-1, 0] : combo === 'Right' ? [1, 0] : combo === 'Up' ? [0, -1] : [0, 1];
      let best = Infinity;
      for (const a of all) {
        if (a[0] === cur[0]) continue;
        const dx = a[1] - cur[1], dy = a[2] - cur[2];
        const along = dx * dir[0] + dy * dir[1];
        if (along <= 0) continue;
        const score = along + Math.abs(dx * dir[1] - dy * dir[0]) * 2;
        if (score < best) { best = score; pick = a; }
      }
    }
    if (!pick) return;
    this.select(new Set([pick[0]]));
    const v = pick[0] === OUTPUT_NODE ? this.out : this.views.get(pick[0]);
    v?.el.focus({ preventScroll: true });
    this.reveal(pick[0]);
  }

  private reveal(id: number): void {
    const c = this.canvas, v = id === OUTPUT_NODE ? this.out : this.views.get(id);
    if (!c || !v) return;
    const { x, y, z } = c.view, w = c.host.clientWidth, h = c.host.clientHeight;
    const sx = v.x * z + x, sy = v.y * z + y;
    let nx = x, ny = y;
    if (sx < 16) nx += 16 - sx; else if (sx + v.w * z > w - 16) nx -= sx + v.w * z - (w - 16);
    if (sy < 16) ny += 16 - sy; else if (sy + v.h * z > h - 16) ny -= sy + v.h * z - (h - 16);
    c.setView({ x: nx, y: ny, z });
  }

  private nudge(combo: string): void {
    const step = 24;
    const d: Point = combo.endsWith('Left') ? [-step, 0] : combo.endsWith('Right') ? [step, 0] : combo.endsWith('Up') ? [0, -step] : [0, step];
    const ids = [...this.selection];
    if (!ids.length) return;
    for (const id of ids) { const p = this.position(id); if (p) this.moveTo(id, [p[0] + d[0], p[1] + d[1]]); }
    this.finishMove(ids);
  }

  deleteSelection(): void {
    const ids = new Set([...this.selection].filter((id) => id !== OUTPUT_NODE && this.graph.nodes.has(id)));
    if (!ids.size) return;
    removeNodes(this.graph, ids);
    this.apply(this.graph);
    this.select(new Set());
    this.focus();
    this.finish();
  }

  private grab(): Clip | null {
    const ids = [...this.selection].filter((id) => this.graph.nodes.has(id));
    if (!ids.length) return null;
    const set = new Set(ids);
    return {
      nodes: ids.map((id) => cloneNode(this.graph.nodes.get(id) as GNode)),
      links: this.graph.links.filter((l) => set.has(l.from[0]) && set.has(l.to[0])).map((l) => ({ from: [...l.from] as [number, string], to: [...l.to] as [number, string] })),
    };
  }

  copy(): void {
    const c = this.grab();
    if (c) { clipboard = c; this.status.note(t('Copied {n} nodes.', { n: c.nodes.length }), true); }
  }

  paste(): void {
    if (clipboard) this.place(clipboard, null);
  }

  duplicate(): void {
    const c = this.grab();
    if (c) this.place(c, [24, 24]);
  }

  private place(clip: Clip, offset: Point | null): void {
    if (this.graph.nodes.size + clip.nodes.length > MAX_NODES) { this.ws.ctx.toast(t('A graph holds at most {n} nodes.', { n: MAX_NODES }), 'error'); return; }
    let d: Point = offset ?? [24, 24];
    const p = this.interaction?.pointer;
    if (!offset && p && this.canvas) {
      const at = this.canvas.toCanvas(p[0], p[1]);
      const x0 = Math.min(...clip.nodes.map((n) => n.position[0])), y0 = Math.min(...clip.nodes.map((n) => n.position[1]));
      d = [at[0] - x0, at[1] - y0];
    }
    const ids = new Map<number, number>();
    let next = nextId(this.graph);
    for (const n of clip.nodes) {
      const id = next++;
      ids.set(n.id, id);
      const copy = cloneNode(n, id);
      copy.position = [Math.round(n.position[0] + d[0]), Math.round(n.position[1] + d[1])];
      if (copy.kind === 'texture' && copy.settings.texture !== null && !this.textureList.some((x) => x.key === String(copy.settings.texture))) copy.settings.texture = null;
      this.graph.nodes.set(id, copy);
    }
    for (const l of clip.links) this.graph.links.push({ from: [ids.get(l.from[0]) as number, l.from[1]], to: [ids.get(l.to[0]) as number, l.to[1]] });
    this.apply(this.graph);
    this.select(new Set(ids.values()));
    this.finish();
  }

  private openLinksMenu(id: number): void {
    const items: PickItem[] = [];
    const ends: Array<{ node: number; dir: 'in' | 'out'; name: string; ty: SocketType; label: string }> = [];
    const all = [...this.views.values(), ...(this.out ? [this.out] : [])];
    for (const v of all) for (const s of v.sockets.values()) ends.push({ node: v.id, dir: s.dir, name: s.name, ty: s.ty, label: `${v.id === OUTPUT_NODE ? t('Material output') : `${this.nodeName(v.id)} ${v.id}`}: ${s.label}` });
    const mine = ends.filter((e) => e.node === id);
    const actions = new Map<string, () => void>();
    for (const a of mine) {
      for (const b of ends) {
        if (b.node === id || b.dir === a.dir || this.interaction?.refusal(a, b, null)) continue;
        const out = a.dir === 'out' ? a : b, inp = a.dir === 'out' ? b : a;
        const key = `c:${out.node}:${out.name}>${inp.node}:${inp.name}`;
        items.push({ id: key, label: `${out.label} > ${inp.label}`, group: t('Connect') });
        actions.set(key, () => this.connect([out.node, out.name], inp.node, inp.name, null));
      }
    }
    for (const l of this.graph.links) {
      if (l.from[0] !== id && l.to[0] !== id) continue;
      const key = `d:${linkKey(l)}`;
      items.push({ id: key, label: `${this.nodeName(l.from[0])} ${l.from[0]}: ${t(words(l.from[1]))} > ${this.nodeName(l.to[0])} ${l.to[0]}: ${t(words(l.to[1]))}`, group: t('Disconnect') });
      actions.set(key, () => this.disconnect(linkKey(l)));
    }
    for (const [input, r] of this.graph.outputs) {
      if (r[0] !== id && id !== OUTPUT_NODE) continue;
      const key = `d:${outputKey(input, r)}`;
      items.push({ id: key, label: `${this.nodeName(r[0])} ${r[0]}: ${t(words(r[1]))} > ${t('Material output')}: ${t(words(input))}`, group: t('Disconnect') });
      actions.set(key, () => this.disconnect(outputKey(input, r)));
    }
    const v = id === OUTPUT_NODE ? this.out : this.views.get(id);
    const r = v?.el.getBoundingClientRect();
    this.menu.show(t('Connect or disconnect'), items, r ? r.right + 8 : 100, r ? r.top : 100, (item) => actions.get(item.id)?.());
  }
}

interface Clip { nodes: GNode[]; links: GLink[] }

let clipboard: Clip | null = null;
