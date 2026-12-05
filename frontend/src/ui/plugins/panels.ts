import { el, q, setAttr, setChecked, setClass, setDisabled, setHidden, setText, setTitle, setValue, inTauri } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { NumberField } from '../number-field';
import { pluginIcon } from './icons';
import { sendPanelValue, type PanelDecl, type PanelField, type PluginInfo, type Values } from './service';
import type { PluginStore } from './store';

const W = 300;
const STORE = 'formshot.plugins.panel.';
const LIVE_TEXT_MS = 250;

interface Field {
  readonly root: HTMLElement;
  set(value: unknown): void;
  enable(on: boolean, why: string): void;
}

type Send = (value: unknown, live: boolean) => void;

const isRgb = (v: unknown): v is number[] => Array.isArray(v) && v.length >= 3 && v.slice(0, 3).every((n) => typeof n === 'number' && Number.isFinite(n));
const hex2 = (n: number): string => Math.round(Math.min(1, Math.max(0, n)) * 255).toString(16).padStart(2, '0');

function toHex(v: unknown): string {
  if (typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v.trim())) return v.trim().toLowerCase();
  if (typeof v === 'string' && /^#[0-9a-f]{3}$/i.test(v.trim())) return '#' + v.trim().slice(1).split('').map((c) => c + c).join('').toLowerCase();
  if (isRgb(v)) {
    const big = v.slice(0, 3).some((n) => n > 1);
    return '#' + v.slice(0, 3).map((n) => hex2(big ? n / 255 : n)).join('');
  }
  return '#808080';
}

function fromHex(hex: string, like: unknown): unknown {
  if (!isRgb(like)) return hex;
  const big = like.slice(0, 3).some((n) => n > 1);
  const parts = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
  return big ? parts.map((n) => Math.round(n * 255)) : parts.map((n) => +n.toFixed(4));
}

async function pickPath(directory: boolean, title: string): Promise<string | null> {
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const picked = await invoke<string | string[] | null>('plugin:dialog|open', { options: { multiple: false, directory, title } });
    if (picked === null) return null;
    return Array.isArray(picked) ? picked[0] ?? null : picked;
  } catch {
    return null;
  }
}

function labelled(f: PanelField, control: string): HTMLElement {
  const root = el(`<label class="fsh-plg-f"><span class="fsh-plg-f-label" data-no-i18n></span>${control}</label>`);
  setText(q(root, '.fsh-plg-f-label'), f.label);
  return root;
}

function numberField(f: PanelField, send: Send): Field {
  const step = f.step ?? (f.min !== undefined && f.max !== undefined && f.max - f.min <= 2 ? 0.01 : 1);
  const opts: ConstructorParameters<typeof NumberField>[0] = {
    label: f.label,
    step,
    integer: Number.isInteger(step) && (f.min === undefined || Number.isInteger(f.min)),
    onInput: (v) => send(v, true),
    onCommit: (v) => send(v, false),
  };
  if (f.min !== undefined) opts.min = f.min;
  if (f.max !== undefined) opts.max = f.max;
  const nf = new NumberField(opts);
  const root = el('<div class="fsh-plg-f is-num"></div>');
  root.appendChild(nf.root);
  return {
    root,
    set: (v) => { if (typeof v === 'number') nf.set(v); else if (typeof v === 'string' && v.trim() && Number.isFinite(Number(v))) nf.set(Number(v)); },
    enable: (on, why) => nf.setDisabled(!on, why),
  };
}

function textField(f: PanelField, send: Send): Field {
  const root = labelled(f, '<input class="fsh-input" type="text" spellcheck="false" autocomplete="off" data-no-i18n>');
  const input = q<HTMLInputElement>(root, 'input');
  let timer = 0;
  input.addEventListener('input', () => {
    window.clearTimeout(timer);
    timer = window.setTimeout(() => send(input.value, true), LIVE_TEXT_MS);
  });
  input.addEventListener('change', () => { window.clearTimeout(timer); send(input.value, false); });
  input.addEventListener('keydown', (e) => e.stopPropagation());
  return {
    root,
    set: (v) => setValue(input, v === undefined || v === null ? '' : String(v)),
    enable: (on, why) => { setDisabled(input, !on); setTitle(input, why); },
  };
}

