import '../styles/settings.css';
import type { ModuleContext } from './app-shell';
import { api } from './api';
import { Dialog, confirmDialog } from './dialog';
import { el, inTauri, patchList, q, setAttr, setClass, setHidden, setStyleVar, setText } from './dom';
import { icon } from './icons';
import { onRegistryChange, registerCommands, settingsPages, type SettingsPageSpec } from './registry';
import { onTheme, onMotion } from './themes';
import { UI_SCALE_EVENT } from './ui-scale';
import { toast } from './toast';
import { t } from '../i18n';
import {
  EXPORT_FORMAT, EXPORT_VERSION, PAGES, RAIL_KEY, allSettings, applyValues, buildPage, exportValues, loadRemote, onSettingChange, pageIcon, readSetting,
  tableRows, writeSetting, type ApplyReport, type BlockEnv, type PageId, type PageView, type SkipReason,
} from './settings-pages';

const SPOT_KEY = 'formshot.dialogSpots';
const MARK = 'fsh-settings-find';
const MARKED = '.fsh-settings-name, .fsh-settings-desc, .fsh-settings-label, .fsh-settings-seclabel, .fsh-settings-tablabel';
const FILE_LIMIT = 1048576;

interface Section {
  id: string;
  order: number;
  tab: HTMLButtonElement;
  sec: HTMLElement;
  body: HTMLElement;
  reset: HTMLButtonElement;
  row?: PageView;
  spec?: SettingsPageSpec;
  mounted: boolean;
  dispose?: () => void;
}

const FOCUSABLE = 'button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), summary, [tabindex]:not([tabindex="-1"])';

class SettingsWindow {
  private readonly scrim: HTMLElement;
  private readonly frame: HTMLElement;
  private readonly nav: HTMLElement;
  private readonly pages: HTMLElement;
  private readonly rail: HTMLElement;
  private readonly head: HTMLElement;
  private readonly port: HTMLElement;
  private readonly shade: SVGPathElement;
  private readonly line: SVGPathElement;
  private readonly find: HTMLInputElement;
  private readonly count: HTMLElement;
  private readonly none: HTMLElement;
  private needle = '';
  private readonly sections = new Map<string, Section>();
  private readonly closers = new Set<() => void>();
  private readonly env: BlockEnv;
  private before: Element | null = null;
  private current = '';
  private openNow = false;
  private syncRaf = 0;
  private spyRaf = 0;
  private wireRaf = 0;
  private spyMuted = 0;
  private wireD = '';
  private portY = Number.NaN;
  private offset = { x: 0, y: 0 };
  private kept = { x: 0, y: 0 };

