import './dropdown.css';
import { el, q, setAttr, setClass, setHidden, setText } from '../shell/dom';
import { icon } from '../shell/icons';
import { barFloor, fitCap, fitMore, FIT_PAD, FIT_PILL, viewHeight, viewRect, viewWidth, watchFit } from './menu-fit';

const NATIVE = 'fsh-dd-native';
const WANTED = `select:not(.${NATIVE}):not([multiple]):not([size])`;
const TYPED_MS = 700;

interface Entry { option: HTMLOptionElement; item: HTMLButtonElement; group: HTMLOptGroupElement | null; head: HTMLElement | null }

let closeOpen: (() => void) | null = null;

function labelText(select: HTMLSelectElement): string {
  const own = select.getAttribute('aria-label');
  if (own) return own;
  const label = select.labels?.[0];
  if (!label) return select.title;
  return Array.from(label.childNodes).filter((n) => !n.contains(select) && !(n instanceof HTMLButtonElement)).map((n) => n.textContent ?? '').join(' ').trim();
}

function enhance(select: HTMLSelectElement): void {
  const btn = el<HTMLButtonElement>(`<button class="fsh-dd-btn" type="button" role="combobox" aria-haspopup="listbox" aria-expanded="false"><span class="fsh-dd-text"><span class="fsh-dd-label" data-no-i18n></span><span class="fsh-dd-size" aria-hidden="true" data-no-i18n></span></span>${icon('chevronDown', 12)}</button>`);
  const pop = el(`<div class="fsh-dd-pop fsh-fit" popover="manual" role="listbox" data-no-i18n><div class="fsh-dd-list fsh-fit-list" role="none"></div>${FIT_PILL}</div>`);
  const list = q(pop, '.fsh-dd-list'), label = q(btn, '.fsh-dd-label'), size = q(btn, '.fsh-dd-size');
  let entries: Entry[] = [];
  let stale = true, picked = -1, typed = '', typedAt = 0;

  const paint = (): void => {
    const on = select.selectedOptions[0];
    setText(label, on?.label ?? '');
    for (const e of entries) {
      const chosen = e.option === on;
      setClass(e.item, 'is-chosen', chosen);
      setAttr(e.item, 'aria-selected', String(chosen));
    }
  };
  const mirror = (): void => {
    const names = ['fsh-dd-btn', ...Array.from(select.classList).filter((c) => c !== NATIVE)].join(' ');
    if (btn.className !== names) btn.className = names;
    if (btn.disabled !== select.disabled) btn.disabled = select.disabled;
    setHidden(btn, !!select.hidden);
    if (btn.title !== select.title) btn.title = select.title;
    setAttr(btn, 'aria-label', labelText(select) || null);
  };
  const measure = (): void => {
    stale = true;
    let longest = '';
    for (const o of Array.from(select.options)) if (o.label.length > longest.length) longest = o.label;
    setText(size, longest);
    paint();
    if (pop.isConnected) { build(); place(); }
  };
  const build = (): void => {
    stale = false;
    list.textContent = '';
    entries = [];
    for (const node of Array.from(select.children)) {
      const group = node instanceof HTMLOptGroupElement ? node : null;
      const options = group ? Array.from(group.children) as HTMLOptionElement[] : node instanceof HTMLOptionElement ? [node] : [];
      let head: HTMLElement | null = null;
      if (group) { head = el('<div class="fsh-dd-head" role="presentation"></div>'); setText(head, group.label); list.appendChild(head); }
      for (const option of options) {
        const item = el<HTMLButtonElement>(`<button class="fsh-dd-item" type="button" role="option" tabindex="-1"><span></span>${icon('check', 14)}</button>`);
        setText(item.firstElementChild, option.label);
        item.title = option.title;
        item.disabled = option.disabled || !!group?.disabled;
        setHidden(item, !!option.hidden);
        item.addEventListener('click', () => choose(option));
        item.addEventListener('pointermove', () => pick(live().indexOf(item), false));
        list.appendChild(item);
        entries.push({ option, item, group, head });
      }
    }
    paint();
  };
  const live = (): HTMLButtonElement[] => entries.filter((e) => !e.item.hidden && !e.item.disabled).map((e) => e.item);
  const pick = (at: number, scroll = true): void => {
    const items = live();
    picked = items.length ? (at + items.length) % items.length : -1;
    items.forEach((n, i) => setClass(n, 'is-picked', i === picked));
    if (!scroll) return;
    items[picked]?.focus({ preventScroll: true });
    items[picked]?.scrollIntoView({ block: 'nearest' });
  };
  const choose = (option: HTMLOptionElement): void => {
    const changed = select.value !== option.value;
    close(true);
    if (!changed) return;
    select.value = option.value;
    select.dispatchEvent(new Event('input', { bubbles: true }));
    select.dispatchEvent(new Event('change', { bubbles: true }));
  };
  const place = (): void => {
    const r = viewRect(btn), floor = barFloor();
    pop.style.minWidth = `${Math.round(r.width)}px`;
    fitCap(pop, floor);
    const w = pop.offsetWidth, h = pop.offsetHeight;
    const below = r.bottom + 4 + h <= viewHeight() - FIT_PAD;
    pop.style.left = `${Math.round(Math.max(FIT_PAD, Math.min(r.left, viewWidth() - w - FIT_PAD)))}px`;
    pop.style.top = `${Math.round(below ? r.bottom + 4 : Math.max(floor, Math.min(r.top - 4 - h, viewHeight() - h - FIT_PAD)))}px`;
    fitMore(pop, list, true);
  };
  const outside = (e: Event): void => { const n = e.target as Node; if (!pop.contains(n) && !btn.contains(n)) close(false); };
  const away = (e: Event): void => { if (!(e.target instanceof Node) || !pop.contains(e.target)) close(false); };
  const close = (back: boolean): void => {
    if (closeOpen !== shut) return;
    closeOpen = null;
    document.removeEventListener('pointerdown', outside, true);
    document.removeEventListener('scroll', away, true);
    window.removeEventListener('resize', away);
    window.removeEventListener('blur', away);
    setAttr(btn, 'aria-expanded', 'false');
    pop.remove();
    if (back && btn.isConnected) btn.focus({ preventScroll: true });
  };
  const shut = (): void => close(false);
  const open = (): void => {
    closeOpen?.();
    if (stale) build(); else paint();
    const items = live();
    if (!items.length) return;
    closeOpen = shut;
    btn.after(pop);
    pop.showPopover();
    list.scrollTop = 0;
    place();
    setAttr(btn, 'aria-expanded', 'true');
    pick(Math.max(0, items.findIndex((n) => n.classList.contains('is-chosen'))));
    document.addEventListener('pointerdown', outside, true);
    document.addEventListener('scroll', away, true);
    window.addEventListener('resize', away);
    window.addEventListener('blur', away);
  };
  const typeTo = (key: string): void => {
    const now = performance.now();
    typed = now - typedAt < TYPED_MS ? typed + key.toLowerCase() : key.toLowerCase();
    typedAt = now;
    const at = live().findIndex((n) => (n.textContent ?? '').trim().toLowerCase().startsWith(typed));
    if (at >= 0) pick(at);
  };

  btn.addEventListener('click', (e) => { e.stopPropagation(); if (pop.isConnected) close(true); else open(); });
  btn.addEventListener('keydown', (e) => {
    if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp') return;
    e.preventDefault();
    e.stopPropagation();
    open();
  });
  pop.addEventListener('click', (e) => e.stopPropagation());
  pop.addEventListener('contextmenu', (e) => { e.preventDefault(); e.stopPropagation(); });
  pop.addEventListener('keydown', (e) => {
    e.stopPropagation();
    if (e.key === 'Escape' || e.key === 'Tab') { e.preventDefault(); close(true); return; }
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); pick(picked + (e.key === 'ArrowDown' ? 1 : -1)); return; }
    if (e.key === 'Home' || e.key === 'End') { e.preventDefault(); pick(e.key === 'Home' ? 0 : -1); return; }
    if (e.key.length === 1 && e.key !== ' ' && !e.ctrlKey && !e.metaKey && !e.altKey) { e.preventDefault(); typeTo(e.key); }
  });

  const value = Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, 'value') as PropertyDescriptor;
  Object.defineProperty(select, 'value', { configurable: true, get: () => value.get?.call(select) as string, set: (v: string) => { value.set?.call(select, v); paint(); } });
  select.focus = (o?: FocusOptions) => btn.focus(o);
  select.addEventListener('click', () => btn.focus());
  select.addEventListener('change', paint);
  new MutationObserver(mirror).observe(select, { attributes: true, attributeFilter: ['class', 'disabled', 'hidden', 'title', 'aria-label'] });
  new MutationObserver(measure).observe(select, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ['label', 'hidden', 'disabled', 'title'] });
  watchFit(pop, list);
  select.classList.add(NATIVE);
  select.after(btn);
  mirror();
  measure();
}

export function startDropdowns(): void {
  if (!('showPopover' in HTMLElement.prototype)) return;
  const pickUp = (root: ParentNode): void => { for (const s of Array.from(root.querySelectorAll<HTMLSelectElement>(WANTED))) enhance(s); };
  pickUp(document);
  new MutationObserver((records) => {
    for (const r of records) for (const n of Array.from(r.addedNodes)) {
      if (!(n instanceof Element) || !n.isConnected) continue;
      if (n instanceof HTMLSelectElement && n.matches(WANTED)) enhance(n); else pickUp(n);
    }
  }).observe(document.body, { childList: true, subtree: true });
}