function toggleField(f: PanelField, send: Send): Field {
  const root = labelled(f, '<span class="fsh-plg-switch"><input type="checkbox" role="switch"><span class="fsh-plg-track" aria-hidden="true"></span></span>');
  root.classList.add('is-toggle');
  const input = q<HTMLInputElement>(root, 'input');
  input.addEventListener('change', () => send(input.checked, false));
  return {
    root,
    set: (v) => setChecked(input, v === true || v === 'true' || v === 1),
    enable: (on, why) => { setDisabled(input, !on); setTitle(root, why); },
  };
}

function choiceField(f: PanelField, send: Send): Field {
  const root = labelled(f, '<select class="fsh-input" data-no-i18n></select>');
  const select = q<HTMLSelectElement>(root, 'select');
  for (const o of f.options) {
    const opt = document.createElement('option');
    opt.value = o;
    opt.textContent = o;
    select.appendChild(opt);
  }
  select.addEventListener('change', () => send(select.value, false));
  return {
    root,
    set: (v) => { if (typeof v === 'string' && f.options.includes(v)) setValue(select, v); else if (typeof v === 'number' && f.options[v] !== undefined) setValue(select, f.options[v]); },
    enable: (on, why) => { setDisabled(select, !on); setTitle(select, why); },
  };
}

function colourField(f: PanelField, send: Send): Field {
  const root = labelled(f, '<span class="fsh-plg-colour"><input type="color" class="fsh-plg-swatch"><input class="fsh-input fsh-plg-hex" type="text" spellcheck="false" autocomplete="off" maxlength="7" data-no-i18n></span>');
  const swatch = q<HTMLInputElement>(root, '.fsh-plg-swatch');
  const hex = q<HTMLInputElement>(root, '.fsh-plg-hex');
  let like: unknown = f.default;
  let raf = 0;
  swatch.addEventListener('input', () => {
    setValue(hex, swatch.value);
    if (raf) return;
    raf = requestAnimationFrame(() => { raf = 0; send(fromHex(swatch.value, like), true); });
  });
  swatch.addEventListener('change', () => { setValue(hex, swatch.value); send(fromHex(swatch.value, like), false); });
  hex.addEventListener('change', () => {
    const v = toHex(hex.value.startsWith('#') ? hex.value : `#${hex.value}`);
    swatch.value = v;
    hex.value = v;
    send(fromHex(v, like), false);
  });
  hex.addEventListener('keydown', (e) => e.stopPropagation());
  return {
    root,
    set: (v) => { if (v === undefined || v === null) return; if (isRgb(v)) like = v; const h = toHex(v); setValue(swatch, h); setValue(hex, h); },
    enable: (on, why) => { setDisabled(swatch, !on); setDisabled(hex, !on); setTitle(root, why); },
  };
}

function pathField(f: PanelField, send: Send, directory: boolean): Field {
  const root = labelled(f, `<span class="fsh-plg-path"><input class="fsh-input" type="text" spellcheck="false" autocomplete="off" data-no-i18n><button type="button" class="fsh-btn is-sm fsh-plg-choose">${icon(directory ? 'folder' : 'file', 14)}</button></span>`);
  const input = q<HTMLInputElement>(root, 'input');
  const choose = q<HTMLButtonElement>(root, '.fsh-plg-choose');
  input.placeholder = directory ? t('Folder path') : t('File path');
  const tip = directory ? t('Choose a folder') : t('Choose a file');
  setAttr(choose, 'aria-label', tip);
  setTitle(choose, tip);
  setClass(root, 'is-browser', !inTauri());
  input.addEventListener('change', () => send(input.value.trim(), false));
  input.addEventListener('keydown', (e) => e.stopPropagation());
  choose.addEventListener('click', () => void pickPath(directory, f.label).then((p) => {
    if (!p) return;
    input.value = p;
    send(p, false);
  }));
  return {
    root,
    set: (v) => setValue(input, typeof v === 'string' ? v : ''),
    enable: (on, why) => { setDisabled(input, !on); setDisabled(choose, !on); setTitle(root, why); },
  };
}

