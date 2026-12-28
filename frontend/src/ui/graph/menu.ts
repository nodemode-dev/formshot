import { el, escapeHtml, patchList, q, setAttr, setClass, setHidden, setStyleVar } from '../../shell/dom';
import { menuCap } from '../../shell/menu';
import { rootZoom } from '../../shell/ui-scale';
import { t } from '../../i18n';

export interface PickItem { id: string; label: string; group: string; hint?: string; deep?: boolean }

const MENU_W = 260, MENU_H = 340, MENU_PAD = 4;
const barFloor = (): number => { const r = document.querySelector('.fsh-menubar')?.getBoundingClientRect(); return r && r.height > 0 ? r.bottom / rootZoom() + MENU_PAD : MENU_PAD; };
const MORE_PILL = '<div class="fsh-graph-menu-more" aria-hidden="true"><svg viewBox="0 0 12 8"><path d="M1.5 1.5 6 6l4.5-4.5" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg></div>';

function ranked(items: PickItem[], terms: string[]): PickItem[] {
  const scored: Array<[number, number, PickItem]> = [];
  items.forEach((i, n) => {
    const label = i.label.toLowerCase();
    if (!terms.every((w) => `${label} ${i.group} ${i.hint ?? ''}`.toLowerCase().includes(w))) return;
    const first = terms[0];
    scored.push([label === first ? 0 : label.startsWith(first) ? 1 : label.includes(first) ? 2 : 3, n, i]);
  });
  return scored.sort((a, b) => a[0] - b[0] || a[1] - b[1]).map((s) => s[2]);
}

export class PickMenu {
  readonly root: HTMLElement;
  private readonly input: HTMLInputElement;
  private readonly list: HTMLElement;
  private readonly empty: HTMLElement;
  private items: PickItem[] = [];
  private shown: PickItem[] = [];
  private active = 0;
  private pick: ((item: PickItem) => void) | null = null;
  private before: HTMLElement | null = null;

  constructor(host: HTMLElement) {
    this.root = el(`<div class="fsh-graph-menu" role="dialog" hidden>
<input class="fsh-input fsh-graph-menu-search" type="search" spellcheck="false" autocomplete="off" role="combobox" aria-expanded="true" aria-controls="fsh-graph-menu-list">
<div class="fsh-graph-menu-list fsh-graph-scroll" id="fsh-graph-menu-list" role="listbox"></div>
<p class="fsh-graph-menu-empty" hidden>${escapeHtml(t('Nothing matches'))}</p>
${MORE_PILL}
</div>`);
    this.input = q<HTMLInputElement>(this.root, 'input');
    this.list = q(this.root, '.fsh-graph-menu-list');
    this.empty = q(this.root, '.fsh-graph-menu-empty');
    host.appendChild(this.root);
    this.input.addEventListener('input', () => { this.active = 0; this.filter(); });
    this.input.addEventListener('keydown', (e) => this.key(e));
    this.list.addEventListener('pointerdown', (e) => e.preventDefault());
    this.list.addEventListener('click', (e) => {
      const row = (e.target as HTMLElement).closest<HTMLElement>('[data-index]');
      if (row) this.choose(Number(row.dataset.index));
    });
    this.list.addEventListener('pointermove', (e) => {
      const row = (e.target as HTMLElement).closest<HTMLElement>('[data-index]');
      if (row && Number(row.dataset.index) !== this.active) { this.active = Number(row.dataset.index); this.mark(); }
    });
    this.input.addEventListener('blur', () => { if (!this.root.hidden) window.setTimeout(() => { if (!this.root.contains(document.activeElement)) this.close(false); }, 0); });
    this.list.addEventListener('scroll', () => this.showMore(), { passive: true });
    window.addEventListener('resize', () => this.close(false));
  }

  get open(): boolean { return !this.root.hidden; }

