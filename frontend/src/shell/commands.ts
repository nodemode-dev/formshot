import {
  entryDescription, entryRequiresArgs, EngineClient, EngineError, REDO_COMMANDS, UNDO_COMMANDS,
} from '../engine/client';
import type { RenderLoop } from '../engine/render';
import { t } from '../i18n';
import { callCommand, getCommand, registerCommands, registerMenu, type CommandSpec, type Disposer } from './registry';
import { toast } from './toast';
import { settleUnsaved } from './unsaved';

export const ENGINE_PREFIX = 'engine.';
const REPLACES_DOCUMENT: ReadonlySet<string> = new Set(['file.new', 'file.open', 'file.close', 'file.recover', 'document.new', 'document.open', 'document.close']);

export const ENGINE_COMMANDS = {
  create: 'document.new',
  open: 'document.open',
  save: 'document.save',
  close: 'document.close',
  import: 'document.import',
  frame: 'camera.frame',
} as const;

export interface WorkspaceHooks {
  openPalette(): void;
  frameAll(): void;
  screenshot(): void;
  hasFrame(): boolean;
  emit(type: string, data: Record<string, unknown>): void;
}

const baseName = (p: string): string => p.split(/[\\/]/).pop() ?? p;
const dirName = (p: string): string => { const i = Math.max(p.lastIndexOf('/'), p.lastIndexOf('\\')); return i > 0 ? p.slice(0, i) : '.'; };

export interface WorkspaceState { hasDocument: boolean; title: string; dirty: boolean }

let engine: EngineClient | null = null;

export function bindEngine(client: EngineClient): void { engine = client; }

let project = '';
const THUMB_WIDTH = 480;

export function preference(key: string): unknown {
  return getCommand('settings.get')?.run({ key });
}

async function thumbnail(frame: Blob): Promise<Blob> {
  const bitmap = await createImageBitmap(frame);
  const scale = Math.min(1, THUMB_WIDTH / bitmap.width);
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(bitmap.width * scale));
  canvas.height = Math.max(1, Math.round(bitmap.height * scale));
  canvas.getContext('2d')?.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  return new Promise((resolve) => canvas.toBlob((b) => resolve(b ?? frame), 'image/webp', 0.86));
}

export function canRun(name: string): boolean {
  return engine !== null && engine.state === 'ready' && engine.has(name);
}

export function why(name: string): string {
  if (!engine || engine.state === 'connecting') return t('Waiting for the engine');
  if (engine.state === 'offline') return t('The FormShot service is not reachable');
  if (engine.state === 'unavailable') return t('The engine is not available');
  if (!engine.has(name)) return t('The engine has no command {name} yet', { name });
  return '';
}

function report(err: unknown): void {
  const text = err instanceof Error ? err.message : String(err);
  engine?.message(text, 'error');
  toast(text, 'error');
}

export async function run(name: string, args: Record<string, unknown> = {}): Promise<unknown> {
  if (!engine) return undefined;
  if (!canRun(name)) {
    const reason = why(name);
    engine.message(reason, 'error');
    toast(reason, 'error');
    return undefined;
  }
  try {
    return await engine.dispatch(name, args);
  } catch (err) {
    report(err);
    return undefined;
  }
}

export function undo(): Promise<unknown> {
  const name = engine?.first(UNDO_COMMANDS);
  return run(name ?? UNDO_COMMANDS[0]);
}

export function redo(): Promise<unknown> {
  const name = engine?.first(REDO_COMMANDS);
  return run(name ?? REDO_COMMANDS[0]);
}

export function workspaceState(): WorkspaceState {
  const doc = engine?.summary?.document ?? null;
  return { hasDocument: doc !== null, title: doc?.title ?? '', dirty: doc?.dirty ?? false };
}

function catalogueSpecs(client: EngineClient): CommandSpec[] {
  return client.catalogue().map((entry) => ({
    id: ENGINE_PREFIX + entry.name,
    label: typeof entry.title === 'string' && entry.title ? entry.title : entry.name,
    description: entryDescription(entry),
    group: t('Engine'),
    palette: !entryRequiresArgs(entry),
    enabled: () => client.state === 'ready',
    run: async (args?: Record<string, unknown>) => {
      if (REPLACES_DOCUMENT.has(entry.name) && !await settleUnsaved()) return undefined;
      return run(entry.name, args ?? {});
    },
  }));
}

