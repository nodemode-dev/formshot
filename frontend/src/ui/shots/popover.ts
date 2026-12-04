import { el, setHidden, setStyleVar } from '../../shell/dom';

export class ShotsPopover {
  readonly root: HTMLElement;
  private anchor: HTMLElement | null = null;
  private readonly closeFns = new Set<() => void>();
  private readonly outside = (e: PointerEvent): void => {
    const target = e.target as Node;
    if (!this.root.contains(target) && !this.anchor?.contains(target)) this.close();
  };

  constructor(className: string, label: string) {
    this.root = el(`<div class="fsh-shots-pop ${className}" role="dialog" hidden></div>`);
    this.root.setAttribute('aria-label', label);
    this.root.addEventListener('keydown', (e) => {
      if (e.key !== 'Escape') return;
      e.stopPropagation();
      const back = this.anchor;
      this.close();
      if (back?.isConnected) back.focus();
    });
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.root);
  }

  get isOpen(): boolean { return !this.root.hidden; }
  get owner(): HTMLElement | null { return this.isOpen ? this.anchor : null; }

  onClose(fn: () => void): void { this.closeFns.add(fn); }

  open(anchor: HTMLElement): void {
    this.anchor = anchor;
    setHidden(this.root, false);
    this.place();
    document.addEventListener('pointerdown', this.outside, true);
    this.root.querySelector<HTMLElement>('input:not([disabled]), button:not([disabled])')?.focus();
  }

  place(): void {
    if (!this.anchor || this.root.hidden) return;
    const r = this.anchor.getBoundingClientRect();
    const w = this.root.offsetWidth;
    const h = this.root.offsetHeight;
    const left = Math.max(8, Math.min(window.innerWidth - w - 8, r.right - w));
    const below = r.bottom + 4;
    const top = below + h > window.innerHeight - 8 ? Math.max(8, r.top - h - 4) : below;
    setStyleVar(this.root, '--fsh-shots-pop-x', `${Math.round(left)}px`);
    setStyleVar(this.root, '--fsh-shots-pop-y', `${Math.round(top)}px`);
  }

  toggle(anchor: HTMLElement): void {
    if (this.isOpen && this.anchor === anchor) this.close();
    else this.open(anchor);
  }

  close(): void {
    if (this.root.hidden) return;
    setHidden(this.root, true);
    document.removeEventListener('pointerdown', this.outside, true);
    for (const fn of this.closeFns) fn();
  }

  dispose(): void { this.close(); this.root.remove(); }
}
