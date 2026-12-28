import { el, patchList, q, setAttr, setClass, setDisabled, setText, setTitle, isMac } from './dom';
import { icon } from './icons';
import {
  commandChecked, commandEnabled, commandLabel, formatKeys, getCommand, keyLabel, menuBarMenus, onRegistryChange, runCommand,
  type MenuEntry, type MergedMenu,
} from './registry';
import { onLanguage, t } from '../i18n';
import { rootZoom } from './ui-scale';

type Sub = { label: string; items: MenuEntry[]; section?: number };
type Cmd = { command: string; label?: string; section?: number; args?: Record<string, unknown> };
const isSub = (e: MenuEntry): e is Sub => 'items' in e;

export interface PendingInfo { label: string; keys?: string; reason: string }
let pending: (id: string) => PendingInfo | undefined = () => undefined;
export function setPendingInfo(fn: (id: string) => PendingInfo | undefined): void { pending = fn; }

const MENU_SHARE = 0.75, MENU_PAD = 4;
export const menuCap = (top: number, zoom = 1): number => {
  const tall = window.innerHeight / zoom;
  return Math.max(0, Math.min(Math.floor(tall * MENU_SHARE), Math.floor(tall - top - MENU_PAD)));
};
const barFloor = (): number => { const r = document.querySelector('.fsh-menubar')?.getBoundingClientRect(); return r && r.height > 0 ? r.bottom / rootZoom() + MENU_PAD : MENU_PAD; };
const isRtl = (): boolean => getComputedStyle(document.documentElement).direction === 'rtl';
export const anyDialogOpen = (): boolean => !!document.querySelector('.fsh-scrim:not([hidden])');

const MORE_PILL = '<div class="fsh-menu-more" aria-hidden="true"><svg viewBox="0 0 12 8"><path d="M1.5 1.5 6 6l4.5-4.5" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg></div>';

function present(entries: MenuEntry[]): string {
  let out = '';
  for (const e of entries) out += isSub(e) ? `[${present(e.items)}]` : getCommand(e.command) ? '1' : '0';
  return out;
}

interface Row { id: string; entry: Cmd; node: HTMLButtonElement; args: Record<string, unknown> | undefined }

export class PopupMenu {
  readonly panel: HTMLElement;
  private readonly list: HTMLElement;
  private rows: Row[] = [];
  private subs: Array<{ sub: Sub; node: HTMLButtonElement; menu: PopupMenu }> = [];
  private key = '';
  private openSub: PopupMenu | null = null;
  private subTop = 0;
  private floor: number | null = null;
  private extra: Record<string, unknown> | undefined;
  onClose: (() => void) | null = null;

  constructor(private readonly parent: PopupMenu | null = null, standalone = false) {
    this.panel = el<HTMLElement>(`<div class="fsh-menu" role="menu" hidden><div class="fsh-menu-list" role="none"></div>${MORE_PILL}</div>`);
    this.list = q(this.panel, '.fsh-menu-list');
    document.getElementById('overlay-root')?.appendChild(this.panel);
    this.panel.addEventListener('contextmenu', (e) => e.preventDefault());
    this.panel.addEventListener('mousedown', (e) => e.preventDefault());
    this.list.addEventListener('scroll', () => { if (this.list.scrollTop !== this.subTop) this.closeSub(); this.showMore(); }, { passive: true });
    if (standalone) {
      document.addEventListener('pointerdown', (e) => { if (this.isOpen && !this.contains(e.target as Node)) this.close(); }, true);
      window.addEventListener('resize', () => this.close());
      window.addEventListener('blur', () => this.close());
    }
  }

  get isOpen(): boolean { return !this.panel.hidden; }

  contains(n: Node): boolean { return this.panel.contains(n) || !!this.openSub?.contains(n); }

