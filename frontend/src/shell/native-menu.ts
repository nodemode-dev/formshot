import { commandChecked, commandEnabled, commandLabel, getCommand, menuBarMenus, runCommand, type MenuEntry, type MergedMenu } from './registry';
import { textFieldFocused } from './dom';
import { anyDialogOpen, type PendingInfo } from './menu';
import { t } from '../i18n';

export const MENUS_IN_WINDOW_KEY = 'formshot.menusInWindow';
export function menusInWindow(): boolean {
  try { return localStorage.getItem(MENUS_IN_WINDOW_KEY) === '1'; } catch { return false; }
}
export const isMacDesktop = (): boolean => '__TAURI_INTERNALS__' in window && /Mac/.test(navigator.platform);
export const wantsNativeMenus = (): boolean => isMacDesktop() && !menusInWindow();

const NAMES: Record<string, string> = { Mod: 'CmdOrCtrl', Alt: 'Alt', Shift: 'Shift', Ctrl: 'Ctrl', Plus: 'Plus', '=': '=', '-': '-', '[': '[', ']': ']', ',': ',', '.': '.', '/': '/', ';': ';', "'": "'", '\\': '\\', '`': '`', Delete: 'Delete', Backspace: 'Backspace', Escape: 'Escape', Enter: 'Enter', Tab: 'Tab', Space: 'Space', ArrowUp: 'Up', ArrowDown: 'Down', ArrowLeft: 'Left', ArrowRight: 'Right', Up: 'Up', Down: 'Down', Left: 'Left', Right: 'Right', Home: 'Home', End: 'End', PageUp: 'PageUp', PageDown: 'PageDown' };

export function accelerator(combo: string | undefined): string | null {
  if (!combo) return null;
  const parts = combo.endsWith('++') ? [...combo.slice(0, -2).split('+'), 'Plus'] : combo.split('+');
  const key = parts[parts.length - 1];
  const fkey = /^F([1-9]|1[0-2])$/.test(key);
  if (!fkey && !parts.some((p) => p === 'Mod' || p === 'Ctrl')) return null;
  const out: string[] = [];
  for (const p of parts) {
    if (NAMES[p]) out.push(NAMES[p]);
    else if (/^[A-Za-z0-9]$/.test(p)) out.push(p.toUpperCase());
    else if (/^F([1-9]|1[0-2])$/.test(p)) out.push(p);
    else return null;
  }
  return out.join('+');
}

const TEXT_EDITS = new Map<string, string>([['edit.undo', 'undo'], ['edit.redo', 'redo'], ['edit.cut', 'cut'], ['edit.copy', 'copy'], ['edit.paste', 'paste'], ['edit.selectAll', 'select-all']]);

type Api = typeof import('@tauri-apps/api/menu');
type Live = { setEnabled(on: boolean): Promise<void>; setChecked?(on: boolean): Promise<void> };
const isSub = (e: MenuEntry): e is { label: string; items: MenuEntry[]; section?: number } => 'items' in e;

export interface AppMenuInfo { name: string; about: string; preferences: string; copyright: string; license: string }

export class NativeMenus {
  appMenu: AppMenuInfo = { name: 'FormShot', about: 'About FormShot', preferences: 'app.settings', copyright: 'Copyright 2026 NodeAgentc, Inc. Apache-2.0', license: 'Apache-2.0' };
  private items: Array<{ id: string; args: Record<string, unknown> | undefined; item: Live; on: boolean; tick: boolean | null }> = [];
  private readonly clicked = new Set<string>();
  private building = false;
  private again = false;
  private stateTimer = 0;
  private shape = '';
  private inflight = '';

  constructor(private readonly pending: (id: string) => PendingInfo | undefined, private readonly menus: () => MergedMenu[] = menuBarMenus) {
    for (const ev of ['pointerup', 'keyup', 'focusin', 'focusout'] as const) window.addEventListener(ev, () => { if (this.items.length) this.refresh(); }, { passive: true });
  }

  private signature(): string {
    const walk = (list: MenuEntry[]): unknown[] => list.map((e) => {
      if (isSub(e)) return [e.label, e.section ?? 0, walk(e.items)];
      const cmd = getCommand(e.command);
      return cmd ? [e.command, e.label ?? commandLabel(cmd), cmd.keys?.[0] ?? '', !!cmd.checked, e.section ?? 0] : [e.command, 0, e.section ?? 0];
    });
    return JSON.stringify(this.menus().map((d) => [d.id, d.label, walk(d.items)]));
  }

