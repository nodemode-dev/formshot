import './menu-fit.css';
import { menuCap } from '../shell/menu';
import { setClass } from '../shell/dom';
import { rootZoom } from '../shell/ui-scale';

export const FIT_PAD = 4;

export function viewRect(node: Element): DOMRect {
  const r = node.getBoundingClientRect(), z = rootZoom();
  return new DOMRect(r.left / z, r.top / z, r.width / z, r.height / z);
}

export const viewWidth = (): number => window.innerWidth / rootZoom();
export const viewHeight = (): number => window.innerHeight / rootZoom();

export const barFloor = (): number => {
  const bar = document.querySelector('.fsh-menubar');
  const r = bar && viewRect(bar);
  return r && r.height > 0 ? r.bottom + FIT_PAD : FIT_PAD;
};

export const FIT_PILL = '<div class="fsh-fit-more" aria-hidden="true"><svg viewBox="0 0 12 8"><path d="M1.5 1.5 6 6l4.5-4.5" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg></div>';

export function fitCap(card: HTMLElement, top: number): void {
  const px = `${menuCap(top, rootZoom())}px`;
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