  constructor(private readonly ctx: ModuleContext) {
    this.env = {
      ctx,
      sync: () => this.queueSync(),
      onClose: (fn) => { this.closers.add(fn); },
      isOpen: () => this.openNow,
    };
    this.scrim = el(`<div class="fsh-settings-scrim" hidden><div class="fsh-settings" role="dialog" aria-modal="true" tabindex="-1">
<header class="fsh-settings-head"><span class="fsh-settings-headicon">${icon('settings', 16)}</span><h2 class="fsh-settings-title"></h2><label class="fsh-settings-find">${icon('search', 14)}<input class="fsh-input" type="search" spellcheck="false" autocomplete="off" data-no-i18n><span class="fsh-settings-find-count fsh-tabular" aria-live="polite"></span></label><button type="button" class="fsh-icon-btn fsh-settings-x" data-a="close">${icon('close', 16)}</button></header>
<div class="fsh-settings-pages"></div>
<p class="fsh-settings-none" hidden></p>
<footer class="fsh-settings-foot"><button type="button" class="fsh-btn is-primary" data-a="done"></button></footer>
<div class="fsh-settings-rail"><nav class="fsh-settings-nav" role="tablist" aria-orientation="vertical"></nav><button type="button" class="fsh-settings-fold" data-a="fold">${pageIcon('fold', 16)}</button></div>
<svg class="fsh-settings-wire" aria-hidden="true"><path class="fsh-settings-wire-shade"></path><path class="fsh-settings-wire-line"></path></svg>
<span class="fsh-settings-port" aria-hidden="true"></span>
</div></div>`);
    this.frame = q(this.scrim, '.fsh-settings');
    this.nav = q(this.scrim, '.fsh-settings-nav');
    this.pages = q(this.scrim, '.fsh-settings-pages');
    this.rail = q(this.scrim, '.fsh-settings-rail');
    this.head = q(this.scrim, '.fsh-settings-head');
    this.port = q(this.scrim, '.fsh-settings-port');
    this.shade = q<SVGPathElement>(this.scrim, '.fsh-settings-wire-shade');
    this.line = q<SVGPathElement>(this.scrim, '.fsh-settings-wire-line');
    this.find = q<HTMLInputElement>(this.scrim, '.fsh-settings-find input');
    this.count = q(this.scrim, '.fsh-settings-find-count');
    this.none = q(this.scrim, '.fsh-settings-none');
    this.find.placeholder = t('Search preferences');
    this.find.setAttribute('aria-label', t('Search preferences'));
    setText(this.none, t('No preference matches.'));
    const title = q(this.scrim, '.fsh-settings-title');
    title.id = 'fsh-settings-title';
    setText(title, t('Preferences'));
    this.frame.setAttribute('aria-labelledby', title.id);
    this.nav.setAttribute('aria-label', t('Preference sections'));
    const x = q(this.scrim, '[data-a="close"]');
    x.setAttribute('aria-label', t('Close'));
    x.title = t('Close');
    setText(q(this.scrim, '[data-a="done"]'), t('Done'));
    this.listen();
    this.bindMove();
    this.paintRail();
    this.place();
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.scrim);
  }

  private listen(): void {
    q(this.scrim, '[data-a="close"]').addEventListener('click', () => this.close());
    q(this.scrim, '[data-a="done"]').addEventListener('click', () => this.close());
    q(this.scrim, '[data-a="fold"]').addEventListener('click', () => {
      const collapsed = !this.frame.classList.contains('is-rail-collapsed');
      try { localStorage.setItem(RAIL_KEY, collapsed ? '1' : '0'); } catch { void 0; }
      this.paintRail();
    });
    this.scrim.addEventListener('pointerdown', (e) => { if (e.target === this.scrim) this.close(); });
    this.scrim.addEventListener('keydown', (e) => this.onKey(e));
    this.nav.addEventListener('click', (e) => {
      const id = (e.target as HTMLElement).closest<HTMLElement>('[data-section]')?.dataset.section;
      if (id) this.show(id, 'smooth');
    });
    this.nav.addEventListener('keydown', (e) => {
      if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp' && e.key !== 'Home' && e.key !== 'End') return;
      e.preventDefault();
      const tabs = (Array.from(this.nav.children) as HTMLElement[]).filter((b) => !b.hidden);
      const at = tabs.findIndex((b) => b.dataset.section === this.current);
      const next = e.key === 'Home' ? tabs[0] : e.key === 'End' ? tabs[tabs.length - 1] : tabs[(at + (e.key === 'ArrowDown' ? 1 : tabs.length - 1)) % tabs.length];
      if (!next?.dataset.section) return;
      this.show(next.dataset.section, 'smooth');
      next.focus();
    });
    this.find.addEventListener('input', () => this.search());
    this.pages.addEventListener('scroll', () => this.queueSpy(), { passive: true });
    new ResizeObserver(() => this.queueWire()).observe(this.frame);
    window.addEventListener('resize', () => this.queueWire());
    onTheme(() => this.queueSync());
    onMotion(() => this.queueSync());
    document.addEventListener(UI_SCALE_EVENT, () => this.queueSync());
    onRegistryChange('settings', () => this.place());
    onRegistryChange('commands', () => this.queueSync());
    onRegistryChange('state', () => this.queueSync());
  }

  private bindMove(): void {
    try {
      const s = JSON.parse(localStorage.getItem(SPOT_KEY) ?? 'null') as { x?: unknown; y?: unknown } | null;
      if (typeof s?.x === 'number' && typeof s.y === 'number') this.kept = { x: s.x, y: s.y };
    } catch { void 0; }
    this.head.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 || (e.target instanceof Element && e.target.closest('button, input, label'))) return;
      const at = { ...this.offset }, sx = e.clientX, sy = e.clientY;
      this.head.setPointerCapture(e.pointerId);
      const move = (ev: PointerEvent): void => this.moveFrame(at.x + ev.clientX - sx, at.y + ev.clientY - sy);
      const up = (): void => {
        this.head.removeEventListener('pointermove', move);
        this.head.removeEventListener('pointerup', up);
        this.head.removeEventListener('pointercancel', up);
        this.kept = { ...this.offset };
        try { localStorage.setItem(SPOT_KEY, JSON.stringify(this.kept)); } catch { return; }
      };
      this.head.addEventListener('pointermove', move);
      this.head.addEventListener('pointerup', up);
      this.head.addEventListener('pointercancel', up);
    });
  }

  private moveFrame(x: number, y: number): void {
    const was = this.offset, r = this.frame.getBoundingClientRect();
    if (!r.width) return;
    const left = r.left - was.x, top = r.top - was.y;
    const nx = Math.min(Math.max(x, 48 - r.width - left), window.innerWidth - 48 - left);
    const ny = Math.min(Math.max(y, -top), window.innerHeight - 44 - top);
    this.offset = { x: nx, y: ny };
    this.frame.style.translate = nx || ny ? `${nx}px ${ny}px` : '';
  }

  private markOpeners(on: boolean): void {
    for (const b of Array.from(document.querySelectorAll('[data-prefs-open]'))) setAttr(b, 'aria-expanded', String(on));
  }

  private onKey(e: KeyboardEvent): void {
    const mod = e.metaKey || e.ctrlKey;
    if (mod && !e.altKey && !e.shiftKey && e.key.toLowerCase() === 'f') {
      e.preventDefault();
      e.stopPropagation();
      this.find.focus();
      this.find.select();
      return;
    }
    if (e.key === 'Escape' && this.find.value) {
      e.preventDefault();
      e.stopPropagation();
      this.clearSearch();
      return;
    }
    if (e.key === 'Escape' || (mod && e.key === ',')) {
      e.preventDefault();
      e.stopPropagation();
      this.close();
      return;
    }
    if (e.key === 'Tab') {
      const items = Array.from(this.frame.querySelectorAll<HTMLElement>(FOCUSABLE)).filter((n) => n.offsetParent !== null);
      const first = items[0], last = items[items.length - 1];
      if (first && last) {
        if (e.shiftKey && document.activeElement === first) { e.preventDefault(); last.focus(); }
        else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus(); }
      }
    }
    e.stopPropagation();
  }

  private paintRail(): void {
    let collapsed = false;
    try { collapsed = localStorage.getItem(RAIL_KEY) === '1'; } catch { collapsed = false; }
    setClass(this.frame, 'is-rail-collapsed', collapsed);
    const fold = q(this.scrim, '[data-a="fold"]');
    const text = t(collapsed ? 'Expand tabs' : 'Collapse tabs');
    setAttr(fold, 'title', text);
    setAttr(fold, 'aria-label', text);
    setAttr(fold, 'aria-expanded', String(!collapsed));
    this.queueWire();
  }

  private make(id: string, title: string, iconName: string, order: number, spec?: SettingsPageSpec): Section {
    const tab = el<HTMLButtonElement>(`<button class="fsh-settings-tab" type="button" role="tab" aria-selected="false" tabindex="-1"><span class="fsh-settings-tabicon">${pageIcon(iconName, 18)}</span><span class="fsh-settings-tablabel"></span></button>`);
    tab.dataset.section = id;
    tab.id = `fsh-settings-tab-${id}`;
    setText(q(tab, '.fsh-settings-tablabel'), t(title));
    tab.title = t(title);
    const sec = el(`<section class="fsh-settings-sec" role="tabpanel"><div class="fsh-settings-secbar"><button class="fsh-settings-sechead" type="button" aria-expanded="true"><span class="fsh-settings-secicon">${pageIcon(iconName, 16)}</span><span class="fsh-settings-seclabel"></span><span class="fsh-settings-chev">${icon('chevronDown', 16)}</span></button><button class="fsh-btn is-sm fsh-settings-pagereset is-idle" type="button" tabindex="-1"></button></div><div class="fsh-settings-secbody"></div></section>`);
    sec.dataset.section = id;
    sec.setAttribute('aria-labelledby', tab.id);
    setText(q(sec, '.fsh-settings-seclabel'), t(title));
    q(sec, '.fsh-settings-sechead').addEventListener('click', () => this.fold(id));
    const reset = q<HTMLButtonElement>(sec, '.fsh-settings-pagereset');
    setText(reset, t('Reset Page'));
    reset.title = t('Restore the defaults of this page');
    reset.addEventListener('click', () => this.resetPage(id, title));
    const body = q(sec, '.fsh-settings-secbody');
    const section: Section = { id, order, tab, sec, body, reset, mounted: false };
    if (spec) section.spec = spec;
    else {
      section.row = buildPage(id as PageId, this.env);
      body.appendChild(section.row.el);
      section.mounted = true;
    }
    return section;
  }

  private place(): void {
    const specs = settingsPages();
    const wanted: Array<{ id: string; title: string; icon: string; order: number; spec?: SettingsPageSpec }> = [
      ...PAGES.map((p) => ({ id: p.id, title: p.title, icon: p.icon, order: p.order })),
      ...specs.filter((s) => !PAGES.some((p) => p.id === s.id)).map((s) => ({ id: s.id, title: s.title, icon: s.icon ?? 'sliders', order: s.order ?? 100, spec: s })),
    ];
    const ids = new Set(wanted.map((w) => w.id));
    for (const [id, s] of this.sections) {
      if (ids.has(id)) continue;
      s.dispose?.();
      s.tab.remove();
      s.sec.remove();
      this.sections.delete(id);
    }
    const sorted = wanted
      .map((w, i) => ({ w, i }))
      .sort((a, b) => a.w.order - b.w.order || a.i - b.i)
      .map(({ w }) => this.sections.get(w.id) ?? this.add(w.id, w.title, w.icon, w.order, w.spec));
    let tabAt: Element | null = this.nav.firstElementChild;
    let secAt: Element | null = this.pages.firstElementChild;
    for (const s of sorted) {
      if (s.tab !== tabAt) this.nav.insertBefore(s.tab, tabAt); else tabAt = tabAt.nextElementSibling;
      if (s.sec !== secAt) this.pages.insertBefore(s.sec, secAt); else secAt = secAt.nextElementSibling;
    }
    if (!this.current || !this.sections.has(this.current)) this.mark(sorted[0]?.id ?? '');
    if (this.openNow) this.mountPending();
    this.queueWire();
  }

  private add(id: string, title: string, iconName: string, order: number, spec?: SettingsPageSpec): Section {
    const s = this.make(id, title, iconName, order, spec);
    this.sections.set(id, s);
    return s;
  }

  private mountPending(): void {
    for (const s of this.sections.values()) {
      if (s.mounted || !s.spec) continue;
      s.mounted = true;
      try {
        const out = s.spec.mount(s.body);
        if (typeof out === 'function') s.dispose = out;
      } catch (err) {
        console.error(`settings page ${s.id} failed`, err);
      }
    }
  }

  open(page?: string): void {
    const target = page && this.sections.has(page) ? page : '';
    if (!this.openNow) {
      this.before = document.activeElement;
      this.openNow = true;
      this.mountPending();
      this.sync();
      setHidden(this.scrim, false);
      this.moveFrame(this.kept.x, this.kept.y);
      this.markOpeners(true);
      void loadRemote().then(() => this.queueSync(), () => undefined);
    }
    if (target) {
      this.mark(target);
      this.scrollTo(target, 'auto');
    }
    this.sections.get(this.current)?.tab.focus({ preventScroll: true });
    this.queueWire();
  }

  close(): void {
    if (!this.openNow) return;
    this.openNow = false;
    for (const fn of this.closers) fn();
    setHidden(this.scrim, true);
    this.markOpeners(false);
    if (this.find.value) this.clearSearch();
    const back = this.before;
    this.before = null;
    if (back instanceof HTMLElement && back.isConnected) back.focus({ preventScroll: true });
  }

  get isOpen(): boolean { return this.openNow; }

  refresh(): void { this.queueSync(); }

  private queueSync(): void {
    if (!this.openNow || this.syncRaf) return;
    this.syncRaf = requestAnimationFrame(() => { this.syncRaf = 0; this.sync(); });
  }

  private sync(): void {
    for (const s of this.sections.values()) {
      if (!s.row) { setHidden(s.reset, true); continue; }
      s.row.sync();
      const idle = !s.row.changed();
      setClass(s.reset, 'is-idle', idle);
      setAttr(s.reset, 'tabindex', idle ? '-1' : '0');
    }
    if (this.needle) this.search();
  }

  private clearSearch(): void {
    this.find.value = '';
    this.search();
  }

  private search(): void {
    const raw = this.find.value.trim().toLowerCase();
    const tokens = raw ? raw.split(/\s+/) : [];
    const moved = raw !== this.needle;
    if (raw && !this.needle) setStyleVar(this.nav, '--fsh-settings-nav-hold', `${this.nav.getBoundingClientRect().height}px`);
    else if (!raw && this.needle) setStyleVar(this.nav, '--fsh-settings-nav-hold', '0px');
    this.needle = raw;
    let total = 0;
    let first = '';
    for (const node of Array.from(this.pages.children) as HTMLElement[]) {
      const s = this.sections.get(node.dataset.section ?? '');
      if (!s) continue;
      const n = s.row ? s.row.filter(tokens) : tokens.every((tk) => this.specHay(s).includes(tk)) ? 1 : 0;
      const on = !tokens.length || n > 0;
      setHidden(s.sec, !on);
      setHidden(s.tab, !on);
      if (on && !first) first = s.id;
      if (tokens.length) total += n;
    }
    setText(this.count, tokens.length ? (total ? t('{n} found', { n: total }) : t('Nothing found')) : '');
    setHidden(this.none, !tokens.length || total > 0);
    if (moved) {
      this.spyMuted = 0;
      this.pages.scrollTop = 0;
      this.queueSpy();
    }
    if (first && this.sections.get(this.current)?.tab.hidden) this.mark(first);
    this.paintMarks(tokens);
    this.queueWire();
  }

  private specHay(s: Section): string {
    const spec = s.spec;
    if (!spec) return '';
    return [spec.title, t(spec.title), spec.group ?? '', ...(spec.keywords ?? []), s.body.textContent ?? ''].join(' \n ').toLowerCase();
  }

  private paintMarks(tokens: readonly string[]): void {
    const reg = (CSS as unknown as { highlights?: Map<string, unknown> }).highlights;
    const Mark = (window as unknown as { Highlight?: new (...ranges: Range[]) => unknown }).Highlight;
    if (!reg || !Mark) return;
    if (!tokens.length) { reg.delete(MARK); return; }
    const ranges: Range[] = [];
    for (const node of Array.from(this.frame.querySelectorAll<HTMLElement>(MARKED))) {
      if (node.closest('[hidden], [data-filtered]')) continue;
      const walk = document.createTreeWalker(node, NodeFilter.SHOW_TEXT);
      for (let n = walk.nextNode(); n; n = walk.nextNode()) {
        const text = (n.nodeValue ?? '').toLowerCase();
        for (const tk of tokens) {
          for (let at = text.indexOf(tk); at >= 0; at = text.indexOf(tk, at + tk.length)) {
            const r = document.createRange();
            r.setStart(n, at);
            r.setEnd(n, at + tk.length);
            ranges.push(r);
          }
        }
      }
    }
    reg.set(MARK, new Mark(...ranges));
  }

  private resetPage(id: string, title: string): void {
    const s = this.sections.get(id);
    if (!s?.row || !s.row.changed()) return;
    const row = s.row;
    void confirmDialog(t('Reset the {page} page?', { page: t(title) }), 'Its preferences go back to how FormShot comes. Other pages keep theirs.', { ok: 'Reset Page', danger: true })
      .then((ok) => {
        if (!ok) return;
        row.reset();
        this.queueSync();
        q(s.sec, '.fsh-settings-sechead').focus({ preventScroll: true });
      });
  }

  private show(id: string, scroll: ScrollBehavior): void {
    if (!this.sections.has(id)) return;
    this.mark(id);
    this.scrollTo(id, scroll);
  }

  private mark(id: string): void {
    if (this.current === id) return;
    this.current = id;
    for (const [sid, s] of this.sections) {
      const on = sid === id;
      setClass(s.sec, 'is-current', on);
      setClass(s.tab, 'is-active', on);
      setAttr(s.tab, 'aria-selected', String(on));
      setAttr(s.tab, 'tabindex', on ? '0' : '-1');
    }
    this.queueWire();
  }

  private scrollTo(id: string, behavior: ScrollBehavior): void {
    const s = this.sections.get(id);
    if (!s) return;
    if (s.sec.classList.contains('is-folded')) this.fold(id);
    const top = s.sec.getBoundingClientRect().top - this.pages.getBoundingClientRect().top + this.pages.scrollTop - 12;
    this.spyMuted = performance.now() + 700;
    this.pages.scrollTo({ top, behavior: document.documentElement.getAttribute('data-motion') === 'reduce' ? 'auto' : behavior });
  }

  private fold(id: string): void {
    const s = this.sections.get(id);
    if (!s) return;
    const folded = !s.sec.classList.contains('is-folded');
    setClass(s.sec, 'is-folded', folded);
    setHidden(s.body, folded);
    setAttr(q(s.sec, '.fsh-settings-sechead'), 'aria-expanded', String(!folded));
    this.queueWire();
    this.queueSpy();
  }

  private queueSpy(): void {
    if (this.spyRaf) return;
    this.spyRaf = requestAnimationFrame(() => {
      this.spyRaf = 0;
      const pages = this.pages;
      if (!pages.clientHeight || performance.now() < this.spyMuted) return;
      const edge = pages.getBoundingClientRect().top + 24;
      const list = (Array.from(pages.children) as HTMLElement[]).filter((n) => !n.hidden);
      let best = '', bestD = Infinity;
      if (pages.scrollHeight > pages.clientHeight + 4 && pages.scrollTop + pages.clientHeight >= pages.scrollHeight - 2) best = list[list.length - 1]?.dataset.section ?? '';
      else for (const sec of list) {
        const top = sec.getBoundingClientRect().top, d = top <= edge ? edge - top : top - edge + 100000;
        if (d < bestD) { bestD = d; best = sec.dataset.section ?? ''; }
      }
      if (best) this.mark(best);
    });
  }

  private queueWire(): void {
    if (this.wireRaf) return;
    this.wireRaf = requestAnimationFrame(() => { this.wireRaf = 0; this.drawWire(); });
  }

  private drawWire(): void {
    if (!this.openNow) return;
    const F = this.frame.getBoundingClientRect();
    const tab = this.sections.get(this.current)?.tab;
    if (tab?.hidden && this.wireD) { this.wireD = ''; this.shade.removeAttribute('d'); this.line.removeAttribute('d'); }
    if (!F.width || !tab || tab.hidden) return;
    const N = this.nav.getBoundingClientRect();
    let T = tab.getBoundingClientRect();
    if (T.top < N.top || T.bottom > N.bottom) {
      this.nav.scrollTop += T.top < N.top ? T.top - N.top - 6 : T.bottom - N.bottom + 6;
      T = tab.getBoundingClientRect();
    }
    const R = this.rail.getBoundingClientRect(), H = this.head.getBoundingClientRect();
    const portY = Math.round(H.bottom - F.top), sx = Math.round(T.right - F.left), ty = Math.round(T.top - F.top + T.height / 2);
    const rr = R.right - F.left, trunk = Math.round(rr - rr * 0.45), dy = portY - ty, r = 10, dir = dy > 0 ? 1 : -1;
    const d = Math.abs(dy) < 2 * r
      ? `M ${sx} ${ty} H ${trunk} V ${portY} H -7`
      : `M ${sx} ${ty} H ${trunk - r} a ${r} ${r} 0 0 ${dir > 0 ? 1 : 0} ${r} ${dir * r} V ${portY - dir * r} a ${r} ${r} 0 0 ${dir > 0 ? 0 : 1} ${r} ${dir * r} H -7`;
    if (d !== this.wireD) { this.wireD = d; this.shade.setAttribute('d', d); this.line.setAttribute('d', d); }
    if (portY !== this.portY) { this.portY = portY; this.port.style.transform = `translateY(${portY}px)`; }
  }
}

