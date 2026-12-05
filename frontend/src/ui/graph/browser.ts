import { el, escapeHtml, patchList, q, setAttr, setClass, setHidden, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { searchEntries, type AddEntry } from './search';

export interface Setup { id: string; name: string; builtin: boolean; graph: unknown }

export type Payload = { kind: 'entry'; entry: AddEntry } | { kind: 'setup'; setup: Setup };

export interface BrowserHost {
  entries(): AddEntry[];
  setups(): Setup[];
  selectionSize(): number;
  addAtCentre(p: Payload): void;
  dragOver(clientX: number, clientY: number, p: Payload): void;
  drop(clientX: number, clientY: number, p: Payload): void;
  dragEnd(): void;
  saveSelection(name: string): void;
  removeSetup(id: string): void;
  toggled(open: boolean): void;
}

interface Row { key: string; head?: string; save?: boolean; payload?: Payload; label?: string; hint?: string; removable?: boolean }

const STORE = 'formshot.graph.browser';
const SLOP = 4;

export class NodeBrowser {
  readonly el: HTMLElement;
  readonly body: HTMLElement;
  private readonly toggle: HTMLButtonElement;
  private readonly search: HTMLInputElement;
  private readonly list: HTMLElement;
  private readonly form: HTMLFormElement;
  private readonly name: HTMLInputElement;
  private readonly ghost: HTMLElement;
  private readonly payloads = new Map<string, Payload>();
  private drag: { pointer: number; x: number; y: number; payload: Payload; moving: boolean } | null = null;
  open = true;

  constructor(private readonly host: BrowserHost, private readonly win: HTMLElement) {
    this.el = el(`<aside class="fsh-graph-side">
<div class="fsh-graph-side-head">
<button type="button" class="fsh-icon-btn fsh-graph-side-toggle" aria-expanded="true">${icon('panelLeft', 16)}</button>
<input class="fsh-input fsh-graph-side-search" type="search" spellcheck="false" autocomplete="off">
</div>
<div class="fsh-graph-side-body">
<div class="fsh-graph-side-list fsh-graph-scroll" role="listbox"></div>
<form class="fsh-graph-save" hidden>
<input class="fsh-input fsh-graph-save-name" type="text" maxlength="80" required>
<div class="fsh-graph-save-row"><button type="button" class="fsh-btn is-sm fsh-graph-save-cancel"></button><button type="submit" class="fsh-btn is-sm is-primary fsh-graph-save-ok"></button></div>
</form>
</div>
</aside>`);
    this.body = q(this.el, '.fsh-graph-side-body');
    this.toggle = q<HTMLButtonElement>(this.el, '.fsh-graph-side-toggle');
    this.search = q<HTMLInputElement>(this.el, '.fsh-graph-side-search');
    this.list = q(this.el, '.fsh-graph-side-list');
    this.form = q<HTMLFormElement>(this.el, '.fsh-graph-save');
    this.name = q<HTMLInputElement>(this.el, '.fsh-graph-save-name');
    this.ghost = el('<div class="fsh-graph-ghost" aria-hidden="true" hidden></div>');
    win.appendChild(this.ghost);
    const label = t('Search nodes, operations and setups');
    setAttr(this.search, 'placeholder', label);
    setAttr(this.search, 'aria-label', label);
    setAttr(this.list, 'aria-label', t('Node browser'));
    setAttr(this.name, 'placeholder', t('Setup name'));
    setAttr(this.name, 'aria-label', t('Setup name'));
    setText(q(this.el, '.fsh-graph-save-cancel'), t('Cancel'));
    setText(q(this.el, '.fsh-graph-save-ok'), t('Save'));
    try { this.open = sessionStorage.getItem(STORE) !== 'closed'; } catch { this.open = true; }
    this.paintToggle();
    this.listen();
  }

  setOpen(open: boolean): void {
    if (this.open === open) return;
    this.open = open;
    try { sessionStorage.setItem(STORE, open ? 'open' : 'closed'); } catch { this.open = open; }
    this.paintToggle();
    this.host.toggled(open);
  }

  focusSearch(): void {
    if (!this.open) this.setOpen(true);
    this.search.focus();
    this.search.select();
  }

  private paintToggle(): void {
    const label = this.open ? t('Hide the node browser') : t('Show the node browser');
    setAttr(this.toggle, 'aria-label', label);
    setTitle(this.toggle, `${label} (T)`);
    setAttr(this.toggle, 'aria-expanded', this.open ? 'true' : 'false');
  }

  refresh(): void {
    const query = this.search.value;
    const rows: Row[] = [];
    this.payloads.clear();
    const push = (key: string, payload: Payload, label: string, hint: string, removable = false): void => {
      this.payloads.set(key, payload);
      rows.push({ key, payload, label, hint, removable });
    };
    const entries = searchEntries(this.host.entries(), query);
    const terms = query.trim().toLowerCase().split(/\s+/).filter(Boolean);
    if (terms.length) {
      for (const e of entries) push(`k:${e.id}`, { kind: 'entry', entry: e }, e.label, e.hint);
    } else {
      let group = '';
      for (const e of entries) {
        if (e.group !== group) { group = e.group; rows.push({ key: `g:${group}`, head: group }); }
        push(`k:${e.id}`, { kind: 'entry', entry: e }, e.label, '');
      }
    }
    const setups = this.host.setups().filter((s) => terms.every((w) => s.name.toLowerCase().includes(w)));
    if (!terms.length || setups.length) rows.push({ key: terms.length ? 'h:setups' : 'h:setups-save', head: t('Setups'), save: !terms.length });
    for (const s of setups) push(`s:${s.id}`, { kind: 'setup', setup: s }, s.builtin ? t(s.name) : s.name, s.builtin ? '' : t('Yours'), !s.builtin);
    if (terms.length && !rows.length) rows.push({ key: 'empty', head: t('Nothing matches') });
    patchList(this.list, rows, {
      key: (r) => r.key,
      create: (r) => this.row(r),
      update: (node, r) => {
        if (r.label !== undefined) setText(q(node, '.fsh-graph-side-label'), r.label);
        if (r.hint !== undefined) setText(q(node, '.fsh-graph-side-hint'), r.hint);
        if (r.head !== undefined && !r.save) setText(node, r.head);
      },
    });
  }

  private row(r: Row): HTMLElement {
    if (r.head !== undefined) {
      if (!r.save) return el(`<div class="fsh-graph-side-group" role="presentation">${escapeHtml(r.head)}</div>`);
      const label = t('Save Selection as Setup');
      return el(`<div class="fsh-graph-side-group is-setups" role="presentation"><span>${escapeHtml(r.head)}</span><button type="button" class="fsh-icon-btn fsh-graph-side-save" aria-label="${escapeHtml(label)}" title="${escapeHtml(label)}">${icon('plus', 14)}</button></div>`);
    }
    const remove = r.removable ? `<button type="button" class="fsh-icon-btn fsh-graph-side-remove" aria-label="${escapeHtml(t('Remove this setup'))}" title="${escapeHtml(t('Remove this setup'))}">${icon('trash', 14)}</button>` : '';
    const node = el(`<div class="fsh-graph-side-item${r.payload?.kind === 'setup' ? ' is-setup' : ''}" role="option" tabindex="0" title="${escapeHtml(t('Drag onto the canvas or a wire, or double-click to add'))}"><span class="fsh-graph-side-label"></span><span class="fsh-graph-side-hint"></span>${remove}</div>`);
    setText(q(node, '.fsh-graph-side-label'), r.label ?? '');
    setText(q(node, '.fsh-graph-side-hint'), r.hint ?? '');
    return node;
  }

  private payloadOf(target: EventTarget | null): Payload | null {
    const item = (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-graph-side-item');
    return item?.dataset.key ? this.payloads.get(item.dataset.key) ?? null : null;
  }

  private openForm(): void {
    if (!this.host.selectionSize()) return;
    this.name.value = '';
    setHidden(this.form, false);
    this.name.focus();
  }

  private closeForm(): void {
    if (this.form.hidden) return;
    setHidden(this.form, true);
    this.search.focus();
  }

  private listen(): void {
    this.toggle.addEventListener('click', () => this.setOpen(!this.open));
    this.search.addEventListener('input', () => { this.list.scrollTop = 0; this.refresh(); });
    this.search.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') {
        const first = this.list.querySelector<HTMLElement>('.fsh-graph-side-item');
        const p = this.payloadOf(first);
        if (p) this.host.addAtCentre(p);
        e.preventDefault();
      } else if (e.key === 'ArrowDown') {
        this.list.querySelector<HTMLElement>('.fsh-graph-side-item')?.focus();
        e.preventDefault();
      } else if (e.key === 'Escape' && this.search.value) {
        this.search.value = '';
        this.refresh();
        e.preventDefault();
      } else return;
      e.stopPropagation();
    });
    this.list.addEventListener('keydown', (e) => {
      const item = (e.target as HTMLElement).closest<HTMLElement>('.fsh-graph-side-item');
      if (!item) return;
      if (e.key === 'Enter') { const p = this.payloadOf(item); if (p) this.host.addAtCentre(p); }
      else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
        const all = [...this.list.querySelectorAll<HTMLElement>('.fsh-graph-side-item')];
        const i = all.indexOf(item) + (e.key === 'ArrowDown' ? 1 : -1);
        if (i < 0) this.search.focus(); else all[Math.min(i, all.length - 1)]?.focus();
      } else return;
      e.preventDefault();
      e.stopPropagation();
    });
    this.list.addEventListener('click', (e) => {
      const target = e.target as HTMLElement;
      if (target.closest('.fsh-graph-side-save')) { this.openForm(); return; }
      const rm = target.closest('.fsh-graph-side-remove');
      if (rm) {
        const p = this.payloadOf(rm);
        if (p?.kind === 'setup') this.host.removeSetup(p.setup.id);
      }
    });
    this.list.addEventListener('dblclick', (e) => {
      if ((e.target as HTMLElement).closest('button')) return;
      const p = this.payloadOf(e.target);
      if (p) this.host.addAtCentre(p);
    });
    this.list.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 || (e.target as HTMLElement).closest('button')) return;
      const p = this.payloadOf(e.target);
      if (!p) return;
      this.drag = { pointer: e.pointerId, x: e.clientX, y: e.clientY, payload: p, moving: false };
    });
    this.list.addEventListener('pointermove', (e) => {
      const d = this.drag;
      if (!d || d.pointer !== e.pointerId) return;
      if (!d.moving && Math.hypot(e.clientX - d.x, e.clientY - d.y) < SLOP) return;
      if (!d.moving) {
        d.moving = true;
        this.list.setPointerCapture(e.pointerId);
        setText(this.ghost, d.payload.kind === 'entry' ? d.payload.entry.label : (d.payload.setup.builtin ? t(d.payload.setup.name) : d.payload.setup.name));
        setHidden(this.ghost, false);
      }
      const r = this.win.getBoundingClientRect();
      this.ghost.style.transform = `translate(${Math.round(e.clientX - r.left + 12)}px, ${Math.round(e.clientY - r.top + 8)}px)`;
      this.host.dragOver(e.clientX, e.clientY, d.payload);
    });
    const end = (e: PointerEvent, cancel: boolean): void => {
      const d = this.drag;
      if (!d || d.pointer !== e.pointerId) return;
      this.drag = null;
      setHidden(this.ghost, true);
      if (d.moving && !cancel) this.host.drop(e.clientX, e.clientY, d.payload);
      this.host.dragEnd();
    };
    this.list.addEventListener('pointerup', (e) => end(e, false));
    this.list.addEventListener('pointercancel', (e) => end(e, true));
    this.form.addEventListener('submit', (e) => {
      e.preventDefault();
      const name = this.name.value.trim();
      if (!name) return;
      setHidden(this.form, true);
      this.host.saveSelection(name);
    });
    q(this.form, '.fsh-graph-save-cancel').addEventListener('click', () => this.closeForm());
    this.form.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.preventDefault(); this.closeForm(); }
      e.stopPropagation();
    });
  }
}
