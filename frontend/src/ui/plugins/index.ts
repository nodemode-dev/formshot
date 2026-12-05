import type { ModuleContext } from '../../shell/app-shell';
import { confirmDialog } from '../../shell/dialog';
import { t } from '../../i18n';
import { PluginCommands, WINDOW_COMMAND } from './commands';
import { askExample, askNewId } from './install';
import { PanelWindow, panelKey } from './panels';
import { PermissionCard } from './permission';
import {
  disablePlugin, enablePlugin, installExample, installTemplate, installZip, removePlugin, restartPlugin, runPluginCommand, type PluginInfo,
} from './service';
import { PluginStore } from './store';
import { PluginsWindow } from './window';

const MENU_ORDER = 65;

const reasonOf = (err: unknown): string => (err instanceof Error ? err.message : String(err));

export function mount(ctx: ModuleContext): void {
  const store = new PluginStore(ctx.events);
  const panels = new Map<string, PanelWindow>();
  let win: PluginsWindow | null = null;
  const openWindow = (select?: string): void => {
    win ??= new PluginsWindow(ctx.slots.overlayRoot, store, hooks, card);
    win.show(select);
  };

  const fail = (name: string, err: unknown): void => ctx.toast(t('{name}: {reason}', { name, reason: reasonOf(err) }), 'error');
  const nameOf = (id: string): string => store.get(id)?.name ?? id;

  const card = new PermissionCard(ctx.events, (id) => store.get(id));
  const ask = async (p: PluginInfo, request: string): Promise<void> => {
    const answer = card.ask(p.id, request);
    openWindow(p.id);
    if (await answer === 'deny') ctx.toast(t('{name} stays off.', { name: p.name }));
  };

  const enable = async (id: string): Promise<void> => {
    const p = store.get(id);
    if (!p) return;
    const r = await enablePlugin(id);
    if (r.state === 'needs_permission') {
      if (r.request) await ask(p, r.request);
      else ctx.toast(r.reason || t('{name} needs your permission before it can run.', { name: p.name }));
    } else if (r.state === 'refused') {
      ctx.toast(r.reason || t('{name} was not allowed to run.', { name: p.name }), 'error');
    }
  };

  const installed = async (run: () => Promise<string>): Promise<string> => {
    let id = '';
    try {
      id = await run();
    } catch (err) {
      ctx.toast(t('Could not install the plugin: {reason}', { reason: reasonOf(err) }), 'error');
      return '';
    }
    await store.refresh();
    const p = id ? store.get(id) : undefined;
    ctx.toast(p ? t('Installed {name}. It stays off until you turn it on.', { name: p.name }) : t('The plugin was installed.'));
    return p ? p.id : '';
  };

  const openPanel = (id: string, panel: string): void => {
    const p = store.get(id);
    const decl = p?.panels.find((x) => x.id === panel);
    if (!p || !decl) return;
    const key = panelKey(id, panel);
    let w = panels.get(key);
    if (!w) {
      w = new PanelWindow(ctx.slots.overlayRoot, store, id, decl, panels.size);
      panels.set(key, w);
    }
    w.show(p);
  };

  const hooks = {
    toggle: async (id: string, on: boolean): Promise<void> => {
      try {
        if (on) await enable(id);
        else await disablePlugin(id);
      } catch (err) {
        fail(nameOf(id), err);
      }
      await store.refresh();
    },
    allow: async (id: string): Promise<void> => {
      try { await enable(id); } catch (err) { fail(nameOf(id), err); }
      await store.refresh();
    },
    restart: async (id: string): Promise<void> => {
      try {
        await restartPlugin(id);
        store.forgetLog(id);
      } catch (err) {
        fail(nameOf(id), err);
      }
      await store.refresh();
    },
    remove: async (id: string): Promise<void> => {
      const p = store.get(id);
      if (!p) return;
      const yes = await confirmDialog('Remove plugin', t('Remove {name}? Its folder is deleted. The data it saved in its own data folder stays, so installing it again picks up where it left off.', { name: p.name }), { ok: 'Remove', danger: true });
      if (!yes) return;
      try {
        await removePlugin(id);
        ctx.toast(t('Removed {name}.', { name: p.name }));
      } catch (err) {
        fail(p.name, err);
      }
      await store.refresh();
    },
    run: (id: string, command: string): void => {
      runPluginCommand(id, command).catch((err: unknown) => fail(nameOf(id), err));
    },
    panel: (id: string, panel: string): void => openPanel(id, panel),
    installZip: (file: File): Promise<string> => installed(() => installZip(file)),
    newPlugin: async (): Promise<string> => {
      const id = await askNewId((x) => store.get(x)?.source === 'user');
      return id ? installed(() => installTemplate(id)) : '';
    },
    addExample: async (): Promise<string> => {
      if (!store.loaded) await store.refresh();
      const id = await askExample(store.plugins.filter((p) => p.source === 'example'));
      return id ? installed(() => installExample(id)) : '';
    },
  };


  const syncPanels = (): void => {
    for (const [key, w] of panels) {
      const [id, panel] = key.split('\n');
      const p = store.get(id);
      const decl = p?.panels.find((x) => x.id === panel);
      if (!p || !decl || JSON.stringify(decl) !== w.shape) {
        w.dispose();
        panels.delete(key);
        continue;
      }
      w.sync(p);
    }
  };

  const commands = new PluginCommands(ctx.registry, store, openPanel);
  store.toastOf = (id, text) => ctx.toast(t('{name}: {reason}', { name: nameOf(id), reason: text }));
  store.on('list', () => {
    commands.sync();
    syncPanels();
    ctx.registry.refreshState();
  });
  store.on('panel', (key) => { const w = panels.get(key); if (w?.open) w.paintValues(); });

  ctx.registry.registerCommand({
    id: WINDOW_COMMAND,
    label: 'Plugins...',
    group: 'Plugins',
    description: 'Show the plugins: turn them on or off, read their logs, install new ones.',
    run: (args) => openWindow(typeof args?.select === 'string' ? args.select : undefined),
  });
  ctx.registry.registerMenu({ id: 'plugins', label: 'Plugins', order: MENU_ORDER, items: [{ command: WINDOW_COMMAND }] });
  ctx.onReady(() => { void store.refresh(); });
}
