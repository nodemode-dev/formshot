import './measure.css';
import { el, q, setAttr, setDisabled, setHidden, setPressed, setText, setTitle } from '../../shell/dom';
import { registerCommands } from '../../shell/registry';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { addOverlayLayer, invalidateOverlays } from '../overlay';
import type { Point, ViewportSession } from '../viewport-input';
import { paintMeasurements } from './draw';
import { measureIcon } from './icons';
import {
  ADD_ANGLE, ADD_DISTANCE, ADD_SIZE, CLEAR, LIST, NEEDED, PICK, REMOVE, SET, VIEW_PICK, parseList, pickedOf,
  type MeasureList, type PickedPoint, type ToolMode,
} from './model';
import { MeasurePanel } from './panel';

const STORE = 'formshot.measure';
const QUIET = /^(measure\.(list|pick)|view\.|camera\.|render\.|selection\.|scene\.summary|scene\.meshes|scene\.mesh_data|history\.barrier)/;
const MODES: readonly ToolMode[] = ['distance', 'angle', 'size'];
const MODE_COMMAND: Record<ToolMode, string> = { distance: ADD_DISTANCE, angle: ADD_ANGLE, size: ADD_SIZE };
const MODE_LABEL: Record<ToolMode, string> = { distance: 'Measure Distance', angle: 'Measure Angle', size: 'Measure Size Box' };
const MODE_KEYS: Record<ToolMode, string> = { distance: ' (Shift+M)', angle: '', size: '' };

interface Stored { panel: boolean; ownAxes: boolean }

function load(): Stored {
  try {
    const raw = JSON.parse(localStorage.getItem(STORE) ?? '{}') as Partial<Stored>;
    return { panel: raw.panel === true, ownAxes: raw.ownAxes === true };
  } catch { return { panel: false, ownAxes: false }; }
}

function hintFor(mode: ToolMode, pending: number): string {
  if (mode === 'size') return 'Click a part to measure its size box, or select parts and choose the tool again.';
  if (mode === 'angle') return ['Click the corner of the angle.', 'Click the end of the first arm.', 'Click the end of the second arm.'][pending] ?? '';
  return pending === 0 ? 'Click the first point. Hold Shift to snap to a corner.' : 'Click the second point. Hold Shift to snap to a corner.';
}

class MeasureTool {
  private readonly ws: Workspace;
  private mode: ToolMode | null = null;
  private pending: PickedPoint[] = [];
  private hover: Point | null = null;
  private data: MeasureList | null = null;
  private highlight: string | null = null;
  private stored = load();
  private fetching = false;
  private again = false;
  private chain: Promise<void> = Promise.resolve();
  private accent = '#f97316';
  private readonly buttons: HTMLButtonElement[];
  private readonly listBtn: HTMLButtonElement;
  private readonly hint: HTMLElement;
  private readonly hintText: HTMLElement;
  private readonly panel: MeasurePanel;

