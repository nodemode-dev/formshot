import { el, escapeHtml, patchList, q, setAttr, setDisabled, setStyleVar, setText, setTitle, setHidden } from '../shell/dom';
import { icon } from '../shell/icons';
import { t } from '../i18n';
import {
  DEVICES_COMMAND, parseDevices, parseEngineView, QUALITIES, SET_DEVICE_COMMAND, STATUS_COMMAND, VIEWPORT_COMMAND,
  type DeviceList, type EngineView, type Quality, type RenderDevice,
} from '../engine/devices';
import { checkNote } from '../engine/gpu/selfcheck';
import type { Workspace } from './context';
import { barFloor, fitCap, fitMore, FIT_PILL, watchFit } from './menu-fit';

export interface Drawing { device: string; backend: string; label: string; note: string }

export interface RegionHooks { state(): { checked: boolean; enabled: boolean; note: string }; toggle(): void }

const QUALITY_LABEL: Record<Quality, string> = { smooth: 'Smooth', balanced: 'Balanced', sharp: 'Sharp' };
const QUALITY_NOTE: Record<Quality, string> = { smooth: 'Fluid while moving', balanced: 'Between the two', sharp: 'More detail while moving' };

const row = (role: string, attr: string, label: string, note = ''): string => `<button class="fsh-ws-menu-item" type="button" role="${role}" ${attr} aria-checked="false">
<span class="fsh-ws-menu-check">${icon('check', 14)}</span><span class="fsh-ws-menu-text"><span class="fsh-ws-menu-label-text">${escapeHtml(label)}</span><span class="fsh-ws-menu-note">${escapeHtml(note)}</span></span></button>`;

export class DeviceMenu {
  readonly menu: HTMLElement;
  private readonly scroller: HTMLElement;
  private list: DeviceList = { devices: [], current: '', active: '' };
  private view: EngineView | null = null;
  private reply = '';
  private pending = '';
  private loading: Promise<void> | null = null;
  private readonly devicesEl: HTMLElement;
  private readonly fns = new Set<() => void>();

