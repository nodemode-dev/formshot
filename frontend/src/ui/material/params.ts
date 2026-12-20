import { el, escapeHtml, patchList, q, setDisabled, setHidden, setHtml, setText, setTitle, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import type { Section } from './list';
import {
  acescgToHex, FIELD_ORDER, fieldLabel, hexToAcescg, keyArg, rgbOf, specFor, stepFor, unitText,
  type FieldSpec, type MaterialDoc, type MaterialType,
} from './model';
import { Popover } from './popover';
import { colourRow, numberRow, toggleRow, type Control } from './rows';
import { CMD, type MaterialStore } from './store';
import { mountTransportParams } from '../transport/material';

export interface ParamsHost {
  current(): string | null;
  slotButton(field: string): HTMLElement | null;
}

const CATEGORY_ORDER = ['Generic', 'Plastic', 'Metal', 'Paint', 'Glass', 'Liquid', 'Gem', 'Rubber', 'Fabric', 'Ceramic', 'Wood', 'Stone', 'Emissive', 'Skin', 'Eye'];

interface Row { field: string; root: HTMLElement; update(d: MaterialDoc | null): void }

export function mountParams(host: HTMLElement, ws: Workspace, store: MaterialStore, edits: Edits, page: ParamsHost): Section {
  const root = el(`<div class="fsh-mat-params-wrap">
<div class="fsh-mat-prow is-select fsh-mat-typerow"><label class="fsh-mat-pctl fsh-mat-selectrow"><span class="fsh-mat-plabel">Type</span><select class="fsh-input fsh-mat-select fsh-mat-type-select"></select></label></div>
<div class="fsh-mat-params"></div>
<p class="fsh-mat-params-note" hidden></p>
<details class="fsh-mat-all"><summary class="fsh-mat-all-head">All parameters</summary><div class="fsh-mat-params fsh-mat-all-list"></div></details>
</div>`);
  host.appendChild(root);
  const typeSelect = q<HTMLSelectElement>(root, '.fsh-mat-type-select');
  const list = q(root, '.fsh-mat-params');
  const note = q(root, '.fsh-mat-params-note');
  const all = q<HTMLDetailsElement>(root, '.fsh-mat-all');
  const allList = q(root, '.fsh-mat-all-list');
  const allRows: Row[] = [];
  const transport = mountTransportParams(list, ws, store, edits, page);
  let pendingType: string | null = null;

  const choice = new Popover('fsh-mat-typechoice', t('Change the material type'));
  choice.root.appendChild(el(`<div class="fsh-mat-choice">
<p class="fsh-mat-choice-text"></p>
<button type="button" class="fsh-btn is-sm is-primary" data-keep="1">Keep values</button>
<button type="button" class="fsh-btn is-sm" data-keep="0">Reset to type</button>
</div>`));
  choice.root.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-keep]');
    const key = page.current();
    if (!b || !key || !pendingType) return;
    const type_id = pendingType;
    pendingType = null;
    choice.close();
    void edits.once(CMD.setType, { key: keyArg(key), type_id, keep: b.dataset.keep === '1' });
  });

  const send = (field: string, value: unknown, final: boolean): void => {
    const key = page.current();
    if (!key) return;
    store.patchParams(key, { [field]: value });
    const args = { key: keyArg(key), values: { [field]: value } };
    const target = `params:${key}`;
    if (final) void edits.commit(target, CMD.setParams, args);
    else edits.live(target, CMD.setParams, args);
  };

  const makeRow = (field: string, spec: FieldSpec, withSlot: boolean): Row => {
    const extra = withSlot ? page.slotButton(field) ?? undefined : undefined;
    let control: Control<number> | Control<string> | Control<boolean>;
    let paint: (d: MaterialDoc) => void;
    if (spec.kind === 'colour') {
      const c = colourRow({
        label: fieldLabel(field),
        onLive: (hex) => { const v = hexToAcescg(hex); if (v) send(field, v, false); },
        onCommit: (hex) => { const v = hexToAcescg(hex); if (v) send(field, v, true); },
      }, extra);
      control = c;
      paint = (d) => { const v = rgbOf(d.params[field]); if (v) c.set(acescgToHex(v)); };
    } else if (spec.kind === 'bool') {
      const b = toggleRow(fieldLabel(field), (on) => {
        const key = page.current();
        if (!key) return;
        store.patchParams(key, { [field]: on });
        void edits.once(CMD.setParams, { key: keyArg(key), values: { [field]: on } });
      }, extra);
      control = b;
      paint = (d) => b.set(d.params[field] === true);
    } else {
      const n = numberRow({
        label: fieldLabel(field), min: spec.min, max: spec.max, step: stepFor(spec), unit: unitText(spec.unit),
        onLive: (v) => send(field, v, false),
        onCommit: (v) => send(field, v, true),
      }, extra);
      control = n;
      paint = (d) => { const v = d.params[field]; if (typeof v === 'number') n.set(v); };
    }
    control.root.dataset.field = field;
    return {
      field,
      root: control.root,
      update: (d) => {
        if (d) paint(d);
        const driven = !!d?.graph?.outputs.includes(field);
        const slot = d?.slots[field];
        const can = ws.canRun(CMD.setParams);
        const why = !d ? t('Reading the material') : !can ? ws.why(CMD.setParams) : driven ? t('Driven by the graph. Edit the graph to change it.') : '';
        control.setDisabled(!d || !can || driven, why);
        if (driven) control.setTag(t('Graph'), t('Driven by the graph. Edit the graph to change it.'));
        else if (slot) control.setTag(slot.multiply === true ? t('Texture ×') : t('Texture'), slot.multiply === true ? t('The texture multiplies this value') : t('A texture drives this value; the value is its fallback'));
        else control.setTag('');
      },
    };
  };

  const shownRows = new Map<string, Row>();

  const typeOptions = (): void => {
    const groups = new Map<string, MaterialType[]>();
    for (const ty of store.types) groups.set(ty.category, [...(groups.get(ty.category) ?? []), ty]);
    const cats = [...groups.keys()].sort((a, b) => {
      const ia = CATEGORY_ORDER.indexOf(a), ib = CATEGORY_ORDER.indexOf(b);
      return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib) || a.localeCompare(b);
    });
    const html = cats.map((c) => `<optgroup label="${escapeHtml(t(c))}">${(groups.get(c) ?? []).map((ty) => `<option value="${escapeHtml(ty.id)}">${escapeHtml(t(ty.name))}</option>`).join('')}</optgroup>`).join('');
    setHtml(typeSelect, html, store.types.map((x) => x.id).join(','));
  };

  const buildAll = (): void => {
    if (allRows.length) return;
    for (const field of FIELD_ORDER) {
      const row = makeRow(field, specFor(field, null), false);
      allRows.push(row);
      allList.appendChild(row.root);
    }
  };

  const update = (): void => {
    typeOptions();
    const key = page.current();
    const row = store.row(key);
    const d = store.doc(key);
    const typeId = d?.typeId ?? row?.typeId ?? '';
    const type = store.type(typeId);
    if (!typeSelect.querySelector(`option[value="${CSS.escape(typeId)}"]`) && typeId) {
      typeSelect.appendChild(el(`<option value="${escapeHtml(typeId)}" data-no-i18n>${escapeHtml(typeId)}</option>`));
    }
    if (!choice.isOpen) setValue(typeSelect, typeId);
    const canType = !!row && ws.canRun(CMD.setType);
    setDisabled(typeSelect, !canType);
    setTitle(typeSelect, !row ? '' : canType ? '' : ws.why(CMD.setType));
    setHidden(root, !row);
    const specs = (type?.shown ?? (d ? FIELD_ORDER.slice(0, 6).map((f) => specFor(f, null)) : [])).filter((s) => !transport.owns(s.field));
    patchList(list, specs, {
      key: (s) => `${s.field}:${s.kind}`,
      create: (s) => {
        const r = makeRow(s.field, s, s.slot);
        shownRows.set(`${s.field}:${s.kind}`, r);
        r.update(d);
        return r.root;
      },
      update: (_node, s) => { shownRows.get(`${s.field}:${s.kind}`)?.update(d); },
    });
    for (const k of [...shownRows.keys()]) if (!specs.some((s) => `${s.field}:${s.kind}` === k)) shownRows.delete(k);
    transport.update(type, d);
    const msg = !row ? '' : !store.types.length ? t('Waiting for the material types') : type ? '' : t('The engine does not know the type {id}; showing the main values.', { id: typeId });
    setText(note, msg);
    setHidden(note, msg === '');
    if (all.open) for (const r of allRows) r.update(d);
  };

  typeSelect.addEventListener('change', () => {
    const key = page.current();
    const d = store.doc(key);
    if (!key) return;
    pendingType = typeSelect.value;
    const from = store.type(d?.typeId ?? store.row(key)?.typeId ?? '');
    const to = store.type(pendingType);
    setText(q(choice.root, '.fsh-mat-choice-text'), t('Change {from} to {to}. Keep the current values, or reset them to the new type?', { from: t(from?.name ?? ''), to: t(to?.name ?? pendingType) }));
    choice.open(typeSelect);
  });
  all.addEventListener('toggle', () => { if (all.open) { buildAll(); update(); } });
  const closeChoice = new MutationObserver(() => {
    if (choice.root.hidden && pendingType !== null) { pendingType = null; update(); }
  });
  closeChoice.observe(choice.root, { attributes: true, attributeFilter: ['hidden'] });

  update();
  const offs = [store.onChange(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return { update, dispose: () => { closeChoice.disconnect(); choice.root.remove(); for (const off of offs) off(); } };
}
