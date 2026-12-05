import type { Disposer, MenuEntry, Registry } from '../../shell/registry';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { runPluginCommand, type PluginInfo } from './service';
import type { PluginStore } from './store';

export const WINDOW_COMMAND = 'plugins.window';

const MOD_ORDER = ['Alt', 'Shift', 'Mod'] as const;
const MOD_NAMES: Record<string, (typeof MOD_ORDER)[number]> = {
  mod: 'Mod', cmd: 'Mod', command: 'Mod', ctrl: 'Mod', control: 'Mod', meta: 'Mod', cmdorctrl: 'Mod',
  shift: 'Shift', alt: 'Alt', option: 'Alt', opt: 'Alt',
};

export function normaliseKeys(raw: string): string {
  const parts = raw.split('+').map((p) => p.trim()).filter(Boolean);
  if (!parts.length) return '';
  const mods = new Set<string>();
  let key = '';
  for (const p of parts) {
    const m = MOD_NAMES[p.toLowerCase()];
    if (m) mods.add(m);
    else if (key) return '';
    else key = p;
  }
  if (!key) return '';
  if (/^[a-z]$/i.test(key)) key = key.toUpperCase();
  else if (/^f\d{1,2}$/i.test(key)) key = key.toUpperCase();
  return MOD_ORDER.filter((m) => mods.has(m)).map((m) => `${m}+`).join('') + key;
}

export const commandId = (plugin: string, cmd: string): string => `plugin.${plugin}.${cmd}`;
export const panelCommandId = (plugin: string, panel: string): string => `plugin.${plugin}.panel.${panel}`;

interface Held { shape: string; offs: Disposer[] }

export class PluginCommands {
  private readonly held = new Map<string, Held>();

  constructor(private readonly registry: Registry, private readonly store: PluginStore, private readonly openPanel: (plugin: string, panel: string) => void) {}

  sync(): void {
    const want = new Map<string, PluginInfo>();
    for (const p of this.store.plugins) if (p.enabled) want.set(p.id, p);
    for (const [id, h] of this.held) {
      const p = want.get(id);
      if (p && this.shapeOf(p) === h.shape) continue;
      for (const off of h.offs) off();
      this.held.delete(id);
    }
    for (const [id, p] of want) if (!this.held.has(id)) this.held.set(id, { shape: this.shapeOf(p), offs: this.register(p) });
  }

  private shapeOf(p: PluginInfo): string {
    return JSON.stringify([p.name, p.commands, p.panels.map((x) => [x.id, x.title])]);
  }

  private register(p: PluginInfo): Disposer[] {
    const offs: Disposer[] = [];
    const reg = this.registry;
    const id = p.id;
    const ready = (): boolean => {
      const now = this.store.get(id);
      return !!now && now.enabled && (now.state === 'running' || !now.hasCode);
    };
    const own: MenuEntry[] = [];
    const extra = new Map<string, MenuEntry[]>();
    for (const c of p.commands) {
      const cid = commandId(id, c.id);
      if (reg.getCommand(cid)) continue;
      const combo = c.keys ? normaliseKeys(c.keys) : '';
      const keys = combo && !reg.commandForCombo(combo) ? [combo] : [];
      offs.push(reg.registerCommand({
        id: cid,
        label: c.title,
        group: p.name,
        description: t('A command of the plugin {name}.', { name: p.name }),
        keys,
        enabled: ready,
        run: () => runPluginCommand(id, c.id).catch((err: unknown) => {
          toast(t('{name}: {reason}', { name: p.name, reason: err instanceof Error ? err.message : String(err) }), 'error');
        }),
      }));
      if (c.menu === 'Plugins' || c.menu === 'Material') own.push({ command: cid });
      if (c.menu === 'Render') push(extra, 'render', { command: cid, section: 8 });
      if (c.menu === 'Scene') push(extra, 'scene', { command: cid, section: 8 });
      if (c.menu === 'Material') push(extra, 'context.part', { command: cid, section: 9 });
    }
    for (const panel of p.panels) {
      const pid = panelCommandId(id, panel.id);
      if (reg.getCommand(pid)) continue;
      offs.push(reg.registerCommand({
        id: pid,
        label: panel.title,
        group: p.name,
        description: t('Shows the panel {panel} of the plugin {name}.', { panel: panel.title, name: p.name }),
        enabled: () => !!this.store.get(id)?.enabled,
        run: () => this.openPanel(id, panel.id),
      }));
      own.push({ command: pid, section: 1 });
    }
    if (own.length) offs.push(reg.registerMenu({ id: 'plugins', items: [{ label: p.name, section: 2, items: own }] }));
    for (const [menu, items] of extra) offs.push(reg.registerMenu({ id: menu, items }));
    return offs;
  }
}

function push(map: Map<string, MenuEntry[]>, key: string, entry: MenuEntry): void {
  const list = map.get(key);
  if (list) list.push(entry);
  else map.set(key, [entry]);
}
