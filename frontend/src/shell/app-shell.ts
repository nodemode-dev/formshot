import { api, type Api } from './api';
import { byId, setAttr, setClass, setHidden, setStyleVar, setText, textFieldFocused, type Disposer } from './dom';
import { events, type Events } from './events';
import { icon, iconEl } from './icons';
import { toast } from './toast';
import {
  commandForCombo, comboOf, getPanel, onRegistryChange, panels, registerCommand, registry, runCommand,
  type PanelSlot, type PanelSpec, type Registry,
} from './registry';
import { t } from '../i18n';
import { VERSION } from '../version';

export type Region = 'library' | 'inspector';

export interface Slots {
  app: HTMLElement;
  topbar: HTMLElement;
  brand: HTMLElement;
  menubar: HTMLElement;
  topbarStart: HTMLElement;
  topbarEnd: HTMLElement;
  library: HTMLElement;
  viewport: HTMLElement;
  inspector: HTMLElement;
  inspectorPage: HTMLElement;
  rail: HTMLElement;
  status: HTMLElement;
  dock: HTMLElement;
  home: HTMLElement;
  overlayRoot: HTMLElement;
}

export interface ShellControls {
  panelHost(id: string): HTMLElement | null;
  setPanelVisible(id: string, visible: boolean): void;
  isOpen(region: Region): boolean;
  setOpen(region: Region, open: boolean): void;
  toggle(region: Region): void;
  width(region: Region): number;
  setWidth(region: Region, px: number): void;
  onLayout(fn: () => void): Disposer;
}

export interface ModuleContext {
  readonly version: string;
  readonly slots: Slots;
  readonly shell: ShellControls;
  readonly registry: Registry;
  readonly api: Api;
  readonly events: Events;
  readonly t: typeof t;
  readonly icon: typeof icon;
  readonly iconEl: typeof iconEl;
  readonly toast: typeof toast;
  onReady(fn: () => void): void;
}

export interface ShellModule {
  id: string;
  mount: (ctx: ModuleContext) => void | Promise<void>;
}

const LAYOUT_KEY = 'formshot.layout';
const LIMITS: Record<Region, { min: number; max: number; fallback: number; attr: string; prop: string; key: 'libraryW' | 'inspectorW' }> = {
  library: { min: 220, max: 480, fallback: 280, attr: 'data-fsh-library', prop: '--fsh-library-open-w', key: 'libraryW' },
  inspector: { min: 260, max: 520, fallback: 320, attr: 'data-fsh-inspector', prop: '--fsh-inspector-open-w', key: 'inspectorW' },
};
const MOUNT_GRACE_MS = 2500;

interface Layout { library?: boolean; inspector?: boolean; libraryW?: number; inspectorW?: number }

function readLayout(): Layout {
  try {
    const raw = JSON.parse(localStorage.getItem(LAYOUT_KEY) ?? 'null');
    return raw && typeof raw === 'object' ? raw as Layout : {};
  } catch {
    return {};
  }
}

function writeLayout(patch: Layout): void {
  try { localStorage.setItem(LAYOUT_KEY, JSON.stringify({ ...readLayout(), ...patch })); } catch { return; }
}

export class Shell {
  readonly slots: Slots;
  readonly controls: ShellControls;
  private readonly hosts = new Map<string, { host: HTMLElement; spec: PanelSpec; off: Disposer | undefined }>();
  private readonly layoutListeners = new Set<() => void>();
  private readonly ready: Array<() => void> = [];

  constructor() {
    this.slots = {
      app: byId('fsh-app'),
      topbar: byId('fsh-topbar'),
      brand: byId('fsh-brand'),
      menubar: byId('fsh-menubar'),
      topbarStart: byId('fsh-topbar-start'),
      topbarEnd: byId('fsh-topbar-end'),
      library: byId('fsh-library'),
      viewport: byId('fsh-viewport'),
      inspector: byId('fsh-inspector'),
      inspectorPage: byId('fsh-inspector-page'),
      rail: byId('fsh-rail'),
      status: byId('fsh-status'),
      dock: byId('fsh-dock'),
      home: byId('fsh-home'),
      overlayRoot: byId('overlay-root'),
    };
    this.controls = {
      panelHost: (id) => this.hosts.get(id)?.host ?? null,
      setPanelVisible: (id, visible) => { const h = this.hosts.get(id); if (h) setHidden(h.host, !visible); },
      isOpen: (region) => document.documentElement.getAttribute(LIMITS[region].attr) !== 'closed',
      setOpen: (region, open) => this.setOpen(region, open),
      toggle: (region) => this.setOpen(region, !this.controls.isOpen(region)),
      width: (region) => this.width(region),
      setWidth: (region, px) => this.setWidth(region, px),
      onLayout: (fn) => { this.layoutListeners.add(fn); return () => { this.layoutListeners.delete(fn); }; },
    };
    setText(byId('fsh-version'), `v${VERSION}`);
    this.registerOwnCommands();
    onRegistryChange('panels', () => this.syncPanels());
    this.listen();
  }

  context(): ModuleContext {
    return {
      version: VERSION,
      slots: this.slots,
      shell: this.controls,
      registry,
      api,
      events,
      t,
      icon,
      iconEl,
      toast,
      onReady: (fn) => { this.ready.push(fn); },
    };
  }

