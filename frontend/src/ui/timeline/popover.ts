import { el, q, setHidden, setStyleVar } from '../../shell/dom';
import { barFloor, fitCap, fitMore, FIT_PILL, watchFit } from '../menu-fit';

export class Popover {
  readonly root: HTMLElement;
  private readonly card: HTMLElement;
  private anchor: HTMLElement | null = null;
  private at: { x: number; y: number } | undefined;
  private closeFns = new Set<() => void>();
  private readonly outside = (e: PointerEvent): void => {
    const target = e.target as Node;
    if (!this.card.contains(target) && !this.anchor?.contains(target)) this.close();
  };
  private readonly resized = (): void => this.place(this.at);

  constructor(className: string, label: string, role = 'dialog') {
    this.card = el(`<div class="fsh-tl-pop fsh-fit ${className}" hidden><div class="fsh-fit-list fsh-tl-pop-list" role="${role}" hidden></div>${FIT_PILL}</div>`);
    this.root = q(this.card, '.fsh-fit-list');
    this.root.setAttribute('aria-label', label);
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.stopPropagation(); e.preventDefault(); this.close(); this.anchor?.focus(); }
    });
    watchFit(this.card, this.root);
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.card);
  }

  get isOpen(): boolean { return !this.card.hidden; }

  onClose(fn: () => void): void { this.closeFns.add(fn); }

  open(anchor: HTMLElement, at?: { x: number; y: number }): void {
    this.anchor = anchor;
    this.at = at;
    setHidden(this.card, false);
    setHidden(this.root, false);
    this.place(at, true);
    document.addEventListener('pointerdown', this.outside, true);
    window.addEventListener('resize', this.resized);
    this.root.querySelector<HTMLElement>('[data-focus], button:not([disabled]), input:not([disabled]), select:not([disabled])')?.focus();
  }

  place(at?: { x: number; y: number }, instant = false): void {
    if (!this.anchor || this.card.hidden) return;
    const floor = Math.max(8, barFloor());
    fitCap(this.card, floor);
    const r = at ? { left: at.x, right: at.x, top: at.y, bottom: at.y } : this.anchor.getBoundingClientRect();
    const w = this.card.offsetWidth;
    const h = this.card.offsetHeight;
    const left = Math.max(8, Math.min(window.innerWidth - w - 8, at ? r.left : r.left));
    const above = r.top - h - 4;
    const top = above >= floor ? above : Math.min(window.innerHeight - h - 8, r.bottom + 4);
    setStyleVar(this.card, '--fsh-tl-pop-x', `${Math.round(left)}px`);
    setStyleVar(this.card, '--fsh-tl-pop-y', `${Math.round(Math.max(floor, top))}px`);
    if (instant) this.root.scrollTop = 0;
    fitMore(this.card, this.root, instant);
  }

  toggle(anchor: HTMLElement): void { if (this.isOpen) this.close(); else this.open(anchor); }

  close(): void {
    if (this.card.hidden) return;
    setHidden(this.card, true);
    setHidden(this.root, true);
    document.removeEventListener('pointerdown', this.outside, true);
    window.removeEventListener('resize', this.resized);
    for (const fn of this.closeFns) fn();
  }
}
