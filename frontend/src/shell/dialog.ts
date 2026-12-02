import { el, q, setText } from './dom';
import { icon } from './icons';
import { t } from '../i18n';

export type DialogSize = 'normal' | 'wide';

export class Dialog {
  readonly scrim: HTMLElement;
  readonly body: HTMLElement;
  private readonly foot: HTMLElement;
  private readonly before: Element | null;
  onClose: (() => void) | null = null;

  constructor(title: string, size: DialogSize = 'normal') {
    this.before = document.activeElement;
    this.scrim = el(`<div class="fsh-scrim" hidden><div class="fsh-dialog${size === 'wide' ? ' is-wide' : ''}" role="dialog" aria-modal="true">
<header class="fsh-dialog-head"><h2 class="fsh-dialog-title"></h2><button type="button" class="fsh-icon-btn fsh-dialog-x" aria-label="${t('Close')}">${icon('close', 16)}</button></header>
<div class="fsh-dialog-body"></div>
<footer class="fsh-dialog-foot"></footer>
</div></div>`);
    setText(q(this.scrim, '.fsh-dialog-title'), t(title));
    this.body = q(this.scrim, '.fsh-dialog-body');
    this.foot = q(this.scrim, '.fsh-dialog-foot');
    q(this.scrim, '.fsh-dialog-x').addEventListener('click', () => this.close());
    this.scrim.addEventListener('pointerdown', (e) => { if (e.target === this.scrim) this.close(); });
    this.scrim.addEventListener('keydown', (e) => { if (e.key === 'Escape') { e.stopPropagation(); this.close(); } });
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.scrim);
  }

  action(label: string, run: () => void | Promise<void>, kind: 'primary' | 'danger' | 'plain' | boolean = 'plain'): HTMLButtonElement {
    const k = kind === true ? 'primary' : kind === false ? 'plain' : kind;
    const b = el<HTMLButtonElement>(`<button type="button" class="fsh-btn${k === 'primary' ? ' is-primary' : k === 'danger' ? ' is-danger' : ''}"></button>`);
    setText(b, t(label));
    b.addEventListener('click', () => void run());
    this.foot.appendChild(b);
    return b;
  }

  open(): void {
    this.scrim.hidden = false;
    const first = this.scrim.querySelector<HTMLElement>('select, input, textarea, .fsh-dialog-foot .is-primary, .fsh-dialog-foot .is-danger');
    first?.focus();
  }

  close(): void {
    this.onClose?.();
    this.onClose = null;
    this.scrim.remove();
    if (this.before instanceof HTMLElement) this.before.focus();
  }
}

export interface ConfirmOptions { ok?: string; cancel?: string; danger?: boolean }

export function confirmDialog(title: string, message: string, opts: ConfirmOptions = {}): Promise<boolean> {
  return new Promise((resolve) => {
    const d = new Dialog(title);
    let answered = false;
    const p = document.createElement('p');
    p.textContent = t(message);
    d.body.appendChild(p);
    d.onClose = () => { if (!answered) resolve(false); };
    d.action(opts.cancel ?? 'Cancel', () => d.close());
    d.action(opts.ok ?? 'OK', () => { answered = true; resolve(true); d.close(); }, opts.danger ? 'danger' : 'primary');
    d.open();
  });
}
