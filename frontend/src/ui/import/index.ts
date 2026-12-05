import './import.css';
import type { ModuleContext } from '../../shell/app-shell';
import { api } from '../../shell/api';
import type { CommandSpec, MenuEntry } from '../../shell/registry';
import { t } from '../../i18n';
import { catalogue, COMMANDS, errorText, resultCounts, type Outcome } from './engine';
import { acceptList, baseName, extOf, isModel, stemOf } from './formats';
import { desktop, expandPaths, listenOpens, pickPaths } from './desktop';
import { confirmDialog } from '../../shell/dialog';
import { mountDropZone } from './drop';
import { forgetImports, recentImports, rememberImport } from './recent';
import { ImportSheet, type Source } from './sheet';
import { groupFiles, type LocalFile } from './upload';

const REFRESH_EVENTS = ['scene.changed', 'document.changed'];

export interface Importer {
  files(items: readonly LocalFile[]): void;
  paths(paths: readonly string[]): Promise<void>;
  pick(): Promise<void>;
}

function idsOf(raw: unknown): string[] {
  const o = raw && typeof raw === 'object' ? raw as Record<string, unknown> : {};
  const sel = Array.isArray(o.selection) ? o.selection : [];
  return sel.map((v) => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : '')).filter(Boolean);
}

