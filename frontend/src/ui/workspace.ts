import '../styles/workspace.css';
import { startAutosave } from '../shell/autosave';
import type { ModuleContext } from '../shell/app-shell';
import { CommandPalette } from '../shell/command-palette';
import { canRun, preference, registerWorkspaceCommands, run, why } from '../shell/commands';
import { refreshState } from '../shell/registry';
import { EngineClient } from '../engine/client';
import { RenderLoop } from '../engine/render';
import type { Workspace } from './context';
import { mountInspector } from './inspector';
import { mountLibrary } from './library';
import { mountStatusbar } from './statusbar';
import { mountViewport } from './viewport';
import { registerViewCommands } from './view-commands';
import { mountTimeline } from './timeline';
import { mountCharacter } from './character';

const RERENDER: ReadonlySet<string> = new Set(['region', 'full', 'display']);

export function mount(ctx: ModuleContext): void {
  const client = new EngineClient();
  const render = new RenderLoop();
  render.options = () => {
    const denoise = preference('viewportDenoise');
    return typeof denoise === 'boolean' ? { denoise } : {};
  };
  const ws: Workspace = { ctx, client, render, run, canRun, why };

  const viewport = mountViewport(ws);
  mountTimeline(ws);
  mountCharacter(ws);
  mountLibrary(ws);
  mountInspector(ws);
  mountStatusbar(ws);

  registerViewCommands(viewport);
  const palette = new CommandPalette(ctx.slots.overlayRoot);
  registerWorkspaceCommands(client, render, {
    openPalette: () => palette.open(),
    frameAll: () => viewport.frameAll(),
    screenshot: () => viewport.screenshot(),
    hasFrame: () => viewport.hasFrame(),
    emit: (type, data) => ctx.events.emit({ ...data, type }),
  });

  client.onDispatch((n) => { if (RERENDER.has(n.change)) render.kick(); });
  client.onState(() => {
    refreshState();
    if (client.state === 'ready') render.retryNow();
  });
  client.onSummary(refreshState);
  startAutosave(ctx, client);
  client.onCatalogue(refreshState);
  render.onChange(refreshState);
  render.onFrame(refreshState);

  ctx.events.on('resync', () => { client.retryNow(); render.retryNow(); });
  ctx.events.on('hello', () => { client.retryNow(); render.retryNow(); });
  for (const type of ['scene.changed', 'document.changed', 'selection.changed', 'history.changed']) {
    ctx.events.on(type, () => { client.scheduleRefresh(); render.kick(); });
  }
  for (const type of ['render.progress', 'render.changed']) ctx.events.on(type, () => render.kick());
  ctx.events.on('ui.settings.changed', (e) => { if (e.id === 'viewportDenoise' && render.running) render.start(); });

  client.start();
  render.start();
}
