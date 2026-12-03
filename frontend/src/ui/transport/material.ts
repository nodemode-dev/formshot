import './transport.css';
import { el, escapeHtml, q, setAttr, setClass, setHidden, setText } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from '../material/edits';
import {
  acescgToHex, fieldLabel, hexToAcescg, keyArg, rgbOf, stepFor, TRANSPORT_LABELS, TRANSPORT_SECTIONS, TRANSPORT_UNITS, unitText,
  type FieldSpec, type MaterialDoc, type MaterialType, type ParamSection, type Rgb,
} from '../material/model';
import { colourRow, numberRow, toggleRow, type Control } from '../material/rows';
import { CMD, type MaterialStore } from '../material/store';
import { cpuBadge, type Badge } from './badge';
import { features, useWhileVisible } from './features';
import { VectorRow } from './vector';

export interface TransportParamsHost { current(): string | null }

export interface TransportParams {
  owns(field: string): boolean;
  update(type: MaterialType | null, d: MaterialDoc | null): void;
}

const CHEVRON = '<svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 9l6 6 6-6"/></svg>';
const EXTRA: Readonly<Record<string, readonly string[]>> = { fibre_density: ['fibre_comb_direction', 'fibre_seed'] };
const OWNED = new Set(TRANSPORT_SECTIONS.flatMap((s) => s.fields));

const DEFAULTS: Readonly<Record<string, unknown>> = {
  transmission_scatter: [0, 0, 0], transmission_scatter_anisotropy: 0, subsurface_scatter_anisotropy: 0, medium_priority: 0,
  edge_radius: 0, edge_other_parts: false,
  fibre_density: 0, fibre_length: 0.004, fibre_root_width: 0.0001, fibre_tip_width: 0.00004, fibre_comb: 0, fibre_comb_direction: [0, -1, 0],
  fibre_randomness: 0.15, fibre_curl: 0, fibre_clumping: 0, fibre_own_color: false, fibre_color: [0.8, 0.8, 0.8],
  fibre_roughness: 0.3, fibre_radial_roughness: 0.6, fibre_seed: 0,
};

const num = (v: unknown, d = 0): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const label = (field: string): string => TRANSPORT_LABELS[field] ?? fieldLabel(field);
const valueOf = (d: MaterialDoc, field: string): unknown => d.params[field] ?? DEFAULTS[field];

function uses(feature: string, p: Record<string, unknown>): boolean {
  const solid = num(p.transmission_weight) > 0 && p.geometry_thin_walled !== true;
  switch (feature) {
    case 'volume': return solid && num(p.transmission_depth) > 0;
    case 'nested_media': return solid && num(p.medium_priority) > 0;
    case 'subsurface': return num(p.subsurface_weight) > 0 && p.geometry_thin_walled !== true;
    case 'rounded_edges': return num(p.edge_radius) > 0;
    case 'fibres': return num(p.fibre_density) > 0 && num(p.fibre_length, 0.004) > 0;
    default: return false;
  }
}

const TYPE_HINTS: Readonly<Record<string, string>> = {
  volume: 'Fills the part with a medium such as smoke, fog or tinted liquid. White light that travels the transmission depth takes on the transmission colour; the scatter amount makes it cloudy.',
  translucent: 'Light enters the part, wanders beneath the surface and leaves elsewhere, as in wax, soap or marble. The subsurface radius sets how far it travels; the radius scale sets it per colour.',
};

const FIELD_FEATURE: Readonly<Record<string, string>> = { medium_priority: 'nested_media', edge_radius: 'rounded_edges', fibre_density: 'fibres' };

interface Row {
  field: string;
  root: HTMLElement;
  control: { setDisabled(d: boolean, why?: string): void; setTag(text: string, why?: string): void };
  paint(d: MaterialDoc): void;
}

interface Group {
  section: ParamSection;
  root: HTMLElement;
  body: HTMLElement;
  toggle: HTMLButtonElement;
  badge: Badge;
  rows: Map<string, Row>;
}

