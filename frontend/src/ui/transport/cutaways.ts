import './transport.css';
import { el, escapeHtml, patchList, q, setAttr, setChecked, setClass, setDisabled, setHidden, setText, setTitle, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import type { NodeSummary } from '../../engine/types';
import type { Workspace } from '../context';
import { acescgToHex, hexToAcescg } from '../material/model';
import { numberRow, toggleRow, type Control } from '../material/rows';
import { section } from '../pages/page';
import { cpuBadge, type Badge } from './badge';
import { capArg, parseCutaway, readCutaways, shapeArg, type CapMode, type CutawayInfo, type ShapeKind } from './doc';
import { cpuOnlyText, features, useWhileVisible } from './features';

const CMD = {
  add: 'scene.add_cutaway',
  set: 'scene.set_cutaway',
  enable: 'cutaway.set_enabled',
  targets: 'cutaway.set_targets',
  select: 'selection.set',
  barrier: 'history.barrier',
  remove: 'scene.remove',
} as const;
const BOUNDS = 'view.bounds';

const SHAPES: ReadonlyArray<readonly [ShapeKind, string]> = [['plane', 'Plane cut'], ['box', 'Box cut'], ['sphere', 'Sphere cut'], ['cylinder', 'Cylinder cut']];
const CAPS: ReadonlyArray<readonly [CapMode, string]> = [['none', 'No cap'], ['part_material', 'Part material'], ['colour', 'Flat colour']];

const SVG = (d: string): string => `<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
const GLYPH: Record<ShapeKind, string> = {
  plane: SVG('<path d="M4 16l6-8h10l-6 8z"/><path d="M12 12v8" stroke-dasharray="2 2"/>'),
  box: SVG('<path d="M12 3l8 4.5v9L12 21l-8-4.5v-9z"/><path d="M4 7.5l8 4.5 8-4.5M12 12v9"/>'),
  sphere: SVG('<circle cx="12" cy="12" r="8"/><path d="M4 12c0 2.2 3.6 4 8 4s8-1.8 8-4"/>'),
  cylinder: SVG('<ellipse cx="12" cy="6" rx="7" ry="2.5"/><path d="M5 6v12c0 1.4 3.1 2.5 7 2.5s7-1.1 7-2.5V6"/>'),
};

const shapeName = (k: ShapeKind): string => t(SHAPES.find(([s]) => s === k)?.[1] ?? k);
const key = (id: string | number): string => String(id);
const idArg = (id: string): number | string => (Number.isSafeInteger(Number(id)) ? Number(id) : id);
const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const body = (v: unknown): Record<string, unknown> => { const o = obj(v); return 'result' in o ? obj(o.result) : o; };
const vec = (v: unknown): [number, number, number] | null =>
  Array.isArray(v) && v.length >= 3 && v.slice(0, 3).every((x) => typeof x === 'number' && Number.isFinite(x)) ? [v[0] as number, v[1] as number, v[2] as number] : null;

interface Dim { root: HTMLElement; control: Control<number>; kinds: ShapeKind[]; read(c: CutawayInfo): number; write(c: CutawayInfo, v: number): void }

export function mountCutaways(host: HTMLElement, ws: Workspace): () => void {
  const { client } = ws;
  const holder = section(host, 'Cutaways');
  const root = el(`<div class="fsh-tr-cut">
<div class="fsh-tr-cut-add" role="group" aria-label="Add a cutaway"><span class="fsh-tr-cut-add-label">Add a cutaway</span>${SHAPES.map(([k, l]) => `<button type="button" class="fsh-icon-btn fsh-tr-cut-shape" data-shape="${k}" title="${escapeHtml(l)}" aria-label="${escapeHtml(l)}">${GLYPH[k]}</button>`).join('')}</div>
<div class="fsh-tr-cut-list" role="listbox" aria-label="Cutaways"></div>
<p class="fsh-tr-cut-empty">No cutaways yet. A cutaway cuts parts open to show what is inside.</p>
<p class="fsh-tr-note fsh-tr-cut-note" role="status" data-no-i18n></p>
<div class="fsh-tr-cut-edit">
<div class="fsh-mat-prow is-select"><label class="fsh-mat-pctl fsh-mat-selectrow"><span class="fsh-mat-plabel">Cutaway shape</span><select class="fsh-input fsh-mat-select fsh-tr-cut-kind">${SHAPES.map(([k, l]) => `<option value="${k}">${escapeHtml(l)}</option>`).join('')}</select></label></div>
<div class="fsh-tr-cut-dims"><p class="fsh-tr-cut-plane">A plane removes everything on the side its blue axis points to. Move and turn it with the gizmo.</p></div>
<div class="fsh-mat-prow is-select fsh-tr-cut-caprow"><label class="fsh-mat-pctl fsh-mat-selectrow"><span class="fsh-mat-plabel">Cut face</span><select class="fsh-input fsh-mat-select fsh-tr-cut-cap">${CAPS.map(([k, l]) => `<option value="${k}">${escapeHtml(l)}</option>`).join('')}</select></label><input class="fsh-tr-cut-capcolour" type="color" aria-label="Cut face colour" title="Cut face colour"></div>
<div class="fsh-tr-cut-toggles"></div>
<div class="fsh-tr-cut-targets"><span class="fsh-tr-cut-targets-label">Cuts</span><span class="fsh-tr-cut-targets-list" data-no-i18n></span></div>
<div class="fsh-tr-cut-actions">
<button type="button" class="fsh-btn is-sm" data-targets="set">Cut the selected parts</button>
<button type="button" class="fsh-btn is-sm" data-targets="add">Add the selected parts</button>
<button type="button" class="fsh-btn is-sm" data-targets="clear">Cut every part</button>
<button type="button" class="fsh-btn is-sm fsh-tr-cut-remove">Remove cutaway</button>
</div>
</div>
</div>`);
  holder.appendChild(root);
  const list = q(root, '.fsh-tr-cut-list');
  const empty = q(root, '.fsh-tr-cut-empty');
  const note = q(root, '.fsh-tr-cut-note');
  const edit = q(root, '.fsh-tr-cut-edit');
  const kindSel = q<HTMLSelectElement>(root, '.fsh-tr-cut-kind');
  const capSel = q<HTMLSelectElement>(root, '.fsh-tr-cut-cap');
  const capColour = q<HTMLInputElement>(root, '.fsh-tr-cut-capcolour');
  const dimsBox = q(root, '.fsh-tr-cut-dims');
  const planeNote = q(root, '.fsh-tr-cut-plane');
  const targetsList = q(root, '.fsh-tr-cut-targets-list');
  const offVisible = useWhileVisible(root);

  let infos = new Map<string, CutawayInfo>();
  let current: string | null = null;
  let epoch = 0;
  let readKey = '';
  let reading = false;
  let again = false;
  let seen = false;
  const badges = new Map<string, Badge>();

  let chain: Promise<unknown> = Promise.resolve();
  const enqueue = (fn: () => Promise<unknown>): Promise<unknown> => {
    chain = chain.then(fn).catch((e: unknown) => { ws.ctx.toast(t('The cutaway could not be changed: {reason}', { reason: e instanceof Error ? e.message : String(e) }), 'error'); });
    return chain;
  };
  let pendingLive: Record<string, unknown> | null = null;
  let liveQueued = false;
  const live = (args: Record<string, unknown>): void => {
    pendingLive = args;
    if (liveQueued) return;
    liveQueued = true;
    requestAnimationFrame(() => {
      liveQueued = false;
      const a = pendingLive;
      pendingLive = null;
      if (a) void enqueue(() => ws.run(CMD.set, a));
    });
  };
  const once = (name: string, args: Record<string, unknown>): void => {
    pendingLive = null;
    void enqueue(() => ws.run(name, args));
    if (ws.canRun(CMD.barrier)) void enqueue(() => ws.run(CMD.barrier, {}));
  };

  const cur = (): CutawayInfo | null => (current ? infos.get(current) ?? null : null);
  const nodes = (): NodeSummary[] => client.summary?.nodes ?? [];
  const cutNodes = (): NodeSummary[] => nodes().filter((n) => n.kind === 'cutaway');

  const patch = (id: string, fn: (c: CutawayInfo) => void): CutawayInfo | null => {
    const c = infos.get(id);
    if (!c) return null;
    fn(c);
    epoch++;
    paint();
    return c;
  };

  const sendValues = (id: string, values: Record<string, unknown>, final: boolean): void => {
    const args = { id: idArg(id), values };
    if (final) once(CMD.set, args);
    else live(args);
  };

  const dim = (label: string, kinds: ShapeKind[], read: (c: CutawayInfo) => number, write: (c: CutawayInfo, v: number) => void): Dim => {
    const change = (v: number, final: boolean): void => {
      if (!current) return;
      const c = patch(current, (x) => write(x, v));
      if (c) sendValues(c.id, { shape: shapeArg(c.shape) }, final);
    };
    const control = numberRow({ label, min: 0.001, max: 5, step: 0.005, unit: 'm', onLive: (v) => change(v, false), onCommit: (v) => change(v, true) });
    control.root.classList.add('fsh-tr-cut-dim');
    dimsBox.appendChild(control.root);
    return { root: control.root, control, kinds, read, write };
  };
  const dims: Dim[] = [
    dim('Width', ['box'], (c) => c.shape.size[0], (c, v) => { c.shape.size = [v, c.shape.size[1], c.shape.size[2]]; }),
    dim('Height', ['box'], (c) => c.shape.size[1], (c, v) => { c.shape.size = [c.shape.size[0], v, c.shape.size[2]]; }),
    dim('Depth', ['box'], (c) => c.shape.size[2], (c, v) => { c.shape.size = [c.shape.size[0], c.shape.size[1], v]; }),
    dim('Radius', ['sphere', 'cylinder'], (c) => c.shape.radius, (c, v) => { c.shape.radius = v; }),
    dim('Cylinder height', ['cylinder'], (c) => c.shape.height, (c, v) => { c.shape.height = v; }),
  ];

  const toggles = q(root, '.fsh-tr-cut-toggles');
  const enabled = toggleRow('Cut is on', (on) => { if (current) { patch(current, (c) => { c.enabled = on; }); once(CMD.enable, { ids: [idArg(current)], enabled: on }); } });
  const invert = toggleRow('Invert the cut', (on) => { if (current) { patch(current, (c) => { c.invert = on; }); sendValues(current, { invert: on }, true); } });
  toggles.append(enabled.root, invert.root);
  setTitle(invert.root, t('Remove the outside of the shape instead of its inside; a plane removes the other side.'));

  const sendCap = (final: boolean): void => {
    const c = cur();
    if (c) sendValues(c.id, { cap: capArg(c.cap) }, final);
  };
  kindSel.addEventListener('change', () => {
    const k = kindSel.value as ShapeKind;
    const c = current ? patch(current, (x) => { x.shape.kind = k; }) : null;
    if (c) sendValues(c.id, { shape: shapeArg(c.shape) }, true);
  });
  capSel.addEventListener('change', () => {
    if (!current) return;
    patch(current, (c) => { c.cap.mode = capSel.value as CapMode; });
    sendCap(true);
  });
  capColour.addEventListener('input', () => {
    const v = hexToAcescg(capColour.value);
    if (current && v) { patch(current, (c) => { c.cap.colour = v; }); sendCap(false); }
  });
  capColour.addEventListener('change', () => {
    const v = hexToAcescg(capColour.value);
    if (current && v) { patch(current, (c) => { c.cap.colour = v; }); sendCap(true); }
  });

  const selectedParts = (): string[] => {
    const byId = new Map(nodes().map((n) => [key(n.id), n]));
    return (client.summary?.selection ?? []).map(key).filter((id) => {
      const n = byId.get(id);
      return !!n && (n.kind === 'part' || n.kind === 'group');
    });
  };

  q(root, '.fsh-tr-cut-actions').addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-targets]');
    const c = cur();
    if (!b || b.disabled || !c) return;
    const op = b.dataset.targets as 'set' | 'add' | 'clear';
    const picked = selectedParts();
    if (op !== 'clear' && !picked.length) return;
    patch(c.id, (x) => { x.targets = op === 'clear' ? [] : op === 'set' ? picked : [...new Set([...x.targets, ...picked])]; });
    once(CMD.targets, op === 'clear' ? { ids: [idArg(c.id)], op } : { ids: [idArg(c.id)], op, nodes: picked.map(idArg) });
  });

  const add = async (kind: ShapeKind): Promise<void> => {
    const targets = selectedParts();
    let b: { min: number[]; max: number[] } | null = client.summary?.bounds ?? null;
    if (targets.length && ws.canRun(BOUNDS)) {
      const vb = body(await ws.run(BOUNDS, { nodes: targets.map(idArg) }));
      const lo = vec(vb.min), hi = vec(vb.max);
      if (lo && hi) b = { min: lo, max: hi };
    }
    const min = b?.min ?? [-0.25, 0, -0.25], max = b?.max ?? [0.25, 0.5, 0.25];
    const centre: [number, number, number] = [(min[0] + max[0]) / 2, (min[1] + max[1]) / 2, (min[2] + max[2]) / 2];
    const ext = [max[0] - min[0], max[1] - min[1], max[2] - min[2]].map((x) => Math.max(0.02, x));
    const r = +(Math.max(...ext) * 0.3).toFixed(3);
    const round = (x: number): number => +x.toFixed(3);
    const shape = { kind, size: [round(ext[0] * 0.5), round(ext[1] * 0.6), round(ext[2] * 0.5)] as [number, number, number], radius: r, height: round(ext[1] * 1.2) };
    const count = cutNodes().length + 1;
    const cutaway: Record<string, unknown> = { shape: shapeArg(shape), cap: { mode: 'part_material' }, enabled: true };
    if (targets.length) cutaway.targets = targets.map(idArg);
    try {
      const reply = body(await ws.run(CMD.add, { name: t('Cutaway {n}', { n: count }), cutaway, transform: { translation: centre.map(round) } }));
      if (ws.canRun(CMD.barrier)) await ws.run(CMD.barrier, {});
      const made = Array.isArray(reply.created) ? reply.created.map(String) : [];
      const id = typeof reply.id === 'string' || typeof reply.id === 'number' ? String(reply.id) : made[0];
      if (!id) return;
      infos.set(id, parseCutaway(id, cutaway));
      current = id;
      epoch++;
      if (ws.canRun(CMD.select)) await ws.run(CMD.select, { ids: [id] });
      client.scheduleRefresh(0);
      paint();
    } catch (e) {
      ws.ctx.toast(t('The cutaway could not be added: {reason}', { reason: e instanceof Error ? e.message : String(e) }), 'error');
    }
  };
  q(root, '.fsh-tr-cut-add').addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-shape]');
    if (b && !b.disabled) void add(b.dataset.shape as ShapeKind);
  });

  list.addEventListener('click', (e) => {
    const row = (e.target as HTMLElement).closest<HTMLElement>('.fsh-tr-cut-row');
    if (!row) return;
    const id = row.dataset.key ?? '';
    const sw = (e.target as HTMLElement).closest<HTMLInputElement>('input[data-role="on"]');
    if (sw) {
      patch(id, (c) => { c.enabled = sw.checked; });
      once(CMD.enable, { ids: [idArg(id)], enabled: sw.checked });
      return;
    }
    choose(id);
  });
  const choose = (id: string): void => {
    current = id;
    paint();
    if (ws.canRun(CMD.select)) void ws.run(CMD.select, { ids: [idArg(id)] }).then(() => client.scheduleRefresh(0));
  };
  list.addEventListener('keydown', (e) => {
    const row = (e.target as HTMLElement).closest<HTMLElement>('.fsh-tr-cut-row');
    if (!row || (e.target as HTMLElement).closest('input')) return;
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      const next = (e.key === 'ArrowDown' ? row.nextElementSibling : row.previousElementSibling) as HTMLElement | null;
      if (next) { next.focus(); choose(next.dataset.key ?? ''); }
    } else if (e.key === 'Enter') choose(row.dataset.key ?? '');
    else if (e.key === ' ') {
      const sw = q<HTMLInputElement>(row, 'input[data-role="on"]');
      if (!sw.disabled) sw.click();
    } else return;
    e.preventDefault();
    e.stopPropagation();
  });
  q(root, '.fsh-tr-cut-remove').addEventListener('click', () => {
    const c = cur();
    if (!c || !ws.canRun(CMD.remove)) return;
    infos.delete(c.id);
    current = null;
    epoch++;
    once(CMD.remove, { ids: [idArg(c.id)] });
    paint();
  });

  const read = async (): Promise<void> => {
    if (reading) { again = true; return; }
    reading = true;
    const started = epoch;
    try {
      const fromSummary = cutNodes().filter((n) => obj(n.raw.cutaway).shape !== undefined);
      const next = fromSummary.length === cutNodes().length && fromSummary.length
        ? new Map(fromSummary.map((n) => [key(n.id), parseCutaway(key(n.id), n.raw.cutaway)]))
        : await readCutaways();
      if (started === epoch) { infos = next; paint(); }
    } catch (e) {
      setText(note, t('The cutaways could not be read: {reason}', { reason: e instanceof Error ? e.message : String(e) }));
      setAttr(note, 'data-on', 'true');
    } finally {
      reading = false;
      if (again) { again = false; void read(); }
    }
  };

  const io = new IntersectionObserver((entries) => {
    seen = entries.some((x) => x.isIntersecting);
    if (seen) follow();
  });
  io.observe(root);

  const follow = (): void => {
    const s = client.summary;
    const cuts = cutNodes();
    const sel = (s?.selection ?? []).map(key);
    const picked = sel.find((id) => cuts.some((n) => key(n.id) === id));
    if (picked && picked !== current) current = picked;
    if (current && !cuts.some((n) => key(n.id) === current)) current = null;
    if (!current && cuts.length) current = key(cuts[cuts.length - 1].id);
    const k = `${s?.revision ?? ''}|${cuts.map((n) => key(n.id)).join(',')}`;
    if (seen && cuts.length && k !== readKey) { readKey = k; void read(); }
    paint();
  };

  const paintRow = (row: HTMLElement, n: NodeSummary): void => {
    const id = key(n.id);
    const c = infos.get(id);
    setText(q(row, '.fsh-tr-cut-name'), n.name);
    setText(q(row, '.fsh-tr-cut-kindtext'), c ? shapeName(c.shape.kind) : '');
    const sw = q<HTMLInputElement>(row, 'input[data-role="on"]');
    setChecked(sw, c?.enabled ?? true);
    setDisabled(sw, !c || !ws.canRun(CMD.enable));
    setAttr(row, 'aria-selected', id === current ? 'true' : 'false');
    setAttr(row, 'tabindex', id === current ? '0' : '-1');
    setClass(row, 'is-off', c?.enabled === false || !n.visible);
    badges.get(id)?.set(features.refused('cutaways') && c?.enabled !== false && n.visible);
  };

  const paint = (): void => {
    const cuts = cutNodes();
    patchList(list, cuts, {
      key: (n) => key(n.id),
      create: (n) => {
        const row = el(`<div class="fsh-tr-cut-row" role="option" tabindex="-1"><input type="checkbox" role="switch" data-role="on" aria-label="Cut is on"><span class="fsh-tr-cut-name" data-no-i18n></span><span class="fsh-tr-cut-kindtext"></span></div>`);
        const badge = cpuBadge();
        row.appendChild(badge.el);
        badges.set(key(n.id), badge);
        paintRow(row, n);
        return row;
      },
      update: paintRow,
    });
    for (const id of [...badges.keys()]) if (!cuts.some((n) => key(n.id) === id)) badges.delete(id);
    const canAdd = ws.canRun(CMD.add);
    for (const b of root.querySelectorAll<HTMLButtonElement>('.fsh-tr-cut-shape')) { setDisabled(b, !canAdd); setTitle(b, canAdd ? t(SHAPES.find(([k]) => k === b.dataset.shape)?.[1] ?? '') : ws.why(CMD.add)); }
    setHidden(empty, cuts.length > 0);
    const refused = features.refused('cutaways');
    const text = refused ? cpuOnlyText(['cutaways']) : '';
    setText(note, text);
    setAttr(note, 'data-on', text ? 'true' : null);
    const c = cur();
    setHidden(edit, !current);
    const can = !!c && ws.canRun(CMD.set);
    setDisabled(kindSel, !can);
    setDisabled(capSel, !can);
    if (c) {
      setValue(kindSel, c.shape.kind);
      setValue(capSel, c.cap.mode);
      const hex = acescgToHex(c.cap.colour);
      if (document.activeElement !== capColour && capColour.value !== hex) capColour.value = hex;
    }
    setDisabled(capColour, !can || c?.cap.mode !== 'colour');
    setAttr(capColour, 'data-off', c?.cap.mode === 'colour' ? null : 'true');
    const kind = c?.shape.kind ?? 'plane';
    for (const d of dims) {
      const on = d.kinds.includes(kind);
      setHidden(d.root, !on);
      if (c && on) d.control.set(d.read(c));
      d.control.setDisabled(!can, can ? '' : c ? ws.why(CMD.set) : '');
    }
    setHidden(planeNote, kind !== 'plane');
    enabled.set(c?.enabled ?? true);
    enabled.setDisabled(!c || !ws.canRun(CMD.enable), c ? ws.why(CMD.enable) : '');
    enabled.setTag(refused && c?.enabled !== false ? 'CPU' : '', t('The GPU engine refuses this, so the picture renders on the CPU.'));
    invert.set(c?.invert ?? false);
    invert.setDisabled(!can, '');
    const byId = new Map(nodes().map((n) => [key(n.id), n.name]));
    setText(targetsList, !c ? '' : c.targets.length ? c.targets.map((id) => byId.get(id) ?? id).join(', ') : t('every part'));
    const removeBtn = q<HTMLButtonElement>(root, '.fsh-tr-cut-remove');
    setDisabled(removeBtn, !c || !ws.canRun(CMD.remove));
    setTitle(removeBtn, c && !ws.canRun(CMD.remove) ? ws.why(CMD.remove) : '');
    const picked = selectedParts().length > 0;
    const canT = !!c && ws.canRun(CMD.targets);
    for (const b of root.querySelectorAll<HTMLButtonElement>('button[data-targets]')) {
      const off = !canT || (b.dataset.targets !== 'clear' && !picked) || (b.dataset.targets === 'clear' && !c?.targets.length);
      setDisabled(b, off);
      setTitle(b, !canT ? ws.why(CMD.targets) : off && b.dataset.targets !== 'clear' ? t('Select parts in the scene first') : '');
    }
  };

  follow();
  const offs = [client.onSummary(follow), client.onState(follow), client.onCatalogue(follow), features.onChange(paint)];
  return () => { io.disconnect(); offVisible(); for (const off of offs) off(); };
}