  setItems(entries: MenuEntry[], extra?: Record<string, unknown>): void {
    const key = JSON.stringify(entries) + present(entries) + JSON.stringify(extra ?? null);
    if (key === this.key) return;
    this.key = key;
    this.extra = extra;
    this.closeSub();
    for (const s of this.subs) s.menu.panel.remove();
    this.list.replaceChildren();
    this.rows = [];
    this.subs = [];
    let section: number | null = null;
    for (const entry of entries) {
      const sec = entry.section ?? 0;
      if (section !== null && sec !== section && this.list.lastElementChild && !this.list.lastElementChild.classList.contains('fsh-menu-sep')) this.list.appendChild(el('<div class="fsh-menu-sep" role="separator"></div>'));
      section = sec;
      if (isSub(entry)) {
        const node = el<HTMLButtonElement>(`<button class="fsh-menu-item fsh-menu-sub" role="menuitem" aria-haspopup="menu" type="button"><span class="fsh-menu-check"></span><span class="fsh-menu-label"></span><span class="fsh-menu-keys fsh-menu-chev">${icon('chevronRight', 12)}</span></button>`);
        setText(q(node, '.fsh-menu-label'), t(entry.label));
        const menu = new PopupMenu(this);
        menu.setItems(entry.items, extra);
        node.addEventListener('pointerenter', () => this.showSub(menu, node));
        node.addEventListener('click', () => this.showSub(menu, node));
        this.subs.push({ sub: entry, node, menu });
        this.list.appendChild(node);
        continue;
      }
      const node = el<HTMLButtonElement>(`<button class="fsh-menu-item" role="menuitem" type="button"><span class="fsh-menu-check">${icon('check', 14)}</span><span class="fsh-menu-label"></span><span class="fsh-menu-keys"></span></button>`);
      const row: Row = { id: entry.command, entry, node, args: entry.args ?? extra };
      node.addEventListener('pointerenter', () => this.closeSub());
      node.addEventListener('click', () => { if (node.disabled) return; this.root().close(); runCommand(row.id, row.args); });
      this.rows.push(row);
      this.list.appendChild(node);
    }
    const last = this.list.lastElementChild;
    if (last?.classList.contains('fsh-menu-sep')) last.remove();
  }

  private root(): PopupMenu { let m: PopupMenu = this; while (m.parent) m = m.parent; return m; }

  items(): HTMLButtonElement[] { return Array.from(this.list.children).filter((n): n is HTMLButtonElement => n instanceof HTMLButtonElement && !n.disabled); }

  deepest(): PopupMenu { let m: PopupMenu = this; while (m.openSub?.isOpen) m = m.openSub; return m; }

  focused(): PopupMenu {
    const a = document.activeElement;
    let m: PopupMenu = this, hit: PopupMenu | null = null;
    for (;;) {
      if (a && m.panel.contains(a)) hit = m;
      if (!m.openSub?.isOpen) break;
      m = m.openSub;
    }
    return hit ?? m;
  }

  openSubAt(row: HTMLElement): PopupMenu | null {
    const s = this.subs.find((x) => x.node === row);
    if (!s) return null;
    this.showSub(s.menu, row);
    return s.menu;
  }

  closeChild(): boolean {
    if (!this.openSub?.isOpen) return false;
    this.closeSub();
    return true;
  }

  leave(): boolean {
    const p = this.parent;
    if (!p) return false;
    const row = p.subs.find((x) => x.menu === this)?.node;
    p.closeSub();
    if (row) focusRow(row);
    return true;
  }

  private showSub(menu: PopupMenu, row: HTMLElement): void {
    if (this.openSub === menu && menu.isOpen) return;
    this.closeSub();
    this.openSub = menu;
    this.subTop = this.list.scrollTop;
    setClass(row, 'is-open', true);
    menu.onClose = () => setClass(row, 'is-open', false);
    menu.openBeside(row.getBoundingClientRect());
  }

  private closeSub(): void {
    const s = this.openSub;
    this.openSub = null;
    s?.close();
  }

