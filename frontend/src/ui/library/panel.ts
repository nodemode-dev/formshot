import './library.css';
import { el, escapeHtml, pendingClass, q, setAttr, setClass, setDisabled, setHidden, setText } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { CATEGORIES, LIST, SAVE, SHELVES, TYPE_LABEL, parseList, projectMaterials, thumbUrl, type Preset, type Shelf } from './data';
import { VirtualGrid } from './grid';
import { TILE_SIZES, loadState, stateSaver, viewKey } from './state';
import { libraryActions, type LibraryActions, type PanelLink } from './actions';
import { PresetDrag } from './drag';
import { SAVE_COMMAND, registerSaveCommand } from './save';
import { commandEnabled, getCommand, onRegistryChange } from '../../shell/registry';

export interface LibraryPanel {
  readonly root: HTMLElement;
  readonly grid: VirtualGrid;
  readonly actions: LibraryActions;
  reload(): void;
}

const EMPTY_NOTE: Record<Shelf, string> = {
  all: 'The library is empty',
  favorites: 'No favorites yet. Right-click a material to add one.',
  recent: 'Materials you apply appear here.',
  project: 'This project has no materials yet.',
  user: 'Materials you save from the selection appear here.',
};

const SEARCH_DELAY_MS = 180;

export function thumbSize(px: number): number {
  return px <= 128 ? 128 : 256;
}

