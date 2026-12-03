import { el, patchList, q, setAttr, setClass, setDisabled, setHidden, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { CameraEdits } from './edits';
import { glyph, setGlyph } from './glyphs';
import { CMD, PROJECTION_LABEL, type CameraRow } from './model';
import type { CameraStore } from './store';

export interface Section { update(): void; dispose(): void }

function freeName(rows: readonly CameraRow[]): string {
  const names = new Set(rows.map((r) => r.name));
  for (let n = rows.length + 1; ; n++) {
    const name = t('Camera {n}', { n });
    if (!names.has(name)) return name;
  }
}

export function mountCameraList(host: HTMLElement, ws: Workspace, store: CameraStore, edits: CameraEdits): Section {
  const root = el(`<div class="fsh-cam-list-wrap">
<div class="fsh-cam-tools" role="toolbar" aria-label="Camera actions">
<button type="button" class="fsh-btn is-sm fsh-cam-add">${icon('plus', 14)}<span>Add camera</span></button>
<span class="fsh-cam-tools-gap"></span>
<button type="button" class="fsh-icon-btn fsh-cam-dup">${glyph('copy')}</button>
<button type="button" class="fsh-icon-btn fsh-cam-rename-btn">${glyph('pencil')}</button>
<button type="button" class="fsh-icon-btn fsh-cam-delete">${icon('trash', 16)}</button>
</div>
<div class="fsh-cam-list" role="listbox" aria-label="Cameras"></div>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-cam-list');
  const addBtn = q<HTMLButtonElement>(root, '.fsh-cam-add');
  const dupBtn = q<HTMLButtonElement>(root, '.fsh-cam-dup');
  const renameBtn = q<HTMLButtonElement>(root, '.fsh-cam-rename-btn');
  const deleteBtn = q<HTMLButtonElement>(root, '.fsh-cam-delete');
  let renaming: number | null = null;
  let choosing: number | null = null;

  const activeIndex = (): number => choosing ?? store.active();

  const choose = async (index: number): Promise<void> => {
    if (index === store.active() || !ws.canRun(CMD.setActive)) return;
    choosing = index;
    update();
    try { await edits.once(CMD.setActive, { index }); } finally {
      choosing = null;
      update();
    }
  };

  const add = async (): Promise<void> => {
    const s = ws.client.summary?.camera;
    const camera: Record<string, unknown> = { name: freeName(store.rows) };
    if (s && Array.isArray(s.position) && Array.isArray(s.target)) {
      camera.position = s.position;
      camera.target = s.target;
      if (Array.isArray(s.up)) camera.up = s.up;
    }
    await edits.once(CMD.add, { camera, activate: true });
  };

  const duplicate = async (): Promise<void> => {
    await edits.once(CMD.duplicate, { index: store.active(), activate: true });
  };

  const remove = async (): Promise<void> => {
    if (store.rows.length < 2) return;
    await edits.once(CMD.remove, { index: store.active() });
  };

  const rowNode = (index: number): HTMLElement | null =>
    (Array.from(list.children) as HTMLElement[]).find((n) => n.dataset.key === String(index)) ?? null;

  const beginRename = (row: HTMLElement): void => {
    const r = store.row(Number(row.dataset.key));
    if (!r || !ws.canRun(CMD.rename)) return;
    renaming = r.index;
    const input = q<HTMLInputElement>(row, '.fsh-cam-rename');
    input.value = r.name;
    setClass(row, 'is-renaming', true);
    setHidden(input, false);
    input.focus();
    input.select();
  };

  const endRename = (row: HTMLElement, commit: boolean): void => {
    const input = q<HTMLInputElement>(row, '.fsh-cam-rename');
    const r = store.row(Number(row.dataset.key));
    renaming = null;
    setHidden(input, true);
    setClass(row, 'is-renaming', false);
    const name = input.value.trim();
    if (commit && r && name && name !== r.name) {
      setText(q(row, '.fsh-cam-item-name'), name);
      void edits.once(CMD.rename, { index: r.index, name }).then(() => ws.client.scheduleRefresh(0));
    }
  };

  const paintRow = (row: HTMLElement, r: CameraRow): void => {
    const on = activeIndex() === r.index;
    setAttr(row, 'aria-selected', on ? 'true' : 'false');
    setGlyph(q(row, '.fsh-cam-item-mark'), on ? 'active' : 'inactive', 16);
    if (renaming !== r.index) setText(q(row, '.fsh-cam-item-name'), r.name);
    setText(q(row, '.fsh-cam-item-kind'), t(PROJECTION_LABEL[r.projection] ?? r.projection));
    setTitle(row, on ? t('Renders the picture') : t('Choose to render through this camera'));
  };

  const action = (b: HTMLButtonElement, label: string, ok: boolean, why: string): void => {
    setDisabled(b, !ok);
    setTitle(b, ok || !why ? t(label) : `${t(label)}: ${why}`);
    setAttr(b, 'aria-label', t(label));
  };

  const update = (): void => {
    patchList(list, store.rows, {
      key: (r) => String(r.index),
      create: (r) => {
        const row = el(`<div class="fsh-cam-item" role="option" tabindex="-1">
<span class="fsh-cam-item-mark" aria-hidden="true"></span>
<span class="fsh-cam-item-text"><span class="fsh-cam-item-name" data-no-i18n></span><span class="fsh-cam-item-kind"></span></span>
<input class="fsh-input fsh-cam-rename" type="text" spellcheck="false" autocomplete="off" data-no-i18n hidden>
</div>`);
        paintRow(row, r);
        return row;
      },
      update: paintRow,
    });
    const count = store.rows.length;
    action(addBtn, 'Add camera', ws.canRun(CMD.add), ws.why(CMD.add));
    action(dupBtn, 'Duplicate camera', count > 0 && ws.canRun(CMD.duplicate), ws.why(CMD.duplicate));
    action(renameBtn, 'Rename camera', count > 0 && ws.canRun(CMD.rename), ws.why(CMD.rename));
    const removeWhy = !ws.canRun(CMD.remove) ? ws.why(CMD.remove) : count < 2 ? t('A document keeps at least one camera') : '';
    action(deleteBtn, 'Delete camera', count > 1 && ws.canRun(CMD.remove), removeWhy);
  };

  addBtn.addEventListener('click', () => { void add(); });
  dupBtn.addEventListener('click', () => { void duplicate(); });
  renameBtn.addEventListener('click', () => { const row = rowNode(store.active()); if (row) beginRename(row); });
  deleteBtn.addEventListener('click', () => { void remove(); });

  const rowOf = (target: EventTarget | null): HTMLElement | null => (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-cam-item') ?? null;
  list.addEventListener('click', (e) => {
    const row = rowOf(e.target);
    if (!row || (e.target as HTMLElement).closest('input')) return;
    row.focus();
    void choose(Number(row.dataset.key));
  });
  list.addEventListener('dblclick', (e) => {
    const row = rowOf(e.target);
    if (row && (e.target as HTMLElement).closest('.fsh-cam-item-name')) beginRename(row);
  });
  list.addEventListener('keydown', (e) => {
    const row = rowOf(e.target);
    if (!row) return;
    if ((e.target as HTMLElement).closest('input')) {
      if (e.key === 'Enter') { endRename(row, true); row.focus(); }
      else if (e.key === 'Escape') { endRename(row, false); row.focus(); }
      e.stopPropagation();
      return;
    }
    if (e.key === 'F2') beginRename(row);
    else if (e.key === 'Enter' || e.key === ' ') void choose(Number(row.dataset.key));
    else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      const next = (e.key === 'ArrowDown' ? row.nextElementSibling : row.previousElementSibling) as HTMLElement | null;
      if (next) { next.focus(); void choose(Number(next.dataset.key)); }
    } else return;
    e.preventDefault();
    e.stopPropagation();
  });
  list.addEventListener('focusout', (e) => {
    const row = rowOf(e.target);
    if ((e.target as HTMLElement).closest('.fsh-cam-rename') && row && renaming === Number(row.dataset.key)) endRename(row, true);
  });

  update();
  const offs = [store.onChange(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return { update, dispose: () => { for (const off of offs) off(); } };
}
