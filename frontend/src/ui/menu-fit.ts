import './menu-fit.css';
import { menuCap } from '../shell/menu';
import { setClass } from '../shell/dom';

export const FIT_PAD = 4;

export const barFloor = (): number => {
  const r = document.querySelector('.fsh-menubar')?.getBoundingClientRect();
  return r && r.height > 0 ? r.bottom + FIT_PAD : FIT_PAD;
};

export const FIT_PILL = '<div class="fsh-fit-more" aria-hidden="true"><svg viewBox="0 0 12 8"><path d="M1.5 1.5 6 6l4.5-4.5" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg></div>';

export function fitCap(card: HTMLElement, top: number): void {
  const px = `${menuCap(top)}px`;
  if (card.style.maxHeight !== px) card.style.maxHeight = px;
}

export function fitMore(card: HTMLElement, list: HTMLElement, instant = false): void {
  const more = !card.hidden && list.scrollHeight - list.clientHeight - list.scrollTop > 1;
  if (instant) setClass(card, 'no-fade', true);
  setClass(card, 'has-more', more);
  if (instant) { void getComputedStyle(card.lastElementChild ?? card).opacity; setClass(card, 'no-fade', false); }
}

export function watchFit(card: HTMLElement, list: HTMLElement): void {
  list.addEventListener('scroll', () => fitMore(card, list), { passive: true });
  new ResizeObserver(() => fitMore(card, list)).observe(list);
}
