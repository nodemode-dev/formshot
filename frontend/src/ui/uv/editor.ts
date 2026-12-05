import '../graph/graph.css';
import './uv.css';
import type { ModuleContext } from '../../shell/app-shell';
import { el, q, setAttr, setClass, setDisabled, setHidden, setPressed, setText, setTitle, setValue } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { parseSummary } from '../../engine/types';
import { EditorWindow } from '../graph/window';
import { uvIcon, type UvIcon } from './icons';
import { cornerEdge, edgeKey, parseLayout, UV_CMD, type Layout } from './model';
import { UvCanvas, type Background, type DragState } from './view';

const STORE = 'formshot.uv.window';
const REFRESH_EVENTS = ['scene.changed', 'document.changed', 'history.changed', 'hello', 'resync', 'ui.workspace.loaded'];
const SELECTION_COMMANDS = /^(selection\.|history\.|view\.pick)/;
const DEBOUNCE_MS = 120;
const STATUS_SIZE = 2048;
const ANGLE = 66;

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const errText = (e: unknown): string => (e instanceof Error ? e.message : String(e));
const fixed = (x: number, d: number): string => (Number.isFinite(x) ? x.toFixed(d) : '-');

interface Part { id: string; name: string; mesh: string }

export class UvEditor {
  private readonly win: EditorWindow;
  private readonly view: UvCanvas;
  private readonly empty: HTMLElement;
  private readonly buttons = new Map<string, HTMLButtonElement>();
  private readonly setSelect: HTMLSelectElement;
  private readonly axis: HTMLSelectElement;
  private readonly bg: HTMLSelectElement;
  private readonly status: Record<'density' | 'stretch' | 'overlap' | 'charts' | 'shared' | 'note', HTMLElement>;
  private readonly pop: HTMLElement;
  private part: Part | null = null;
  private set = 0;
  private layout: Layout | null = null;
  private projectPath = '';
  private busy = false;
  private timer = 0;
  private loading = false;
  private again = false;
  private pictureFor = '';
  private freshCharts = false;
  private readonly seams = new Map<string, Map<string, 'cut' | 'join'>>();
  private live: { sent: DragState; pending: DragState | null; inflight: boolean; done: boolean; failed: boolean } | null = null;