const FILE_NAME = 'formshot-preferences.json';
const baseName = (p: string): string => p.split(/[\\/]/).pop() ?? p;

async function tauriInvoke<T>(cmd: string, args: Record<string, unknown>): Promise<T> {
  const { invoke } = await import('@tauri-apps/api/core');
  return invoke<T>(cmd, args);
}

function download(name: string, text: string): void {
  const url = URL.createObjectURL(new Blob([text], { type: 'application/json' }));
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  a.hidden = true;
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function browserFile(): Promise<File | null> {
  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = '.json,application/json';
    input.hidden = true;
    let done = false;
    const finish = (f: File | null): void => { if (done) return; done = true; input.remove(); resolve(f); };
    input.addEventListener('change', () => finish(input.files?.[0] ?? null));
    input.addEventListener('cancel', () => finish(null));
    document.body.appendChild(input);
    input.click();
  });
}

const filters = (): Array<Record<string, unknown>> => [{ name: t('FormShot preferences'), extensions: ['json'] }];

async function saveText(text: string): Promise<string | null> {
  if (inTauri()) {
    let path: string | null | undefined;
    try {
      path = await tauriInvoke<string | null>('plugin:dialog|save', { options: { title: t('Export Preferences'), defaultPath: FILE_NAME, filters: filters() } });
    } catch {
      path = undefined;
    }
    if (path === null) return null;
    if (typeof path === 'string') {
      await api.cmd('prefs.write_file', { path, text });
      return baseName(path);
    }
  }
  download(FILE_NAME, text);
  return FILE_NAME;
}