  constructor(private readonly ws: Workspace, overlayRoot: HTMLElement, private readonly button: HTMLButtonElement, private readonly drawing: () => Drawing, private readonly region: RegionHooks) {
    this.menu = el(`<div class="fsh-ws-menu fsh-ws-devmenu fsh-fit" role="menu" aria-label="${escapeHtml(t('Device and Quality'))}" hidden><div class="fsh-fit-list" role="none">
<div class="fsh-ws-devmenu-head" role="presentation"><span class="fsh-ws-devmenu-now" data-no-i18n></span><span class="fsh-ws-devmenu-note fsh-selectable" data-no-i18n></span></div>
<div class="fsh-ws-menu-heading" role="presentation">${escapeHtml(t('Render device'))}</div>
<div class="fsh-ws-devmenu-devices" role="group"></div>
<div class="fsh-ws-menu-sep" role="separator"></div>
<div class="fsh-ws-menu-heading" role="presentation">${escapeHtml(t('Viewport quality'))}</div>
${QUALITIES.map((qn) => row('menuitemradio', `data-quality="${qn}"`, t(QUALITY_LABEL[qn]), t(QUALITY_NOTE[qn]))).join('')}
${row('menuitemcheckbox', 'data-item="adaptive"', t('Adaptive sampling'), t('Stops where the picture is clean'))}
<div class="fsh-ws-menu-sep" role="separator"></div>
${row('menuitemcheckbox', 'data-item="region"', t('Render Region'))}
<div class="fsh-ws-menu-sep" role="separator"></div>
<button class="fsh-ws-menu-item" type="button" role="menuitem" data-item="prefs" data-cmd="app.settings" data-cmd-args='{"page":"rendering"}'><span class="fsh-ws-menu-check"></span><span class="fsh-ws-menu-text"><span>${escapeHtml(t('Rendering Preferences...'))}</span><span class="fsh-ws-menu-note">${escapeHtml(t('Saved choices for this computer'))}</span></span></button>
</div>${FIT_PILL}</div>`);
    this.scroller = q(this.menu, '.fsh-fit-list');
    watchFit(this.menu, this.scroller);
    overlayRoot.appendChild(this.menu);
    this.devicesEl = q(this.menu, '.fsh-ws-devmenu-devices');
    button.addEventListener('click', () => (this.menu.hidden ? this.open() : this.close()));
    this.menu.addEventListener('click', (e) => {
      const item = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-ws-menu-item');
      if (!item || item.disabled) return;
      if (item.dataset.device) void this.choose(item.dataset.device);
      else if (item.dataset.quality) void this.viewport({ quality: item.dataset.quality });
      else if (item.dataset.item === 'adaptive') void this.viewport({ adaptive: !(this.view?.adaptive ?? false) });
      else if (item.dataset.item === 'region') { this.close(); this.region.toggle(); return; }
      else if (item.dataset.item === 'prefs') { this.close(); return; }
      for (const fn of this.fns) fn();
    });
    this.menu.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); this.close(); button.focus(); return; }
      if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp' && e.key !== 'Home' && e.key !== 'End') return;
      e.preventDefault();
      e.stopPropagation();
      const items = [...this.menu.querySelectorAll<HTMLButtonElement>('.fsh-ws-menu-item')].filter((r) => !r.disabled);
      if (e.key === 'Home' || e.key === 'End') { items[e.key === 'Home' ? 0 : items.length - 1]?.focus(); return; }
      const i = items.indexOf(document.activeElement as HTMLButtonElement);
      items[(i + (e.key === 'ArrowDown' ? 1 : items.length - 1)) % items.length]?.focus();
    });
    window.addEventListener('resize', () => { if (!this.menu.hidden) this.place(); });
    document.addEventListener('pointerdown', (e) => {
      const n = e.target as Node;
      if (!this.menu.contains(n) && !button.contains(n)) this.close();
    }, true);
    window.addEventListener('blur', () => this.close());
  }

  onItem(fn: () => void): void { this.fns.add(fn); }

  get isOpen(): boolean { return !this.menu.hidden; }

  refresh(): Promise<void> {
    if (this.loading) return this.loading;
    const c = this.ws.client;
    if (!c.has(DEVICES_COMMAND) && !c.has(STATUS_COMMAND)) { this.paint(); return Promise.resolve(); }
    this.loading = Promise.all([
      c.has(DEVICES_COMMAND) ? c.dispatch(DEVICES_COMMAND, {}).then((r) => { this.list = parseDevices(r); }, () => undefined) : null,
      c.has(STATUS_COMMAND) ? c.dispatch(STATUS_COMMAND, {}).then((r) => { this.view = parseEngineView(r); }, () => undefined) : null,
    ]).then(() => { this.loading = null; this.paint(); });
    return this.loading;
  }

  private place(instant = false): void {
    const r = this.button.getBoundingClientRect();
    const top = Math.max(barFloor(), Math.round(r.bottom + 6));
    fitCap(this.menu, top);
    setStyleVar(this.menu, '--fsh-ws-menu-x', `${Math.round(r.right)}px`);
    setStyleVar(this.menu, '--fsh-ws-menu-y', `${top}px`);
    if (instant) this.scroller.scrollTop = 0;
    fitMore(this.menu, this.scroller, instant);
  }

  open(): void {
    this.paint();
    void this.refresh();
    setHidden(this.menu, false);
    this.place(true);
    setAttr(this.button, 'aria-expanded', 'true');
    const first = this.menu.querySelector<HTMLButtonElement>('.fsh-ws-menu-item[aria-checked="true"]:not(:disabled)') ?? this.menu.querySelector<HTMLButtonElement>('.fsh-ws-menu-item:not(:disabled)');
    first?.focus();
  }

  close(): void {
    if (this.menu.hidden) return;
    setHidden(this.menu, true);
    setAttr(this.button, 'aria-expanded', 'false');
  }

  deviceName(id: string): string {
    return this.list.devices.find((d) => d.id === id)?.name ?? id;
  }

  summary(): string {
    const d = this.drawing();
    const name = d.device ? this.deviceName(d.device) : '';
    return [name, d.backend && !name.includes(d.backend) ? d.backend : '', t(d.label)].filter(Boolean).join(' · ');
  }

  paint(): void {
    const d = this.drawing();
    const now = this.summary();
    setText(q(this.menu, '.fsh-ws-devmenu-now'), now ? t('Drawing: {device}', { device: now }) : t('Waiting for the engine'));
    const note = this.pending ? t('Switching to {device}...', { device: this.deviceName(this.pending) }) : this.reply || d.note || this.view?.note || checkNote();
    setText(q(this.menu, '.fsh-ws-devmenu-note'), note);
    const canDevice = this.ws.canRun(SET_DEVICE_COMMAND);
    const selected = this.view?.selected || this.list.current;
    const update = (n: HTMLElement, dev: RenderDevice): void => {
      const b = n as HTMLButtonElement;
      setText(q(b, '.fsh-ws-menu-label-text'), dev.name);
      const bits = [dev.kind === 'cpu' ? t('Processor') : dev.backend, dev.rayQuery ? t('ray queries') : ''].filter(Boolean).join(' · ');
      const sub = dev.available ? bits : dev.reason || t('Not available');
      setText(q(b, '.fsh-ws-menu-note'), sub);
      setTitle(b, dev.available ? '' : sub);
      setAttr(b, 'aria-checked', dev.id === selected ? 'true' : 'false');
      setDisabled(b, !canDevice || !dev.available || this.pending !== '');
    };
    patchList<RenderDevice>(this.devicesEl, this.list.devices, {
      key: (dev) => dev.id,
      create: (dev) => { const n = el(row('menuitemradio', `data-device="${escapeHtml(dev.id)}" data-no-i18n`, dev.name)); update(n, dev); return n; },
      update,
    });
    const canView = this.ws.canRun(VIEWPORT_COMMAND);
    const why = canView ? '' : this.ws.why(VIEWPORT_COMMAND);
    for (const qn of QUALITIES) {
      const b = q<HTMLButtonElement>(this.menu, `[data-quality="${qn}"]`);
      setAttr(b, 'aria-checked', this.view?.quality === qn ? 'true' : 'false');
      setDisabled(b, !canView);
      setTitle(b, why);
    }
    const ad = q<HTMLButtonElement>(this.menu, '[data-item="adaptive"]');
    setAttr(ad, 'aria-checked', this.view?.adaptive === true ? 'true' : 'false');
    setDisabled(ad, !canView);
    setTitle(ad, why);
    const rg = q<HTMLButtonElement>(this.menu, '[data-item="region"]');
    const rs = this.region.state();
    setAttr(rg, 'aria-checked', rs.checked ? 'true' : 'false');
    setDisabled(rg, !rs.enabled);
    setText(q(rg, '.fsh-ws-menu-note'), rs.note);
    setTitle(rg, rs.enabled ? '' : rs.note);
  }

  private async choose(id: string): Promise<void> {
    if (id === this.list.current && !this.reply && this.drawing().backend !== 'WebGPU') return;
    this.pending = id;
    this.reply = '';
    this.paint();
    try {
      const r = await this.ws.client.dispatch<Record<string, unknown>>(SET_DEVICE_COMMAND, { id });
      const o = r && typeof r === 'object' && r.result && typeof r.result === 'object' ? r.result as Record<string, unknown> : r ?? {};
      this.reply = typeof o.note === 'string' ? o.note : '';
    } catch (err) {
      this.reply = err instanceof Error ? err.message : String(err);
    }
    this.pending = '';
    await this.refresh();
  }

  private async viewport(args: Record<string, unknown>): Promise<void> {
    try {
      this.view = parseEngineView(await this.ws.client.dispatch(VIEWPORT_COMMAND, args));
    } catch (err) {
      this.reply = err instanceof Error ? err.message : String(err);
    }
    this.paint();
  }
}
