import type { ModuleContext } from '../../shell/app-shell';
import { confirmDialog } from '../../shell/dialog';
import { inTauri } from '../../shell/dom';
import { t } from '../../i18n';
import { jobs } from '../render/jobs';
import { output } from '../render/output';
import { store } from '../render/store';
import { blocked, FARM_COMMAND, follow, reasonOf, sendPlan } from './actions';
import { batchName } from './labels';
import { addWorker, cancelBatch, removeWorker, tokenAction, type WorkerInfo } from './service';
import { farm } from './store';
import { FarmWindow, type FarmHooks } from './window';

const absolute = (p: string): boolean => p.startsWith('/') || /^[a-zA-Z]:[\\/]/.test(p) || p.startsWith('\\\\');
const fileName = (p: string): string => p.split(/[\\/]/).pop() ?? p;

async function pickTokenFile(save: boolean): Promise<string> {
  if (!inTauri()) return '';
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const options = { title: save ? t('Export the farm token') : t('Import a farm token'), defaultPath: 'farm.token' };
    const picked = await invoke<string | string[] | null>(save ? 'plugin:dialog|save' : 'plugin:dialog|open', { options: save ? options : { ...options, multiple: false, directory: false } });
    return Array.isArray(picked) ? picked[0] ?? '' : picked ?? '';
  } catch {
    return '';
  }
}

export function mount(ctx: ModuleContext): void {
  let win: FarmWindow | null = null;

  const pathProblem = (path: string): string => {
    if (!path) return t('Write the path of the token file first.');
    if (!absolute(path)) return t('The token file must be a full path, such as {example}.', { example: '/Volumes/Key/farm.token' });
    return '';
  };

  const tokenStep = async (action: 'create' | 'import' | 'export', path: string | undefined, done: () => string): Promise<string> => {
    try {
      const status = await tokenAction(action, path);
      if (status) farm.setToken(status);
      else await farm.readToken();
      return done();
    } catch (err) {
      await farm.readToken();
      return t('The farm token was not changed: {reason}', { reason: reasonOf(err) });
    }
  };

  const hooks: FarmHooks = {
    send: sendPlan,
    blocked,
    addWorker: async (address) => {
      try {
        const w = await addWorker(address);
        if (w) farm.putWorker(w);
        await farm.readWorkers();
        farm.schedule(400);
        return '';
      } catch (err) {
        return t('Could not add {address}: {reason}', { address, reason: reasonOf(err) });
      }
    },
    removeWorker: async (w: WorkerInfo) => {
      const name = w.name || w.address;
      if (w.jobs.length) {
        const yes = await confirmDialog('Remove worker', t('Remove {name}? The jobs it renders now go back to the queue for the other workers.', { name }), { ok: 'Remove', danger: true });
        if (!yes) return;
      }
      try {
        await removeWorker(w.address);
        farm.dropWorker(w.address);
      } catch (err) {
        ctx.toast(t('Could not remove {name}: {reason}', { name, reason: reasonOf(err) }), 'error');
      }
      await farm.readWorkers();
    },
    createToken: () => tokenStep('create', undefined, () => t('A new farm token is stored on this machine. Export it to a file and import that file on every worker.')),
    importToken: async (path) => {
      const why = pathProblem(path);
      if (why) return why;
      return tokenStep('import', path, () => t('The token from {file} is stored on this machine. Compare the fingerprint with the other machines.', { file: fileName(path) }));
    },
    exportToken: async (path) => {
      const why = pathProblem(path);
      if (why) return why;
      return tokenStep('export', path, () => t('The token is written to {file}. Anyone who has this file can send work to your workers: move it to the other machine and delete it.', { file: fileName(path) }));
    },
    pickTokenFile,
    cancel: async (id) => {
      try {
        await cancelBatch(id);
      } catch (err) {
        ctx.toast(t('Could not cancel the batch: {reason}', { reason: reasonOf(err) }), 'error');
      }
      await farm.readBatches();
    },
    openFolder: (folder) => {
      void jobs.openFolder(folder).catch((err: unknown) => ctx.toast(t('Could not open the folder: {reason}', { reason: reasonOf(err) }), 'error'));
    },
  };

  const openWindow = (): void => {
    if (!win) {
      const w = new FarmWindow(ctx.slots.overlayRoot, farm, hooks);
      store.onChange(() => w.repaintForm());
      output.onChange(() => w.repaintForm());
      win = w;
    }
    void store.reload();
    win.show();
  };

  for (const type of ['document.changed', 'scene.changed', 'ui.workspace.loaded']) ctx.events.on(type, () => { if (win?.open) store.schedule(150); });
  farm.on((topic) => { if (topic === 'batches') follow(); });
  farm.onEnded((b) => {
    const name = batchName(b);
    const open = { label: t('Open Folder'), run: () => hooks.openFolder(b.folder) };
    if (b.state === 'done') ctx.toast(t('Farm batch finished: {name}, {n} pictures', { name, n: b.done }), 'info', open);
    else if (b.state === 'failed') ctx.toast(t('Farm batch finished with {n} failed: {name}', { n: b.failed, name }), 'error', open);
    else if (b.state === 'cancelled') ctx.toast(t('Farm batch cancelled: {name}', { name }), 'info');
  });

  ctx.registry.registerCommand({
    id: FARM_COMMAND,
    label: 'Render Farm...',
    group: 'Render',
    description: 'Render a batch on other machines: the farm token, the workers and the batches sent to them.',
    checked: () => win?.open === true,
    run: (args) => { if (win?.open && args?.open !== true) win.close(); else openWindow(); },
  });
  ctx.registry.registerMenu({ id: 'render', items: [{ command: FARM_COMMAND, section: 2 }] });
}