async function openText(): Promise<{ name: string; text: string } | null> {
  if (inTauri()) {
    let path: string | string[] | null | undefined;
    try {
      path = await tauriInvoke<string | string[] | null>('plugin:dialog|open', { options: { multiple: false, directory: false, title: t('Import Preferences'), filters: filters() } });
    } catch {
      path = undefined;
    }
    if (path === null) return null;
    const one = Array.isArray(path) ? path[0] : path;
    if (typeof one === 'string') {
      const r = await api.cmd<{ text?: unknown }>('prefs.read_file', { path: one });
      return { name: baseName(one), text: typeof r?.text === 'string' ? r.text : '' };
    }
  }
  const file = await browserFile();
  if (!file) return null;
  if (file.size > FILE_LIMIT) throw new Error(t('The file is larger than a preferences file can be.'));
  return { name: file.name, text: await file.text() };
}

const errorText = (err: unknown): string => (err instanceof Error ? err.message : String(err));

function exportDialog(version: string): void {
  const d = new Dialog('Export Preferences');
  const p = el('<p class="fsh-settings-filenote"></p>');
  setText(p, t('Saves every preference in this window to one file, to keep or to take to another computer. Keyboard shortcuts are not in it: export them from the Keyboard Shortcuts page. The render device stays with this computer.'));
  d.body.appendChild(p);
  d.action('Cancel', () => d.close());
  d.action('Export...', async () => {
    const doc = { format: EXPORT_FORMAT, version: EXPORT_VERSION, app: 'FormShot', appVersion: version, exported: new Date().toISOString(), values: exportValues() };
    try {
      const name = await saveText(`${JSON.stringify(doc, null, 2)}\n`);
      if (name === null) return;
      d.close();
      toast(t('Preferences exported to {name}', { name }));
    } catch (err) {
      toast(t('Could not export the preferences: {error}', { error: errorText(err) }), 'error');
    }
  }, 'primary');
  d.open();
}

