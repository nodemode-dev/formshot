import { el, escapeHtml, patchList, q, setAttr, setClass, setHidden, setStyleVar } from '../../shell/dom';
import { t } from '../../i18n';

export interface PickItem { id: string; label: string; group: string; hint?: string }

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
    const w = 260, h = 340;
    setStyleVar(this.root, '--fsh-graph-mx', `${Math.round(Math.min(Math.max(4, x), window.innerWidth - w - 4))}px`);
    setStyleVar(this.root, '--fsh-graph-my', `${Math.round(Math.min(Math.max(4, y), window.innerHeight - h - 4))}px`);
    setHidden(this.root, false);
    this.input.focus();
  }

  close(refocus = true): void {
    if (this.root.hidden) return;
    setHidden(this.root, true);
    this.pick = null;
    if (refocus && this.before?.isConnected) this.before.focus({ preventScroll: true });
  }

  private filter(): void {
    const words = this.input.value.trim().toLowerCase().split(/\s+/).filter(Boolean);
    this.shown = this.items.filter((i) => words.every((w) => `${i.label} ${i.group} ${i.hint ?? ''}`.toLowerCase().includes(w)));
    const rows: Array<{ key: string; group?: string; item?: PickItem; n: number }> = [];
    let group = '';
    this.shown.forEach((i, n) => {
      if (i.group !== group) { group = i.group; rows.push({ key: `g:${group}`, group, n: -1 }); }
      rows.push({ key: `i:${i.id}`, item: i, n });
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
