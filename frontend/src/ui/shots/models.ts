import { el, escapeHtml, patchList, q, setAttr, setClass, setDisabled, setHidden, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { glyph } from './glyphs';
import { createdString, MODEL_CMD, type ModelSetView } from './model';
import { ShotsPopover } from './popover';
import { inlineName, type InlineName } from './rename';
import { action, type Section } from './shots';
import { sortable } from './sortable';
import type { ShotsStore } from './store';

export function mountModelSets(host: HTMLElement, ws: Workspace, store: ShotsStore): Section {
  const root = el(`<div class="fsh-shots-block">
<div class="fsh-shots-tools" role="toolbar">
<button type="button" class="fsh-btn is-sm fsh-models-add">${icon('plus', 14)}<span>${escapeHtml(t('Add from what is shown'))}</span></button>
<span class="fsh-shots-gap"></span>
</div>
<div class="fsh-shots-list fsh-models-list" role="listbox"></div>
<p class="fsh-shots-empty" hidden></p>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-models-list');
  const empty = q(root, '.fsh-shots-empty');
  const addBtn = q<HTMLButtonElement>(root, '.fsh-models-add');
  setAttr(list, 'aria-label', t('Model sets'));
  setAttr(q(root, '.fsh-shots-tools'), 'aria-label', t('Model set actions'));
  setStyleVar(list, '--fsh-shots-reserve', String(store.remembered.models));
  setClass(list, 'is-reserved', store.remembered.models > 0);

  const names = new WeakMap<HTMLElement, InlineName>();
  const models = (): ModelSetView[] => store.ordered('models.order', store.models);
  const byId = (id: string): ModelSetView | undefined => store.models.find((m) => m.id === id);
  const rowFor = (id: string): HTMLElement | null => list.querySelector<HTMLElement>(`:scope > [data-key="${CSS.escape(id)}"]`);
  const activeId = (): string | null => store.shown('models.active', store.models.find((m) => m.active)?.id ?? null);

  const choose = (id: string): void => {
    const m = byId(id);
    if (!m || !ws.canRun(MODEL_CMD.select) || (activeId() === id && m.applied)) return;
    store.hold('models.active', id);
    void store.act(MODEL_CMD.select, { id });
  };
  const rename = (id: string): void => {
    const row = rowFor(id);
    const m = byId(id);
    if (!row || !m || !ws.canRun(MODEL_CMD.set)) return;
    row.dataset.editing = 'true';
    names.get(row)?.begin(store.shown(`model.name.${id}`, m.name));
  };
  const move = (id: string, index: number): void => {
    if (!ws.canRun(MODEL_CMD.move)) return;
    const keys = models().map((m) => m.id).filter((k) => k !== id);
    const at = Math.max(0, Math.min(keys.length, index));
    keys.splice(at, 0, id);
    store.hold('models.order', keys);
    void store.act(MODEL_CMD.move, { id, index: at });
  };
  const nudge = (id: string, by: number): void => {
    const at = models().findIndex((m) => m.id === id);
    if (at < 0 || at + by < 0 || at + by >= store.models.length) return;
    move(id, at + by);
  };
  const add = async (): Promise<void> => {
    if (!ws.canRun(MODEL_CMD.add)) return;
    const before = new Set(store.models.map((m) => m.id));
    const reply = await store.act(MODEL_CMD.add, { name: t('Model set {n}', { n: store.models.length + 1 }) });
    const id = createdString(reply) || store.models.find((m) => !before.has(m.id))?.id || '';
    if (!id) return;
    rowFor(id)?.focus();
    rename(id);
  };
  const remove = async (id: string): Promise<void> => {
    const at = models().findIndex((m) => m.id === id);
    await store.act(MODEL_CMD.remove, { id });
    const next = models()[Math.min(at, store.models.length - 1)];
    if (next) rowFor(next.id)?.focus();
  };

  const menu = new ShotsPopover('fsh-shots-options', t('Model set options'));
  menu.root.innerHTML = `<div class="fsh-shots-menu">
<button type="button" class="fsh-shots-menu-item" data-act="rename">${glyph('rename', 14)}<span>${escapeHtml(t('Rename'))}</span><kbd>F2</kbd></button>
<button type="button" class="fsh-shots-menu-item" data-act="up">${icon('chevronUp', 14)}<span>${escapeHtml(t('Move up'))}</span></button>
<button type="button" class="fsh-shots-menu-item" data-act="down">${icon('chevronDown', 14)}<span>${escapeHtml(t('Move down'))}</span></button>
<div class="fsh-shots-menu-rule" role="separator"></div>
<button type="button" class="fsh-shots-menu-item is-danger" data-act="remove">${icon('trash', 14)}<span>${escapeHtml(t('Remove model set'))}</span></button>
</div>`;
  let menuFor = '';
  const paintMenu = (): void => {
    if (!menu.isOpen) return;
    const at = models().findIndex((m) => m.id === menuFor);
    if (at < 0) { menu.close(); return; }
    const enable = (act: string, ok: boolean): void => setDisabled(q<HTMLButtonElement>(menu.root, `[data-act="${act}"]`), !ok);
    enable('rename', ws.canRun(MODEL_CMD.set));
    enable('up', at > 0 && ws.canRun(MODEL_CMD.move));
    enable('down', at < store.models.length - 1 && ws.canRun(MODEL_CMD.move));
    enable('remove', ws.canRun(MODEL_CMD.remove));
  };
  const openMenu = (id: string, anchor: HTMLElement): void => {
    if (menu.isOpen && menuFor === id) { menu.close(); return; }
    menuFor = id;
    menu.open(anchor);
    paintMenu();
  };
  menu.root.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act]');
    const id = menuFor;
    if (!b || b.disabled || !id) return;
    const act = b.dataset.act;
    if (act === 'up' || act === 'down') { nudge(id, act === 'up' ? -1 : 1); return; }
    menu.close();
    if (act === 'rename') rename(id);
    else if (act === 'remove') void remove(id);
  });

  const subOf = (m: ModelSetView): string => {
    const base = m.nodes === 1 ? t('Shows 1 node') : t('Shows {n} nodes', { n: m.nodes });
    if (m.missing) return `${base} · ${t('{n} gone', { n: m.missing })}`;
    return activeId() === m.id && !m.applied ? `${base} · ${t('changed since it was chosen')}` : base;
  };

  const paintRow = (row: HTMLElement, m: ModelSetView): void => {
    const on = activeId() === m.id;
    setAttr(row, 'aria-selected', on ? 'true' : 'false');
    setClass(row, 'is-current', on);
    setClass(row, 'is-stale', on && !m.applied && m.active);
    setText(q(row, '.fsh-shots-name'), store.shown(`model.name.${m.id}`, m.name));
    setText(q(row, '.fsh-shots-sub'), subOf(m));
    const mark = q(row, '.fsh-shots-mark');
    setAttr(mark, 'aria-hidden', on ? null : 'true');
    setTitle(mark, on ? t('Chosen model set') : '');
  };

  const createRow = (m: ModelSetView): HTMLElement => {
    const row = el(`<div class="fsh-shots-row fsh-models-row" role="option" tabindex="-1">
<span class="fsh-shots-grip">${glyph('grip', 14)}</span>
<span class="fsh-shots-text"><span class="fsh-shots-name" data-no-i18n></span><input class="fsh-input fsh-shots-name-input" type="text" maxlength="80" spellcheck="false" hidden><span class="fsh-shots-sub" data-no-i18n></span></span>
<span class="fsh-shots-mark" role="img">${glyph('current', 14)}</span>
<button type="button" class="fsh-icon-btn fsh-shots-more" aria-haspopup="dialog">${icon('more', 16)}</button>
</div>`);
    const more = q<HTMLButtonElement>(row, '.fsh-shots-more');
    setAttr(more, 'aria-label', t('Model set options'));
    setTitle(more, t('Model set options'));
    setAttr(q(row, '.fsh-shots-mark'), 'aria-label', t('Chosen model set'));
    const input = q<HTMLInputElement>(row, '.fsh-shots-name-input');
    setAttr(input, 'aria-label', t('Model set name'));
    names.set(row, inlineName(q(row, '.fsh-shots-name'), input, (name) => {
      store.hold(`model.name.${m.id}`, name);
      void store.act(MODEL_CMD.set, { id: m.id, name });
    }));
    input.addEventListener('blur', () => { delete row.dataset.editing; });
    paintRow(row, m);
    return row;
  };

  const update = (): void => {
    patchList(list, models(), { key: (m) => m.id, create: createRow, update: paintRow });
    if (store.loaded) setClass(list, 'is-reserved', false);
    const ready = ws.client.state === 'ready' && store.loaded;
    const msg = !ws.client.has(MODEL_CMD.list) && ws.client.state === 'ready' ? t('This engine has no model sets yet.')
      : !ready || store.models.length ? ''
      : t('No model sets yet. Show and hide parts until the product looks right, then Add from what is shown.');
    setText(empty, msg);
    setHidden(empty, msg === '');
    action(addBtn, 'Add from what is shown', ws.canRun(MODEL_CMD.add), ws.why(MODEL_CMD.add));
    paintMenu();
  };

  const rowOf = (target: EventTarget | null): HTMLElement | null => {
    const row = (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-shots-row');
    return row && row.parentElement === list ? row : null;
  };
  addBtn.addEventListener('click', () => { void add(); });
  list.addEventListener('click', (e) => {
    const row = rowOf(e.target);
    const id = row?.dataset.key;
    if (!row || !id) return;
    if ((e.target as HTMLElement).closest('.fsh-shots-more')) { openMenu(id, q(row, '.fsh-shots-more')); return; }
    row.focus();
    choose(id);
  });
  list.addEventListener('dblclick', (e) => {
    const row = rowOf(e.target);
    if (row?.dataset.key && (e.target as HTMLElement).closest('.fsh-shots-name')) rename(row.dataset.key);
  });
  list.addEventListener('keydown', (e) => {
    const row = rowOf(e.target);
    const id = row?.dataset.key;
    if (!row || !id || e.target !== row) return;
    if ((e.key === 'ArrowDown' || e.key === 'ArrowUp') && e.altKey) nudge(id, e.key === 'ArrowUp' ? -1 : 1);
    else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      const next = (e.key === 'ArrowDown' ? row.nextElementSibling : row.previousElementSibling) as HTMLElement | null;
      next?.focus();
    } else if (e.key === 'Enter' || e.key === ' ') choose(id);
    else if (e.key === 'F2') rename(id);
    else if (e.key === 'Delete' || e.key === 'Backspace') { if (ws.canRun(MODEL_CMD.remove)) void remove(id); }
    else if (e.key === 'ContextMenu' || (e.key === 'F10' && e.shiftKey)) openMenu(id, q(row, '.fsh-shots-more'));
    else return;
    e.preventDefault();
    e.stopPropagation();
  });
  const offSort = sortable(list, {
    item: '.fsh-shots-row', handle: '.fsh-shots-grip', axis: 'y', type: 'application/x-formshot-model-set',
    onMove: (id, index) => move(id, index),
  });

  update();
  return { update, dispose: () => { menu.dispose(); offSort(); } };
}
