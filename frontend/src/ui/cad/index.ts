import './cad.css';
import type { ModuleContext } from '../../shell/app-shell';
import { attachSheet } from './offer';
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
}
