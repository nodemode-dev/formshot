import { el, q, setHidden, setStyleVar } from '../../shell/dom';
import { barFloor, fitCap, fitMore, FIT_PILL, viewHeight, viewRect, viewWidth, watchFit } from '../menu-fit';

export class Popover {
  readonly root: HTMLElement;
  private readonly card: HTMLElement;
  private anchor: HTMLElement | null = null;
  private readonly outside = (e: PointerEvent): void => {
    const target = e.target as Node;
    if (!this.card.contains(target) && !this.anchor?.contains(target)) this.close();
  };
  private readonly resized = (): void => this.place();

  constructor(className: string, label: string) {
    this.card = el(`<div class="fsh-lit-pop fsh-fit ${className}" hidden><div class="fsh-fit-list" role="dialog" hidden></div>${FIT_PILL}</div>`);
    this.root = q(this.card, '.fsh-fit-list');
    this.root.setAttribute('aria-label', label);
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.stopPropagation(); this.close(); this.anchor?.focus(); }
    });
    watchFit(this.card, this.root);
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.card);
  }

  get isOpen(): boolean { return !this.card.hidden; }

  open(anchor: HTMLElement): void {
    this.anchor = anchor;
    setHidden(this.card, false);
    setHidden(this.root, false);
    this.place(true);
    document.addEventListener('pointerdown', this.outside, true);
    window.addEventListener('resize', this.resized);
    this.root.querySelector<HTMLElement>('button:not([disabled]), input:not([disabled])')?.focus();
  }

  place(instant = false): void {
    if (!this.anchor || this.card.hidden) return;
    const floor = Math.max(8, barFloor());
    fitCap(this.card, floor);
    const r = viewRect(this.anchor);
    const w = this.card.offsetWidth;
    const h = this.card.offsetHeight;
    const left = Math.max(8, Math.min(viewWidth() - w - 8, r.right - w));
    const below = r.bottom + 4;
    const top = Math.max(floor, below + h > viewHeight() - 8 ? r.top - h - 4 : below);
    setStyleVar(this.card, '--fsh-lit-pop-x', `${Math.round(left)}px`);
    setStyleVar(this.card, '--fsh-lit-pop-y', `${Math.round(top)}px`);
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
  }

  dispose(): void { this.close(); this.card.remove(); }
}