const SKIP_TEXT: Record<SkipReason, string> = {
  unknown: 'Not a preference of this FormShot',
  machine: 'Kept per computer',
  off: 'Not available here',
  invalid: 'Not a value this preference takes',
};

function parsePrefs(text: string): Record<string, unknown> {
  let doc: unknown;
  try { doc = JSON.parse(text); } catch { throw new Error(t('This file is not a FormShot preferences file.')); }
  const o = doc && typeof doc === 'object' && !Array.isArray(doc) ? doc as Record<string, unknown> : null;
  const values = o?.values;
  if (!o || o.format !== EXPORT_FORMAT || !values || typeof values !== 'object' || Array.isArray(values)) throw new Error(t('This file is not a FormShot preferences file.'));
  if (typeof o.version !== 'number' || !Number.isInteger(o.version) || o.version < 1) throw new Error(t('This file is not a FormShot preferences file.'));
  if (o.version > EXPORT_VERSION) throw new Error(t('This file comes from a newer FormShot (format {version}).', { version: o.version }));
  return values as Record<string, unknown>;
}

function importDialog(after: () => void): void {
  const d = new Dialog('Import Preferences');
  const intro = el('<p class="fsh-settings-filenote"></p>');
  setText(intro, t('Applies the preferences in a file exported from FormShot. Preferences this FormShot does not know, or values it cannot use, are skipped and listed here. Keyboard shortcuts are imported from the Keyboard Shortcuts page.'));
  const report = el('<div class="fsh-settings-report" role="status"><p class="fsh-settings-report-head"></p><ul class="fsh-settings-report-list" data-no-i18n></ul></div>');
  const head = q(report, '.fsh-settings-report-head');
  const list = q(report, '.fsh-settings-report-list');
  d.body.append(intro, report);
  let pending: ApplyReport['language'] = null;
  const fill = (n: HTMLElement, s: ApplyReport['skipped'][number]): void => {
    setText(q(n, '.fsh-settings-report-key'), s.key);
    setText(q(n, '.fsh-settings-report-why'), t(SKIP_TEXT[s.reason]));
  };
  const show = (text: string, skipped: ApplyReport['skipped']): void => {
    setText(head, text);
    patchList(list, skipped, {
      key: (s) => s.key,
      create: (s) => { const n = el('<li><code class="fsh-settings-report-key"></code><span class="fsh-settings-report-why"></span></li>'); fill(n, s); return n; },
      update: fill,
    });
  };
  show(t('No file read yet.'), []);
  d.onClose = () => { pending?.(); };
  d.action('Close', () => d.close());
  d.action('Choose File...', async () => {
    try {
      const file = await openText();
      if (!file) return;
      const r = await applyValues(parsePrefs(file.text));
      pending = r.language;
      after();
      const parts = [t('{name}: applied {n} preferences.', { name: file.name, n: r.applied.length })];
      if (pending) parts.push(t('FormShot reloads in the new language when you close this.'));
      if (r.skipped.length) parts.push(t('Skipped {n}:', { n: r.skipped.length }));
      show(parts.join(' '), r.skipped);
    } catch (err) {
      show(errorText(err), []);
    }
  }, 'primary');
  d.open();
}