  constructor(private readonly s: ViewportSession) {
    this.ws = s.camera.ws;
    const host = s.target.parentElement ?? s.target;
    const island = el(`<div class="fsh-ws-island fsh-ms-island" role="toolbar" aria-label="Measure">
  ${MODES.map((m) => `<button class="fsh-ws-tool" type="button" data-ms-mode="${m}" title="${MODE_LABEL[m]}${MODE_KEYS[m]}" aria-label="${MODE_LABEL[m]}" aria-pressed="false">${measureIcon(m)}</button>`).join('')}
  <span class="fsh-ms-sep" aria-hidden="true"></span>
  <button class="fsh-ws-tool fsh-ms-list-btn" type="button" title="Measurements" aria-label="Measurements" aria-pressed="false">${measureIcon('list')}</button>
</div>`);
    this.hint = el('<div class="fsh-ms-hint" role="status" hidden><span class="fsh-ms-hint-text"></span><span class="fsh-ms-hint-esc">Esc stops measuring.</span></div>');
    host.append(island, this.hint);
    this.hintText = q(this.hint, '.fsh-ms-hint-text');
    this.buttons = [...island.querySelectorAll<HTMLButtonElement>('[data-ms-mode]')];
    this.listBtn = q<HTMLButtonElement>(island, '.fsh-ms-list-btn');
    for (const b of this.buttons) b.addEventListener('click', () => this.choose(b.dataset.msMode as ToolMode));
    this.listBtn.addEventListener('click', () => this.setPanel(!this.panel.open));
    this.panel = new MeasurePanel(host, {
      rename: (id, name) => void this.edit(SET, { id, name }),
      show: (id, visible) => void this.edit(SET, { id, visible }),
      remove: (id) => void this.edit(REMOVE, { id }),
      clear: () => void this.edit(CLEAR, {}),
      precision: (digits) => void this.edit(SET, { precision: digits }),
      highlight: (id) => { if (this.highlight !== id) { this.highlight = id; invalidateOverlays(); } },
      close: () => this.setPanel(false),
      ownAxes: (on) => { this.stored.ownAxes = on; this.save(); },
    });
    this.panel.setOwnAxes(this.stored.ownAxes);
    this.setPanel(this.stored.panel);

    addOverlayLayer((ctx, overlay) => paintMeasurements(ctx, overlay, s.camera, {
      items: this.data?.items ?? [], pending: this.pending.map((p) => p.point), hover: this.hover,
      mode: this.mode, highlight: this.highlight, accent: this.accent,
    }));
    registerCommands([
      { id: 'measure.tool', label: 'Measure', group: 'View', keys: ['Shift+M'], description: 'Measure distances in the viewport; choose again to stop.', run: () => this.choose(this.mode ?? 'distance') },
      { id: 'measure.panel', label: 'Measurements List', group: 'View', checked: () => this.panel.open, run: () => this.setPanel(!this.panel.open) },
    ]);
    const client = this.ws.client;
    client.onDispatch((n) => { if (!QUIET.test(n.name)) this.refresh(); });
    client.onSummary(() => this.refresh());
    client.onCatalogue(() => { this.paintTools(); this.refresh(); });
    client.onState(() => this.paintTools());
    window.addEventListener('keydown', (e) => this.key(e), true);
    s.setTool({ click: (p, m, double) => this.click(p, m.shift, double), hover: (p) => this.hoverAt(p) });
    this.readAccent();
    this.paintTools();
  }

  private readAccent(): void {
    const v = getComputedStyle(this.s.target).getPropertyValue('--accent-color').trim();
    if (v) this.accent = v;
  }

  private save(): void {
    try { localStorage.setItem(STORE, JSON.stringify(this.stored)); } catch { return; }
  }

  private setPanel(open: boolean): void {
    this.panel.setOpen(open);
    setPressed(this.listBtn, open);
    if (this.stored.panel !== open) { this.stored.panel = open; this.save(); }
    if (open) this.refresh();
  }

  private choose(mode: ToolMode): void {
    if (mode === 'size') {
      const sel = (this.ws.client.summary?.selection ?? []).map(String);
      if (sel.length && this.mode !== 'size') { void this.addSize(sel); return; }
    }
    if (this.mode === mode) { this.stop(); return; }
    if (!this.ws.canRun(MODE_COMMAND[mode])) { this.ws.client.message(this.ws.why(MODE_COMMAND[mode]), 'error'); return; }
    this.readAccent();
    this.mode = mode;
    this.pending = [];
    this.paintTools();
    invalidateOverlays();
  }

  private stop(): void {
    this.mode = null;
    this.pending = [];
    this.hover = null;
    this.paintTools();
    invalidateOverlays();
  }

  private key(e: KeyboardEvent): void {
    if (e.key !== 'Escape' || !this.mode) return;
    const target = e.target as HTMLElement | null;
    if (target && (target.tagName === 'INPUT' || target.tagName === 'TEXTAREA' || target.isContentEditable)) return;
    e.preventDefault();
    e.stopPropagation();
    if (this.pending.length) { this.pending = []; this.paintTools(); invalidateOverlays(); } else this.stop();
  }

