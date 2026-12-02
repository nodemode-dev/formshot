import { el, escapeHtml, setHidden } from '../../shell/dom';
import { formatKeys } from '../../shell/registry';
import { t } from '../../i18n';
import { KEY_ACTIONS } from './keys';

export class HelpPopover {
  readonly root: HTMLElement;
  private before: HTMLElement | null = null;

  constructor(host: HTMLElement) {
    const rows = KEY_ACTIONS.map((a) => {
      const keys = a.shown.map((k) => `<kbd>${escapeHtml(k === 'Space' ? t('Space bar') : formatKeys(k))}</kbd>`).join(' ');
      return `<div class="fsh-graph-help-row" role="listitem"><span class="fsh-graph-help-keys" data-no-i18n>${keys}</span><span>${escapeHtml(t(a.label))}</span></div>`;
    }).join('');
    this.root = el(`<div class="fsh-graph-help" role="dialog" aria-label="${escapeHtml(t('Node editor keys'))}" tabindex="-1" hidden>
<h3 class="fsh-graph-help-title">${escapeHtml(t('Node editor keys'))}</h3>
<div class="fsh-graph-help-list fsh-graph-scroll" role="list">${rows}</div>
<p class="fsh-graph-help-note">${escapeHtml(t('Undo and redo use the app keys, Mod+Z and Shift+Mod+Z.'))}</p>
</div>`);
    host.appendChild(this.root);
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); this.close(); }
    });
    this.root.addEventListener('focusout', (e) => {
      if (!this.root.contains(e.relatedTarget as Node | null)) this.close(false);
    });
  }

  get open(): boolean { return !this.root.hidden; }

  toggle(): void {
    if (this.open) { this.close(); return; }
    this.before = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    setHidden(this.root, false);
    this.root.focus({ preventScroll: true });
  }

  close(refocus = true): void {
    if (this.root.hidden) return;
    setHidden(this.root, true);
    if (refocus && this.before?.isConnected) this.before.focus({ preventScroll: true });
  }
}
