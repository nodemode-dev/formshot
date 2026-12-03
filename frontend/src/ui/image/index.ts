import './image.css';
import { el, escapeHtml, setHidden, setText } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { mountDisplay } from './display';
import { ImageEdits } from './edits';
import { mountGrade } from './grade';
import { SECTIONS } from './model';
import { ImageStore } from './store';

export function mountImage(host: HTMLElement, page: HTMLElement, ws: Workspace): () => void {
  const store = new ImageStore(ws);
  const edits = new ImageEdits(ws, store);
  const root = el('<div class="fsh-img"></div>');
  host.appendChild(root);
  const status = el('<p class="fsh-ws-note fsh-img-error" role="status" hidden></p>');

  const offs: Array<() => void> = [];
  for (const spec of SECTIONS) offs.push(mountGrade(root, ws, store, edits, spec));
  offs.push(mountDisplay(root, ws, store, edits));
  root.appendChild(el(`<p class="fsh-ws-hint fsh-img-keep">${escapeHtml(t('Changes on this page only re-develop the picture; the render keeps its samples.'))}</p>`));
  root.appendChild(status);

  const paintStatus = (): void => {
    setText(status, store.error);
    setHidden(status, store.error === '');
  };
  const visible = (): void => store.setVisible(!page.hidden && ws.ctx.shell.isOpen('inspector'));
  const watch = new MutationObserver(visible);
  watch.observe(page, { attributes: true, attributeFilter: ['hidden'] });
  const offLayout = ws.ctx.shell.onLayout(visible);
  visible();
  paintStatus();
  offs.push(store.onChange(paintStatus));
  return () => { watch.disconnect(); offLayout(); for (const off of offs) off(); };
}
