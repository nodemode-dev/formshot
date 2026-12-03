import { el, setHidden } from '../../shell/dom';

export class Popover {
  readonly root: HTMLElement;
  private anchor: HTMLElement | null = null;
  private readonly outside = (e: PointerEvent): void => {
    const t = e.target as Node;
    if (!this.root.contains(t) && !this.anchor?.contains(t)) this.close();
  };

  constructor(className: string, label: string) {
    this.root = el(`<div class="fsh-mat-pop ${className}" role="dialog" hidden></div>`);
    this.root.setAttribute('aria-label', label);
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.stopPropagation(); this.close(); this.anchor?.focus(); }
    });
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.root);
  }

  get isOpen(): boolean { return !this.root.hidden; }

  open(anchor: HTMLElement): void {
    this.anchor = anchor;
    setHidden(this.root, false);
    const r = anchor.getBoundingClientRect();
    const w = this.root.offsetWidth;
    const h = this.root.offsetHeight;
    const left = Math.max(8, Math.min(window.innerWidth - w - 8, r.left));
    const below = r.bottom + 4;
    const top = below + h > window.innerHeight - 8 ? Math.max(8, r.top - h - 4) : below;
    this.root.style.setProperty('--fsh-mat-pop-x', `${Math.round(left)}px`);
    this.root.style.setProperty('--fsh-mat-pop-y', `${Math.round(top)}px`);
    document.addEventListener('pointerdown', this.outside, true);
    this.root.querySelector<HTMLElement>('button:not([disabled])')?.focus();
  }

  close(): void {
    if (this.root.hidden) return;
    setHidden(this.root, true);
    document.removeEventListener('pointerdown', this.outside, true);
  }
}