  async mountModules(modules: readonly ShellModule[]): Promise<void> {
    const ctx = this.context();
    const runs = modules.map(async (m) => {
      try {
        await m.mount(ctx);
      } catch (err) {
        console.error(`module ${m.id} failed to mount`, err);
        toast(t('Part of the window failed to load: {name}', { name: m.id }), 'error');
      }
    });
    await Promise.race([Promise.all(runs), new Promise((r) => window.setTimeout(r, MOUNT_GRACE_MS))]);
    this.syncPanels();
    for (const fn of this.ready.splice(0)) {
      try { fn(); } catch (err) { console.error(err); }
    }
  }

  private slotOf(slot: PanelSlot): HTMLElement {
    return slot === 'library' ? this.slots.library : slot === 'viewport' ? this.slots.viewport : this.slots.status;
  }

  private syncPanels(): void {
    for (const [id, h] of this.hosts) {
      if (getPanel(id) === h.spec) continue;
      try { h.off?.(); } catch (err) { console.error(err); }
      h.host.remove();
      this.hosts.delete(id);
    }
    const all = panels();
    for (const spec of all) {
      if (this.hosts.has(spec.id)) continue;
      const slot = this.slotOf(spec.slot);
      const host = document.createElement('section');
      host.className = 'fsh-panel';
      host.id = `fsh-panel-${spec.id}`;
      host.dataset.panel = spec.id;
      setClass(host, 'is-grow', spec.grow === true);
      setClass(host, 'is-overlay', spec.overlay === true);
      if (spec.title) setAttr(host, 'aria-label', spec.title);
      if (spec.hidden) host.hidden = true;
      const order = spec.order ?? 100;
      const next = Array.from(slot.children).find((c) => {
        const other = (c as HTMLElement).dataset.panel;
        const o = other ? getPanel(other) : undefined;
        return o !== undefined && (o.order ?? 100) > order;
      }) ?? null;
      slot.insertBefore(host, next);
      let off: Disposer | undefined;
      try {
        const r = spec.mount(host);
        off = typeof r === 'function' ? r : undefined;
      } catch (err) {
        console.error(`panel ${spec.id} failed to mount`, err);
      }
      this.hosts.set(spec.id, { host, spec, off });
    }
  }

  private width(region: Region): number {
    const lim = LIMITS[region];
    const v = readLayout()[lim.key];
    return typeof v === 'number' && v >= lim.min && v <= lim.max ? v : lim.fallback;
  }

  private setWidth(region: Region, px: number): void {
    const lim = LIMITS[region];
    const w = Math.round(Math.min(lim.max, Math.max(lim.min, px)));
    setStyleVar(document.documentElement, lim.prop, `${w}px`);
    writeLayout({ [lim.key]: w });
    this.layoutChanged();
  }

  private setOpen(region: Region, open: boolean): void {
    const lim = LIMITS[region];
    setAttr(document.documentElement, lim.attr, open ? 'open' : 'closed');
    writeLayout({ [region]: open });
    this.layoutChanged();
  }

  private layoutChanged(): void {
    for (const fn of this.layoutListeners) fn();
    registry.refreshState();
  }

  private registerOwnCommands(): void {
    registerCommand({ id: 'view.toggleLibrary', label: 'Library', group: 'View', icon: 'panelLeft', keys: ['M'], run: () => this.controls.toggle('library'), checked: () => this.controls.isOpen('library') });
    registerCommand({ id: 'view.toggleInspector', label: 'Inspector', group: 'View', icon: 'panelRight', keys: ['Space'], run: () => this.controls.toggle('inspector'), checked: () => this.controls.isOpen('inspector') });
  }

  private listen(): void {
    document.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement | null)?.closest<HTMLElement>('[data-cmd]');
      if (!b?.dataset.cmd || b.matches(':disabled, [aria-disabled="true"]')) return;
      e.preventDefault();
      runCommand(b.dataset.cmd, argsOf(b));
    });
    document.addEventListener('keydown', (e) => {
      const b = e.target instanceof HTMLElement && e.target.matches('[data-cmd][role="button"]') ? e.target : null;
      if (b?.dataset.cmd && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); runCommand(b.dataset.cmd, argsOf(b)); }
    });
    window.addEventListener('keydown', (e) => {
      if (e.defaultPrevented || e.isComposing) return;
      const combo = comboOf(e);
      if ((e.ctrlKey || e.metaKey) && ((e.ctrlKey && e.metaKey) || !combo.includes('Mod+'))) return;
      const cmd = commandForCombo(combo);
      if (!cmd) return;
      if (textFieldFocused() && !cmd.allowInField) return;
      if (runCommand(cmd.id)) e.preventDefault();
    });
  }
}

function argsOf(node: HTMLElement): Record<string, unknown> | undefined {
  const raw = node.dataset.cmdArgs;
  if (!raw) return undefined;
  try {
    const v = JSON.parse(raw) as unknown;
    return v && typeof v === 'object' ? v as Record<string, unknown> : undefined;
  } catch {
    return undefined;
  }
}

let shell: Shell | null = null;

export function startShell(): Shell {
  if (!shell) shell = new Shell();
  return shell;
}