  openAt(x: number, y: number): void {
    this.floor = barFloor();
    this.refresh();
    this.panel.style.visibility = 'hidden';
    this.panel.hidden = false;
    const z = rootZoom(), wide = window.innerWidth / z, tall = window.innerHeight / z;
    this.panel.style.maxHeight = `${menuCap(this.floor, z)}px`;
    this.list.scrollTop = 0;
    const w = this.panel.offsetWidth, h = this.panel.offsetHeight;
    const px = x / z, py = y / z;
    const fitsRight = px + w <= wide - MENU_PAD, fitsLeft = px - w >= MENU_PAD, fitsBelow = py + h <= tall - MENU_PAD;
    const want = isRtl() ? (fitsLeft ? px - w : px) : (fitsRight ? px : px - w);
    const left = Math.max(MENU_PAD, Math.min(want, wide - w - MENU_PAD));
    const top = Math.max(this.floor, Math.min(fitsBelow ? py : py - h, tall - h - MENU_PAD));
    this.panel.style.left = `${Math.round(left)}px`;
    this.panel.style.top = `${Math.round(top)}px`;
    this.showMore(true);
    this.panel.style.visibility = '';
  }

  openUnder(anchor: DOMRect, y: number): void {
    const z = rootZoom(), under = y / z;
    this.floor = under;
    this.refresh();
    this.panel.style.visibility = 'hidden';
    this.panel.hidden = false;
    this.panel.style.maxHeight = `${menuCap(under, z)}px`;
    this.list.scrollTop = 0;
    const w = this.panel.offsetWidth;
    const want = isRtl() ? anchor.right / z - w : anchor.left / z;
    const left = Math.max(MENU_PAD, Math.min(want, window.innerWidth / z - w - MENU_PAD));
    this.panel.style.left = `${Math.round(left)}px`;
    this.panel.style.top = `${Math.round(under)}px`;
    this.showMore(true);
    this.panel.style.visibility = '';
  }

  private openBeside(row: DOMRect): void {
    this.refresh();
    this.panel.style.visibility = 'hidden';
    this.panel.hidden = false;
    const floor = this.root().floor, pad = MENU_PAD;
    const z = rootZoom(), wide = window.innerWidth / z;
    this.panel.style.maxHeight = floor === null ? '' : `${menuCap(floor, z)}px`;
    this.list.scrollTop = 0;
    const w = this.panel.offsetWidth, h = this.panel.offsetHeight;
    const right = row.right / z - 2, left = row.left / z - w + 2;
    const x = isRtl()
      ? (left >= pad ? left : Math.min(right, wide - w - pad))
      : (right + w <= wide - pad ? right : Math.max(pad, left));
    const y = Math.max(floor ?? pad, Math.min(row.top / z - pad, window.innerHeight / z - h - pad));
    this.panel.style.left = `${Math.round(x)}px`;
    this.panel.style.top = `${Math.round(y)}px`;
    this.showMore(true);
    this.panel.style.visibility = '';
  }

  private showMore(instant = false): void {
    const l = this.list;
    const more = this.root().floor !== null && !this.panel.hidden && l.scrollHeight - l.clientHeight - l.scrollTop > 1;
    if (instant) setClass(this.panel, 'no-fade', true);
    setClass(this.panel, 'has-more', more);
    if (instant) { void getComputedStyle(this.panel.lastElementChild ?? this.panel).opacity; setClass(this.panel, 'no-fade', false); }
  }

  refresh(): void {
    let checks = false;
    for (const r of this.rows) {
      const cmd = getCommand(r.id);
      const label = q(r.node, '.fsh-menu-label'), keys = q(r.node, '.fsh-menu-keys');
      if (!cmd) {
        const info = pending(r.id);
        setText(label, t(r.entry.label ?? info?.label ?? r.id));
        setText(keys, info?.keys ? formatKeys(info.keys) : '');
        setDisabled(r.node, true);
        setClass(r.node, 'is-pending', true);
        setTitle(r.node, info ? t(info.reason) : '');
        setClass(r.node, 'is-checked', false);
        continue;
      }
      setClass(r.node, 'is-pending', false);
      setText(label, t(r.entry.label ?? commandLabel(cmd)));
      setText(keys, keyLabel(cmd));
      const on = commandEnabled(cmd);
      setDisabled(r.node, !on);
      setTitle(r.node, !on && cmd.description ? t(cmd.description) : '');
      const tick = commandChecked(cmd);
      if (tick !== undefined) checks = true;
      setClass(r.node, 'is-checked', tick === true);
    }
    setClass(this.panel, 'has-checks', checks);
  }