export function registerWorkspaceCommands(client: EngineClient, render: RenderLoop, hooks: WorkspaceHooks): Disposer {
  bindEngine(client);
  const undoName = (): string | null => client.first(UNDO_COMMANDS);
  const redoName = (): string | null => client.first(REDO_COMMANDS);
  const offs: Disposer[] = [];

  offs.push(registerCommands([
    { id: 'edit.palette', label: 'Command Palette', group: 'Edit', icon: 'search', keys: ['Mod+K', 'Shift+Mod+P'], allowInField: true, palette: false, run: () => hooks.openPalette() },
    {
      id: 'edit.undo', label: 'Undo', group: 'Edit', icon: 'undo', keys: ['Mod+Z'],
      enabled: () => { const n = undoName(); return n !== null && canRun(n) && client.summary?.canUndo !== false; },
      run: () => undo(),
    },
    {
      id: 'edit.redo', label: 'Redo', group: 'Edit', icon: 'redo', keys: ['Shift+Mod+Z', 'Mod+Y'],
      enabled: () => { const n = redoName(); return n !== null && canRun(n) && client.summary?.canRedo !== false; },
      run: () => redo(),
    },
    {
      id: 'file.save', label: 'Save', group: 'File', icon: 'save', keys: ['Mod+S'], allowInField: true,
      enabled: () => canRun(ENGINE_COMMANDS.save),
      run: async () => {
        const out = await run(ENGINE_COMMANDS.save, {});
        if (out === undefined) return;
        client.message(t('Saved'));
        const frame = render.frameBlob;
        if (project && frame) {
          await thumbnail(frame).then((image) => callCommand('library.saveThumb', { project, image })).catch(() => undefined);
        }
        hooks.emit('ui.workspace.saved', { title: workspaceState().title, project });
      },
    },
    {
      id: 'file.import', label: 'Import Model...', group: 'File', icon: 'import', keys: ['Mod+I'],
      run: async (args?: Record<string, unknown>) => {
        const path = typeof args?.path === 'string' ? args.path : '';
        if (!path) { toast('Importing models arrives in 0.5.0'); return; }
        const out = await run(ENGINE_COMMANDS.import, { path });
        if (out !== undefined) client.message(t('Imported {name}', { name: baseName(path) }));
      },
    },
    { id: 'render.start', label: 'Start Render', group: 'Render', icon: 'play', enabled: () => !render.active, run: () => render.start() },
    { id: 'render.stop', label: 'Stop Render', group: 'Render', icon: 'stop', enabled: () => render.active, run: () => render.stop() },
    {
      id: 'viewport.pause', label: () => (render.isPaused ? 'Resume Render' : 'Pause Render'), group: 'Render', icon: 'pause', keys: ['Shift+P'],
      enabled: () => render.active, checked: () => render.isPaused, run: () => render.togglePause(),
    },
    { id: 'viewport.screenshot', label: 'Save Viewport Image', group: 'View', icon: 'image', keys: ['P'], enabled: () => hooks.hasFrame(), run: () => hooks.screenshot() },
    { id: 'view.frame', label: 'Frame Selection', group: 'View', icon: 'fit', keys: ['F'], run: () => hooks.frameAll() },
    {
      id: 'workspace.load', label: 'Open Project File', group: 'File', palette: false,
      run: async (args?: Record<string, unknown>) => {
        const a = args ?? {};
        const str = (k: string): string => (typeof a[k] === 'string' ? a[k] as string : '');
        const path = str('path');
        if (!path) throw new Error(t('No project path was given'));
        if (a.asked !== true && !await settleUnsaved()) return false;
        project = str('project');
        const fresh = a.saved === false || a.isNew === true;
        const first = fresh ? ENGINE_COMMANDS.create : ENGINE_COMMANDS.open;
        if (!canRun(first)) throw new Error(why(first));
        try {
          if (fresh) await client.dispatch(first, { path, title: str('title'), template: str('sample') || str('template') });
          else await client.dispatch(first, { path });
        } catch (err) {
          if (err instanceof EngineError) client.message(err.message, 'error');
          throw err;
        }
        const mesh = str('mesh');
        if (fresh && mesh) {
          const dot = mesh.lastIndexOf('.');
          const meshPath = `${dirName(path)}/mesh${dot >= 0 ? mesh.slice(dot).toLowerCase() : ''}`;
          await run(ENGINE_COMMANDS.import, { path: meshPath, name: mesh });
        }
        await client.refresh();
        const samples = preference('renderSamples');
        if (fresh && typeof samples === 'number' && canRun('render.set_settings') && client.summary?.render?.samples !== samples) {
          await run('render.set_settings', { samples });
        }
        render.start();
        const state = workspaceState();
        const title = state.title || str('title') || baseName(path);
        client.message(t('Opened {title}', { title }));
        hooks.emit('ui.workspace.loaded', { title, path });
        return state;
      },
    },
    {
      id: 'workspace.close', label: 'Close Project', group: 'File',
      enabled: () => canRun(ENGINE_COMMANDS.close),
      run: async () => {
        if (!await settleUnsaved()) return workspaceState();
        const out = await run(ENGINE_COMMANDS.close, {});
        if (out === undefined) return workspaceState();
        project = '';
        await client.refresh();
        hooks.emit('ui.workspace.closed', {});
        return workspaceState();
      },
    },
    { id: 'workspace.state', label: 'Project State', group: 'File', palette: false, run: () => workspaceState() },
  ]));

  offs.push(client.onDispatch((n) => {
    if (n.change === 'none' && client.entry(n.name)?.mutates === true) client.scheduleRefresh();
  }));

  offs.push(registerMenu({ id: 'view', items: [{ command: 'viewport.screenshot', section: 1 }] }));
  offs.push(registerMenu({ id: 'render', items: [{ command: 'viewport.pause', section: 0 }] }));

  let engineOff: Disposer | null = null;
  let engineNames = '';
  const syncCatalogue = (): void => {
    const names = client.catalogue().map((e) => e.name).sort().join('\n');
    if (names === engineNames) return;
    engineNames = names;
    engineOff?.();
    engineOff = registerCommands(catalogueSpecs(client));
  };
  offs.push(client.onCatalogue(syncCatalogue));
  syncCatalogue();

  return () => { engineOff?.(); for (const off of offs) off(); };
}