  constructor(private readonly ctx: ModuleContext) {
    this.win = new EditorWindow(ctx.slots.overlayRoot, STORE, 'fsh-uv-title');
    this.win.root.classList.add('fsh-uv-win');
    this.win.setTitle(t('UV Editor'));
    this.win.body.appendChild(el(`<div class="fsh-uv-bar" role="toolbar" aria-label="${t('UV tools')}"></div>`));
    const stage = el('<div class="fsh-uv-stage"></div>');
    this.win.body.appendChild(stage);
    this.view = new UvCanvas(stage);
    this.empty = el(`<div class="fsh-uv-empty" hidden><p></p></div>`);
    stage.appendChild(this.empty);
    const bar = q(this.win.body, '.fsh-uv-bar');
    const group = (): HTMLElement => { const g = el('<div class="fsh-uv-group"></div>'); bar.appendChild(g); return g; };
    const g1 = group();
    this.button(g1, 'unwrap', 'unwrap', 'Unwrap', 'Cut at seams and sharp edges, flatten every chart and pack them', () => void this.unwrap(), true);
    this.button(g1, 'relax', 'relax', 'Relax', 'Even out stretch in the selected charts (all charts when none is selected)', () => void this.write(UV_CMD.relax, { charts: this.selectedCharts() }));
    this.button(g1, 'pack', 'pack', 'Pack', 'Pack every chart into the square with even texel density', () => void this.write(UV_CMD.pack, {}));
    this.button(g1, 'symmetry', 'symmetry', 'Symmetry', 'Give the mirrored half the same layout as the positive half across the chosen axis', () => void this.symmetrize());
    this.axis = el<HTMLSelectElement>(`<select class="fsh-input fsh-uv-axis" aria-label="${t('Mirror axis')}" title="${t('Mirror axis')}"><option value="x">X</option><option value="y">Y</option><option value="z">Z</option></select>`);
    g1.appendChild(this.axis);
    const g2 = group();
    this.button(g2, 'seam', 'seam', 'Seams', 'Click an edge to cut it or join it; the next Unwrap uses these seams', () => this.toggleSeams());
    this.button(g2, 'heat', 'stretch', 'Stretch', 'Colour charts by stretch: blue none, yellow 1.5, red 2 and more', () => this.toggleHeat());
    this.bg = el<HTMLSelectElement>(`<select class="fsh-input fsh-uv-bg" aria-label="${t('Background')}" title="${t('Background')}"><option value="checker">${t('Checker')}</option><option value="picture">${t('Base colour image')}</option><option value="none">${t('None')}</option></select>`);
    g2.appendChild(this.bg);
    const g3 = group();
    this.setSelect = el<HTMLSelectElement>(`<select class="fsh-input fsh-uv-set" aria-label="${t('UV set')}" title="${t('UV set')}"></select>`);
    g3.appendChild(this.setSelect);
    this.iconButton(g3, 'addSet', icon('plus', 16), 'Add a UV set (unwrapped automatically)', () => void this.addSet());
    this.iconButton(g3, 'copySet', uvIcon('copy'), 'Copy this UV set into a new set', () => void this.copySet());
    this.iconButton(g3, 'removeSet', icon('trash', 16), 'Remove this UV set', () => void this.removeSet());
    const g4 = group();
    g4.classList.add('is-end');
    this.button(g4, 'export', null, 'Export Layout', 'Save a picture of this layout as SVG or PNG', () => this.toggleExport());
    const frame = el<HTMLButtonElement>(`<button type="button" class="fsh-icon-btn">${icon('fit', 16)}</button>`);
    frame.setAttribute('aria-label', t('Frame the layout'));
    frame.title = `${t('Frame the layout')} (F)`;
    frame.addEventListener('click', () => this.view.frame());
    this.win.tools.appendChild(frame);
    this.pop = this.exportPopover();
    this.win.body.appendChild(this.pop);
    const footer = this.win.status;
    const span = (cls: string): HTMLElement => { const s = el(`<span class="fsh-uv-st ${cls}"></span>`); footer.appendChild(s); return s; };
    this.status = { density: span('is-density'), stretch: span('is-stretch'), overlap: span('is-overlap'), charts: span('is-charts'), shared: span('is-shared'), note: span('is-note') };
    this.setSelect.addEventListener('change', () => { this.set = Number(this.setSelect.value) || 0; this.pictureFor = ''; this.schedule(0); });
    this.bg.addEventListener('change', () => this.setBackground(this.bg.value as Background));
    this.view.onSelect = () => this.paintButtons();
    this.view.onDrag = (d, done) => this.drag(d, done);
    this.view.onSeam = (c) => this.toggleSeam(c);
    this.win.root.addEventListener('keydown', (e) => this.key(e));
    this.win.onClose = () => { setHidden(this.pop, true); };
    for (const type of REFRESH_EVENTS) ctx.events.on(type, (e) => { if (e.source !== 'uv') this.schedule(); });
    ctx.events.on('ui.dispatched', (e) => { if (typeof e.name === 'string' && SELECTION_COMMANDS.test(e.name)) this.schedule(); });
    this.paintButtons();
    this.paintStatus();
  }

  get open(): boolean { return this.win.open; }

  show(): void {
    this.win.show();
    this.schedule(0);
    requestAnimationFrame(() => this.view.canvas.focus({ preventScroll: true }));
  }

  close(): void { this.win.close(); }

  private button(host: HTMLElement, id: string, glyph: UvIcon | null, label: string, tip: string, run: () => void, primary = false): void {
    const b = el<HTMLButtonElement>(`<button type="button" class="fsh-btn fsh-uv-btn${primary ? ' is-primary' : ''}">${glyph ? uvIcon(glyph) : ''}<span>${t(label)}</span></button>`);
    b.title = t(tip);
    b.addEventListener('click', run);
    host.appendChild(b);
    this.buttons.set(id, b);
  }

