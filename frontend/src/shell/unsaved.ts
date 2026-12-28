import { api } from './api';
import { Dialog, confirmDialog } from './dialog';
import { inTauri } from './dom';
import { toast } from './toast';
import { parseSummary, type DocumentSummary } from '../engine/types';
import { t } from '../i18n';

const ANSWER_MS = 8000;
const EXIT_EVENT = 'formshot://exit-requested';

let asking = false;
let discarded = -1;

export const unsavedQuestionOpen = (): boolean => asking;
export const discardedRevision = (): number => discarded;

async function saveOpen(doc: DocumentSummary): Promise<boolean> {
  try {
    const args: Record<string, unknown> = {};
    if (!doc.path && inTauri()) {
      const { invoke } = await import('@tauri-apps/api/core');
      const picked = await invoke<string | null>('plugin:dialog|save', { options: { defaultPath: `${doc.title || 'Untitled'}.fshot`, filters: [{ name: 'FormShot', extensions: ['fshot'] }] } });
      if (!picked) return false;
      args.path = picked;
    }
    await api.dispatch('file.save', args);
    return true;
  } catch (err) {
    toast(err instanceof Error ? err.message : String(err), 'error');
    return false;
  }
}

function choose(doc: DocumentSummary, revision: number): Promise<boolean> {
  return new Promise((resolve) => {
    const d = new Dialog('Save your changes?');
    let answered = false;
    const answer = (go: boolean): void => { answered = true; d.close(); resolve(go); };
    const p = document.createElement('p');
    p.textContent = t('The open project has changes that are not saved.');
    d.body.appendChild(p);
    d.onClose = () => { if (!answered) resolve(false); };
    d.action('Cancel', () => d.close());
    d.action('Do not save', () => { discarded = revision; answer(true); }, 'danger');
    const save = d.action('Save', async () => {
      answered = true;
      d.close();
      resolve(await saveOpen(doc));
    }, 'primary');
    d.open();
    save.focus();
  });
}

async function ask(): Promise<boolean> {
  let summary;
  try {
    summary = parseSummary(await api.dispatch('scene.summary', {}, { timeoutMs: ANSWER_MS }));
  } catch {
    return confirmDialog('Save your changes?', 'The engine did not answer, so unsaved changes cannot be checked.', { ok: 'Continue', danger: true });
  }
  const doc = summary?.document;
  if (!summary || !doc?.dirty) return true;
  return choose(doc, summary.revision);
}

export async function settleUnsaved(): Promise<boolean> {
  if (asking) return false;
  asking = true;
  try {
    return await ask();
  } finally {
    asking = false;
  }
}

export async function quitAfterAsking(): Promise<void> {
  if (asking) return;
  const go = await settleUnsaved();
  const { invoke } = await import('@tauri-apps/api/core');
  await invoke('confirm_exit', { cancel: !go });
}

export async function listenForExit(): Promise<void> {
  if (!inTauri()) return;
  try {
    const { listen } = await import('@tauri-apps/api/event');
    const { invoke } = await import('@tauri-apps/api/core');
    await listen(EXIT_EVENT, () => { void quitAfterAsking().catch((err: unknown) => toast(err instanceof Error ? err.message : String(err), 'error')); });
    await invoke('listen_for_exit');
  } catch (err) {
    console.error(err);
  }
}
