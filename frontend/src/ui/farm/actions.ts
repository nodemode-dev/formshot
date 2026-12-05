import { t } from '../../i18n';
import { errorText, store } from '../render/store';
import { planProblem, submitArgs } from './plan';
import { submitBatch } from './service';
import { farm } from './store';
import type { SendResult } from './form';

export const FARM_COMMAND = 'render.farm';

export const reasonOf = (err: unknown): string => errorText(err).replace(/^farm\.[a-z_]+:\s*/, '');

let held: (() => void) | null = null;

export function follow(): void {
  if (held || !farm.running()) return;
  held = farm.use();
  const off = farm.on((topic) => {
    if (topic !== 'batches' || farm.running()) return;
    off();
    held?.();
    held = null;
  });
}

export function blocked(): string {
  if (farm.available === false) return t('This engine has no render farm. FormShot 0.14.0 or later renders on other machines.');
  if (farm.available === null) return t('Looking for the render farm...');
  if (farm.token && !farm.token.exists) return t('Create or import a farm token first: workers only accept a dispatcher with the same token.');
  if (farm.workersLoaded && farm.workers.length === 0) return t('Add a worker first: the machines that render are listed under Workers in Render Farm.');
  return '';
}

export async function sendPlan(): Promise<SendResult> {
  try {
    if (!store.loaded) await store.reload();
    const why = blocked() || planProblem();
    if (why) return { text: why, error: true };
    const id = await submitBatch(submitArgs());
    await farm.readBatches();
    follow();
    const b = farm.batch(id);
    const n = b?.total ?? 0;
    return { text: n === 1 ? t('Batch {id} sent to the farm: 1 job.', { id }) : t('Batch {id} sent to the farm: {n} jobs.', { id, n }), error: false };
  } catch (err) {
    return { text: t('The farm did not take the batch: {reason}', { reason: reasonOf(err) }), error: true };
  }
}
