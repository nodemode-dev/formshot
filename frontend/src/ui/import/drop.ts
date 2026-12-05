import { el, q, setClass, setStyleVar } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { desktop, listenNativeDrop } from './desktop';
import { FORMAT_LABELS } from './formats';
import { droppedFiles, type LocalFile } from './upload';

export interface DropTarget {
  files(items: LocalFile[]): void;
  paths(paths: string[]): void;
  onHome(paths: string[]): void;
}

export type NativeDropClaim = (paths: string[], x: number, y: number) => boolean;

const claims = new Set<NativeDropClaim>();

export function claimNativeDrop(claim: NativeDropClaim): () => void {
  claims.add(claim);
  return () => { claims.delete(claim); };
}

const DOM_DROP_WINDOW_MS = 600;
const NATIVE_SETTLE_MS = 300;

const homeOpen = (): boolean => { const h = document.getElementById('fsh-home'); return !!h && !h.hidden; };
const dialogOpen = (): boolean => document.querySelector('#overlay-root .fsh-scrim:not([hidden])') !== null;
const carriesFiles = (e: DragEvent): boolean => Array.from(e.dataTransfer?.types ?? []).includes('Files');

export function mountDropZone(overlayRoot: HTMLElement, viewport: HTMLElement, target: DropTarget): void {
  const chips = FORMAT_LABELS.map((f) => `<span class="fsh-imp-drop-chip">${f}</span>`).join('');
  const root = el(`<div class="fsh-imp-drop" hidden aria-hidden="true">
<div class="fsh-imp-drop-frame"></div>
<div class="fsh-imp-drop-card"><span class="fsh-imp-drop-icon">${icon('import', 26)}</span>
<p class="fsh-imp-drop-title">${t('Drop to import into the scene')}</p>
<p class="fsh-imp-drop-chips" translate="no">${chips}</p>
<p class="fsh-imp-drop-hint">${t('Several files import one after another. Buffers, materials and textures beside a model go with it.')}</p>
</div></div>`);
  overlayRoot.appendChild(root);
  const frame = q(root, '.fsh-imp-drop-frame');

  const place = (): void => {
    const r = viewport.getBoundingClientRect();
    setStyleVar(frame, '--fsh-imp-drop-x', `${Math.round(r.left)}px`);
    setStyleVar(frame, '--fsh-imp-drop-y', `${Math.round(r.top)}px`);
    setStyleVar(frame, '--fsh-imp-drop-w', `${Math.round(r.width)}px`);
    setStyleVar(frame, '--fsh-imp-drop-h', `${Math.round(r.height)}px`);
  };
  const over = (x: number, y: number): void => {
    const r = viewport.getBoundingClientRect();
    setClass(root, 'is-viewport', x >= r.left && x <= r.right && y >= r.top && y <= r.bottom);
  };
  const show = (): void => {
    if (!root.hidden) return;
    place();
    root.hidden = false;
  };
  const hide = (): void => {
    if (root.hidden) return;
    root.hidden = true;
    setClass(root, 'is-viewport', false);
  };

  let depth = 0;
  let lastDomDrop = 0;
  const wanted = (e: DragEvent): boolean => carriesFiles(e) && !homeOpen() && !dialogOpen();

  window.addEventListener('drop', (e) => { if (carriesFiles(e)) lastDomDrop = performance.now(); }, true);
  window.addEventListener('dragenter', (e) => {
    if (!wanted(e) || desktop()) return;
    depth++;
    show();
  });
  window.addEventListener('dragover', (e) => {
    if (!wanted(e) || desktop()) return;
    e.preventDefault();
    if (e.dataTransfer) e.dataTransfer.dropEffect = 'copy';
    show();
    over(e.clientX, e.clientY);
  });
  window.addEventListener('dragleave', (e) => {
    if (desktop() || root.hidden) return;
    depth = Math.max(0, depth - 1);
    if (depth === 0 || e.relatedTarget === null) { depth = 0; hide(); }
  });
  window.addEventListener('drop', (e) => {
    depth = 0;
    hide();
    if (desktop() || e.defaultPrevented || !wanted(e) || !e.dataTransfer) return;
    e.preventDefault();
    void droppedFiles(e.dataTransfer).then((items) => target.files(items));
  });
  window.addEventListener('blur', () => { depth = 0; hide(); });

  void listenNativeDrop((d) => {
    if (d.type === 'leave') { hide(); return; }
    if (d.type === 'enter') { if (!homeOpen() && !dialogOpen()) show(); return; }
    if (d.type === 'over') { if (!root.hidden) over(d.x, d.y); return; }
    hide();
    if (dialogOpen() || !d.paths.length) return;
    if (!homeOpen() && [...claims].some((claim) => claim(d.paths, d.x, d.y))) return;
    if (!homeOpen()) { target.paths(d.paths); return; }
    const at = performance.now();
    window.setTimeout(() => {
      if (Math.abs(lastDomDrop - at) < DOM_DROP_WINDOW_MS) return;
      target.onHome(d.paths);
    }, NATIVE_SETTLE_MS);
  });
}