  async build(force = false): Promise<void> {
    const sigNow = this.signature();
    if (this.building) {
      if (!force && sigNow === this.inflight) return;
      this.again = true;
      return;
    }
    if (!force && this.items.length && sigNow === this.shape) return;
    this.building = true;
    this.inflight = sigNow;
    try {
      const api: Api = await import('@tauri-apps/api/menu');
      const items: typeof this.items = [];
      const taken = new Set<string>();
      const sep = (): Promise<unknown> => api.PredefinedMenuItem.new({ item: 'Separator' });
      const make = async (entry: MenuEntry): Promise<unknown> => {
        if (isSub(entry)) return api.Submenu.new({ text: t(entry.label), items: (await list(entry.items)) as never[] });
        const id = entry.command;
        const cmd = getCommand(id);
        if (!cmd) {
          const info = this.pending(id);
          return api.MenuItem.new({ text: t(entry.label ?? info?.label ?? id), enabled: false });
        }
        const text = t(entry.label ?? commandLabel(cmd));
        const edit = TEXT_EDITS.get(id);
        const found = accelerator(cmd.keys?.[0]);
        const acc = found && !taken.has(found) ? found : null;
        if (acc) taken.add(acc);
        const opts = { text, enabled: this.enabled(id), action: () => {
          if (edit && textFieldFocused()) void import('@tauri-apps/api/core').then((m) => m.invoke('text_edit', { action: edit })).catch(() => { document.execCommand(edit === 'select-all' ? 'selectAll' : edit); });
          else if (this.enabled(id)) runCommand(id, entry.args);
          this.clicked.add(id);
          this.refresh();
        } };
        const on = opts.enabled, checked = commandChecked(cmd), tick = checked === undefined ? null : checked;
        let item: Live;
        if (tick !== null) {
          const copts = { ...opts, checked: tick };
          try { item = await api.CheckMenuItem.new(acc ? { ...copts, accelerator: acc } : { ...copts }); } catch { item = await api.CheckMenuItem.new(copts); }
        } else {
          try { item = await api.MenuItem.new(acc ? { ...opts, accelerator: acc } : { ...opts }); } catch { item = await api.MenuItem.new(opts); }
        }
        items.push({ id, args: entry.args, item, on, tick });
        return item;
      };
      const list = async (entries: MenuEntry[]): Promise<unknown[]> => {
        const out: unknown[] = [];
        let section: number | null = null;
        for (const e of entries) {
          const sec = e.section ?? 0;
          if (section !== null && sec !== section && out.length) out.push(await sep());
          section = sec;
          const made = await make(e);
          if (made) out.push(made);
        }
        return out;
      };
      const app = this.appMenu;
      const top: unknown[] = [];
      top.push(await api.Submenu.new({ text: app.name, items: [
        await api.PredefinedMenuItem.new({ item: { About: { name: app.name, copyright: app.copyright, license: app.license } }, text: t(app.about) }),
        await sep(),
        ...(getCommand(app.preferences) ? [await make({ command: app.preferences })] : []),
        await sep(),
        await api.PredefinedMenuItem.new({ item: 'Services' }),
        await sep(),
        await api.PredefinedMenuItem.new({ item: 'Hide' }),
        await api.PredefinedMenuItem.new({ item: 'HideOthers' }),
        await api.PredefinedMenuItem.new({ item: 'ShowAll' }),
        await sep(),
        await api.PredefinedMenuItem.new({ item: 'Quit' }),
      ] as never[] }));
      const windowItems = async (): Promise<unknown[]> => [
        await api.PredefinedMenuItem.new({ item: 'Minimize' }),
        await api.PredefinedMenuItem.new({ item: 'Maximize' }),
        await api.PredefinedMenuItem.new({ item: 'Fullscreen' }),
        await sep(),
        await api.PredefinedMenuItem.new({ item: 'BringAllToFront' }),
      ];
      const defs = this.menus();
      const ownWindow = defs.some((d) => d.id === 'window');
      let help: { setAsHelpMenuForNSApp(): Promise<void> } | null = null;
      let win: { setAsWindowsMenuForNSApp(): Promise<void> } | null = null;
      for (const def of defs) {
        const made = await list(def.items);
        if (def.id === 'help' && !ownWindow) {
          win = await api.Submenu.new({ text: t('Window'), items: (await windowItems()) as never[] });
          top.push(win);
        }
        if (def.id === 'window') {
          if (made.length) made.push(await sep());
          made.push(...(await windowItems()));
        }
        const sub = await api.Submenu.new({ text: t(def.label), items: made as never[] });
        if (def.id === 'help') help = sub;
        if (def.id === 'window') win = sub;
        top.push(sub);
      }
      const menu = await api.Menu.new({ items: top as never[] });
      await menu.setAsAppMenu();
      if (win) void win.setAsWindowsMenuForNSApp().catch(() => undefined);
      if (help) void help.setAsHelpMenuForNSApp().catch(() => undefined);
      this.items = items;
      this.shape = sigNow;
      document.documentElement.classList.add('has-native-menus');
    } catch (err) {
      if (!this.items.length) document.documentElement.classList.remove('has-native-menus');
      throw err;
    } finally {
      this.building = false;
      if (this.again) { this.again = false; void this.build().catch(() => undefined); }
    }
  }

  private enabled(id: string): boolean {
    if (TEXT_EDITS.has(id) && textFieldFocused()) return true;
    if (anyDialogOpen()) return false;
    const cmd = getCommand(id);
    return !!cmd && commandEnabled(cmd);
  }

  refresh(): void {
    if (this.stateTimer || !this.items.length) return;
    this.stateTimer = window.setTimeout(() => {
      this.stateTimer = 0;
      if (this.signature() !== this.shape) { void this.build().catch(() => undefined); return; }
      for (const entry of this.items) {
        const cmd = getCommand(entry.id);
        if (!cmd) continue;
        const on = this.enabled(entry.id);
        if (on !== entry.on) { entry.on = on; void entry.item.setEnabled(on).catch(() => undefined); }
        const checked = commandChecked(cmd);
        if (checked === undefined || !entry.item.setChecked) continue;
        if (checked !== entry.tick || this.clicked.has(entry.id)) { entry.tick = checked; void entry.item.setChecked(checked).catch(() => undefined); }
      }
      this.clicked.clear();
    }, 150);
  }
}