  relabel(): void {
    this.refresh();
    for (const s of this.subs) { setText(q(s.node, '.fsh-menu-label'), t(s.sub.label)); s.menu.relabel(); }
  }

  close(): void {
    this.closeSub();
    if (this.panel.hidden) return;
    this.panel.hidden = true;
    this.onClose?.();
  }
}

export function focusRow(node: HTMLElement): void {
  node.focus({ preventScroll: true });
  node.scrollIntoView({ block: 'nearest' });
}

class TypeAhead {
  private word = '';
  private at = 0;
  jump(items: HTMLButtonElement[], from: number, ch: string): void {
    const now = performance.now();
    this.word = now - this.at < 700 ? this.word + ch.toLowerCase() : ch.toLowerCase();
    this.at = now;
    const start = this.word.length === 1 ? from + 1 : Math.max(0, from);
    for (let k = 0; k < items.length; k++) {
      const n = items[(start + k) % items.length];
      if ((n.querySelector('.fsh-menu-label')?.textContent ?? '').trim().toLowerCase().startsWith(this.word)) { focusRow(n); break; }
    }
  }
}

type Step = 'next' | 'prev' | 'close' | 'done' | null;

function menuKey(e: KeyboardEvent, top: PopupMenu, typing: TypeAhead): Step {
  if (e.ctrlKey || e.metaKey || e.altKey) return null;
  const rtl = isRtl(), fwd = rtl ? 'ArrowLeft' : 'ArrowRight', back = rtl ? 'ArrowRight' : 'ArrowLeft';
  const cur = top.focused(), items = cur.items(), at = items.findIndex((n) => n === document.activeElement);
  const go = (i: number): void => { if (items.length) focusRow(items[(i + items.length) % items.length]); };
  if (e.key === 'ArrowDown') { go(at + 1); return 'done'; }
  if (e.key === 'ArrowUp') { go(at < 0 ? -1 : at - 1); return 'done'; }
  if (e.key === 'Home') { go(0); return 'done'; }
  if (e.key === 'End') { go(-1); return 'done'; }
  if (e.key === fwd) { const sub = at >= 0 ? cur.openSubAt(items[at]) : null; if (sub) { const f = sub.items()[0]; if (f) focusRow(f); return 'done'; } return 'next'; }
  if (e.key === back) return cur.closeChild() || cur.leave() ? 'done' : 'prev';
  if ((e.key === 'Enter' || e.key === ' ') && at >= 0) { const sub = cur.openSubAt(items[at]); if (sub) { const f = sub.items()[0]; if (f) focusRow(f); } else items[at].click(); return 'done'; }
  if (e.key === 'Escape') return cur.closeChild() || cur.leave() ? 'done' : 'close';
  if (e.key === 'Tab') return 'close';
  if (e.key.length === 1 && /\S/.test(e.key) && !e.shiftKey) { typing.jump(items, at, e.key); return 'done'; }
  return null;
}

interface Bar { id: string; btn: HTMLButtonElement; menu: PopupMenu; def: MergedMenu }

export class MenuBar {
  private readonly bars = new Map<string, Bar>();
  private order: string[] = [];
  private openId: string | null = null;
  private returnTo: HTMLElement | null = null;
  private barBack: HTMLElement | null = null;
  private altLone = false;
  private readonly typing = new TypeAhead();

  constructor(private readonly host: HTMLElement) {
    this.sync();
    onRegistryChange('menus', () => this.sync());
    const live = (): void => { if (this.openId) this.bars.get(this.openId)?.menu.deepest().refresh(); };
    onRegistryChange('commands', live);
    onRegistryChange('state', live);
    document.addEventListener('pointerdown', (e) => {
      this.altLone = false;
      if (!this.openId) return;
      const b = this.bars.get(this.openId), n = e.target as Node;
      if (b && !b.menu.contains(n) && !b.btn.contains(n)) this.close();
    }, true);
    window.addEventListener('blur', () => { this.close(); this.altLone = false; setClass(document.documentElement, 'fsh-menu-mnemonics', false); });
    window.addEventListener('resize', () => this.close());
    document.addEventListener('keydown', (e) => this.key(e), true);
    document.addEventListener('keyup', (e) => this.altUp(e), true);
    onLanguage(() => { for (const b of this.bars.values()) { setText(b.btn, t(b.def.label)); b.menu.relabel(); } });
  }

