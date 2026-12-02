import './cad.css';
import type { ModuleContext } from '../../shell/app-shell';
import { t } from '../../i18n';
import { attachSheet } from './offer';
import { cadIndex } from './parts';
import { ESTIMATE, openRetessellate, RETESSELLATE } from './retess';
import { worker } from './service';
import { settingsPage } from './settings';

const SETTINGS_PAGE = 'cad';

export function mount(ctx: ModuleContext): void {
  const { registry } = ctx;
  registry.registerSettingsPage({
    id: SETTINGS_PAGE, title: 'CAD Import', icon: 'import', order: 62, group: 'Files',
    keywords: ['STEP', 'IGES', 'STP', 'IGS', 'CAD', 'worker', 'OpenCascade', 'tessellation', 'quality', 'chord', 'angle'],
    mount: settingsPage,
  });
  registry.registerCommands([
    {
      id: 'cad.settings', label: 'CAD Import Settings...', group: 'File', icon: 'settings',
      description: 'The CAD worker that opens STEP and IGES files, and the default CAD quality.',
      run: () => registry.runCommand('app.settings', { page: SETTINGS_PAGE }),
    },
    {
      id: 'cad.fetchWorker', label: 'Download the CAD Worker', group: 'File', icon: 'import',
      description: 'Download and check the program that opens STEP and IGES files.',
      enabled: () => !worker.running,
      run: () => { registry.runCommand('app.settings', { page: SETTINGS_PAGE }); return worker.start(); },
    },
    {
      id: 'cad.sheet', label: 'CAD Options in the Import Sheet', group: 'File', palette: false,
      run: (args) => {
        const select = args?.select, row = args?.row;
        if (select instanceof HTMLSelectElement && row instanceof HTMLElement) attachSheet(select, row);
      },
    },
  ]);
  worker.onChange(() => registry.refreshState());

  const engine = new Set<string>();
  let catalogueRead = false;
  const readCatalogue = (): void => {
    void ctx.api.catalogue({ timeoutMs: 8000 }).then((c) => {
      engine.clear();
      for (const cmd of c.commands) if (typeof cmd.name === 'string') engine.add(cmd.name);
      catalogueRead = true;
      update();
    }, () => undefined);
  };
  const why = (): string => {
    if (catalogueRead && !engine.has(RETESSELLATE)) return t('This engine cannot re-tessellate CAD parts.');
    if (cadIndex.state !== 'ready') return '';
    if (!cadIndex.parts.size) return t('Nothing in this document came from a STEP or IGES file.');
    if (cadIndex.selection.length && !cadIndex.selected().length) return t('None of the selected parts came from a STEP or IGES file. Clear the selection to rebuild every CAD part.');
    return '';
  };
  const DESCRIPTION = 'Rebuild the meshes of parts imported from STEP or IGES at another quality, as one undo step.';
  let shown = '';
  const update = (): void => {
    const reason = why();
    if (reason === shown) return;
    shown = reason;
    const cmd = registry.getCommand(RETESSELLATE);
    if (cmd) cmd.description = reason || DESCRIPTION;
    registry.refreshState();
  };
  registry.registerCommand({
    id: RETESSELLATE, label: 'Re-tessellate CAD Parts...', group: 'Scene', icon: 'refresh', description: DESCRIPTION,
    enabled: () => { cadIndex.touch(); return why() === ''; },
    run: () => openRetessellate(() => engine.has(ESTIMATE)),
  });
  registry.registerMenu({ id: 'scene', items: [{ command: RETESSELLATE, section: 3 }] });
  registry.registerMenu({ id: 'context.part', items: [{ command: RETESSELLATE, section: 5 }] });
  registry.registerMenu({ id: 'file', items: [{ command: 'cad.settings', section: 2 }] });
  if (!registry.getCommand('file.importCad')) registry.registerCommand({
    id: 'file.importCad', label: 'Import CAD (STEP, IGES)...', group: 'File', icon: 'import',
    description: 'Choose STEP or IGES files to import; they open through the CAD worker.',
    enabled: () => registry.getCommand('file.import') !== undefined,
    run: () => registry.runCommand('file.import'),
  });
  cadIndex.onChange(update);
  registry.onCommandRun((cmd) => { if (cmd.id !== RETESSELLATE && !cmd.id.startsWith('cad.')) cadIndex.schedule(); });
  ctx.events.on('hello', readCatalogue);
  ctx.events.on('resync', readCatalogue);
  ctx.onReady(readCatalogue);
}
