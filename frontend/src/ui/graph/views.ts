import { el, escapeHtml, q, setAttr, setClass, setText, setTitle, swapMedia } from '../../shell/dom';
import { t } from '../../i18n';
import { boolControl, colourControl, numberControl, selectControl, stepFor, type Control, type Edit } from './fields';
import { TYPE_WORDS, words } from './labels';
import { inputValue, materialInputType, OUTPUT_NODE, type Catalogue, type GNode, type SettingSpec, type SocketType, type SocketValue } from './model';
import { RampControl } from './ramp';
import type { TextureInfo } from './source';

export type Dir = 'in' | 'out';

export interface Sock {
  el: HTMLElement;
  row: HTMLElement;
  dir: Dir;
  name: string;
  ty: SocketType;
  label: string;
  dy: number;
}

export interface NodeHost {
  cat: Catalogue;
  textures(): TextureInfo[];
  editInput(node: number, socket: string, value: SocketValue, live: boolean): void;
  editSetting(node: number, name: string, value: unknown, live: boolean): void;
  addImage(node: number): void;
}

export const NODE_W = 208;
export const OUTPUT_W = 196;
const ADD_IMAGE = '__add';
const PROJECTIONS = ['uv', 'box', 'planar', 'cylindrical', 'spherical'] as const;
const SPACES = ['', 'srgb', 'linear', 'acescg', 'data'] as const;

export function shapeOf(n: GNode): string {
  return n.kind === 'constant' ? `constant:${Array.isArray(n.settings.value) ? 'colour' : 'float'}` : n.kind;
}

function sockHtml(dir: Dir, ty: SocketType, name: string): string {
  return `<button type="button" class="fsh-graph-sock is-${dir} is-${ty}" tabindex="-1" data-dir="${dir}" data-sock="${escapeHtml(name)}" data-ty="${ty}"></button>`;
}

abstract class BaseView {
  readonly el: HTMLElement;
  readonly sockets = new Map<string, Sock>();
  x = Number.NaN;
  y = Number.NaN;
  w = NODE_W;
  h = 0;
  protected readonly body: HTMLElement;
  private readonly head: HTMLElement;

  constructor(readonly id: number, title: string, extra: string) {
    this.el = el(`<div class="fsh-graph-node ${extra}" role="group" tabindex="-1" aria-selected="false" data-node="${id}"><header class="fsh-graph-node-head"><span class="fsh-graph-node-title"></span><span class="fsh-graph-node-badge" hidden>!</span></header><div class="fsh-graph-node-body"></div></div>`);
    this.head = q(this.el, '.fsh-graph-node-head');
    this.body = q(this.el, '.fsh-graph-node-body');
    setText(q(this.el, '.fsh-graph-node-title'), title);
  }

  place(x: number, y: number): boolean {
    if (x === this.x && y === this.y) return false;
    this.x = x;
    this.y = y;
    this.el.style.transform = `translate(${x}px, ${y}px)`;
    return true;
  }

  measure(): void {
    this.w = this.el.offsetWidth || this.w;
    this.h = this.el.offsetHeight;
    for (const s of this.sockets.values()) s.dy = s.row.offsetTop + s.row.offsetHeight / 2;
  }

  socketAt(dir: Dir, name: string): [number, number] | null {
    const s = this.sockets.get(`${dir}:${name}`);
    return s && Number.isFinite(this.x) ? [this.x + (dir === 'out' ? this.w : 0), this.y + s.dy] : null;
  }

  setSelected(on: boolean): void {
    setClass(this.el, 'is-selected', on);
    setAttr(this.el, 'aria-selected', on ? 'true' : 'false');
  }

  setError(message: string | null): void {
    setClass(this.el, 'is-error', message !== null);
    const badge = q(this.head, '.fsh-graph-node-badge');
    if (badge.hidden !== (message === null)) badge.hidden = message === null;
    setTitle(badge, message ?? '');
  }