export function mountLibraryPanel(ws: Workspace, host: HTMLElement): LibraryPanel {
  const state = loadState();
  const save = stateSaver(state);
  const restoreView = state.view;
  let restored = false;
  let settled = false;

  const shelves = SHELVES.map(([id, label]) => `<button class="fsh-ws-shelf" type="button" role="tab" data-shelf="${id}" aria-selected="false">${escapeHtml(t(label))}</button>`).join('');
  const cats = CATEGORIES.map((c) => `<li><button class="fsh-ws-cat" type="button" data-cat="${c}" aria-pressed="false"><span class="fsh-ws-cat-name">${escapeHtml(t(c))}</span><span class="fsh-ws-cat-count fsh-tabular" data-no-i18n>0</span></button></li>`).join('');
  const root = el(`<div class="fsh-ws-lib fsh-lib">
<div class="fsh-ws-lib-head"><span class="fsh-ws-lib-title">${icon('library', 14)}<span>${escapeHtml(t('Library'))}</span></span><span class="fsh-lib-head-tools"><button class="fsh-icon-btn" type="button" data-cmd="file.importMaterial" title="${escapeHtml(t('Import Material...'))}" aria-label="${escapeHtml(t('Import Material...'))}">${icon('import', 14)}</button><button class="fsh-icon-btn fsh-lib-save-btn" type="button" data-cmd="${SAVE_COMMAND}" title="${escapeHtml(t('Save Selected Material to Library'))}" aria-label="${escapeHtml(t('Save Selected Material to Library'))}" hidden>${icon('plus', 14)}</button></span></div>
<label class="fsh-ws-lib-search">${icon('search', 14)}<input class="fsh-input" type="search" placeholder="${escapeHtml(t('Search materials'))}" aria-label="${escapeHtml(t('Search materials'))}" spellcheck="false" autocomplete="off"></label>
<div class="fsh-ws-lib-shelves" role="tablist" aria-label="${escapeHtml(t('Shelves'))}">${shelves}</div>
<div class="fsh-lib-body">
  <ul class="fsh-ws-lib-cats" aria-label="${escapeHtml(t('Categories'))}">${cats}</ul>
  <div class="fsh-lib-pane">
    <div class="fsh-lib-busy" aria-hidden="true"></div>
    <div class="fsh-lib-note" role="status" hidden>${icon('material', 28)}<p></p></div>
  </div>
</div>
<div class="fsh-lib-foot"><span class="fsh-lib-count fsh-tabular" role="status"></span><label class="fsh-lib-size" title="${escapeHtml(t('Tile size'))}">${icon('grid', 12)}<input type="range" min="0" max="${TILE_SIZES.length - 1}" step="1" aria-label="${escapeHtml(t('Tile size'))}"></label></div>
</div>`);
  host.appendChild(root);

  const pane = q(root, '.fsh-lib-pane');
  const busy = q(root, '.fsh-lib-busy');
  const note = q(root, '.fsh-lib-note');
  const noteText = q(note, 'p');
  const count = q(root, '.fsh-lib-count');
  const sizeInput = q<HTMLInputElement>(root, '.fsh-lib-size > input');
  const catButtons = [...root.querySelectorAll<HTMLElement>('.fsh-ws-cat')];
  const catCounts = new Map(catButtons.map((b) => [b.dataset.cat ?? '', q(b, '.fsh-ws-cat-count')]));

  let all: Preset[] = [];
  let problem = '';
  let loadSeq = 0;

  let byId = new Map<string, Preset>();
  const byName = new Map<string, Preset>();
  const thumbFor = (item: Preset, size: number): string | null => {
    if (item.material === null) return thumbUrl(item, size);
    const same = byName.get(`${item.type}|${item.name}`);
    return same ? thumbUrl(same, size) : null;
  };
  const link: PanelLink = {
    find: (id) => byId.get(id),
    active: () => grid.active,
    reload: () => { void load(); },
    repaint: (id) => grid.refreshItem(id),
    rectOf: (id) => grid.rectOf(id),
    shelf: () => state.shelf,
  };
  const actions = libraryActions(ws, link);
  const grid = new VirtualGrid({
    thumb: (item, px) => thumbFor(item, thumbSize(px)),
    badge: (item) => t(TYPE_LABEL[item.type] ?? item.type),
    activate: (item) => { void actions.apply(item, 'part'); },
    menu: (item, x, y) => actions.menu(item, x, y),
    press: (item, e) => drag.press(item, e),
    activeChanged: (item) => { if (!restored) return; state.active = item?.id ?? ''; save(); },
    scrolled: (top) => { if (!restored) return; state.scroll = Math.round(top); save(); },
  }, escapeHtml(t('Materials')));
  pane.insertBefore(grid.root, note);
  const drag = new PresetDrag(ws.ctx.slots.overlayRoot, grid.root, {
    thumb: (item) => thumbFor(item, thumbSize(TILE_SIZES[state.size])),
    drop: (item, node, scope) => { void actions.apply(item, scope, [node]); },
  });
  grid.setTileSize(TILE_SIZES[state.size]);

  const paintControls = (): void => {
    for (const b of root.querySelectorAll<HTMLElement>('.fsh-ws-shelf')) {
      const on = b.dataset.shelf === state.shelf;
      setAttr(b, 'aria-selected', on ? 'true' : 'false');
      setAttr(b, 'tabindex', on ? '0' : '-1');
    }
    for (const b of catButtons) setAttr(b, 'aria-pressed', b.dataset.cat === state.category ? 'true' : 'false');
    if (sizeInput.value !== String(state.size)) sizeInput.value = String(state.size);
  };

  const show = (): void => {
    const counts = new Map<string, number>(CATEGORIES.map((c) => [c, 0]));
    for (const p of all) counts.set(p.category, (counts.get(p.category) ?? 0) + 1);
    for (const [cat, node] of catCounts) {
      const n = counts.get(cat) ?? 0;
      setText(node, String(n));
      setClass(node.parentElement, 'is-empty', n === 0);
    }
    byId = new Map(all.map((p) => [p.id, p]));
    const items = state.category ? all.filter((p) => p.category === state.category) : all;
    grid.setItems(items, restored ? '' : state.active);
    if (!restored && settled) {
      if (viewKey(state) === restoreView && items.length) grid.scrollTo(state.scroll);
      restored = true;
    }
    let text = problem;
    if (!text && !items.length && state.query.trim()) text = t('No materials match {query}', { query: state.query.trim() });
    if (!text && !items.length) text = state.category && all.length ? t('Nothing in {category} here', { category: t(state.category) }) : t(EMPTY_NOTE[state.shelf]);
    setText(noteText, text);
    setHidden(note, items.length > 0 && !problem);
    setText(count, problem ? '' : items.length === 1 ? t('1 material') : t('{n} materials', { n: items.length }));
  };

  const fetchList = async (): Promise<Preset[]> => {
    const args: Record<string, unknown> = {};
    const query = state.query.trim();
    if (query) args.query = query;
    if (state.shelf !== 'all') args.shelf = state.shelf;
    const list = parseList(await ws.client.dispatch(LIST, args));
    return state.shelf === 'user' ? list.filter((p) => p.user) : list;
  };

  const load = async (): Promise<void> => {
    const seq = ++loadSeq;
    if (state.shelf === 'project') {
      problem = '';
      const words = state.query.trim().toLowerCase().split(/\s+/).filter(Boolean);
      all = projectMaterials(ws.client.summary).filter((p) => {
        const hay = `${p.name} ${p.category} ${p.type}`.toLowerCase();
        return words.every((w) => hay.includes(w));
      });
      if (ws.client.summary) settled = true;
      show();
      return;
    }
    if (!ws.canRun(LIST)) {
      all = [];
      problem = ws.why(LIST);
      show();
      return;
    }
    const stop = pendingClass(busy);
    try {
      const list = await fetchList();
      if (seq !== loadSeq) return;
      all = list;
      for (const p of list) byName.set(`${p.type}|${p.name}`, p);
      problem = '';
    } catch (err) {
      if (seq !== loadSeq) return;
      all = [];
      problem = err instanceof Error ? err.message : String(err);
    } finally {
      stop();
    }
    settled = true;
    show();
  };

  q(root, '.fsh-ws-lib-shelves').addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-ws-shelf');
    const next = b?.dataset.shelf as Shelf | undefined;
    if (!next || next === state.shelf) return;
    state.shelf = next;
    state.scroll = 0;
    save();
    paintControls();
    grid.scrollTo(0);
    void load();
  });
  q(root, '.fsh-ws-lib-shelves').addEventListener('keydown', (e) => {
    if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
    const i = SHELVES.findIndex(([id]) => id === state.shelf);
    const next = SHELVES[(i + (e.key === 'ArrowRight' ? 1 : SHELVES.length - 1)) % SHELVES.length][0];
    e.preventDefault();
    e.stopPropagation();
    root.querySelector<HTMLElement>(`.fsh-ws-shelf[data-shelf="${next}"]`)?.click();
    root.querySelector<HTMLElement>(`.fsh-ws-shelf[data-shelf="${next}"]`)?.focus();
  });
  q(root, '.fsh-ws-lib-cats').addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-ws-cat');
    if (!b?.dataset.cat) return;
    state.category = state.category === b.dataset.cat ? '' : b.dataset.cat;
    state.scroll = 0;
    save();
    paintControls();
    grid.scrollTo(0);
    show();
  });
  const search = q<HTMLInputElement>(root, 'input[type="search"]');
  search.value = state.query;
  let searchTimer: number | undefined;
  const searchNow = (): void => {
    window.clearTimeout(searchTimer);
    searchTimer = undefined;
    if (search.value === state.query) return;
    state.query = search.value;
    state.scroll = 0;
    save();
    grid.scrollTo(0);
    void load();
  };
  search.addEventListener('input', () => {
    window.clearTimeout(searchTimer);
    searchTimer = window.setTimeout(searchNow, SEARCH_DELAY_MS);
  });
  search.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && search.value) { search.value = ''; searchNow(); e.stopPropagation(); return; }
    if (e.key === 'Enter') { searchNow(); e.preventDefault(); return; }
    if (e.key === 'ArrowDown') { searchNow(); grid.focus(); if (!grid.active) grid.setActive(0); e.preventDefault(); }
  });
  sizeInput.addEventListener('input', () => {
    const n = Math.max(0, Math.min(TILE_SIZES.length - 1, Number(sizeInput.value) | 0));
    if (n === state.size) return;
    state.size = n;
    save();
    grid.setTileSize(TILE_SIZES[n]);
  });

  let materialsSig = '';
  ws.client.onSummary(() => {
    const sig = (ws.client.summary?.materials ?? []).map((m) => `${String(m.key)}:${String(m.name)}:${String(m.type_id)}`).join('|');
    if (sig === materialsSig) return;
    materialsSig = sig;
    if (state.shelf === 'project') void load();
  });
  const saveBtn = q<HTMLButtonElement>(root, '.fsh-lib-save-btn');
  registerSaveCommand(ws, () => { if (state.shelf === 'user') void load(); });
  const paintSave = (): void => {
    setHidden(saveBtn, !ws.client.has(SAVE));
    const cmd = getCommand(SAVE_COMMAND);
    setDisabled(saveBtn, !cmd || !commandEnabled(cmd));
  };
  onRegistryChange('state', paintSave);
  ws.client.onSummary(paintSave);
  ws.client.onCatalogue(paintSave);
  paintSave();
  let listed = ws.canRun(LIST);
  const catalogue = (): void => {
    const has = ws.canRun(LIST);
    if (!has && state.shelf !== 'project' && problem !== ws.why(LIST)) { problem = ws.why(LIST); show(); }
    if (has === listed) return;
    listed = has;
    void load();
  };
  ws.client.onCatalogue(catalogue);
  ws.client.onState(catalogue);

  paintControls();
  show();
  void load();
  return { root, grid, actions, reload: () => { void load(); } };
}