export function mount(ctx: ModuleContext): void {
  const { registry, events } = ctx;
  const reload = (): void => { void catalogue.load(); };
  events.on('hello', reload);
  events.on('resync', reload);
  catalogue.onChange(() => registry.refreshState());
  reload();

  const changed = (): void => { for (const type of REFRESH_EVENTS) events.emit({ type }); };

  const finished = (name: string, path: string, outcome: Outcome): void => {
    if (outcome.state === 'cancelled') { ctx.toast(t('The import of {name} was cancelled.', { name })); return; }
    if (outcome.state === 'failed') { ctx.toast(t('Could not import {name}: {reason}', { name, reason: outcome.error }), 'error'); return; }
    const c = resultCounts(outcome.result);
    let text = t('Imported {name}.', { name });
    if (c.parts !== null && c.parts > 1 && c.triangles !== null) text = t('Imported {name}: {parts} parts, {triangles} triangles.', { name, parts: c.parts, triangles: new Intl.NumberFormat().format(c.triangles) });
    else if (c.parts !== null && c.parts > 1) text = t('Imported {name}: {parts} parts.', { name, parts: c.parts });
    if (c.warnings.length > 1) text = `${text} ${t('{n} warnings; the Scene page lists the parts.', { n: c.warnings.length })}`;
    else if (c.warnings.length === 1) text = `${text} ${c.warnings[0]}`;
    ctx.toast(text);
    changed();
    events.emit({ type: 'ui.import.done', name, path });
  };

  const open = (sources: Source[]): void => {
    if (!sources.length) {
      ctx.toast(t('Nothing to import: FormShot imports GLB, glTF, OBJ, STL, PLY, 3MF, FBX, USD, USDZ, 3DM, IFC, STEP and IGES files.'), 'error');
      return;
    }
    if (catalogue.state !== 'ready') reload();
    new ImportSheet(sources, { finished }).open();
  };

  const picker = document.createElement('input');
  picker.type = 'file';
  picker.multiple = true;
  picker.accept = acceptList();
  picker.hidden = true;
  picker.className = 'fsh-imp-picker';
  ctx.slots.overlayRoot.appendChild(picker);
  picker.addEventListener('change', () => {
    const files = Array.from(picker.files ?? []);
    picker.value = '';
    importer.files(files.map((file) => ({ file, rel: file.name })));
  });

  const importer: Importer = {
    files(items) {
      open(groupFiles(items).map((job) => ({ kind: 'browser', job, name: job.main.name })));
    },
    async paths(paths) {
      const found = paths.every(isModel) ? [...paths] : await expandPaths(paths);
      open(found.map((path) => ({ kind: 'path', path, name: baseName(path) })));
    },
    async pick() {
      const chosen = await pickPaths();
      if (chosen === null) { picker.click(); return; }
      if (chosen.length) await importer.paths(chosen);
    },
  };

  const run = (args?: Record<string, unknown>): Promise<void> | void => {
    const a = args ?? {};
    if (Array.isArray(a.files)) {
      const files = a.files.filter((f): f is File => f instanceof File);
      importer.files(files.map((file) => ({ file, rel: file.webkitRelativePath || file.name })));
      return;
    }
    const list = Array.isArray(a.paths) ? a.paths.filter((p): p is string => typeof p === 'string') : typeof a.path === 'string' && a.path ? [a.path] : [];
    if (list.length) return importer.paths(list);
    return importer.pick();
  };

  const importSpec: CommandSpec = {
    id: 'file.import', label: 'Import Model...', group: 'File', icon: 'import', keys: ['Mod+I'],
    description: desktop() ? 'Choose model files and import them into the scene with options.' : 'Send model files to FormShot and import them into the scene with options.',
    run,
  };
  const existing = registry.getCommand('file.import');
  if (existing) Object.assign(existing, { label: importSpec.label, description: importSpec.description, icon: importSpec.icon, enabled: undefined, run });
  else registry.registerCommand(importSpec);

  registry.registerCommands([
    { id: 'import.files', label: 'Import Files', group: 'File', palette: false, run },
    {
      id: 'file.reimport', label: 'Reimport', group: 'File', icon: 'refresh',
      description: 'Read the source files of the selected parts (or of every imported part) again, keeping their materials.',
      enabled: () => catalogue.has(COMMANDS.reimport),
      run: async () => {
        let nodes: string[] = [];
        try { nodes = idsOf(await api.dispatch(COMMANDS.summary, {})); } catch { nodes = []; }
        try {
          const out = await api.dispatch(COMMANDS.reimport, nodes.length ? { nodes } : {}, { timeoutMs: 600000 });
          const o = out && typeof out === 'object' ? out as Record<string, unknown> : {};
          const n = (k: string): number => (typeof o[k] === 'number' ? o[k] as number : Array.isArray(o[k]) ? (o[k] as unknown[]).length : 0);
          ctx.toast(t('Reimported: updated {matched}, new {added}, hidden {hidden}.', { matched: n('matched'), added: n('added'), hidden: n('hidden') }));
          changed();
        } catch (err) {
          ctx.toast(t('Could not reimport: {reason}', { reason: errorText(err) }), 'error');
        }
      },
    },
  ]);
  registry.registerMenu({ id: 'file', items: [{ command: 'file.reimport', section: 2 }] });

  let recentOff: (() => void) | null = null;
  let recentKey = '';
  const syncRecent = (): void => {
    const list = recentImports();
    const key = list.map((r) => r.path).join('\n');
    if (key === recentKey && recentOff) return;
    recentKey = key;
    recentOff?.();
    const items: MenuEntry[] = list.length
      ? [...list.map((r) => ({ command: 'import.recent', label: r.name, args: { path: r.path } })), { command: 'import.clearRecent', section: 1 }]
      : [{ command: 'import.noRecent' }];
    recentOff = registry.registerMenu({ id: 'file', items: [{ label: 'Recent Imports', section: 2, items }] });
  };
  registry.registerCommands([
    {
      id: 'import.recent', label: 'Import Recent File', group: 'File', palette: false,
      run: (a) => { if (typeof a?.path === 'string' && a.path) return importer.paths([a.path]); return undefined; },
    },
    { id: 'import.clearRecent', label: 'Clear Recent Imports', group: 'File', palette: false, run: () => { forgetImports(); syncRecent(); } },
    { id: 'import.noRecent', label: 'No Recent Imports', group: 'File', palette: false, enabled: () => false, run: () => undefined },
  ]);
  events.on('ui.import.done', (e) => { rememberImport(typeof e.name === 'string' ? e.name : '', typeof e.path === 'string' ? e.path : ''); syncRecent(); });
  syncRecent();

  mountDropZone(ctx.slots.overlayRoot, ctx.slots.viewport, {
    files: (items) => importer.files(items),
    paths: (paths) => { void importer.paths(paths); },
    onHome: (paths) => {
      void registry.callCommand('file.new', { title: stemOf(paths[0]) }).then(() => importer.paths(paths)).catch((err: unknown) => ctx.toast(errorText(err), 'error'));
    },
  });

  const engineReady = (): Promise<boolean> => new Promise((resolve) => {
    if (catalogue.state === 'ready') { resolve(true); return; }
    const stop = (ok: boolean): void => { off(); window.clearTimeout(timer); resolve(ok); };
    const off = catalogue.onChange(() => { if (catalogue.state === 'ready') stop(true); });
    const timer = window.setTimeout(() => stop(false), 60000);
  });

  const documentState = async (): Promise<{ hasDocument: boolean; title: string; dirty: boolean }> => {
    try {
      const out = await registry.callCommand('workspace.state');
      const s = out.result && typeof out.result === 'object' ? out.result as Record<string, unknown> : {};
      return { hasDocument: s.hasDocument === true, title: typeof s.title === 'string' ? s.title : '', dirty: s.dirty === true };
    } catch {
      return { hasDocument: false, title: '', dirty: false };
    }
  };

  const openGiven = async (given: readonly string[]): Promise<void> => {
    const projects = given.filter((p) => extOf(p) === 'fshot');
    const models = given.filter(isModel);
    if (projects.length > 1) ctx.toast(t('FormShot opens one project at a time; {n} other project files were left unopened.', { n: projects.length - 1 }));
    if (projects.length) {
      const path = projects[0];
      const state = await documentState();
      const sure = !state.hasDocument || !state.dirty || await confirmDialog(t('Discard unsaved changes?'), t('Opening {name} will close the open project and discard its unsaved changes.', { name: baseName(path) }));
      if (!sure) return;
      try {
        await registry.callCommand('workspace.load', { path, title: stemOf(path), saved: true });
      } catch (err) {
        ctx.toast(t('Could not open {name}: {reason}', { name: baseName(path), reason: errorText(err) }), 'error');
        return;
      }
    }
    if (!models.length) return;
    const state = await documentState();
    if (state.hasDocument) {
      if (document.documentElement.classList.contains('fsh-home-open')) events.emit({ type: 'ui.workspace.loaded', title: state.title, path: '' });
    } else {
      try {
        await registry.callCommand('file.new', { title: stemOf(models[0]) });
      } catch (err) {
        ctx.toast(errorText(err), 'error');
        return;
      }
    }
    await importer.paths(models);
  };

  let opening: Promise<void> = Promise.resolve();
  ctx.onReady(() => {
    void listenOpens((paths) => {
      opening = opening.then(async () => {
        if (!await engineReady()) { ctx.toast(t('The engine did not start in time, so the files FormShot was given were not opened.'), 'error'); return; }
        await openGiven(paths);
      }).catch((err: unknown) => ctx.toast(errorText(err), 'error'));
    });
  });
}
