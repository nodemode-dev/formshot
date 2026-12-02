import { el, escapeHtml, patchList, pendingClass, q, setAttr, setClass, setDisabled, setHidden, setHtml, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { toastError } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { glyph } from './glyphs';
import { baseName, chooseImage, discardUpload } from './image';
import type { Section } from './list';
import { COLOUR_INPUTS, fieldLabel, isObj, keyArg, SLOTTABLE, type MaterialDoc } from './model';
import { colourRow, numberRow, selectRow, toggleRow, type Control } from './rows';
import { CMD, type MaterialStore } from './store';

export interface SlotsHost { current(): string | null }

type Slot = Record<string, unknown>;

const PROJECTIONS = [['uv', 'UV set'], ['box', 'Box'], ['planar', 'Planar'], ['cylindrical', 'Cylindrical'], ['spherical', 'Spherical']] as const;
const SPACES = [['object', 'Object space'], ['world', 'World space']] as const;
const WRAPS = [['repeat', 'Repeat'], ['clamp', 'Clamp'], ['mirror', 'Mirror']] as const;
const FILTERS = [['trilinear', 'Trilinear'], ['bilinear', 'Bilinear'], ['nearest', 'Nearest']] as const;
const SPACES_COLOUR = [['auto', 'Automatic'], ['srgb', 'sRGB'], ['linear', 'Linear sRGB'], ['acescg', 'ACEScg'], ['data', 'Data (raw)']] as const;
const CHANNELS = [['rgb', 'RGB'], ['r', 'Red'], ['g', 'Green'], ['b', 'Blue'], ['a', 'Alpha'], ['luminance', 'Luminance']] as const;
const FALLBACKS = [['auto', 'Automatic'], ['custom', 'Custom colour']] as const;

const n = (v: unknown, d: number): number => typeof v === 'number' && Number.isFinite(v) ? v : d;
const pair = (v: unknown, d: [number, number]): [number, number] => Array.isArray(v) && v.length >= 2 ? [n(v[0], d[0]), n(v[1], d[1])] : d;
const RAD = Math.PI / 180;

function hexOf(c: unknown): string {
  const a = Array.isArray(c) ? c : [0, 0, 0];
  return '#' + [0, 1, 2].map((i) => Math.round(Math.min(1, Math.max(0, n(a[i], 0))) * 255).toString(16).padStart(2, '0')).join('');
}

function rgbaOf(hex: string, alpha: number): [number, number, number, number] {
  const m = /^#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(hex) ?? ['', '00', '00', '00'];
  return [parseInt(m[1], 16) / 255, parseInt(m[2], 16) / 255, parseInt(m[3], 16) / 255, alpha];
}

interface Editor { input: string; root: HTMLElement; update(d: MaterialDoc): void; setOpen(open: boolean): void }

export interface SlotsSection extends Section {
  button(field: string): HTMLElement;
  open(input: string): void;
}

export function mountSlots(host: HTMLElement, ws: Workspace, store: MaterialStore, edits: Edits, page: SlotsHost): SlotsSection {
  const root = el(`<div class="fsh-mat-slots">
<div class="fsh-mat-slot-list"></div>
<p class="fsh-mat-slots-empty">No textures. Use the texture button beside a value, or add a map here.</p>
<div class="fsh-mat-prow is-select fsh-mat-addmap"><label class="fsh-mat-pctl fsh-mat-selectrow"><span class="fsh-mat-plabel">Add a map</span><select class="fsh-input fsh-mat-select"></select></label></div>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-mat-slot-list');
  const empty = q(root, '.fsh-mat-slots-empty');
  const add = q<HTMLSelectElement>(root, '.fsh-mat-addmap select');
  const buttons = new Map<string, Set<HTMLButtonElement>>();
  const editors = new Map<string, Editor>();
  const opened = new Set<string>();

  const send = (input: string, slot: Slot, final: boolean): void => {
    const key = page.current();
    if (!key) return;
    store.patchSlot(key, input, slot);
    const args = { key: keyArg(key), input, slot };
    const target = `slot:${key}:${input}`;
    if (final) void edits.commit(target, CMD.setSlot, args);
    else edits.live(target, CMD.setSlot, args);
  };

  const pick = async (input: string, busyNode: HTMLElement): Promise<void> => {
    const key = page.current();
    if (!key || !ws.canRun(CMD.setSlot)) return;
    let stop: (() => void) | null = null;
    let image;
    try {
      image = await chooseImage((busy) => {
        if (busy) stop = pendingClass(busyNode);
        else { stop?.(); stop = null; }
      });
    } catch (err) {
      toastError(err);
      return;
    }
    if (!image) return;
    const reply = await edits.once(CMD.setSlot, { key: keyArg(key), input, slot: {}, path: image.path });
    if (reply === undefined) { void discardUpload(image.upload); return; }
    opened.add(input);
    update();
  };

  const clear = (input: string): void => {
    const key = page.current();
    if (!key) return;
    store.patchSlot(key, input, null);
    opened.delete(input);
    void edits.once(CMD.clearSlot, { key: keyArg(key), input });
  };

  const makeEditor = (input: string): Editor => {
    const colour = COLOUR_INPUTS.has(input);
    const geometry = input === 'normal' || input === 'bump' || input === 'displacement';
    const node = el(`<div class="fsh-mat-slot" data-input="${escapeHtml(input)}">
<div class="fsh-mat-slot-head">
<button type="button" class="fsh-mat-slot-toggle" aria-expanded="false">${icon('chevronRight', 12)}<span class="fsh-mat-slot-input"></span><span class="fsh-mat-slot-file" data-no-i18n></span></button>
<button type="button" class="fsh-icon-btn fsh-mat-slot-replace">${glyph('texture')}</button>
<button type="button" class="fsh-icon-btn fsh-mat-slot-clear">${glyph('unlink')}</button>
</div>
<div class="fsh-mat-slot-body" hidden></div>
</div>`);
    setText(q(node, '.fsh-mat-slot-input'), t(fieldLabel(input)));
    const replace = q<HTMLButtonElement>(node, '.fsh-mat-slot-replace');
    const clearBtn = q<HTMLButtonElement>(node, '.fsh-mat-slot-clear');
    setTitle(replace, t('Replace the image'));
    setAttr(replace, 'aria-label', t('Replace the image'));
    setTitle(clearBtn, t('Clear the texture slot'));
    setAttr(clearBtn, 'aria-label', t('Clear the texture slot'));
    replace.addEventListener('click', () => { void pick(input, replace); });
    clearBtn.addEventListener('click', () => clear(input));
    const toggle = q<HTMLButtonElement>(node, '.fsh-mat-slot-toggle');
    const body = q(node, '.fsh-mat-slot-body');
    toggle.addEventListener('click', () => {
      if (opened.has(input)) opened.delete(input); else opened.add(input);
      setOpen(opened.has(input));
    });

    let cur: Slot = {};
    const get = (): Slot => cur;
    const proj = (): Slot => isObj(get().projection) ? get().projection as Slot : { kind: 'uv', set: 0 };
    const xf = (): Slot => isObj(get().transform) ? get().transform as Slot : {};

    const controls: Array<{ c: Control<never> | Control<number> | Control<string> | Control<boolean>; paint: () => void; show?: () => boolean }> = [];
    const addRow = <T>(c: Control<T>, paint: (c: Control<T>) => void, show?: () => boolean): void => {
      body.appendChild(c.root);
      controls.push({ c: c as unknown as Control<never>, paint: () => paint(c), show });
    };

    addRow(selectRow('Projection', PROJECTIONS, (v) => {
      const p = v === 'uv' ? { kind: 'uv', set: n(proj().set, 0) } : v === 'box' ? { kind: 'box', blend: n(proj().blend, 0.5) } : { kind: v };
      send(input, { projection: p }, true);
    }), (c) => c.set(String(proj().kind ?? 'uv')));
    addRow(numberRow({ label: 'UV set', min: 0, max: 3, step: 1, integer: true, onLive: (v) => send(input, { projection: { kind: 'uv', set: v } }, false), onCommit: (v) => send(input, { projection: { kind: 'uv', set: v } }, true) }),
      (c) => c.set(n(proj().set, 0)), () => proj().kind === 'uv');
    addRow(numberRow({ label: 'Blend', min: 0, max: 1, step: 0.01, onLive: (v) => send(input, { projection: { kind: 'box', blend: v } }, false), onCommit: (v) => send(input, { projection: { kind: 'box', blend: v } }, true) }),
      (c) => c.set(n(proj().blend, 0.5)), () => proj().kind === 'box');
    addRow(selectRow('Space', SPACES, (v) => send(input, { transform: { space: v } }, true)),
      (c) => c.set(String(xf().space ?? 'object')), () => proj().kind !== 'uv');
    const vec = (field: 'offset' | 'scale', i: 0 | 1, label: string, d: [number, number]): void => {
      const value = (v: number): Slot => { const p = pair(xf()[field], d); p[i] = v; return { transform: { [field]: p } }; };
      addRow(numberRow({ label, step: 0.01, onLive: (v) => send(input, value(v), false), onCommit: (v) => send(input, value(v), true) }),
        (c) => c.set(pair(xf()[field], d)[i]));
    };
    vec('offset', 0, 'Offset U', [0, 0]);
    vec('offset', 1, 'Offset V', [0, 0]);
    vec('scale', 0, 'Scale U', [1, 1]);
    vec('scale', 1, 'Scale V', [1, 1]);
    addRow(numberRow({ label: 'Rotation', min: -180, max: 180, step: 1, unit: '°', onLive: (v) => send(input, { transform: { rotation: v * RAD } }, false), onCommit: (v) => send(input, { transform: { rotation: v * RAD } }, true) }),
      (c) => c.set(Math.round(n(xf().rotation, 0) / RAD * 100) / 100));
    addRow(selectRow('Wrap', WRAPS, (v) => send(input, { wrap: v }, true)), (c) => c.set(String(get().wrap ?? 'repeat')));
    addRow(selectRow('Filter', FILTERS, (v) => send(input, { filter: v }, true)), (c) => c.set(String(get().filter ?? 'trilinear')));
    addRow(selectRow('Colour space', SPACES_COLOUR, (v) => send(input, { colour_space: v === 'auto' ? null : v }, true)),
      (c) => c.set(typeof get().colour_space === 'string' ? String(get().colour_space) : 'auto'));
    addRow(selectRow('Channel', CHANNELS, (v) => send(input, { channel: v }, true)), (c) => c.set(String(get().channel ?? 'rgb')));
    if (!colour && !geometry) {
      const range = (i: 0 | 1, label: string): void => {
        const value = (v: number): Slot => { const r = pair(get().range, [0, 1]); r[i] = v; return { range: r }; };
        addRow(numberRow({ label, step: 0.01, onLive: (v) => send(input, value(v), false), onCommit: (v) => send(input, value(v), true) }),
          (c) => c.set(pair(get().range, [0, 1])[i]));
      };
      range(0, 'Range from');
      range(1, 'Range to');
      addRow(toggleRow('Invert', (on) => send(input, { invert: on }, true)), (c) => c.set(get().invert === true));
    }
    if (!geometry) addRow(toggleRow('Multiply by the value', (on) => send(input, { multiply: on }, true)), (c) => c.set(get().multiply === true));
    if (geometry) {
      const unit = input === 'normal' ? '' : 'm';
      const step = input === 'normal' ? 0.01 : 0.0001;
      addRow(numberRow({ label: 'Strength', min: 0, max: input === 'normal' ? 4 : input === 'bump' ? 0.01 : 0.1, step, unit, onLive: (v) => send(input, { strength: v }, false), onCommit: (v) => send(input, { strength: v }, true) }),
        (c) => c.set(n(get().strength, input === 'normal' ? 1 : input === 'bump' ? 0.001 : 0.01)));
    }
    if (input === 'normal') addRow(toggleRow('Flip green (DirectX)', (on) => send(input, { flip_y: on }, true)), (c) => c.set(get().flip_y === true));
    addRow(selectRow('Fallback', FALLBACKS, (v) => send(input, { fallback: v === 'auto' ? null : rgbaOf(hexOf(get().fallback), 1) }, true)),
      (c) => c.set(Array.isArray(get().fallback) ? 'custom' : 'auto'));
    addRow(colourRow({ label: 'Fallback colour', onLive: (hex) => send(input, { fallback: rgbaOf(hex, 1) }, false), onCommit: (hex) => send(input, { fallback: rgbaOf(hex, 1) }, true) }),
      (c) => c.set(hexOf(get().fallback)), () => Array.isArray(get().fallback));

    const setOpen = (open: boolean): void => {
      setHidden(body, !open);
      setAttr(toggle, 'aria-expanded', open ? 'true' : 'false');
      setClass(node, 'is-open', open);
    };

    return {
      input,
      root: node,
      setOpen,
      update: (d) => {
        cur = d.slots[input] ?? {};
        const tex = store.textures.get(String(cur.texture ?? ''));
        const file = tex ? baseName(tex.path) : t('Texture {key}', { key: String(cur.texture ?? '') });
        setText(q(node, '.fsh-mat-slot-file'), file);
        setTitle(toggle, tex?.path ?? '');
        const can = ws.canRun(CMD.setSlot);
        const driven = !!d.graph?.outputs.includes(input);
        setDisabled(replace, !can);
        setDisabled(clearBtn, !ws.canRun(CMD.clearSlot));
        setClass(node, 'is-driven', driven);
        for (const x of controls) {
          x.paint();
          x.c.setDisabled(!can, can ? '' : ws.why(CMD.setSlot));
          if (x.show) setHidden(x.c.root, !x.show());
        }
        setOpen(opened.has(input));
      },
    };
  };

  const update = (): void => {
    const key = page.current();
    const d = store.doc(key);
    const inputs = d ? Object.keys(d.slots) : [];
    setHidden(root, !store.row(key));
    patchList(list, inputs, {
      key: (i) => i,
      create: (i) => {
        const ed = makeEditor(i);
        editors.set(i, ed);
        if (d) ed.update(d);
        return ed.root;
      },
      update: (_node, i) => { if (d) editors.get(i)?.update(d); },
    });
    for (const k of [...editors.keys()]) if (!inputs.includes(k)) editors.delete(k);
    setHidden(empty, inputs.length > 0 || !d);
    const free = (SLOTTABLE as readonly string[]).filter((i) => !inputs.includes(i));
    const opts = `<option value="">${escapeHtml(t('Choose an input'))}</option>` + free.map((i) => `<option value="${i}">${escapeHtml(t(fieldLabel(i)))}</option>`).join('');
    setHtml(add, opts, free.join(','));
    const can = !!d && ws.canRun(CMD.setSlot);
    setDisabled(add, !can || !free.length);
    setTitle(add, !d ? t('Reading the material') : ws.canRun(CMD.setSlot) ? '' : ws.why(CMD.setSlot));
    for (const [field, set] of buttons) {
      for (const b of [...set]) {
        if (!b.isConnected) { set.delete(b); continue; }
        const has = !!d?.slots[field];
        const label = has ? t('Edit the texture of {input}', { input: t(fieldLabel(field)) }) : t('Drive {input} with a texture', { input: t(fieldLabel(field)) });
        setAttr(b, 'aria-pressed', has ? 'true' : 'false');
        setTitle(b, can ? label : !d ? t('Reading the material') : ws.why(CMD.setSlot));
        setAttr(b, 'aria-label', label);
        setDisabled(b, !can);
      }
    }
  };

  add.addEventListener('change', () => {
    const input = add.value;
    add.value = '';
    if (input) void pick(input, add.closest('.fsh-mat-addmap') as HTMLElement);
  });

  const open = (input: string): void => {
    opened.add(input);
    const ed = editors.get(input);
    if (!ed) return;
    ed.setOpen(true);
    ed.root.scrollIntoView({ block: 'nearest' });
  };

  const button = (field: string): HTMLElement => {
    const b = el<HTMLButtonElement>(`<button type="button" class="fsh-icon-btn fsh-mat-slotbtn" aria-pressed="false">${glyph('texture', 14)}</button>`);
    b.addEventListener('click', () => {
      const d = store.doc(page.current());
      if (d?.slots[field]) open(field);
      else void pick(field, b);
    });
    let set = buttons.get(field);
    if (!set) { set = new Set(); buttons.set(field, set); }
    set.add(b);
    return b;
  };

  update();
  const offs = [store.onChange(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return { update, button, open, dispose: () => { for (const off of offs) off(); } };
}