function labelField(f: PanelField): Field {
  const root = el('<p class="fsh-plg-f is-label fsh-selectable" data-no-i18n></p>');
  setText(root, f.label);
  return {
    root,
    set: (v) => setText(root, typeof v === 'string' && v ? v : typeof v === 'number' ? String(v) : f.label),
    enable: () => undefined,
  };
}

function buttonField(f: PanelField, send: Send): Field {
  const root = el('<div class="fsh-plg-f is-button"><button type="button" class="fsh-btn" data-no-i18n></button></div>');
  const b = q<HTMLButtonElement>(root, 'button');
  setText(b, f.label);
  b.addEventListener('click', () => send(true, false));
  return {
    root,
    set: () => undefined,
    enable: (on, why) => { setDisabled(b, !on); setTitle(b, why); },
  };
}

function makeField(f: PanelField, send: Send): Field {
  switch (f.kind) {
    case 'number': return numberField(f, send);
    case 'text': return textField(f, send);
    case 'toggle': return toggleField(f, send);
    case 'choice': return choiceField(f, send);
    case 'colour': return colourField(f, send);
    case 'file': return pathField(f, send, false);
    case 'folder': return pathField(f, send, true);
    case 'label': return labelField(f);
    case 'button': return buttonField(f, send);
  }
}

export const panelKey = (id: string, panel: string): string => `${id}\n${panel}`;
export const panelShape = (p: PanelDecl): string => JSON.stringify(p);

export class PanelWindow {
  readonly root: HTMLElement;
  readonly shape: string;
  private readonly fields = new Map<string, Field>();
  private readonly status: HTMLElement;
  private readonly live = new Map<string, unknown>();
  private readonly busy = new Set<string>();
  private raf = 0;
  private x = 0;
  private y = 0;
  private live_ = false;

