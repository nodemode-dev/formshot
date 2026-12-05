import { el, escapeHtml, q, setAttr, setDisabled, setHidden, setStyleVar, setText, setTitle } from '../shell/dom';
import { icon } from '../shell/icons';
import { t } from '../i18n';
import { barFloor, fitCap, fitMore, FIT_PILL, watchFit } from './menu-fit';

export interface IslandItem {
  id: string;
  label: string;
  checked(): boolean;
  enabled(): boolean;
  note(): string;
  run(): void;
}

export class IslandMenu {
  readonly menu: HTMLElement;
  private readonly list: HTMLElement;
  private readonly rows = new Map<string, HTMLButtonElement>();

  constructor(overlayRoot: HTMLElement, private readonly button: HTMLButtonElement, label: string, private readonly items: IslandItem[], private readonly radio: boolean) {
    const role = radio ? 'menuitemradio' : 'menuitemcheckbox';
    const html = items.map((it) => `<button class="fsh-ws-menu-item" type="button" role="${role}" data-item="${escapeHtml(it.id)}" aria-checked="false">
<span class="fsh-ws-menu-check">${icon('check', 14)}</span><span class="fsh-ws-menu-text"><span>${escapeHtml(t(it.label))}</span><span class="fsh-ws-menu-note"></span></span></button>`).join('');
    this.menu = el(`<div class="fsh-ws-menu fsh-fit" role="menu" aria-label="${escapeHtml(t(label))}" hidden><div class="fsh-fit-list" role="none">${html}</div>${FIT_PILL}</div>`);
    this.list = q(this.menu, '.fsh-fit-list');
    watchFit(this.menu, this.list);
    overlayRoot.appendChild(this.menu);
    for (const it of items) this.rows.set(it.id, q<HTMLButtonElement>(this.menu, `[data-item="${it.id}"]`));
    button.addEventListener('click', () => (this.menu.hidden ? this.open() : this.close()));
    this.menu.addEventListener('click', (e) => {
      const row = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-ws-menu-item');
      const it = row ? items.find((x) => x.id === row.dataset.item) : undefined;
      if (!row || !it || row.disabled) return;
      it.run();
      if (radio) { this.close(); button.focus(); } else this.paint();
    });
    this.menu.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); this.close(); button.focus(); return; }
      if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp' && e.key !== 'Home' && e.key !== 'End') return;
      e.preventDefault();
      e.stopPropagation();
      const list = [...this.rows.values()].filter((r) => !r.disabled);
      if (e.key === 'Home' || e.key === 'End') { list[e.key === 'Home' ? 0 : list.length - 1]?.focus(); return; }
      const i = list.indexOf(document.activeElement as HTMLButtonElement);
      list[(i + (e.key === 'ArrowDown' ? 1 : list.length - 1)) % list.length]?.focus();
    });
    window.addEventListener('resize', () => { if (!this.menu.hidden) this.place(); });
    document.addEventListener('pointerdown', (e) => {
      const n = e.target as Node;
      if (!this.menu.contains(n) && !button.contains(n)) this.close();
    }, true);
    window.addEventListener('blur', () => this.close());
  }

  paint(): void {
    for (const it of this.items) {
      const row = this.rows.get(it.id);
      if (!row) continue;
      const on = it.checked();
      setAttr(row, 'aria-checked', on ? 'true' : 'false');
      setDisabled(row, !it.enabled());
      const note = it.note();
      const noteEl = q(row, '.fsh-ws-menu-note');
      setText(noteEl, note);
      setTitle(row, note);
    }
  }

  private place(instant = false): void {
    const r = this.button.getBoundingClientRect();
    const top = Math.max(barFloor(), Math.round(r.bottom + 6));
    fitCap(this.menu, top);
    setStyleVar(this.menu, '--fsh-ws-menu-x', `${Math.round(r.right)}px`);
    setStyleVar(this.menu, '--fsh-ws-menu-y', `${top}px`);
    if (instant) this.list.scrollTop = 0;
    fitMore(this.menu, this.list, instant);
  }

  open(): void {
    this.paint();
    setHidden(this.menu, false);
    this.place(true);
    setAttr(this.button, 'aria-expanded', 'true');
    const first = [...this.rows.values()].find((row) => row.getAttribute('aria-checked') === 'true' && !row.disabled) ?? [...this.rows.values()].find((row) => !row.disabled);
    first?.focus();
  }

  close(): void {
    if (this.menu.hidden) return;
    setHidden(this.menu, true);
    setAttr(this.button, 'aria-expanded', 'false');
  }
}