export function mountTransportParams(after: HTMLElement, ws: Workspace, store: MaterialStore, edits: Edits, page: TransportParamsHost): TransportParams {
  const wrap = el('<div class="fsh-tr-groups"></div>');
  const hint = el('<p class="fsh-tr-typehint" hidden></p>');
  after.after(hint, wrap);
  useWhileVisible(wrap);
  const groups = new Map<string, Group>();
  const opened = new Map<string, boolean>();
  const scatterColour = new Map<string, Rgb>();
  let lastType: MaterialType | null = null;
  let lastDoc: MaterialDoc | null = null;

  const send = (field: string, value: unknown, final: boolean): void => {
    const key = page.current();
    if (!key) return;
    store.patchParams(key, { [field]: value });
    const args = { key: keyArg(key), values: { [field]: value } };
    const target = `params:${key}`;
    if (final) void edits.commit(target, CMD.setParams, args);
    else edits.live(target, CMD.setParams, args);
  };

  const scatterOf = (d: MaterialDoc): { colour: Rgb; amount: number } => {
    const v = rgbOf(d.params.transmission_scatter) ?? [0, 0, 0];
    const amount = Math.max(v[0], v[1], v[2]);
    if (amount > 0) {
      const c: Rgb = [v[0] / amount, v[1] / amount, v[2] / amount];
      scatterColour.set(d.key, c);
      return { colour: c, amount };
    }
    return { colour: scatterColour.get(d.key) ?? [1, 1, 1], amount: 0 };
  };

  const numberFor = (field: string, spec: FieldSpec | null): Row => {
    const shown = TRANSPORT_UNITS[field];
    const scale = shown?.scale ?? 1;
    const min = shown ? shown.min : spec?.min ?? 0;
    const max = shown ? shown.max : spec?.max ?? 1;
    const n = numberRow({
      label: label(field), min, max, integer: shown?.integer,
      step: shown?.integer ? 1 : stepFor({ field, kind: 'float', min, max, unit: '', slot: false }),
      unit: shown ? shown.unit : unitText(spec?.unit ?? ''),
      onLive: (v) => send(field, shown?.integer ? Math.round(v) : v / scale, false),
      onCommit: (v) => send(field, shown?.integer ? Math.round(v) : v / scale, true),
    });
    return { field, root: n.root, control: n, paint: (d) => { const v = valueOf(d, field); n.set(typeof v === 'number' ? v * scale : 0); } };
  };

  const scatterRows = (): Row[] => {
    const colour = colourRow({
      label: label('transmission_scatter'),
      onLive: (hex) => setScatter(hex, null, false),
      onCommit: (hex) => setScatter(hex, null, true),
    });
    const u = TRANSPORT_UNITS.transmission_scatter_amount;
    const amount = numberRow({
      label: label('transmission_scatter_amount'), min: u.min, max: u.max, step: stepFor({ field: '', kind: 'float', min: u.min, max: u.max, unit: '', slot: false }),
      onLive: (v) => setScatter(null, v, false),
      onCommit: (v) => setScatter(null, v, true),
    });
    return [
      { field: 'transmission_scatter', root: colour.root, control: colour, paint: (d) => colour.set(acescgToHex(scatterOf(d).colour)) },
      { field: 'transmission_scatter_amount', root: amount.root, control: amount, paint: (d) => amount.set(scatterOf(d).amount) },
    ];
  };

  const setScatter = (hex: string | null, amount: number | null, final: boolean): void => {
    const key = page.current();
    const d = store.doc(key);
    if (!key || !d) return;
    const cur = scatterOf(d);
    let c = cur.colour;
    if (hex !== null) {
      const v = hexToAcescg(hex);
      if (!v) return;
      const m = Math.max(v[0], v[1], v[2]);
      c = m > 0 ? [v[0] / m, v[1] / m, v[2] / m] : [1, 1, 1];
      scatterColour.set(key, c);
    }
    const a = amount ?? cur.amount;
    const r = (x: number): number => +(x * a).toFixed(6);
    send('transmission_scatter', [r(c[0]), r(c[1]), r(c[2])], final);
  };

  const vectorFor = (field: string, names: readonly [string, string, string], min: number, max: number, fallback: Rgb): Row => {
    const row = new VectorRow(label(field), names, min, max, (v, final) => send(field, v, final));
    return { field, root: row.root, control: row, paint: (d) => row.set(rgbOf(valueOf(d, field)) ?? fallback) };
  };

  const makeRows = (field: string, spec: FieldSpec | null): Row[] => {
    if (field === 'transmission_scatter') return scatterRows();
    if (field === 'subsurface_radius_scale') return [vectorFor(field, ['R', 'G', 'B'], 0, 1, [1, 1, 1])];
    if (field === 'fibre_comb_direction') return [vectorFor(field, ['X', 'Y', 'Z'], -1, 1, [0, -1, 0])];
    const kind = spec?.kind ?? (field === 'fibre_color' ? 'colour' : field === 'fibre_own_color' || field === 'edge_other_parts' ? 'bool' : 'float');
    if (kind === 'colour') {
      const c = colourRow({
        label: label(field),
        onLive: (hex) => { const v = hexToAcescg(hex); if (v) send(field, v, false); },
        onCommit: (hex) => { const v = hexToAcescg(hex); if (v) send(field, v, true); },
      });
      return [{ field, root: c.root, control: c, paint: (d) => { const v = rgbOf(valueOf(d, field)); if (v) c.set(acescgToHex(v)); } }];
    }
    if (kind === 'bool') {
      const b: Control<boolean> = toggleRow(label(field), (on) => {
        const key = page.current();
        if (!key) return;
        store.patchParams(key, { [field]: on });
        void edits.once(CMD.setParams, { key: keyArg(key), values: { [field]: on } });
      });
      return [{ field, root: b.root, control: b, paint: (d) => b.set(valueOf(d, field) === true) }];
    }
    return [numberFor(field, spec)];
  };

  const groupFor = (section: ParamSection): Group => {
    let g = groups.get(section.id);
    if (g) return g;
    const bodyId = `fsh-tr-group-${section.id}`;
    const root = el(`<section class="fsh-tr-group" data-group="${escapeHtml(section.id)}">
<button type="button" class="fsh-tr-group-head" aria-expanded="false" aria-controls="${bodyId}"><span class="fsh-tr-chev">${CHEVRON}</span><span class="fsh-tr-group-title">${escapeHtml(t(section.title))}</span><span class="fsh-tr-group-dot" aria-hidden="true"></span></button>
<div class="fsh-tr-group-body" id="${bodyId}" hidden></div>
</section>`);
    const toggle = q<HTMLButtonElement>(root, '.fsh-tr-group-head');
    const badge = cpuBadge();
    toggle.appendChild(badge.el);
    g = { section, root, body: q(root, '.fsh-tr-group-body'), toggle, badge, rows: new Map() };
    const group = g;
    toggle.addEventListener('click', () => {
      const key = `${page.current() ?? ''}:${section.id}`;
      const open = toggle.getAttribute('aria-expanded') !== 'true';
      opened.set(key, open);
      paintOpen(group, open);
    });
    groups.set(section.id, g);
    return g;
  };

  const paintOpen = (g: Group, open: boolean): void => {
    setAttr(g.toggle, 'aria-expanded', open ? 'true' : 'false');
    setClass(g.root, 'is-open', open);
    setHidden(g.body, !open);
  };

  const fieldsFor = (section: ParamSection, type: MaterialType | null): { field: string; spec: FieldSpec | null }[] => {
    const shown = type?.shown ?? [];
    const out: { field: string; spec: FieldSpec | null }[] = [];
    for (const field of section.fields) {
      const spec = shown.find((s) => s.field === field) ?? null;
      if (spec) out.push({ field, spec });
      else if (shown.some((s) => (EXTRA[s.field] ?? []).includes(field))) out.push({ field, spec: null });
    }
    return out;
  };

  const paintRow = (r: Row, d: MaterialDoc | null, used: Set<string>): void => {
    if (d) r.paint(d);
    const driven = !!d?.graph?.outputs.includes(r.field);
    const can = ws.canRun(CMD.setParams);
    const why = !d ? t('Reading the material') : !can ? ws.why(CMD.setParams) : driven ? t('Driven by the graph. Edit the graph to change it.') : '';
    r.control.setDisabled(!d || !can || driven, why);
    const feature = FIELD_FEATURE[r.field];
    if (driven) r.control.setTag(t('Graph'), t('Driven by the graph. Edit the graph to change it.'));
    else if (feature && used.has(feature) && features.refused(feature)) r.control.setTag('CPU', t('The GPU engine refuses this, so the picture renders on the CPU.'));
    else r.control.setTag('');
  };

  let openedFor = '';
  const update = (type: MaterialType | null, d: MaterialDoc | null): void => {
    lastType = type;
    const about = type ? TYPE_HINTS[type.id] ?? '' : '';
    setText(hint, about ? t(about) : '');
    setHidden(hint, about === '');
    lastDoc = d;
    const key = page.current() ?? '';
    const used = new Set<string>();
    if (d) for (const f of ['volume', 'nested_media', 'subsurface', 'rounded_edges', 'fibres']) if (uses(f, d.params)) used.add(f);
    const fresh = d !== null && openedFor !== `${key}:${d.typeId}`;
    if (fresh) openedFor = `${key}:${d?.typeId ?? ''}`;
    let index = 0;
    for (const section of TRANSPORT_SECTIONS) {
      const fields = fieldsFor(section, type);
      const g = fields.length ? groupFor(section) : groups.get(section.id);
      if (!g) continue;
      if (!fields.length) { if (g.root.isConnected) g.root.remove(); continue; }
      const want = new Set<string>();
      let cursor: Element | null = g.body.firstElementChild;
      for (const { field, spec } of fields) {
        let rows = [...g.rows.values()].filter((r) => r.field === field || (field === 'transmission_scatter' && r.field === 'transmission_scatter_amount'));
        if (!rows.length) {
          rows = makeRows(field, spec);
          for (const r of rows) { r.root.dataset.field = r.field; g.rows.set(r.field, r); }
        }
        for (const r of rows) {
          want.add(r.field);
          if (r.root !== cursor) g.body.insertBefore(r.root, cursor);
          else cursor = cursor.nextElementSibling;
          paintRow(r, d, used);
        }
      }
      for (const [f, r] of g.rows) if (!want.has(f) && r.root.isConnected) r.root.remove();
      const at = wrap.children[index] ?? null;
      if (g.root !== at) wrap.insertBefore(g.root, at);
      index++;
      const featureOf = section.id === 'medium' ? ['volume', 'nested_media'] : [section.feature];
      const mine = featureOf.filter((f) => used.has(f));
      g.badge.set(mine.some((f) => features.refused(f)));
      setClass(g.root, 'is-used', mine.length > 0);
      const remembered = opened.get(`${key}:${section.id}`);
      if (remembered !== undefined) paintOpen(g, remembered);
      else if (fresh) paintOpen(g, mine.length > 0 || (section.id === 'medium' && d?.typeId === 'volume') || (section.id === 'subsurface' && d?.typeId === 'translucent'));
    }
  };

  features.onChange(() => update(lastType, lastDoc));
  return { owns: (field) => OWNED.has(field), update };
}