  constructor(host: HTMLElement, private readonly store: PluginStore, private readonly plugin: string, readonly decl: PanelDecl, index: number) {
    this.shape = panelShape(decl);
    this.root = el(`<section class="fsh-plg-panel" role="dialog" aria-modal="false" hidden>
<header class="fsh-plg-panel-head"><span class="fsh-plg-panel-mark">${pluginIcon('panel', 14)}</span><h2 class="fsh-plg-panel-title" data-no-i18n></h2><span class="fsh-plg-panel-from" data-no-i18n></span><button type="button" class="fsh-icon-btn fsh-plg-panel-x">${icon('close', 14)}</button></header>
<div class="fsh-plg-panel-body"></div>
<footer class="fsh-plg-panel-status" aria-live="polite"></footer>
</section>`);
    setText(q(this.root, '.fsh-plg-panel-title'), decl.title);
    setAttr(this.root, 'aria-label', decl.title);
    const x = q<HTMLButtonElement>(this.root, '.fsh-plg-panel-x');
    setAttr(x, 'aria-label', t('Close'));
    setTitle(x, t('Close'));
    x.addEventListener('click', () => this.close());
    this.status = q(this.root, '.fsh-plg-panel-status');
    const body = q(this.root, '.fsh-plg-panel-body');
    for (const f of decl.fields) {
      const field = makeField(f, (v, liveSend) => this.send(f.id, v, liveSend));
      field.root.dataset.field = f.id;
      field.root.dataset.kind = f.kind;
      if (f.default !== undefined) field.set(f.default);
      this.fields.set(f.id, field);
      body.appendChild(field.root);
    }
    if (!decl.fields.length) {
      const p = el('<p class="fsh-plg-panel-empty"></p>');
      setText(p, t('This panel has no fields.'));
      body.appendChild(p);
    }
    this.root.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !e.defaultPrevented) { e.stopPropagation(); this.close(); } });
    const saved = this.saved();
    this.x = saved?.x ?? window.innerWidth - W - 24 - index * 24;
    this.y = saved?.y ?? 72 + index * 24;
    this.drag(q(this.root, '.fsh-plg-panel-head'));
    host.appendChild(this.root);
  }

  get open(): boolean { return !this.root.hidden; }

  private saved(): { x: number; y: number } | null {
    try {
      const v = JSON.parse(sessionStorage.getItem(STORE + panelKey(this.plugin, this.decl.id)) ?? 'null') as { x?: unknown; y?: unknown } | null;
      return v && typeof v.x === 'number' && typeof v.y === 'number' ? { x: v.x, y: v.y } : null;
    } catch { return null; }
  }

  private place(): void {
    const x = Math.round(Math.min(Math.max(this.x, 40 - W), window.innerWidth - 40));
    const y = Math.round(Math.min(Math.max(this.y, 0), window.innerHeight - 36));
    this.x = x;
    this.y = y;
    const tr = `translate(${x}px, ${y}px)`;
    if (this.root.style.transform !== tr) this.root.style.transform = tr;
  }

  private drag(head: HTMLElement): void {
    let pointer = -1, sx = 0, sy = 0, fx = 0, fy = 0;
    head.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 || (e.target as HTMLElement).closest('button')) return;
      pointer = e.pointerId; sx = e.clientX; sy = e.clientY; fx = this.x; fy = this.y;
      head.setPointerCapture(e.pointerId);
      e.preventDefault();
    });
    head.addEventListener('pointermove', (e) => {
      if (e.pointerId !== pointer) return;
      this.x = fx + e.clientX - sx;
      this.y = fy + e.clientY - sy;
      this.place();
    });
    const up = (e: PointerEvent): void => {
      if (e.pointerId !== pointer) return;
      pointer = -1;
      try { sessionStorage.setItem(STORE + panelKey(this.plugin, this.decl.id), JSON.stringify({ x: this.x, y: this.y })); } catch { return; }
    };
    head.addEventListener('pointerup', up);
    head.addEventListener('pointercancel', up);
  }

  show(p: PluginInfo | undefined): void {
    this.sync(p);
    this.paintValues();
    if (this.root.hidden) {
      this.place();
      this.root.hidden = false;
    }
    void this.store.loadPanel(this.plugin, this.decl.id).catch((err: unknown) => {
      setText(this.status, t('Could not read the panel: {reason}', { reason: err instanceof Error ? err.message : String(err) }));
    });
  }

  close(): void { setHidden(this.root, true); }

  dispose(): void {
    if (this.raf) cancelAnimationFrame(this.raf);
    this.root.remove();
  }

  sync(p: PluginInfo | undefined): void {
    const running = !!p && p.enabled && (p.state === 'running' || !p.hasCode);
    this.live_ = running;
    const why = !p ? t('This plugin was removed.')
      : !p.enabled ? t('Turn {name} on to use this panel.', { name: p.name })
      : p.state === 'starting' ? t('{name} is starting.', { name: p.name })
      : p.state === 'crashed' ? t('{name} stopped with an error. Restart it in the Plugins window.', { name: p.name })
      : p.state === 'needs_permission' ? t('{name} is waiting for your permission.', { name: p.name })
      : p.state === 'refused' ? t('{name} was not allowed to run.', { name: p.name })
      : p.state === 'stopped' && p.hasCode ? t('{name} is not running.', { name: p.name })
      : '';
    for (const f of this.fields.values()) f.enable(running, why);
    setText(q(this.root, '.fsh-plg-panel-from'), p?.name ?? '');
    setText(this.status, why);
    setClass(this.root, 'is-idle', !running);
  }

  paintValues(): void {
    const values: Values = this.store.valuesOf(this.plugin, this.decl.id) ?? {};
    for (const [id, f] of this.fields) if (id in values) f.set(values[id]);
  }

  private send(field: string, value: unknown, liveSend: boolean): void {
    if (!this.live_) return;
    this.store.setLocal(this.plugin, this.decl.id, field, value);
    this.live.set(field, value);
    if (!liveSend) { this.flush(field); return; }
    if (this.raf) return;
    this.raf = requestAnimationFrame(() => {
      this.raf = 0;
      for (const k of [...this.live.keys()]) this.flush(k);
    });
  }

  private flush(field: string): void {
    if (this.busy.has(field) || !this.live.has(field)) return;
    const value = this.live.get(field);
    this.live.delete(field);
    this.busy.add(field);
    sendPanelValue(this.plugin, this.decl.id, field, value).catch((err: unknown) => {
      toast(t('{name}: {reason}', { name: this.decl.title, reason: err instanceof Error ? err.message : String(err) }), 'error');
    }).finally(() => {
      this.busy.delete(field);
      this.flush(field);
    });
  }
}