  setLinked(name: string, on: boolean, to: string): void {
    const s = this.sockets.get(`in:${name}`);
    if (!s) return;
    setClass(s.row, 'is-linked', on);
    setAttr(s.el, 'aria-label', on ? t('{socket} input, linked from {from}', { socket: s.label, from: to }) : t('{socket} input, {type}', { socket: s.label, type: t(TYPE_WORDS[s.ty]) }));
  }

  protected addSocketRow(dir: Dir, name: string, ty: SocketType, label: string, control: Control | null): HTMLElement {
    const row = el(`<div class="fsh-graph-row is-${dir}">${sockHtml(dir, ty, name)}<span class="fsh-graph-row-label"></span></div>`);
    setText(q(row, '.fsh-graph-row-label'), label);
    if (control) { row.classList.add('has-field'); row.appendChild(control.el); }
    const sockEl = q(row, '.fsh-graph-sock');
    sockEl.setAttribute('aria-label', dir === 'out'
      ? t('{socket} output, {type}', { socket: label, type: t(TYPE_WORDS[ty]) })
      : t('{socket} input, {type}', { socket: label, type: t(TYPE_WORDS[ty]) }));
    this.body.appendChild(row);
    this.sockets.set(`${dir}:${name}`, { el: sockEl, row, dir, name, ty, label, dy: 0 });
    return row;
  }
}

export class NodeView extends BaseView {
  readonly kind: string;
  readonly shape: string;
  private readonly inputs = new Map<string, Control>();
  private readonly settings = new Map<string, Control>();
  private readonly rgba = new Map<string, number[]>();
  private ramp: RampControl | null = null;
  private texture: HTMLSelectElement | null = null;
  private texturesSig = '';

  constructor(private readonly host: NodeHost, node: GNode) {
    const spec = host.cat.byId.get(node.kind);
    super(node.id, t(spec?.label ?? words(node.kind)), `is-kind-${node.kind}${spec?.procedural ? ' is-pattern' : ''}`);
    this.kind = node.kind;
    this.shape = shapeOf(node);
    this.el.setAttribute('aria-label', t('{kind} node {id}', { kind: t(spec?.label ?? words(node.kind)), id: node.id }));
    const outputs = node.kind === 'constant' ? [{ name: 'value', ty: (Array.isArray(node.settings.value) ? 'colour' : 'float') as SocketType }] : (spec?.outputs ?? []);
    for (const o of outputs) this.addSocketRow('out', o.name, o.ty, t(words(o.name)), null);
    for (const s of spec?.settings ?? []) this.addSetting(node, s);
    for (const i of spec?.inputs ?? []) {
      const id = node.id, name = i.name;
      const edit: Edit = (v, live) => host.editInput(id, name, v as SocketValue, live);
      let control: Control | null = null;
      if (i.ty === 'float') control = numberControl(words(name), { step: stepFor(i.default[0]) }, edit);
      else if (i.ty === 'colour') control = colourControl(words(name), edit);
      this.addSocketRow('in', name, i.ty, t(words(name)), control);
      if (control) this.inputs.set(name, control);
    }
    this.update(node);
  }

  update(node: GNode): void {
    const spec = this.host.cat.byId.get(node.kind);
    for (const i of spec?.inputs ?? []) this.inputs.get(i.name)?.set(inputValue(i, node));
    for (const [name, c] of this.settings) c.set(node.settings[name]);
    if (this.ramp) this.ramp.setInterpolation(String(node.settings.interpolation ?? 'linear'));
    this.refreshTextures();
    const tex = this.texture;
    if (tex) {
      const v = node.settings.texture;
      const want = v === null || v === undefined ? '' : String(v);
      if (tex.value !== want && document.activeElement !== tex) tex.value = want;
    }
  }