  private iconButton(host: HTMLElement, id: string, svg: string, label: string, run: () => void): void {
    const b = el<HTMLButtonElement>(`<button type="button" class="fsh-icon-btn">${svg}</button>`);
    b.setAttribute('aria-label', t(label));
    b.title = t(label);
    b.addEventListener('click', run);
    host.appendChild(b);
    this.buttons.set(id, b);
  }

  private key(e: KeyboardEvent): void {
    const target = e.target as HTMLElement;
    if (target.closest('input, select, textarea')) return;
    if (e.key === 'Escape') {
      if (!this.pop.hidden) setHidden(this.pop, true);
      else this.close();
      e.preventDefault();
    } else if (e.key === 'f' || e.key === 'F') {
      this.view.frame();
      e.preventDefault();
    } else if ((e.ctrlKey || e.metaKey) && (e.key === 'a' || e.key === 'A')) {
      this.view.selectAll();
      e.preventDefault();
    }
  }

  private schedule(delay = DEBOUNCE_MS): void {
    if (!this.win.open) return;
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.refresh(), delay);
  }

  private async refresh(): Promise<void> {
    if (!this.win.open) return;
    if (this.loading || this.busy || this.live) { this.again = true; return; }
    this.loading = true;
    try {
      const summary = parseSummary(await this.ctx.api.dispatch('scene.summary', {}));
      this.projectPath = summary?.document?.path ?? '';
      const nodes = new Map((summary?.nodes ?? []).map((n) => [String(n.id), n]));
      let part: Part | null = null;
      for (const id of summary?.selection ?? []) {
        const n = nodes.get(String(id));
        if (n && n.kind === 'part' && n.raw.mesh != null) { part = { id: String(n.id), name: n.name, mesh: String(n.raw.mesh) }; break; }
      }
      if (part?.mesh !== this.part?.mesh) { this.set = 0; this.pictureFor = ''; }
      this.part = part;
      if (!part) {
        this.layout = null;
        this.view.setLayout(null, false);
        this.paintAll();
        return;
      }
      const wantPicture = this.bg.value === 'picture' && this.pictureFor !== `${part.id}:${this.set}`;
      const raw = await this.ctx.api.dispatch(UV_CMD.layout, { node: part.id, set: this.set, binary: true, picture: wantPicture });
      const l = parseLayout(raw);
      if (l && wantPicture) this.loadPicture(l, part);
      if (l && this.set >= Math.max(1, l.sets)) this.set = 0;
      this.layout = l;
      this.view.edits = this.editsFor(l?.mesh ?? '');
      this.view.setLayout(l, !this.freshCharts);
      this.freshCharts = false;
      this.paintAll();
    } catch (err) {
      this.note(t('Could not read the UV layout: {reason}', { reason: errText(err) }), true);
    } finally {
      this.loading = false;
      if (this.again) { this.again = false; this.schedule(0); }
    }
  }

  private loadPicture(l: Layout, part: Part): void {
    this.pictureFor = `${part.id}:${this.set}`;
    if (!l.picture) { this.view.setPicture(null, false); return; }
    const img = new Image();
    const flip = l.picture.flipY;
    img.onload = () => this.view.setPicture(img, flip);
    img.src = `data:${l.picture.mime};base64,${l.picture.data}`;
  }

  private setBackground(b: Background): void {
    this.view.background = b;
    if (b === 'picture' && this.part && this.pictureFor !== `${this.part.id}:${this.set}`) this.schedule(0);
    this.view.draw();
  }

  private editsFor(mesh: string): Map<string, 'cut' | 'join'> {
    let m = this.seams.get(mesh);
    if (!m) { m = new Map(); this.seams.set(mesh, m); }
    return m;
  }

  private selectedCharts(): number[] {
    return [...this.view.selected].sort((a, b) => a - b);
  }

  private target(): Record<string, unknown> | null {
    return this.part ? { node: this.part.id, set: this.set } : null;
  }

  private async write(name: string, args: Record<string, unknown>, after?: (reply: Obj) => void): Promise<void> {
    const tgt = this.target();
    if (!tgt || this.busy || this.live) return;
    this.busy = true;
    this.paintButtons();
    this.note(t('Working...'), false, true);
    try {
      const reply = obj(await this.ctx.api.dispatch(name, { ...tgt, ...args }));
      const res = Object.keys(obj(reply.result)).length ? obj(reply.result) : reply;
      after?.(res);
      this.freshCharts = name !== UV_CMD.pack && name !== UV_CMD.relax;
      this.ctx.events.emit({ type: 'document.changed', source: 'uv' });
      this.note('', false);
    } catch (err) {
      this.note(errText(err), true);
    } finally {
      this.busy = false;
      this.paintButtons();
      this.schedule(0);
    }
  }

  private async unwrap(): Promise<void> {
    const edits = this.layout ? this.editsFor(this.layout.mesh) : new Map<string, 'cut' | 'join'>();
    const pairs = (kind: 'cut' | 'join'): number[][] => [...edits].filter(([, v]) => v === kind).map(([k]) => k.split(':').map(Number));
    await this.write(UV_CMD.unwrap, { seams: pairs('cut'), joins: pairs('join'), angle: ANGLE });
  }

  private async symmetrize(): Promise<void> {
    await this.write(UV_CMD.symmetrize, { axis: this.axis.value }, (r) => {
      if (typeof r.matched === 'number') this.ctx.toast(t('{matched} triangles now share the layout of their mirror image; {unmatched} have none.', { matched: r.matched, unmatched: Number(r.unmatched ?? 0) }));
    });
  }

  private async addSet(): Promise<void> {
    await this.write(UV_CMD.addSet, {}, (r) => { if (typeof r.set === 'number') this.set = r.set; });
  }

  private async copySet(): Promise<void> {
    await this.write(UV_CMD.copySet, { from: this.set }, (r) => { if (typeof r.set === 'number') this.set = r.set; });
  }

  private async removeSet(): Promise<void> {
    await this.write(UV_CMD.removeSet, {}, () => { this.set = Math.max(0, this.set - 1); });
  }

  private toggleSeams(): void {
    this.view.seamMode = !this.view.seamMode;
    setClass(this.view.canvas, 'is-seams', this.view.seamMode);
    this.paintButtons();
    this.view.draw();
  }

  private toggleHeat(): void {
    this.view.heat = !this.view.heat;
    this.paintButtons();
    this.view.draw();
  }

  private toggleSeam(corner: number): void {
    const l = this.layout;
    if (!l) return;
    const [a, b] = cornerEdge(l, corner);
    const key = edgeKey(a, b);
    const edits = this.editsFor(l.mesh);
    const isSeam = l.edges[corner] === 1;
    const now = edits.get(key);
    if (now) edits.delete(key);
    else edits.set(key, isSeam ? 'join' : 'cut');
    this.view.edits = edits;
    this.view.draw();
    this.paintStatus();
  }

  private drag(d: DragState, done: boolean): void {
    if (!this.part || this.busy) { this.view.dropPreview(); return; }
    if (!this.live) this.live = { sent: { kind: d.kind, translate: [0, 0], angle: 0, scale: 1, pivot: d.pivot }, pending: null, inflight: false, done: false, failed: false };
    this.live.pending = d;
    this.live.done ||= done;
    void this.pump();
  }

  private async pump(): Promise<void> {
    const lv = this.live;
    if (!lv || lv.inflight || !this.part) return;
    const p = lv.pending;
    const args: Record<string, unknown> = { node: this.part.id, set: this.set, charts: this.selectedCharts(), merge: true };
    let send = false;
    if (p && !lv.failed) {
      if (p.kind === 'move') {
        const dt = [p.translate[0] - lv.sent.translate[0], p.translate[1] - lv.sent.translate[1]];
        if (Math.abs(dt[0]) + Math.abs(dt[1]) > 1e-9) { args.translate = dt; send = true; }
      } else if (p.kind === 'rotate') {
        const da = p.angle - lv.sent.angle;
        if (Math.abs(da) > 1e-9) { args.rotate = (da * 180) / Math.PI; args.pivot = p.pivot; send = true; }
      } else {
        const ds = p.scale / lv.sent.scale;
        if (Math.abs(ds - 1) > 1e-9) { args.scale = ds; args.pivot = p.pivot; send = true; }
      }
    }
    if (send && p) {
      lv.inflight = true;
      try {
        await this.ctx.api.dispatch(UV_CMD.transform, args);
        lv.sent = { ...p };
        this.ctx.events.emit({ type: 'document.changed', source: 'uv' });
      } catch (err) {
        lv.failed = true;
        this.note(errText(err), true);
      } finally {
        lv.inflight = false;
      }
      void this.pump();
      return;
    }
    if (!lv.done) return;
    this.live = null;
    await this.ctx.api.dispatch('history.barrier', {}).catch(() => undefined);
    if (lv.failed) this.view.dropPreview();
    this.schedule(0);
  }

  private exportPopover(): HTMLElement {
    const pop = el(`<form class="fsh-uv-pop" hidden>
<label class="fsh-uv-row"><span>${t('Format')}</span><select class="fsh-input" data-k="format"><option value="png">PNG</option><option value="svg">SVG</option></select></label>
<label class="fsh-uv-row"><span>${t('Size')}</span><select class="fsh-input" data-k="size"><option value="1024">1024</option><option value="2048" selected>2048</option><option value="4096">4096</option></select></label>
<label class="fsh-uv-row is-check"><input type="checkbox" data-k="stretch"><span>${t('Colour by stretch')}</span></label>
<label class="fsh-uv-row is-path"><span>${t('File')}</span><input class="fsh-input" data-k="path" spellcheck="false" placeholder="${t('Leave empty to download')}"></label>
<div class="fsh-uv-actions"><button type="button" class="fsh-btn" data-k="cancel">${t('Cancel')}</button><button type="submit" class="fsh-btn is-primary">${t('Export')}</button></div>
</form>`);
    pop.addEventListener('submit', (e) => { e.preventDefault(); void this.exportLayout(); });
    q(pop, '[data-k="cancel"]').addEventListener('click', () => setHidden(pop, true));
    q<HTMLSelectElement>(pop, '[data-k="format"]').addEventListener('change', () => this.suggestPath(true));
    return pop;
  }

  private suggestPath(force: boolean): void {
    const input = q<HTMLInputElement>(this.pop, '[data-k="path"]');
    const fmt = q<HTMLSelectElement>(this.pop, '[data-k="format"]').value;
    if (!force && input.value) return;
    const dir = this.projectPath.replace(/[\\/][^\\/]*$/, '');
    if (!dir || !this.part) { if (force && input.value) input.value = input.value.replace(/\.(png|svg)$/i, `.${fmt}`); return; }
    const sep = dir.includes('\\') && !dir.includes('/') ? '\\' : '/';
    const name = (this.part.name || 'part').replace(/[^\w.-]+/g, '_');
    input.value = `${dir}${sep}${name}-uv${this.set + 1}.${fmt}`;
  }

  private toggleExport(): void {
    const show = this.pop.hidden;
    if (show) this.suggestPath(false);
    setHidden(this.pop, !show);
    if (show) q<HTMLSelectElement>(this.pop, '[data-k="format"]').focus();
  }

  private async exportLayout(): Promise<void> {
    const tgt = this.target();
    if (!tgt) return;
    const val = (k: string): string => q<HTMLInputElement | HTMLSelectElement>(this.pop, `[data-k="${k}"]`).value;
    const path = val('path').trim();
    const format = val('format');
    const args: Record<string, unknown> = { ...tgt, format, size: Number(val('size')), stretch: q<HTMLInputElement>(this.pop, '[data-k="stretch"]').checked };
    if (path) args.path = path;
    try {
      const reply = obj(await this.ctx.api.dispatch(UV_CMD.exportLayout, args));
      const r = Object.keys(obj(reply.result)).length ? obj(reply.result) : reply;
      if (typeof r.data_b64 === 'string') {
        const bin = atob(r.data_b64);
        const bytes = new Uint8Array(bin.length);
        for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
        const url = URL.createObjectURL(new Blob([bytes], { type: String(r.mime ?? 'application/octet-stream') }));
        const a = document.createElement('a');
        a.href = url;
        a.download = `${(this.part?.name || 'layout').replace(/[^\w.-]+/g, '_')}-uv${this.set + 1}.${format}`;
        a.click();
        window.setTimeout(() => URL.revokeObjectURL(url), 2000);
      } else {
        this.ctx.toast(t('Layout saved to {path}', { path: String(r.path ?? path) }));
      }
      setHidden(this.pop, true);
    } catch (err) {
      this.note(errText(err), true);
    }
  }

  private paintAll(): void {
    this.win.setTitle(this.part ? `${t('UV Editor')} · ${this.part.name || t('Part')}` : t('UV Editor'));
    const l = this.layout;
    setHidden(this.empty, !!(l && l.uvs.length));
    setText(q(this.empty, 'p'), !this.part ? t('Select a part to edit its UVs.') : !l ? t('Reading the layout...') : t('This part has no UVs yet. Unwrap it to make a layout.'));
    const n = Math.max(1, l?.sets ?? 0);
    const opts = this.setSelect.options;
    while (opts.length > n) this.setSelect.remove(opts.length - 1);
    for (let i = opts.length; i < n; i++) {
      const o = document.createElement('option');
      o.value = String(i);
      this.setSelect.appendChild(o);
    }
    for (let i = 0; i < n; i++) setText(opts[i], t('UV set {n}', { n: i + 1 }));
    setValue(this.setSelect, String(this.set));
    this.paintButtons();
    this.paintStatus();
  }

  private paintButtons(): void {
    const l = this.layout;
    const has = !!(this.part && l);
    const uvs = !!(l && l.uvs.length);
    const off = this.busy || !!this.live;
    const b = (id: string): HTMLButtonElement => this.buttons.get(id) as HTMLButtonElement;
    setDisabled(b('unwrap'), !has || off);
    for (const id of ['relax', 'pack', 'symmetry', 'export', 'copySet', 'removeSet']) setDisabled(b(id), !uvs || off);
    setDisabled(b('addSet'), !has || off || (l?.sets ?? 0) >= (l?.maxSets ?? 4));
    setDisabled(this.setSelect, !has || off || (l?.sets ?? 0) < 2);
    setDisabled(this.axis, !uvs || off);
    setPressed(b('seam'), this.view.seamMode);
    setPressed(b('heat'), this.view.heat);
    setAttr(b('unwrap'), 'aria-busy', this.busy ? 'true' : null);
    const relax = this.view.selected.size ? t('Even out stretch in the {n} selected charts', { n: this.view.selected.size }) : t('Even out stretch in the selected charts (all charts when none is selected)');
    setTitle(b('relax'), relax);
  }

  private paintStatus(): void {
    const l = this.layout;
    const s = this.status;
    if (!l || !l.uvs.length) {
      for (const k of ['density', 'stretch', 'overlap', 'charts', 'shared'] as const) setText(s[k], '');
    } else {
      const st = l.stats;
      const pxPerMm = st.mmPerUv > 0 ? STATUS_SIZE / st.mmPerUv : 0;
      setText(s.density, st.mmPerUv > 0 ? t('{mm} mm per UV · {px} px/mm at {size}', { mm: fixed(st.mmPerUv, 1), px: fixed(pxPerMm, 2), size: STATUS_SIZE }) : '');
      const flipped = st.flipped ? t(' · {n} flipped', { n: st.flipped }) : '';
      setText(s.stretch, t('Stretch {mean} mean · {worst} worst', { mean: fixed(st.mean, 2), worst: fixed(st.worst, 2) }) + flipped);
      setText(s.overlap, st.overlap == null ? '' : t('Overlap {pct}%', { pct: fixed(st.overlap * 100, 1) }));
      const edits = this.editsFor(l.mesh).size;
      setText(s.charts, t('{n} charts', { n: l.chartCount }) + (edits ? t(' · {n} seam edits', { n: edits }) : ''));
      const users = l.users.length;
      setText(s.shared, users > 1 ? t('Shared by {n} parts: edits change all of them', { n: users }) : '');
      setTitle(s.shared, users > 1 ? l.users.map((u) => u.name).join(', ') : '');
    }
    setClass(s.shared, 'is-warn', !!l && l.users.length > 1);
  }

  private note(text: string, error: boolean, pending = false): void {
    setText(this.status.note, text);
    setClass(this.status.note, 'is-error', error && !!text);
    setClass(this.status.note, 'is-pending', pending);
  }
}
