import { el, setHidden, setStyleVar } from '../../shell/dom';

export class Popover {
  readonly root: HTMLElement;
  private anchor: HTMLElement | null = null;
  private readonly outside = (e: PointerEvent): void => {
    const target = e.target as Node;
    if (!this.root.contains(target) && !this.anchor?.contains(target)) this.close();
  };

  constructor(className: string, label: string) {
    this.root = el(`<div class="fsh-lit-pop ${className}" role="dialog" hidden></div>`);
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
    const left = Math.max(8, Math.min(window.innerWidth - w - 8, r.right - w));
    const below = r.bottom + 4;
    const top = below + h > window.innerHeight - 8 ? Math.max(8, r.top - h - 4) : below;
    setStyleVar(this.root, '--fsh-lit-pop-x', `${Math.round(left)}px`);
    setStyleVar(this.root, '--fsh-lit-pop-y', `${Math.round(top)}px`);
    document.addEventListener('pointerdown', this.outside, true);
    this.root.querySelector<HTMLElement>('button:not([disabled]), input:not([disabled])')?.focus();
  }

  toggle(anchor: HTMLElement): void { if (this.isOpen) this.close(); else this.open(anchor); }

  close(): void {
    if (this.root.hidden) return;
    setHidden(this.root, true);
    document.removeEventListener('pointerdown', this.outside, true);
  }

  dispose(): void { this.close(); this.root.remove(); }
}