  private hoverAt(p: Point | null): void {
    if (!this.mode) { if (this.hover) { this.hover = null; invalidateOverlays(); } return; }
    this.hover = p;
    if (this.pending.length) invalidateOverlays();
  }

  private click(p: Point, snap: boolean, double: boolean): boolean {
    if (!this.mode) return false;
    if (double) return true;
    this.chain = this.chain.then(() => this.pickAt(p, snap));
    return true;
  }

  private async pickAt(p: Point, snap: boolean): Promise<void> {
    const mode = this.mode;
    if (!mode) return;
    const r = this.s.frame();
    const width = r.width, height = r.height;
    if (width < 1 || height < 1 || p.x < 0 || p.y < 0 || p.x > width || p.y > height) return;
    const client = this.ws.client;
    const name = this.ws.canRun(PICK) ? PICK : this.ws.canRun(VIEW_PICK) ? VIEW_PICK : null;
    if (!name) { client.message(this.ws.why(PICK), 'error'); return; }
    const args: Record<string, unknown> = { x: p.x, y: p.y, width, height };
    if (name === PICK) args.snap = snap ? 'vertex' : 'none';
    let hit: PickedPoint | null = null;
    try { hit = pickedOf(await client.dispatch(name, args)); } catch (err) {
      client.message(err instanceof Error ? err.message : String(err), 'error');
      return;
    }
    if (this.mode !== mode) return;
    if (!hit) { client.message(t('Click on a part to place a point')); return; }
    if (mode === 'size') { await this.addSize([hit.node]); return; }
    this.pending.push(hit);
    this.paintTools();
    invalidateOverlays();
    if (this.pending.length < NEEDED[mode]) return;
    const pts = this.pending.map((x) => ({ node: x.node, point: x.point }));
    this.pending = [];
    this.paintTools();
    if (mode === 'distance') await this.edit(ADD_DISTANCE, { a: pts[0], b: pts[1] });
    else await this.edit(ADD_ANGLE, { vertex: pts[0], a: pts[1], b: pts[2] });
    invalidateOverlays();
  }

  private async addSize(nodes: string[]): Promise<void> {
    const args: Record<string, unknown> = { nodes };
    if (this.stored.ownAxes) args.frame = 'local';
    await this.edit(ADD_SIZE, args);
  }

  private async edit(name: string, args: Record<string, unknown>): Promise<void> {
    await this.ws.run(name, args);
    this.refresh();
  }

  private refresh(): void {
    if (!this.ws.canRun(LIST)) {
      if (this.data) { this.data = null; this.paintList(); }
      return;
    }
    if (this.fetching) { this.again = true; return; }
    this.fetching = true;
    void this.ws.client.dispatch(LIST, {}).then((reply) => {
      const next = parseList(reply);
      if (next) { this.data = next; this.paintList(); }
    }, () => undefined).finally(() => {
      this.fetching = false;
      if (this.again) { this.again = false; this.refresh(); }
    });
  }

  private paintList(): void {
    this.panel.update(this.data, this.ws.canRun(SET));
    if (this.highlight && !this.data?.items.some((i) => i.id === this.highlight)) this.highlight = null;
    invalidateOverlays();
  }

  private paintTools(): void {
    for (const b of this.buttons) {
      const mode = b.dataset.msMode as ToolMode;
      setPressed(b, this.mode === mode);
      const can = this.ws.canRun(MODE_COMMAND[mode]);
      setDisabled(b, !can);
      setTitle(b, can ? `${t(MODE_LABEL[mode])}${MODE_KEYS[mode]}` : this.ws.why(MODE_COMMAND[mode]));
    }
    setDisabled(this.listBtn, !this.ws.canRun(LIST));
    setAttr(this.s.target.parentElement, 'data-measuring', this.mode ?? null);
    setHidden(this.hint, this.mode === null);
    setText(this.hintText, this.mode ? t(hintFor(this.mode, this.pending.length)) : '');
  }
}

export function mountMeasure(s: ViewportSession): void {
  new MeasureTool(s);
}