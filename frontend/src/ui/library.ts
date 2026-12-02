import { el, q, setAttr, setClass } from '../shell/dom';
import { icon } from '../shell/icons';
import { registerPanel } from '../shell/registry';
import { t } from '../i18n';
import type { Workspace } from './context';

const SHELF_KEY = 'formshot.library.shelf';
const SHELVES: ReadonlyArray<readonly [string, string]> = [
  ['all', 'All'],
  ['favorites', 'Favorites'],
  ['recent', 'Recent'],
  ['project', 'In project'],
];
const CATEGORIES: readonly string[] = ['Metal', 'Plastic', 'Glass', 'Paint', 'Rubber', 'Fabric', 'Wood', 'Stone', 'Ceramic', 'Liquid', 'Gem', 'Emissive'];

function storedShelf(): string {
  try {
    const v = localStorage.getItem(SHELF_KEY);
    return SHELVES.some(([id]) => id === v) ? v as string : 'all';
  } catch {
    return 'all';
  }
}

function saveShelf(id: string): void {
  try { localStorage.setItem(SHELF_KEY, id); } catch { return; }
}

export function mountLibrary(ws: Workspace): void {
  registerPanel({
    id: 'workspace.library',
    slot: 'library',
    order: 10,
    grow: true,
    title: 'Library',
    mount(host) {
      const shelves = SHELVES.map(([id, label]) => `<button class="fsh-ws-shelf" type="button" role="tab" data-shelf="${id}" aria-selected="false">${t(label)}</button>`).join('');
      const cats = CATEGORIES.map((c) => `<li><button class="fsh-ws-cat" type="button" data-cat="${c}" aria-pressed="false"><span class="fsh-ws-cat-name">${t(c)}</span><span class="fsh-ws-cat-count fsh-tabular" data-no-i18n>0</span></button></li>`).join('');
      const root = el(`<div class="fsh-ws-lib">
<div class="fsh-ws-lib-head"><span class="fsh-ws-lib-title">${icon('library', 14)}<span>${t('Library')}</span></span></div>
<label class="fsh-ws-lib-search">${icon('search', 14)}<input class="fsh-input" type="search" placeholder="Search materials" aria-label="Search materials" spellcheck="false" autocomplete="off"></label>
<div class="fsh-ws-lib-shelves" role="tablist" aria-label="Shelves">${shelves}</div>
<div class="fsh-ws-lib-body">
  <ul class="fsh-ws-lib-cats" aria-label="Categories">${cats}</ul>
  <div class="fsh-ws-lib-grid" role="list">
    <div class="fsh-ws-empty is-center">${icon('material', 28)}<p>${t('Materials arrive in 0.5.0')}</p></div>
  </div>
</div>
<div class="fsh-ws-splitter" role="separator" aria-orientation="vertical" aria-label="Resize the library" tabindex="0"></div>
</div>`);
      host.appendChild(root);

      let shelf = storedShelf();
      let category = '';
      const paint = (): void => {
        for (const b of root.querySelectorAll<HTMLElement>('.fsh-ws-shelf')) {
          const on = b.dataset.shelf === shelf;
          setAttr(b, 'aria-selected', on ? 'true' : 'false');
          setAttr(b, 'tabindex', on ? '0' : '-1');
        }
        for (const b of root.querySelectorAll<HTMLElement>('.fsh-ws-cat')) setAttr(b, 'aria-pressed', b.dataset.cat === category ? 'true' : 'false');
      };
      q(root, '.fsh-ws-lib-shelves').addEventListener('click', (e) => {
        const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-ws-shelf');
        if (!b?.dataset.shelf) return;
        shelf = b.dataset.shelf;
        saveShelf(shelf);
        paint();
      });
      q(root, '.fsh-ws-lib-cats').addEventListener('click', (e) => {
        const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-ws-cat');
        if (!b?.dataset.cat) return;
        category = category === b.dataset.cat ? '' : b.dataset.cat;
        paint();
      });
      const search = q<HTMLInputElement>(root, 'input[type="search"]');
      search.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && search.value) { search.value = ''; e.stopPropagation(); }
      });
      paint();
      splitter(q(root, '.fsh-ws-splitter'), root, ws);
    },
  });
}

function splitter(handle: HTMLElement, root: HTMLElement, ws: Workspace): void {
  const shell = ws.ctx.shell;
  let startX = 0, startW = 0, pointer = -1;
  handle.addEventListener('pointerdown', (e) => {
    if (e.button !== 0) return;
    pointer = e.pointerId;
    startX = e.clientX;
    startW = shell.width('library');
    handle.setPointerCapture(e.pointerId);
    setClass(root, 'is-resizing', true);
    e.preventDefault();
  });
  handle.addEventListener('pointermove', (e) => {
    if (e.pointerId !== pointer) return;
    shell.setWidth('library', startW + e.clientX - startX);
  });
  const end = (e: PointerEvent): void => {
    if (e.pointerId !== pointer) return;
    pointer = -1;
    setClass(root, 'is-resizing', false);
  };
  handle.addEventListener('pointerup', end);
  handle.addEventListener('pointercancel', end);
  handle.addEventListener('dblclick', () => shell.setWidth('library', 280));
  handle.addEventListener('keydown', (e) => {
    const step = e.shiftKey ? 40 : 10;
    if (e.key === 'ArrowLeft') shell.setWidth('library', shell.width('library') - step);
    else if (e.key === 'ArrowRight') shell.setWidth('library', shell.width('library') + step);
    else return;
    e.preventDefault();
    e.stopPropagation();
  });
}