  get isOpen(): boolean { return this.openId !== null; }

  private visible(): boolean { return this.host.offsetHeight > 0; }

  private sync(): void {
    const defs = menuBarMenus();
    const ids = new Set(defs.map((d) => d.id));
    for (const [id, b] of this.bars) if (!ids.has(id)) { if (this.openId === id) this.close(); b.menu.panel.remove(); this.bars.delete(id); }
    patchList(this.host, defs, {
      key: (d) => d.id,
      create: (d) => this.make(d).btn,
      update: (node, d) => { const b = this.bars.get(d.id); if (b) { b.def = d; setText(node, t(d.label)); } },
    });
    this.order = defs.map((d) => d.id);
  }

  private make(def: MergedMenu): Bar {
    const btn = el<HTMLButtonElement>('<button class="fsh-menu-btn" type="button" aria-haspopup="menu" aria-expanded="false"></button>');
    setText(btn, t(def.label));
    const menu = new PopupMenu();
    const bar: Bar = { id: def.id, btn, menu, def };
    menu.onClose = () => {
      if (this.openId !== bar.id) return;
      const inside = !!document.activeElement?.closest('.fsh-menu'), back = this.returnTo;
      this.openId = null;
      setClass(btn, 'is-open', false);
      setAttr(btn, 'aria-expanded', 'false');
      this.returnTo = null;
      if (inside && back?.isConnected) back.focus();
    };
    btn.addEventListener('pointerdown', (e) => {
      if (e.button !== 0) return;
      e.preventDefault();
      if (this.openId === bar.id) this.close(); else this.open(bar.id);
    });
    btn.addEventListener('pointerenter', () => { if (this.openId && this.openId !== bar.id) this.open(bar.id); });
    btn.addEventListener('click', (e) => { if (e.detail === 0) this.open(bar.id, true); });
    this.bars.set(def.id, bar);
    return bar;
  }

  private at(i: number): Bar { const n = this.order.length; return this.bars.get(this.order[((i % n) + n) % n]) as Bar; }

  private altUp(e: KeyboardEvent): void {
    if (e.key !== 'Alt') return;
    setClass(document.documentElement, 'fsh-menu-mnemonics', false);
    if (!this.altLone) return;
    this.altLone = false;
    if (this.openId || anyDialogOpen() || !this.order.length || !this.visible()) return;
    e.preventDefault();
    const from = document.activeElement;
    this.barBack = from instanceof HTMLElement && !this.host.contains(from) ? from : this.barBack;
    this.at(0).btn.focus();
  }

  private leaveBar(): void {
    const back = this.barBack;
    this.barBack = null;
    if (back?.isConnected && back !== document.body) back.focus(); else (document.activeElement as HTMLElement | null)?.blur();
  }

