import { el, escapeHtml, patchList, q, setAttr, setChecked, setClass, setDisabled, setHidden, setStyleVar, setText, setTitle } from '../../shell/dom';
import { events } from '../../shell/events';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { glyph } from './glyphs';
import { createdString, INCLUDE_KEYS, INCLUDE_LABELS, SHOT_CMD, type Include, type IncludeKey, type ShotView } from './model';
import { ShotsPopover } from './popover';
import { inlineName, type InlineName } from './rename';
import { openRenderSettings, renderShots } from './render';
import { sortable } from './sortable';
import type { ShotsStore } from './store';

const PENDING_MS = 6000;

export interface Section { update(): void; dispose(): void }

export interface ShotsSection extends Section {
  add(): Promise<void>;
  renderAll(): Promise<void>;
}

export function action(b: HTMLButtonElement, label: string, ok: boolean, why: string): void {
  setDisabled(b, !ok);
  const text = t(label);
  setAttr(b, 'aria-label', text);
  setTitle(b, ok || !why ? text : why);
}

export function mountShots(host: HTMLElement, ws: Workspace, store: ShotsStore): ShotsSection {
  const root = el(`<div class="fsh-shots-block">
<div class="fsh-shots-tools" role="toolbar">
<button type="button" class="fsh-btn is-sm fsh-shots-add">${icon('plus', 14)}<span>${escapeHtml(t('Add shot'))}</span></button>
<span class="fsh-shots-gap"></span>
<button type="button" class="fsh-btn is-sm fsh-shots-render">${icon('render', 14)}<span class="fsh-shots-render-label"></span></button>
<button type="button" class="fsh-icon-btn fsh-shots-output">${icon('sliders', 16)}</button>
</div>
<div class="fsh-shots-list" role="listbox" aria-multiselectable="true"></div>
<div class="fsh-shots-row is-pending" aria-hidden="true" hidden><span class="fsh-shots-grip"></span><span class="fsh-shots-text"><span class="fsh-shots-name"></span><span class="fsh-shots-sub"></span></span></div>
<p class="fsh-shots-empty" hidden></p>
<p class="fsh-shots-status" role="status"></p>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-shots-list');
  const pending = q(root, '.fsh-shots-row.is-pending');
  const empty = q(root, '.fsh-shots-empty');
  const addBtn = q<HTMLButtonElement>(root, '.fsh-shots-add');
  const renderBtn = q<HTMLButtonElement>(root, '.fsh-shots-render');
  const outputBtn = q<HTMLButtonElement>(root, '.fsh-shots-output');
  const status = q(root, '.fsh-shots-status');
  let rendering = false;
  let statusTimer: number | undefined;
  const say = (text: string, error: boolean): void => {
    setText(status, text);
    setTitle(status, text);
    setClass(status, 'is-error', error);
    window.clearTimeout(statusTimer);
    statusTimer = window.setTimeout(() => { setText(status, ''); setTitle(status, ''); setClass(status, 'is-error', false); }, 8000);
  };
  setAttr(list, 'aria-label', t('Shots'));
  setAttr(q(root, '.fsh-shots-tools'), 'aria-label', t('Shot actions'));
  setStyleVar(list, '--fsh-shots-reserve', String(store.remembered.shots));
  setClass(list, 'is-reserved', store.remembered.shots > 0);

  const selected = new Set<string>();
  let revealing = '';
  const names = new WeakMap<HTMLElement, InlineName>();
  const rowFor = (id: string): HTMLElement | null => list.querySelector<HTMLElement>(`:scope > [data-key="${CSS.escape(id)}"]`);
  const rename = (id: string): void => {
    const row = rowFor(id);
    const s = byId(id);
    if (!row || !s || !ws.canRun(SHOT_CMD.set)) return;
    row.dataset.editing = 'true';
    names.get(row)?.begin(store.shown(`shot.name.${id}`, s.name));
  };
  const commitName = (id: string, name: string): void => {
    store.hold(`shot.name.${id}`, name);
    void store.act(SHOT_CMD.set, { id, name });
  };

  const menu = new ShotsPopover('fsh-shots-options', t('Shot options'));
  menu.root.innerHTML = `<div class="fsh-shots-menu">
<button type="button" class="fsh-shots-menu-item" data-act="rename">${glyph('rename', 14)}<span>${escapeHtml(t('Rename'))}</span><kbd>F2</kbd></button>
<button type="button" class="fsh-shots-menu-item" data-act="recapture">${glyph('recapture', 14)}<span>${escapeHtml(t('Recapture from the current view'))}</span></button>
<button type="button" class="fsh-shots-menu-item" data-act="duplicate">${glyph('duplicate', 14)}<span>${escapeHtml(t('Duplicate shot'))}</span></button>
<button type="button" class="fsh-shots-menu-item" data-act="up">${icon('chevronUp', 14)}<span>${escapeHtml(t('Move up'))}</span></button>
<button type="button" class="fsh-shots-menu-item" data-act="down">${icon('chevronDown', 14)}<span>${escapeHtml(t('Move down'))}</span></button>
<div class="fsh-shots-menu-rule" role="separator"></div>
<p class="fsh-shots-pop-title">${escapeHtml(t('Applying the shot restores'))}</p>
${INCLUDE_KEYS.map((k) => `<label class="fsh-shots-flag"><input type="checkbox" data-flag="${k}"><span>${escapeHtml(t(INCLUDE_LABELS[k]))}</span></label>`).join('')}
<div class="fsh-shots-menu-rule" role="separator"></div>
<button type="button" class="fsh-shots-menu-item is-danger" data-act="remove">${icon('trash', 14)}<span>${escapeHtml(t('Remove shot'))}</span></button>
</div>`;
  let menuFor = '';
  const paintMenu = (): void => {
    if (!menu.isOpen) return;
    const s = byId(menuFor);
    if (!s) { menu.close(); return; }
    const keys = shots().map((x) => x.id);
    const at = keys.indexOf(s.id);
    const can = (b: string, ok: boolean, why = ''): void => {
      const btn = q<HTMLButtonElement>(menu.root, `[data-act="${b}"]`);
      setDisabled(btn, !ok);
      setTitle(btn, ok ? '' : why);
    };
    can('rename', ws.canRun(SHOT_CMD.set), ws.why(SHOT_CMD.set));
    can('recapture', ws.canRun(SHOT_CMD.update), ws.why(SHOT_CMD.update));
    can('duplicate', ws.canRun(SHOT_CMD.duplicate), ws.why(SHOT_CMD.duplicate));
    can('up', at > 0 && ws.canRun(SHOT_CMD.move), ws.why(SHOT_CMD.move));
    can('down', at >= 0 && at < keys.length - 1 && ws.canRun(SHOT_CMD.move), ws.why(SHOT_CMD.move));
    can('remove', ws.canRun(SHOT_CMD.remove), ws.why(SHOT_CMD.remove));
    const flags = store.shown<Include>(`shot.include.${s.id}`, s.include);
    for (const box of menu.root.querySelectorAll<HTMLInputElement>('input[data-flag]')) {
      setChecked(box, flags[box.dataset.flag as IncludeKey]);
      setDisabled(box, !ws.canRun(SHOT_CMD.set));
    }
  };
  const openMenu = (id: string, anchor: HTMLElement): void => {
    if (menu.isOpen && menuFor === id) { menu.close(); return; }
    menuFor = id;
    menu.open(anchor);
    paintMenu();
    menu.place();
  };
  const move = (id: string, index: number): void => {
    const keys = shots().map((s) => s.id).filter((k) => k !== id);
    const at = Math.max(0, Math.min(keys.length, index));
    keys.splice(at, 0, id);
    store.hold('shots.order', keys);
    void store.act(SHOT_CMD.move, { id, index: at });
  };
  const nudge = (id: string, by: number): void => {
    const at = shots().findIndex((s) => s.id === id);
    if (at < 0 || at + by < 0 || at + by >= store.shots.length) return;
    move(id, at + by);
  };
  const remove = async (id: string): Promise<void> => {
    const keys = shots().map((s) => s.id);
    const at = keys.indexOf(id);
    await store.act(SHOT_CMD.remove, { id });
    selected.delete(id);
    const next = shots()[Math.min(at, store.shots.length - 1)];
    if (next) rowFor(next.id)?.focus();
    update();
  };
  const duplicate = async (id: string): Promise<void> => {
    const before = new Set(store.shots.map((s) => s.id));
    const reply = await store.act(SHOT_CMD.duplicate, { id });
    const made = createdString(reply) || store.shots.find((s) => !before.has(s.id))?.id || '';
    if (!made) return;
    rowFor(made)?.focus();
  };
  menu.root.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act]');
    const id = menuFor;
    if (!b || !id || b.disabled) return;
    const act = b.dataset.act;
    if (act === 'up' || act === 'down') { nudge(id, act === 'up' ? -1 : 1); return; }
    menu.close();
    if (act === 'rename') rename(id);
    else if (act === 'recapture') void store.act(SHOT_CMD.update, { id });
    else if (act === 'duplicate') void duplicate(id);
    else if (act === 'remove') void remove(id);
  });
  menu.root.addEventListener('change', (e) => {
    const box = (e.target as HTMLElement).closest<HTMLInputElement>('input[data-flag]');
    const s = byId(menuFor);
    if (!box || !s) return;
    const flag = box.dataset.flag as IncludeKey;
    const next = { ...store.shown<Include>(`shot.include.${s.id}`, s.include), [flag]: box.checked };
    store.hold(`shot.include.${s.id}`, next);
    void store.act(SHOT_CMD.set, { id: s.id, include: { [flag]: box.checked } });
  });
  let pendingTimer: number | undefined;
  let adding = false;

  const shots = (): ShotView[] => store.ordered('shots.order', store.shots);
  const byId = (id: string): ShotView | undefined => store.shots.find((s) => s.id === id);

  const endPending = (): void => {
    window.clearTimeout(pendingTimer);
    adding = false;
    setHidden(pending, true);
  };
  const beginPending = (): void => {
    setText(q(pending, '.fsh-shots-name'), t('Shot {n}', { n: store.shots.length + 1 }));
    setText(q(pending, '.fsh-shots-sub'), t('Capturing the view'));
    adding = true;
    setHidden(pending, false);
    setHidden(empty, true);
    window.clearTimeout(pendingTimer);
    pendingTimer = window.setTimeout(() => { endPending(); update(); }, PENDING_MS);
  };

  const apply = async (id: string): Promise<void> => {
    const s = byId(id);
    if (!s || !ws.canRun(SHOT_CMD.apply)) return;
    const reply = await store.act(SHOT_CMD.apply, { id });
    const o = reply && typeof reply === 'object' ? reply as Record<string, unknown> : {};
    const skipped = Array.isArray(o.skipped) ? o.skipped.length : 0;
    if (skipped) ws.ctx.toast(t('{name} applied; {n} nodes it names are gone and were skipped.', { name: s.name, n: skipped }), 'info');
  };

  const add = async (): Promise<void> => {
    if (adding || !ws.canRun(SHOT_CMD.add)) return;
    const before = new Set(store.shots.map((s) => s.id));
    beginPending();
    const reply = await store.act(SHOT_CMD.add, {});
    endPending();
    const id = createdString(reply) || store.shots.find((s) => !before.has(s.id))?.id || '';
    update();
    if (!id) return;
    rowFor(id)?.focus();
    rename(id);
  };

  const paintRow = (row: HTMLElement, s: ShotView): void => {
    setAttr(row, 'aria-selected', selected.has(s.id) ? 'true' : 'false');
    setText(q(row, '.fsh-shots-name'), store.shown(`shot.name.${s.id}`, s.name));
    const sub = s.missing.length ? `${t('{n} nodes it names are gone', { n: s.missing.length })} · ${s.summary}` : s.summary;
    setText(q(row, '.fsh-shots-sub'), sub);
    setTitle(q(row, '.fsh-shots-text'), sub);
    setClass(row, 'is-warn', s.missing.length > 0);
    setClass(row, 'is-current', s.matches);
    const mark = q(row, '.fsh-shots-mark');
    setAttr(mark, 'aria-hidden', s.matches ? null : 'true');
    setTitle(mark, s.matches ? t('The document matches this shot') : '');
    action(q<HTMLButtonElement>(row, '.fsh-shots-apply'), 'Apply shot', ws.canRun(SHOT_CMD.apply), ws.why(SHOT_CMD.apply));
  };

  const createRow = (s: ShotView): HTMLElement => {
    const row = el(`<div class="fsh-shots-row" role="option" tabindex="-1">
<span class="fsh-shots-grip">${glyph('grip', 14)}</span>
<span class="fsh-shots-text"><span class="fsh-shots-name" data-no-i18n></span><input class="fsh-input fsh-shots-name-input" type="text" maxlength="120" spellcheck="false" hidden><span class="fsh-shots-sub" data-no-i18n></span></span>
<span class="fsh-shots-mark" role="img">${glyph('current', 14)}</span>
<button type="button" class="fsh-icon-btn fsh-shots-apply">${glyph('apply', 16)}</button>
<button type="button" class="fsh-icon-btn fsh-shots-more" aria-haspopup="dialog">${icon('more', 16)}</button>
</div>`);
    const more = q<HTMLButtonElement>(row, '.fsh-shots-more');
    setAttr(more, 'aria-label', t('Shot options'));
    setTitle(more, t('Shot options'));
    setAttr(q(row, '.fsh-shots-mark'), 'aria-label', t('Current'));
    const input = q<HTMLInputElement>(row, '.fsh-shots-name-input');
    setAttr(input, 'aria-label', t('Shot name'));
    names.set(row, inlineName(q(row, '.fsh-shots-name'), input, (v) => commitName(s.id, v)));
    input.addEventListener('blur', () => { delete row.dataset.editing; });
    paintRow(row, s);
    return row;
  };

  const update = (): void => {
    const all = shots();
    for (const id of [...selected]) if (!byId(id)) selected.delete(id);
    patchList(list, all, { key: (s) => s.id, create: createRow, update: paintRow });
    if (store.loaded) setClass(list, 'is-reserved', false);
    const ready = ws.client.state === 'ready' && store.loaded;
    const msg = !ws.client.has(SHOT_CMD.list) && ws.client.state === 'ready' ? t('This engine has no shots yet.')
      : !ready || adding || all.length ? ''
      : t('No shots yet. Set up the view, then Add shot keeps the camera, image style, environment, lights and render settings under a name.');
    setText(empty, msg);
    setHidden(empty, msg === '');
    action(addBtn, 'Add shot', ws.canRun(SHOT_CMD.add) && !adding, ws.why(SHOT_CMD.add));
    const label = selected.size ? 'Render selected shots' : 'Render all shots';
    setText(q(renderBtn, '.fsh-shots-render-label'), t(label));
    action(renderBtn, label, all.length > 0 && !rendering && ws.canRun(SHOT_CMD.render), all.length ? ws.why(SHOT_CMD.render) : t('Add a shot first'));
    setAttr(renderBtn, 'aria-busy', rendering ? 'true' : null);
    action(outputBtn, 'Final Render settings', true, '');
    paintMenu();
    if (revealing && store.loaded) { const id = revealing; revealing = ''; reveal(id); }
  };

  const render = async (ids: string[] | null): Promise<void> => {
    if (rendering || !store.shots.length) return;
    rendering = true;
    update();
    try {
      const out = await renderShots(ws, ids);
      say(out.text, !out.ok);
    } finally {
      rendering = false;
      update();
    }
  };

  const rowOf = (target: EventTarget | null): HTMLElement | null => {
    const row = (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-shots-row');
    return row && row.parentElement === list ? row : null;
  };
  let anchor = '';
  const pick = (id: string, e: MouseEvent | KeyboardEvent): void => {
    const keys = shots().map((s) => s.id);
    if (e.shiftKey && anchor && keys.includes(anchor)) {
      const [a, b] = [keys.indexOf(anchor), keys.indexOf(id)].sort((x, y) => x - y);
      selected.clear();
      for (const k of keys.slice(a, b + 1)) selected.add(k);
    } else if (e.metaKey || e.ctrlKey) {
      if (selected.has(id)) selected.delete(id); else selected.add(id);
      anchor = id;
    } else {
      selected.clear();
      selected.add(id);
      anchor = id;
    }
    update();
  };
  const reveal = (id: string): void => {
    const row = rowFor(id);
    if (!row) return;
    revealing = '';
    selected.clear();
    selected.add(id);
    anchor = id;
    update();
    row.scrollIntoView({ block: 'nearest' });
    row.focus();
  };
  const offReveal = events.on('ui.shots.reveal', (e) => {
    if (e.kind !== 'shot' || typeof e.id !== 'string') return;
    revealing = e.id;
    reveal(e.id);
  });

  addBtn.addEventListener('click', () => { void add(); });
  renderBtn.addEventListener('click', () => {
    const ids = shots().map((s) => s.id).filter((id) => selected.has(id));
    void render(ids.length ? ids : null);
  });
  outputBtn.addEventListener('click', () => openRenderSettings());
  list.addEventListener('click', (e) => {
    const row = rowOf(e.target);
    const id = row?.dataset.key;
    if (!row || !id) return;
    if ((e.target as HTMLElement).closest('.fsh-shots-apply')) { void apply(id); return; }
    if ((e.target as HTMLElement).closest('.fsh-shots-more')) { openMenu(id, q(row, '.fsh-shots-more')); return; }
    row.focus();
    pick(id, e);
  });
  list.addEventListener('dblclick', (e) => {
    const row = rowOf(e.target);
    if (!row?.dataset.key || (e.target as HTMLElement).closest('button')) return;
    void apply(row.dataset.key);
  });
  list.addEventListener('keydown', (e) => {
    const row = rowOf(e.target);
    const id = row?.dataset.key;
    if (!row || !id || e.target !== row) return;
    if ((e.key === 'ArrowDown' || e.key === 'ArrowUp') && e.altKey) {
      nudge(id, e.key === 'ArrowUp' ? -1 : 1);
    } else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      const next = (e.key === 'ArrowDown' ? row.nextElementSibling : row.previousElementSibling) as HTMLElement | null;
      if (next?.dataset.key) { next.focus(); pick(next.dataset.key, e); }
    } else if (e.key === 'F2') {
      rename(id);
    } else if (e.key === 'Delete' || e.key === 'Backspace') {
      if (ws.canRun(SHOT_CMD.remove)) void remove(id);
    } else if (e.key === 'ContextMenu' || (e.key === 'F10' && e.shiftKey)) {
      openMenu(id, q(row, '.fsh-shots-more'));
    } else if (e.key === 'Enter') {
      void apply(id);
    } else if (e.key === ' ') {
      pick(id, e);
    } else if (e.key === 'Escape' && selected.size) {
      selected.clear();
      update();
    } else return;
    e.preventDefault();
    e.stopPropagation();
  });

  const offSort = sortable(list, {
    item: '.fsh-shots-row', handle: '.fsh-shots-grip', axis: 'y', type: 'application/x-formshot-shot',
    onMove: (id, index) => { if (ws.canRun(SHOT_CMD.move)) move(id, index); },
  });

  update();
  return {
    update,
    add,
    renderAll: () => render(null),
    dispose: () => { window.clearTimeout(pendingTimer); window.clearTimeout(statusTimer); menu.dispose(); offSort(); offReveal(); },
  };
}
