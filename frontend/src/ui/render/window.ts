import { el, q, setAttr, setHidden, setStyleVar, setText } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { mountTransport } from './transport';

export type Tab = 'settings' | 'queue';

const PLACE_KEY = 'formshot.render.window';

interface Place { x: number; y: number }

function readPlace(): Place | null {
  try {
    const v = JSON.parse(sessionStorage.getItem(PLACE_KEY) ?? 'null') as Place | null;
    return v && Number.isFinite(v.x) && Number.isFinite(v.y) ? v : null;
  } catch {
    return null;
  }
}

export class RenderWindow {
  readonly root: HTMLElement;
  readonly settings: HTMLElement;
  readonly queue: HTMLElement;
  readonly foot: HTMLElement;
  private readonly tabs = new Map<Tab, HTMLButtonElement>();
  private readonly panels = new Map<Tab, HTMLElement>();
  private readonly listeners = new Set<(open: boolean) => void>();
  private readonly tabListeners = new Set<(tab: Tab) => void>();
  private place: Place | null = readPlace();
  private before: Element | null = null;
  tab: Tab = 'settings';

  constructor() {
    this.root = el(`<section class="fsh-render-win" role="dialog" aria-modal="false" aria-labelledby="fsh-render-title" hidden>
<header class="fsh-render-head">
<h2 class="fsh-render-title" id="fsh-render-title">Final Render</h2>
<div class="fsh-render-tabs" role="tablist" aria-label="Final Render">
<button type="button" class="fsh-render-tab" role="tab" id="fsh-render-tab-settings" aria-controls="fsh-render-panel-settings" data-tab="settings">Output Settings</button>
<button type="button" class="fsh-render-tab" role="tab" id="fsh-render-tab-queue" aria-controls="fsh-render-panel-queue" data-tab="queue"><span>Render Queue</span><span class="fsh-render-count fsh-tabular" data-no-i18n></span></button>
</div>
<button type="button" class="fsh-icon-btn fsh-render-x" aria-label="Close" title="Close">${icon('close', 16)}</button>
</header>
<div class="fsh-render-panels">
<div class="fsh-render-panel fsh-render-scroll" role="tabpanel" id="fsh-render-panel-settings" aria-labelledby="fsh-render-tab-settings" data-panel="settings"></div>
<div class="fsh-render-panel" role="tabpanel" id="fsh-render-panel-queue" aria-labelledby="fsh-render-tab-queue" data-panel="queue" hidden></div>
</div>
<footer class="fsh-render-foot"></footer>
</section>`);
    this.settings = q(this.root, '[data-panel="settings"]');
    this.queue = q(this.root, '[data-panel="queue"]');
    this.foot = q(this.root, '.fsh-render-foot');
    this.panels.set('settings', this.settings);
    this.panels.set('queue', this.queue);
    for (const b of this.root.querySelectorAll<HTMLButtonElement>('[role="tab"]')) {
      const tab = b.dataset.tab as Tab;
      this.tabs.set(tab, b);
      b.addEventListener('click', () => this.show(tab));
      b.addEventListener('keydown', (e) => {
        if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
        e.preventDefault();
        const next: Tab = tab === 'settings' ? 'queue' : 'settings';
        this.show(next);
        this.tabs.get(next)?.focus();
      });
    }
    q(this.root, '.fsh-render-x').addEventListener('click', () => this.close());
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && !e.defaultPrevented) { e.stopPropagation(); this.close(); }
    });
    this.drag(q(this.root, '.fsh-render-head'));
    this.paintTabs();
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.root);
    void import('../movie/index').then((m) => m.mountMovie(this));
    window.addEventListener('resize', () => { if (!this.root.hidden) this.applyPlace(); });
    mountTransport(this);
    void import('../farm/section').then((m) => m.mountFarmSection(this));
  }

  get isOpen(): boolean { return !this.root.hidden; }

  onOpen(fn: (open: boolean) => void): void { this.listeners.add(fn); }
  onTab(fn: (tab: Tab) => void): void { this.tabListeners.add(fn); }

  open(tab?: Tab): void {
    if (tab) this.show(tab);
    if (this.isOpen) { this.focusTab(); return; }
    this.before = document.activeElement;
    this.applyPlace();
    setHidden(this.root, false);
    for (const fn of this.listeners) fn(true);
    this.focusTab();
  }

  close(): void {
    if (!this.isOpen) return;
    setHidden(this.root, true);
    for (const fn of this.listeners) fn(false);
    if (this.before instanceof HTMLElement && this.before.isConnected) this.before.focus();
    this.before = null;
  }

  toggle(tab?: Tab): void {
    if (this.isOpen && (!tab || tab === this.tab)) this.close();
    else this.open(tab);
  }

  show(tab: Tab): void {
    if (this.tab === tab) return;
    this.tab = tab;
    this.paintTabs();
    for (const fn of this.tabListeners) fn(tab);
  }

  setCount(text: string): void { setText(q(this.root, '.fsh-render-count'), text); }

  private focusTab(): void { this.tabs.get(this.tab)?.focus(); }

  private paintTabs(): void {
    for (const [tab, b] of this.tabs) {
      const on = tab === this.tab;
      setAttr(b, 'aria-selected', on ? 'true' : 'false');
      setAttr(b, 'tabindex', on ? '0' : '-1');
      setHidden(this.panels.get(tab) as HTMLElement, !on);
    }
  }

  private applyPlace(): void {
    const w = this.root.offsetWidth || 760, h = this.root.offsetHeight || 640;
    const maxX = Math.max(8, window.innerWidth - w - 8), maxY = Math.max(8, window.innerHeight - h - 8);
    const p = this.place ?? { x: Math.round((window.innerWidth - Math.min(w, window.innerWidth)) / 2), y: Math.max(56, Math.round((window.innerHeight - h) / 2)) };
    setStyleVar(this.root, '--fsh-render-x', `${Math.min(maxX, Math.max(8, p.x))}px`);
    setStyleVar(this.root, '--fsh-render-y', `${Math.min(maxY, Math.max(8, p.y))}px`);
  }

  private drag(handle: HTMLElement): void {
    handle.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 || (e.target as HTMLElement).closest('button, input, select')) return;
      const r = this.root.getBoundingClientRect();
      const dx = e.clientX - r.left, dy = e.clientY - r.top;
      handle.setPointerCapture(e.pointerId);
      const move = (ev: PointerEvent): void => {
        this.place = { x: Math.round(ev.clientX - dx), y: Math.round(ev.clientY - dy) };
        this.applyPlace();
      };
      const up = (): void => {
        handle.removeEventListener('pointermove', move);
        handle.removeEventListener('pointerup', up);
        handle.removeEventListener('pointercancel', up);
        try { sessionStorage.setItem(PLACE_KEY, JSON.stringify(this.place)); } catch { return; }
      };
      handle.addEventListener('pointermove', move);
      handle.addEventListener('pointerup', up);
      handle.addEventListener('pointercancel', up);
    });
  }
}