  refreshTextures(): void {
    const tex = this.texture;
    if (!tex) return;
    const list = this.host.textures();
    const sig = list.map((x) => `${x.key}=${x.name}`).join('|');
    if (sig === this.texturesSig) return;
    this.texturesSig = sig;
    const keep = tex.value;
    const want: Array<[string, string]> = [['', t('None')], ...list.map((x): [string, string] => [x.key, x.name]), [ADD_IMAGE, t('Add image...')]];
    const have = new Map<string, HTMLOptionElement>();
    for (const o of Array.from(tex.options)) have.set(o.value, o);
    want.forEach(([value, label], i) => {
      let o = have.get(value);
      if (!o) { o = document.createElement('option'); o.value = value; }
      if (o.textContent !== label) o.textContent = label;
      if (value !== '' && value !== ADD_IMAGE) o.setAttribute('data-no-i18n', '');
      if (tex.options[i] !== o) tex.insertBefore(o, tex.options[i] ?? null);
      have.delete(value);
    });
    for (const o of have.values()) o.remove();
    tex.value = keep;
  }

  private addRow(control: Control): void {
    const row = el('<div class="fsh-graph-row is-setting"></div>');
    row.appendChild(control.el);
    this.body.appendChild(row);
  }

  private addSetting(node: GNode, s: SettingSpec): void {
    const id = node.id, name = s.name;
    const edit: Edit = (v, live) => this.host.editSetting(id, name, v, live);
    let c: Control | null = null;
    switch (s.kind) {
      case 'enum': c = selectControl(words(name), s.values.map((v) => [v, words(v)] as const), edit); break;
      case 'u32': c = numberControl(words(name), { step: 1, min: 0, integer: true }, edit); break;
      case 'bool': c = boolControl(words(name), edit); break;
      case 'colour_space': {
        const sel = selectControl(words(name), SPACES.map((v) => [v, v ? words(v) : 'Automatic'] as const), (v, live) => edit(v === '' ? null : v, live));
        c = sel;
        break;
      }
      case 'rgba': {
        const col = colourControl(words(name), (v, live) => {
          const cur = this.currentRgba(name);
          const rgb = v as number[];
          edit([rgb[0], rgb[1], rgb[2], cur[3] ?? 1], live);
        });
        c = { el: col.el, set: (v) => { if (Array.isArray(v)) { this.rgba.set(name, v.map(Number)); col.set(v); } } };
        break;
      }
      case 'projection': {
        const sel = selectControl(words(name), PROJECTIONS.map((v) => [v, words(v)] as const), (v, live) => edit(v === 'box' ? { kind: 'box', blend: 0.5 } : v === 'uv' ? { kind: 'uv', set: 0 } : { kind: v }, live));
        c = { el: sel.el, set: (v) => sel.set((v && typeof v === 'object' ? (v as Record<string, unknown>).kind : 'uv') ?? 'uv') };
        break;
      }
      case 'transform': this.addTransform(id, name); return;
      case 'texture': this.addTexture(id); return;
      case 'stops': {
        this.ramp = new RampControl(edit);
        const row = el('<div class="fsh-graph-row is-ramp"></div>');
        row.appendChild(this.ramp.el);
        this.body.appendChild(row);
        this.settings.set(name, this.ramp);
        return;
      }
      case 'value': this.addConstant(node); return;
      default: return;
    }
    if (c) { this.addRow(c); this.settings.set(name, c); }
  }

  private currentRgba(name: string): number[] { return this.rgba.get(name) ?? [0.5, 0.5, 0.5, 1]; }

