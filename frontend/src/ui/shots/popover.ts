import { el, q, setHidden, setStyleVar } from '../../shell/dom';
import { barFloor, fitCap, fitMore, FIT_PILL, viewHeight, viewRect, viewWidth, watchFit } from '../menu-fit';

export class ShotsPopover {
  readonly root: HTMLElement;
  private readonly card: HTMLElement;
  private anchor: HTMLElement | null = null;
  private readonly closeFns = new Set<() => void>();
  private readonly outside = (e: PointerEvent): void => {
    const target = e.target as Node;
    if (!this.card.contains(target) && !this.anchor?.contains(target)) this.close();
  };
  private readonly resized = (): void => this.place();

  constructor(className: string, label: string) {
    this.card = el(`<div class="fsh-shots-pop fsh-fit ${className}" hidden><div class="fsh-fit-list" role="dialog" hidden></div>${FIT_PILL}</div>`);
    this.root = q(this.card, '.fsh-fit-list');
    this.root.setAttribute('aria-label', label);
    this.root.addEventListener('keydown', (e) => {
      if (e.key !== 'Escape') return;
      e.stopPropagation();
      const back = this.anchor;
      this.close();
      if (back?.isConnected) back.focus();
    });
    watchFit(this.card, this.root);
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.card);
  }

  get isOpen(): boolean { return !this.card.hidden; }
  get owner(): HTMLElement | null { return this.isOpen ? this.anchor : null; }

  onClose(fn: () => void): void { this.closeFns.add(fn); }

  open(anchor: HTMLElement): void {
    this.anchor = anchor;
    setHidden(this.card, false);
    setHidden(this.root, false);
    this.place(true);
    document.addEventListener('pointerdown', this.outside, true);
    window.addEventListener('resize', this.resized);
    this.root.querySelector<HTMLElement>('input:not([disabled]), button:not([disabled])')?.focus();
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
    setStyleVar(this.card, '--fsh-shots-pop-x', `${Math.round(left)}px`);
    setStyleVar(this.card, '--fsh-shots-pop-y', `${Math.round(top)}px`);
    if (instant) this.root.scrollTop = 0;
    fitMore(this.card, this.root, instant);
  }

  toggle(anchor: HTMLElement): void {
    if (this.isOpen && this.anchor === anchor) this.close();
    else this.open(anchor);
  }

  close(): void {
    if (this.card.hidden) return;
    setHidden(this.card, true);
    setHidden(this.root, true);
    document.removeEventListener('pointerdown', this.outside, true);
    window.removeEventListener('resize', this.resized);
    for (const fn of this.closeFns) fn();
  }

  dispose(): void { this.close(); this.card.remove(); }
}