  show(title: string, items: PickItem[], x: number, y: number, pick: (item: PickItem) => void): void {
    this.before = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    this.items = items;
    this.pick = pick;
    this.active = 0;
    this.input.value = '';
    setAttr(this.input, 'placeholder', title);
    setAttr(this.input, 'aria-label', title);
    this.filter();
    const floor = barFloor();
    this.root.style.visibility = 'hidden';
    setHidden(this.root, false);
    const z = rootZoom(), wide = window.innerWidth / z, tall = window.innerHeight / z;
    this.root.style.maxHeight = `${Math.min(MENU_H, menuCap(floor, z))}px`;
    this.list.scrollTop = 0;
    const w = this.root.offsetWidth || MENU_W, h = this.root.offsetHeight;
    const px = x / z, py = y / z;
    const fitsRight = px + w <= wide - MENU_PAD, fitsBelow = py + h <= tall - MENU_PAD;
    const left = Math.max(MENU_PAD, Math.min(fitsRight ? px : px - w, wide - w - MENU_PAD));
    const top = Math.max(floor, Math.min(fitsBelow ? py : py - h, tall - h - MENU_PAD));
    setStyleVar(this.root, '--fsh-graph-mx', `${Math.round(left)}px`);
    setStyleVar(this.root, '--fsh-graph-my', `${Math.round(top)}px`);
    this.showMore(true);
    this.root.style.visibility = '';
    this.input.focus();
  }

  private showMore(instant = false): void {
    const l = this.list;
    const more = !this.root.hidden && l.scrollHeight - l.clientHeight - l.scrollTop > 1;
    if (instant) setClass(this.root, 'no-fade', true);
    setClass(this.root, 'has-more', more);
    if (instant) { void getComputedStyle(this.root.lastElementChild ?? this.root).opacity; setClass(this.root, 'no-fade', false); }
  }

  close(refocus = true): void {
    if (this.root.hidden) return;
    setHidden(this.root, true);
    this.pick = null;
    if (refocus && this.before?.isConnected) this.before.focus({ preventScroll: true });
  }

  private filter(): void {
    const words = this.input.value.trim().toLowerCase().split(/\s+/).filter(Boolean);
    const searching = words.length > 0;
    this.shown = searching ? ranked(this.items, words) : this.items.filter((i) => !i.deep);
    const rows: Array<{ key: string; group?: string; item?: PickItem; n: number }> = [];
    let group = '';
    this.shown.forEach((i, n) => {
      if (searching) { rows.push({ key: `s:${i.id}`, item: { ...i, hint: i.hint ?? i.group }, n }); return; }
      if (i.group !== group) { group = i.group; rows.push({ key: `g:${group}`, group, n: -1 }); }
      rows.push({ key: `i:${i.id}`, item: { ...i, hint: i.deep ? i.hint : undefined }, n });
    });
    patchList(this.list, rows, {
      key: (r) => r.key,
      create: (r) => (r.item
        ? el(`<div class="fsh-graph-menu-item" role="option"><span>${escapeHtml(r.item.label)}</span>${r.item.hint ? `<span class="fsh-graph-menu-hint">${escapeHtml(r.item.hint)}</span>` : ''}</div>`)
        : el(`<div class="fsh-graph-menu-group" role="presentation">${escapeHtml(r.group ?? '')}</div>`)),
      update: () => undefined,
    });
    for (const row of this.list.children) {
      const r = rows.find((x) => x.key === (row as HTMLElement).dataset.key);
      if (r?.item) { (row as HTMLElement).dataset.index = String(r.n); row.id = `fsh-graph-opt-${r.n}`; }
    }
    setHidden(this.empty, this.shown.length > 0);
    this.mark();
    this.showMore();
  }

  private mark(): void {
    for (const row of this.list.querySelectorAll<HTMLElement>('[data-index]')) {
      const on = Number(row.dataset.index) === this.active;
      setClass(row, 'is-active', on);
      setAttr(row, 'aria-selected', on ? 'true' : 'false');
      if (on) row.scrollIntoView({ block: 'nearest' });
    }
    setAttr(this.input, 'aria-activedescendant', this.shown.length ? `fsh-graph-opt-${this.active}` : null);
  }

  private choose(i: number): void {
    const item = this.shown[i];
    const fn = this.pick;
    if (!item || !fn) return;
    this.close();
    fn(item);
  }

  private key(e: KeyboardEvent): void {
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      if (this.shown.length) this.active = (this.active + (e.key === 'ArrowDown' ? 1 : this.shown.length - 1)) % this.shown.length;
      this.mark();
    } else if (e.key === 'Enter') this.choose(this.active);
    else if (e.key === 'Escape') this.close();
    else if (e.key === 'Tab') { e.preventDefault(); this.close(); }
    else { e.stopPropagation(); return; }
    e.preventDefault();
    e.stopPropagation();
  }
}