  private key(e: KeyboardEvent): void {
    if (!this.visible() || !this.order.length) return;
    const stop = (): void => { e.preventDefault(); e.stopPropagation(); };
    if (e.key === 'Alt') {
      if (!e.repeat && !isMac && !this.openId && !anyDialogOpen() && !e.ctrlKey && !e.metaKey && !e.shiftKey) { this.altLone = true; setClass(document.documentElement, 'fsh-menu-mnemonics', true); }
      return;
    }
    this.altLone = false;
    const rtl = isRtl();
    if (!this.openId) {
      if (anyDialogOpen() || e.ctrlKey || e.metaKey) return;
      const at = this.order.findIndex((id) => this.bars.get(id)?.btn === document.activeElement);
      if (at >= 0 && !e.altKey && !e.shiftKey) {
        const focus = (i: number): void => this.at(i).btn.focus();
        if (e.key === (rtl ? 'ArrowLeft' : 'ArrowRight')) { stop(); focus(at + 1); return; }
        if (e.key === (rtl ? 'ArrowRight' : 'ArrowLeft')) { stop(); focus(at - 1); return; }
        if (e.key === 'Home') { stop(); focus(0); return; }
        if (e.key === 'End') { stop(); focus(-1); return; }
        if (e.key === 'ArrowDown' || e.key === 'ArrowUp' || e.key === 'Enter' || e.key === ' ') { stop(); this.open(this.order[at], true); return; }
        if (e.key === 'Escape') { stop(); this.leaveBar(); return; }
        if (e.key.length === 1 && /\S/.test(e.key)) {
          const hit = this.order.find((id) => (this.bars.get(id)?.btn.textContent ?? '').trim().charAt(0).toLowerCase() === e.key.toLowerCase());
          if (hit) { stop(); this.open(hit, true); }
          return;
        }
      }
      if (e.key === 'F10' && !e.altKey && !e.shiftKey && !isMac) { stop(); this.open(this.order[0], true); return; }
      if (!e.altKey || e.shiftKey || isMac || !/^Key[A-Z]$/.test(e.code)) return;
      const letter = e.code.slice(3).toLowerCase();
      const hit = this.order.find((id) => (this.bars.get(id)?.btn.textContent ?? '').trim().charAt(0).toLowerCase() === letter);
      if (!hit) return;
      stop();
      this.open(hit, true);
      return;
    }
    const cur = this.bars.get(this.openId);
    if (!cur) return;
    const step = menuKey(e, cur.menu, this.typing);
    if (!step) return;
    stop();
    const i = this.order.indexOf(cur.id);
    if (step === 'next') this.open(this.at(i + 1).id, true);
    else if (step === 'prev') this.open(this.at(i - 1).id, true);
    else if (step === 'close') this.close();
  }

  open(id: string, keyboard = false): void {
    const b = this.bars.get(id);
    if (!b) return;
    const from = document.activeElement, keep = this.returnTo;
    this.shut();
    this.returnTo = keep ?? (keyboard && from instanceof HTMLElement && !from.closest('.fsh-menu') && !this.host.contains(from) ? from : null);
    b.menu.setItems(b.def.items);
    this.openId = id;
    setClass(b.btn, 'is-open', true);
    setAttr(b.btn, 'aria-expanded', 'true');
    const r = b.btn.getBoundingClientRect();
    b.menu.openUnder(r, Math.max(r.bottom + MENU_PAD, this.host.getBoundingClientRect().bottom + 1));
    if (keyboard) { const f = b.menu.items()[0]; if (f) focusRow(f); }
  }

  private shut(): void {
    if (!this.openId) return;
    const b = this.bars.get(this.openId);
    this.openId = null;
    if (!b) return;
    setClass(b.btn, 'is-open', false);
    setAttr(b.btn, 'aria-expanded', 'false');
    b.menu.close();
  }

  close(): void {
    const inside = !!document.activeElement?.closest('.fsh-menu');
    this.shut();
    const back = this.returnTo;
    this.returnTo = null;
    if (inside && back?.isConnected) back.focus();
  }
}

export class ContextMenus {
  private readonly menu = new PopupMenu(null, true);
  private readonly typing = new TypeAhead();
  private back: HTMLElement | null = null;

  constructor() {
    this.menu.onClose = () => {
      const back = this.back;
      this.back = null;
      if (document.activeElement?.closest('.fsh-menu') && back?.isConnected) back.focus();
    };
    document.addEventListener('keydown', (e) => {
      if (!this.menu.isOpen) return;
      const step = menuKey(e, this.menu, this.typing);
      if (!step) return;
      e.preventDefault();
      e.stopPropagation();
      if (step === 'close') this.menu.close();
    }, true);
    const live = (): void => { if (this.menu.isOpen) this.menu.deepest().refresh(); };
    onRegistryChange('commands', live);
    onRegistryChange('state', live);
  }

  open(entries: MenuEntry[], x: number, y: number, extra?: Record<string, unknown>, keyboard = false): boolean {
    if (!entries.length) return false;
    this.menu.close();
    const from = document.activeElement;
    this.back = from instanceof HTMLElement && !from.closest('.fsh-menu') ? from : null;
    this.menu.setItems(entries, extra);
    this.menu.openAt(x, y);
    if (keyboard) { const f = this.menu.items()[0]; if (f) focusRow(f); }
    return true;
  }

  close(): void { this.menu.close(); }
}
