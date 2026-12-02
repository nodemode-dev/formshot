import '../styles/settings.css';
import type { ModuleContext } from './app-shell';
import { el, q, setAttr, setClass, setHidden, setText } from './dom';
import { icon } from './icons';
import { onRegistryChange, registerCommands, settingsPages, type SettingsPageSpec } from './registry';
import { onTheme, onMotion } from './themes';
import { t } from '../i18n';
import { PAGES, RAIL_KEY, allSettings, buildPage, loadRemote, onSettingChange, pageIcon, readSetting, writeSetting, type BlockEnv, type PageId, type Row } from './settings-pages';

interface Section {
  id: string;
  order: number;
  tab: HTMLButtonElement;
  sec: HTMLElement;
  body: HTMLElement;
  row?: Row;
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

  constructor(private readonly ctx: ModuleContext) {
    this.env = {
      ctx,
      sync: () => this.queueSync(),
      onClose: (fn) => { this.closers.add(fn); },
      isOpen: () => this.openNow,
    };
    this.scrim = el(`<div class="fsh-settings-scrim" hidden><div class="fsh-settings" role="dialog" aria-modal="true">
<header class="fsh-settings-head"><span class="fsh-settings-headicon">${icon('settings', 16)}</span><h2 class="fsh-settings-title"></h2><button type="button" class="fsh-icon-btn fsh-settings-x" data-a="close">${icon('close', 16)}</button></header>
<div class="fsh-settings-pages"></div>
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
      const tabs = Array.from(this.nav.children) as HTMLElement[];
      const at = tabs.findIndex((b) => b.dataset.section === this.current);
      const next = e.key === 'Home' ? tabs[0] : e.key === 'End' ? tabs[tabs.length - 1] : tabs[(at + (e.key === 'ArrowDown' ? 1 : tabs.length - 1)) % tabs.length];
      if (!next?.dataset.section) return;
      this.show(next.dataset.section, 'smooth');
      next.focus();
    });
    this.pages.addEventListener('scroll', () => this.queueSpy(), { passive: true });
    new ResizeObserver(() => this.queueWire()).observe(this.frame);
    window.addEventListener('resize', () => this.queueWire());
    onTheme(() => this.queueSync());
    onMotion(() => this.queueSync());
    onRegistryChange('settings', () => this.place());
    onRegistryChange('commands', () => this.queueSync());
    onRegistryChange('state', () => this.queueSync());
  }

  private onKey(e: KeyboardEvent): void {
    const mod = e.metaKey || e.ctrlKey;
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
    const sec = el(`<section class="fsh-settings-sec" role="tabpanel"><button class="fsh-settings-sechead" type="button" aria-expanded="true"><span class="fsh-settings-secicon">${pageIcon(iconName, 16)}</span><span class="fsh-settings-seclabel"></span><span class="fsh-settings-chev">${icon('chevronDown', 16)}</span></button><div class="fsh-settings-secbody"></div></section>`);
    sec.dataset.section = id;
    sec.setAttribute('aria-labelledby', tab.id);
    setText(q(sec, '.fsh-settings-seclabel'), t(title));
    q(sec, '.fsh-settings-sechead').addEventListener('click', () => this.fold(id));
    const body = q(sec, '.fsh-settings-secbody');
    const section: Section = { id, order, tab, sec, body, mounted: false };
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
    const back = this.before;
    this.before = null;
    if (back instanceof HTMLElement && back.isConnected) back.focus({ preventScroll: true });
  }

  get isOpen(): boolean { return this.openNow; }

  private queueSync(): void {
    if (!this.openNow || this.syncRaf) return;
    this.syncRaf = requestAnimationFrame(() => { this.syncRaf = 0; this.sync(); });
  }

  private sync(): void {
    for (const s of this.sections.values()) s.row?.sync();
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
      const list = Array.from(pages.children) as HTMLElement[];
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
    if (!F.width || !tab) return;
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

export function mount(ctx: ModuleContext): void {
  const win = new SettingsWindow(ctx);
  onSettingChange((id, value) => ctx.events.emit({ type: 'ui.settings.changed', id, value }));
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
  ]);
  ctx.onReady(() => { void loadRemote().catch(() => undefined); });
}