export function mount(ctx: ModuleContext): void {
  const win = new SettingsWindow(ctx);
  onSettingChange((id, value) => {
    ctx.events.emit({ type: 'ui.settings.changed', id, value });
    win.refresh();
  });
  registerCommands([
    {
      id: 'app.settings', label: 'Preferences...', group: 'App', icon: 'settings', keys: ['Mod+,'], allowInField: true,
      description: 'Open the preferences: theme, language, shortcuts, rendering and agents.',
      run: (args) => { if (win.isOpen && !args?.page) win.close(); else win.open(typeof args?.page === 'string' ? args.page : undefined); },
    },
    { id: 'app.shortcuts', label: 'Keyboard Shortcuts...', group: 'App', description: 'Show and change the keyboard shortcuts.', run: () => win.open('keyboard') },
    {
      id: 'settings.get', label: 'Read a Preference', group: 'App', palette: false,
      run: (args) => (typeof args?.key === 'string' ? readSetting(args.key) : allSettings()),
    },
    {
      id: 'settings.set', label: 'Change a Preference', group: 'App', palette: false,
      run: (args) => (typeof args?.key === 'string' ? writeSetting(args.key, args.value) : undefined),
    },
    {
      id: 'settings.list', label: 'List the Preferences', group: 'App', palette: false,
      description: 'Every preference in the table: id, page, group, label, help, type, default, current value and where it is kept.',
      run: () => tableRows(),
    },
    {
      id: 'settings.export', label: 'Export Preferences...', group: 'App', icon: 'export',
      description: 'Saves every preference in this window to one file, to keep or to take to another computer.',
      run: () => exportDialog(ctx.version),
    },
    {
      id: 'settings.import', label: 'Import Preferences...', group: 'App', icon: 'import',
      description: 'Reads a preferences file and applies every setting in it that this FormShot knows.',
      run: () => importDialog(() => win.refresh()),
    },
  ]);
  ctx.onReady(() => { void loadRemote().catch(() => undefined); });
}
