import { el, setHidden, setStyleVar } from '../../shell/dom';

export class Popover {
  readonly root: HTMLElement;
  private anchor: HTMLElement | null = null;
  private closeFns = new Set<() => void>();
  private readonly outside = (e: PointerEvent): void => {
    const target = e.target as Node;
    if (!this.root.contains(target) && !this.anchor?.contains(target)) this.close();
  };

  constructor(className: string, label: string, role = 'dialog') {
    this.root = el(`<div class="fsh-tl-pop ${className}" role="${role}" hidden></div>`);
    this.root.setAttribute('aria-label', label);
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.stopPropagation(); e.preventDefault(); this.close(); this.anchor?.focus(); }
    });
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.root);
  }

  get isOpen(): boolean { return !this.root.hidden; }

  onClose(fn: () => void): void { this.closeFns.add(fn); }

  open(anchor: HTMLElement, at?: { x: number; y: number }): void {
    this.anchor = anchor;
    setHidden(this.root, false);
    this.place(at);
    document.addEventListener('pointerdown', this.outside, true);
    this.root.querySelector<HTMLElement>('[data-focus], button:not([disabled]), input:not([disabled]), select:not([disabled])')?.focus();
  }

  place(at?: { x: number; y: number }): void {
    if (!this.anchor || this.root.hidden) return;
    const r = at ? { left: at.x, right: at.x, top: at.y, bottom: at.y } : this.anchor.getBoundingClientRect();
    const w = this.root.offsetWidth;
    const h = this.root.offsetHeight;
    const left = Math.max(8, Math.min(window.innerWidth - w - 8, at ? r.left : r.left));
    const above = r.top - h - 4;
    const top = above >= 8 ? above : Math.min(window.innerHeight - h - 8, r.bottom + 4);
    setStyleVar(this.root, '--fsh-tl-pop-x', `${Math.round(left)}px`);
    setStyleVar(this.root, '--fsh-tl-pop-y', `${Math.round(Math.max(8, top))}px`);
  }

  toggle(anchor: HTMLElement): void { if (this.isOpen) this.close(); else this.open(anchor); }

  close(): void {
    if (this.root.hidden) return;
    setHidden(this.root, true);
    document.removeEventListener('pointerdown', this.outside, true);
    for (const fn of this.closeFns) fn();
  }
}
