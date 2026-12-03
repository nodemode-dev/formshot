import { el, escapeHtml, q, setAttr, setClass, setDisabled, setHidden, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { GLYPHS } from './glyphs';

const KEY = 'formshot.image.collapsed';

function stored(): Set<string> {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) ?? '[]') as unknown;
    return new Set(Array.isArray(raw) ? raw.filter((x): x is string => typeof x === 'string') : []);
  } catch {
    return new Set();
  }
}

function save(ids: Set<string>): void {
  try { localStorage.setItem(KEY, JSON.stringify([...ids])); } catch { return; }
}

export interface Section {
  readonly root: HTMLElement;
  readonly body: HTMLElement;
  setModified(on: boolean, why?: string): void;
}

export function collapsible(host: HTMLElement, id: string, title: string, onReset: () => void): Section {
  const bodyId = `fsh-img-sec-${id}`;
  const root = el(`<section class="fsh-ws-section fsh-img-sec" data-section="${escapeHtml(id)}">
<div class="fsh-img-sec-head">
<button class="fsh-img-sec-toggle" type="button" aria-expanded="true" aria-controls="${bodyId}"><span class="fsh-img-chev">${GLYPHS.chevron}</span><h3 class="fsh-ws-section-title fsh-img-sec-title">${escapeHtml(t(title))}</h3><span class="fsh-img-sec-dot" aria-hidden="true"></span></button>
<button class="fsh-icon-btn fsh-img-sec-reset" type="button" disabled>${GLYPHS.reset}</button>
</div>
<div class="fsh-ws-section-body fsh-img-sec-body" id="${bodyId}"></div>
</section>`);
  const toggle = q<HTMLButtonElement>(root, '.fsh-img-sec-toggle');
  const reset = q<HTMLButtonElement>(root, '.fsh-img-sec-reset');
  const body = q(root, '.fsh-img-sec-body');
  const label = t('Reset {name} to defaults', { name: t(title) });
  setTitle(reset, label);
  setAttr(reset, 'aria-label', label);

  const paint = (open: boolean): void => {
    setAttr(toggle, 'aria-expanded', open ? 'true' : 'false');
    setClass(root, 'is-collapsed', !open);
    setHidden(body, !open);
  };
  paint(!stored().has(id));
  toggle.addEventListener('click', () => {
    const ids = stored();
    const open = ids.has(id);
    if (open) ids.delete(id); else ids.add(id);
    save(ids);
    paint(open);
  });
  reset.addEventListener('click', () => { if (!reset.disabled) onReset(); });
  host.appendChild(root);

  return {
    root,
    body,
    setModified: (on, why = '') => {
      setClass(root, 'is-modified', on);
      setDisabled(reset, !on || why !== '');
      setTitle(reset, why || label);
    },
  };
}