  private addTransform(id: number, name: string): void {
    let cur: Record<string, unknown> = {};
    const pair = (v: unknown, i: number, d: number): number => (Array.isArray(v) && typeof v[i] === 'number' ? v[i] as number : d);
    const send = (patch: Record<string, unknown>, live: boolean): void => { cur = { ...cur, ...patch }; this.host.editSetting(id, name, cur, live); };
    const parts: Array<[string, (v: number) => Record<string, unknown>, (o: Record<string, unknown>) => number, number]> = [
      ['Scale X', (v) => ({ scale: [v, pair(cur.scale, 1, 1)] }), (o) => pair(o.scale, 0, 1), 0.01],
      ['Scale Y', (v) => ({ scale: [pair(cur.scale, 0, 1), v] }), (o) => pair(o.scale, 1, 1), 0.01],
      ['Rotation', (v) => ({ rotation: (v * Math.PI) / 180 }), (o) => Math.round(((Number(o.rotation) || 0) * 180) / Math.PI * 100) / 100, 1],
      ['Offset X', (v) => ({ offset: [v, pair(cur.offset, 1, 0)] }), (o) => pair(o.offset, 0, 0), 0.01],
      ['Offset Y', (v) => ({ offset: [pair(cur.offset, 0, 0), v] }), (o) => pair(o.offset, 1, 0), 0.01],
    ];
    const controls = parts.map(([label, patch, , step]) => {
      const c = numberControl(label, { step }, (v, live) => send(patch(v as number), live));
      this.addRow(c);
      return c;
    });
    this.settings.set(name, {
      el: this.body,
      set: (v) => {
        cur = v && typeof v === 'object' ? { ...(v as Record<string, unknown>) } : {};
        parts.forEach(([, , read], i) => controls[i].set(read(cur)));
      },
    });
  }

  private addTexture(id: number): void {
    const row = el(`<div class="fsh-graph-row is-setting"><label class="fsh-graph-field is-select"><span class="fsh-graph-field-label">${escapeHtml(t(words('texture')))}</span><select class="fsh-input fsh-graph-select" aria-label="${escapeHtml(t(words('texture')))}"></select></label></div>`);
    const sel = q<HTMLSelectElement>(row, 'select');
    this.texture = sel;
    let last = '';
    sel.addEventListener('focus', () => { last = sel.value; });
    sel.addEventListener('change', () => {
      if (sel.value === ADD_IMAGE) { sel.value = last; this.host.addImage(id); return; }
      last = sel.value;
      this.host.editSetting(id, 'texture', sel.value === '' ? null : Number(sel.value), false);
    });
    this.body.appendChild(row);
    this.refreshTextures();
  }

  private addConstant(node: GNode): void {
    const id = node.id;
    const colour = Array.isArray(node.settings.value);
    const type = selectControl('Type', [['float', 'Number'], ['colour', 'Colour']], (v) => {
      this.host.editSetting(id, 'value', v === 'colour' ? [0.5, 0.5, 0.5] : 0.5, false);
    });
    type.set(colour ? 'colour' : 'float');
    this.addRow(type);
    const edit: Edit = (v, live) => this.host.editSetting(id, 'value', v, live);
    const c = colour ? colourControl(words('value'), edit) : numberControl(words('value'), { step: 0.01 }, edit);
    this.addRow(c);
    this.settings.set('value', c);
  }
}

export class OutputView extends BaseView {
  private readonly swatch: HTMLImageElement;
  private readonly box: HTMLElement;

  constructor(cat: Catalogue) {
    super(OUTPUT_NODE, t('Material output'), 'is-output');
    this.w = OUTPUT_W;
    this.el.setAttribute('aria-label', t('Material output'));
    this.box = el(`<div class="fsh-graph-preview is-empty"><img alt="" decoding="async" draggable="false"></div>`);
    this.swatch = q<HTMLImageElement>(this.box, 'img');
    this.swatch.alt = t('Material preview');
    this.body.appendChild(this.box);
    for (const i of cat.inputs) {
      if (!i.graph) continue;
      this.addSocketRow('in', i.name, materialInputType(cat, i.name), t(words(i.name)), null);
    }
  }

  async setPreview(src: string | null): Promise<void> {
    if (!src) return;
    try { await swapMedia(this.swatch, src); } catch { return; }
    setClass(this.box, 'is-empty', false);
  }
}
