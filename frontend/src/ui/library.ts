import { el, q, setClass } from '../shell/dom';
import { registerPanel } from '../shell/registry';
import { t } from '../i18n';
import type { Workspace } from './context';
import { mountLibraryPanel } from './library/panel';

export function mountLibrary(ws: Workspace): void {
  registerPanel({
    id: 'workspace.library',
    slot: 'library',
    order: 10,
    grow: true,
    title: 'Library',
    mount(host) {
      const panel = mountLibraryPanel(ws, host);
      const root = panel.root;
      root.appendChild(el(`<div class="fsh-ws-splitter" role="separator" aria-orientation="vertical" aria-label="${t('Resize the library')}" tabindex="0"></div>`));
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
