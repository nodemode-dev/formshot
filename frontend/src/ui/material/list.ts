import { el, escapeHtml, patchList, q, setAttr, setClass, setDisabled, setHidden, setHtml, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { glyph } from './glyphs';
import { acescgToHex, isObj, keyArg, type MaterialRow, type MaterialType } from './model';
import { Popover } from './popover';
import { CMD, type MaterialStore } from './store';
import { SWATCH_PX, type Swatches } from './swatch';

export interface ListHost {
  current(): string | null;
  pick(key: string | null): void;
  selectionParts(): string[];
  selectionMaterials(): ReadonlySet<string>;
}

const CATEGORY_ORDER = ['Generic', 'Plastic', 'Metal', 'Paint', 'Glass', 'Liquid', 'Gem', 'Rubber', 'Fabric', 'Ceramic', 'Wood', 'Stone', 'Emissive', 'Skin', 'Eye'];

export function typeLabel(store: MaterialStore, id: string): string {
  return t(store.type(id)?.name ?? id);
}

function createdKey(reply: unknown): string | null {
  const created = isObj(reply) && Array.isArray(reply.created) ? reply.created : [];
  const k = created[0];
  return typeof k === 'string' || typeof k === 'number' ? String(k) : null;
}

export interface Section { update(): void; dispose(): void }

export function mountList(host: HTMLElement, ws: Workspace, store: MaterialStore, edits: Edits, swatches: Swatches, page: ListHost): Section {
  const root = el(`<div class="fsh-mat-list-wrap">
<div class="fsh-mat-tools" role="toolbar" aria-label="Material actions">
<button type="button" class="fsh-btn is-sm fsh-mat-new" aria-haspopup="dialog">${icon('plus', 14)}<span>New</span>${icon('chevronDown', 12)}</button>
<span class="fsh-mat-tools-gap"></span>
<button type="button" class="fsh-icon-btn fsh-mat-assign">${glyph('assign')}</button>
<button type="button" class="fsh-icon-btn fsh-mat-dup">${glyph('copy')}</button>
<button type="button" class="fsh-icon-btn fsh-mat-rename">${glyph('pencil')}</button>
<button type="button" class="fsh-icon-btn fsh-mat-delete">${icon('trash', 16)}</button>
</div>
<div class="fsh-mat-list" role="listbox" aria-label="Materials"></div>
<p class="fsh-mat-list-empty" hidden></p>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-mat-list');
  const empty = q(root, '.fsh-mat-list-empty');
  const newBtn = q<HTMLButtonElement>(root, '.fsh-mat-new');
  const assignBtn = q<HTMLButtonElement>(root, '.fsh-mat-assign');
  const dupBtn = q<HTMLButtonElement>(root, '.fsh-mat-dup');
  const renameBtn = q<HTMLButtonElement>(root, '.fsh-mat-rename');
  const deleteBtn = q<HTMLButtonElement>(root, '.fsh-mat-delete');
  let renaming: string | null = null;

  const picker = new Popover('fsh-mat-types', t('Material types'));
  picker.root.addEventListener('click', (e) => {
    if ((e.target as HTMLElement).closest('button[data-cmd]')) { picker.close(); return; }
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-type]');
    if (!b) return;
    picker.close();
    void create(b.dataset.type ?? 'generic', b.dataset.metal ?? null);
  });

  const paintPicker = (): void => {
    const groups = new Map<string, MaterialType[]>();
    for (const ty of store.types) {
      const list = groups.get(ty.category) ?? [];
      list.push(ty);
      groups.set(ty.category, list);
    }
    const cats = [...groups.keys()].sort((a, b) => {
      const ia = CATEGORY_ORDER.indexOf(a), ib = CATEGORY_ORDER.indexOf(b);
      return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib) || a.localeCompare(b);
    });
    const templates = `<section class="fsh-mat-type-group"><div class="fsh-mat-type-grid"><button type="button" class="fsh-mat-type" data-cmd="templates.open">${escapeHtml(t('Material Templates...'))}</button><button type="button" class="fsh-mat-type" data-cmd="file.importMaterial">${escapeHtml(t('Import Material...'))}</button></div></section>`;
    const html = cats.map((cat) => {
      const items = (groups.get(cat) ?? []).map((ty) => `<button type="button" class="fsh-mat-type" data-type="${escapeHtml(ty.id)}">${escapeHtml(t(ty.name))}</button>`).join('');
      const metals = cat === 'Metal' && store.metals.length
        ? `<div class="fsh-mat-metals" role="group" aria-label="${escapeHtml(t('Measured metals'))}">${store.metals.map((m) => `<button type="button" class="fsh-mat-metal" data-type="metal" data-metal="${escapeHtml(m.id)}"><span class="fsh-mat-metal-chip" style="--fsh-mat-chip:${acescgToHex(m.baseColor)}"></span>${escapeHtml(t(m.name))}</button>`).join('')}</div>`
        : '';
      return `<section class="fsh-mat-type-group"><h4>${escapeHtml(t(cat))}</h4><div class="fsh-mat-type-grid">${items}</div>${metals}</section>`;
    }).join('');
    setHtml(picker.root, (html || `<p class="fsh-mat-pop-empty">${escapeHtml(t('The engine lists no material types yet'))}</p>`) + templates, JSON.stringify([store.types.map((x) => x.id), store.metals.map((m) => m.id)]));
  };

  const create = async (typeId: string, metalId: string | null): Promise<void> => {
    let args: Record<string, unknown> = { type: typeId };
    const metal = metalId ? store.metals.find((m) => m.id === metalId) : null;
    const ty = store.type(typeId);
    if (metal && ty) {
      args = { material: { name: t(metal.name), type_id: ty.id, params: { ...ty.params, base_color: metal.baseColor }, textures: [], ...(ty.graph ? { graph: ty.graph } : {}) } };
    } else if (ty) args = { type: typeId, name: t(ty.name) };
    const key = createdKey(await edits.once(CMD.create, args));
    if (key) page.pick(key);
  };

  const duplicate = async (): Promise<void> => {
    const key = page.current();
    const d = store.doc(key);
    if (!key || !d) return;
    const material: Record<string, unknown> = {
      name: t('{name} copy', { name: d.name }), type_id: d.typeId, params: d.params, textures: d.textures,
    };
    if (Object.keys(d.slots).length) material.slots = d.slots;
    if (d.graph) material.graph = d.graph.raw;
    const made = createdKey(await edits.once(CMD.create, { material }));
    if (made) page.pick(made);
  };

  const inUseText = (n: number): string => n === 1
    ? t('In use by 1 part. Assign another material to it first.')
    : t('In use by {n} parts. Assign another material to them first.', { n });

  const remove = async (): Promise<void> => {
    const key = page.current();
    const row = store.row(key);
    if (!key || !row) return;
    if (row.uses > 0) { toast(t('{name} cannot be deleted. {reason}', { name: row.name, reason: inUseText(row.uses) }), 'error'); return; }
    const index = store.rows.findIndex((r) => r.key === key);
    await edits.once(CMD.remove, { key: keyArg(key) });
    const next = store.rows.filter((r) => r.key !== key)[Math.max(0, index - 1)];
    page.pick(next?.key ?? null);
  };

  const assign = async (): Promise<void> => {
    const key = page.current();
    const ids = page.selectionParts();
    if (!key || !ids.length) return;
    await edits.once(CMD.assign, { ids: ids.map(keyArg), material: keyArg(key) });
  };

  const beginRename = (row: HTMLElement): void => {
    const r = store.row(row.dataset.key ?? null);
    if (!r || !ws.canRun(CMD.rename)) return;
    renaming = r.key;
    const input = q<HTMLInputElement>(row, '.fsh-mat-rename-input');
    input.value = r.name;
    setClass(row, 'is-renaming', true);
    setHidden(input, false);
    input.focus();
    input.select();
  };

  const endRename = (row: HTMLElement, commit: boolean): void => {
    const input = q<HTMLInputElement>(row, '.fsh-mat-rename-input');
    const r = store.row(row.dataset.key ?? null);
    renaming = null;
    setHidden(input, true);
    setClass(row, 'is-renaming', false);
    const name = input.value.trim();
    if (commit && r && name && name !== r.name) {
      setText(q(row, '.fsh-mat-row-name'), name);
      void edits.once(CMD.rename, { key: keyArg(r.key), name });
    }
  };

  const paintRow = (row: HTMLElement, r: MaterialRow): void => {
    const current = page.current() === r.key;
    setAttr(row, 'aria-selected', current ? 'true' : 'false');
    setClass(row, 'is-in-selection', page.selectionMaterials().has(r.key));
    if (renaming !== r.key) setText(q(row, '.fsh-mat-row-name'), r.name);
    setText(q(row, '.fsh-mat-row-type'), typeLabel(store, r.typeId));
    const count = q(row, '.fsh-mat-row-uses');
    setText(count, r.uses ? String(r.uses) : '');
    setTitle(count, r.uses === 1 ? t('Used by 1 part') : t('Used by {n} parts', { n: r.uses }));
    swatches.paint(q<HTMLCanvasElement>(row, 'canvas'), r.key);
  };

  const action = (b: HTMLButtonElement, label: string, ok: boolean, why: string): void => {
    setDisabled(b, !ok);
    const text = ok || !why ? t(label) : `${t(label)}: ${why}`;
    setTitle(b, text);
    setAttr(b, 'aria-label', t(label));
  };

  const update = (): void => {
    patchList(list, store.rows, {
      key: (r) => r.key,
      create: (r) => {
        const row = el(`<div class="fsh-mat-row" role="option" tabindex="-1">
<canvas class="fsh-mat-swatch" width="${SWATCH_PX}" height="${SWATCH_PX}" aria-hidden="true"></canvas>
<span class="fsh-mat-row-text"><span class="fsh-mat-row-name" data-no-i18n></span><span class="fsh-mat-row-type"></span></span>
<input class="fsh-input fsh-mat-rename-input" type="text" spellcheck="false" autocomplete="off" data-no-i18n hidden>
<span class="fsh-mat-row-uses fsh-tabular"></span>
</div>`);
        paintRow(row, r);
        return row;
      },
      update: paintRow,
    });
    const s = ws.client.summary;
    const msg = ws.client.state !== 'ready' || !s ? '' : store.rows.length ? '' : t('No materials yet. Create one from a type with New.');
    setText(empty, msg);
    setHidden(empty, msg === '');
    const key = page.current();
    const row = store.row(key);
    const parts = page.selectionParts();
    action(newBtn, 'New material', ws.canRun(CMD.create) && store.types.length > 0, ws.canRun(CMD.create) ? t('Waiting for the material types') : ws.why(CMD.create));
    action(dupBtn, 'Duplicate material', !!row && !!store.doc(key) && ws.canRun(CMD.create), !row ? t('Pick a material first') : ws.why(CMD.create) || t('Waiting for the material settings'));
    action(renameBtn, 'Rename material', !!row && ws.canRun(CMD.rename), !row ? t('Pick a material first') : ws.why(CMD.rename));
    const inUse = row ? row.uses : 0;
    action(deleteBtn, 'Delete material', !!row && ws.canRun(CMD.remove), !row ? t('Pick a material first') : ws.why(CMD.remove));
    setAttr(deleteBtn, 'aria-disabled', inUse > 0 ? 'true' : null);
    if (inUse > 0) setTitle(deleteBtn, `${t('Delete material')}: ${inUseText(inUse)}`);
    const assignWhy = !row ? t('Pick a material first') : !ws.canRun(CMD.assign) ? ws.why(CMD.assign) : parts.length ? '' : t('Select parts in the viewport or the scene first');
    action(assignBtn, 'Assign to selection', !!row && parts.length > 0 && ws.canRun(CMD.assign), assignWhy);
    if (picker.isOpen) paintPicker();
  };

  newBtn.addEventListener('click', () => {
    if (picker.isOpen) { picker.close(); return; }
    paintPicker();
    picker.open(newBtn);
  });
  assignBtn.addEventListener('click', () => { void assign(); });
  dupBtn.addEventListener('click', () => { void duplicate(); });
  renameBtn.addEventListener('click', () => {
    const row = Array.from(list.children).find((n) => (n as HTMLElement).dataset.key === page.current()) as HTMLElement | undefined;
    if (row) beginRename(row);
  });
  deleteBtn.addEventListener('click', () => { void remove(); });

  const rowOf = (target: EventTarget | null): HTMLElement | null => (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-mat-row') ?? null;
  list.addEventListener('click', (e) => {
    const row = rowOf(e.target);
    if (!row || (e.target as HTMLElement).closest('input')) return;
    row.focus();
    page.pick(row.dataset.key ?? null);
  });
  list.addEventListener('dblclick', (e) => {
    const row = rowOf(e.target);
    if (row && (e.target as HTMLElement).closest('.fsh-mat-row-name')) beginRename(row);
  });
  list.addEventListener('keydown', (e) => {
    const row = rowOf(e.target);
    if (!row) return;
    const input = (e.target as HTMLElement).closest('input');
    if (input) {
      if (e.key === 'Enter') { endRename(row, true); row.focus(); }
      else if (e.key === 'Escape') { endRename(row, false); row.focus(); }
      e.stopPropagation();
      return;
    }
    if (e.key === 'F2') beginRename(row);
    else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      const next = (e.key === 'ArrowDown' ? row.nextElementSibling : row.previousElementSibling) as HTMLElement | null;
      if (next) { next.focus(); page.pick(next.dataset.key ?? null); }
    } else return;
    e.preventDefault();
    e.stopPropagation();
  });
  list.addEventListener('focusout', (e) => {
    const input = (e.target as HTMLElement).closest('.fsh-mat-rename-input');
    const row = rowOf(e.target);
    if (input && row && renaming === row.dataset.key) endRename(row, true);
  });

  update();
  const offs = [store.onChange(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return { update, dispose: () => { picker.close(); picker.root.remove(); for (const off of offs) off(); } };
}
