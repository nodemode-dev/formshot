import { t } from '../../i18n';
import type { BatchState, BatchStatus, JobState, WorkerInfo, WorkerState } from './service';

export type Tone = 'ok' | 'busy' | 'bad' | 'off' | 'wait';

export function workerLabel(s: WorkerState): string {
  switch (s) {
    case 'ready': return t('Ready');
    case 'busy': return t('Rendering');
    case 'unreachable': return t('Unreachable');
    case 'refused': return t('Refused');
    default: return t('Connecting');
  }
}

export function workerTone(s: WorkerState): Tone {
  return s === 'ready' ? 'ok' : s === 'busy' ? 'busy' : s === 'connecting' ? 'wait' : 'bad';
}

export function jobLabel(s: JobState): string {
  switch (s) {
    case 'sending': return t('Sending');
    case 'rendering': return t('Rendering');
    case 'done': return t('Done');
    case 'failed': return t('Failed');
    case 'cancelled': return t('Cancelled');
    default: return t('Queued');
  }
}

export function jobTone(s: JobState): Tone {
  return s === 'done' ? 'ok' : s === 'sending' || s === 'rendering' ? 'busy' : s === 'failed' ? 'bad' : 'off';
}

export function batchLabel(s: BatchState): string {
  switch (s) {
    case 'done': return t('Done');
    case 'failed': return t('Failed');
    case 'cancelled': return t('Cancelled');
    default: return t('Running');
  }
}

export function batchTone(s: BatchState): Tone {
  return s === 'done' ? 'ok' : s === 'failed' ? 'bad' : s === 'cancelled' ? 'off' : 'busy';
}

export function workerDetail(w: WorkerInfo): string {
  if (w.error && (w.state === 'unreachable' || w.state === 'refused')) return w.error;
  if (w.state === 'unreachable') return t('Not answering. FormShot tries again on its own.');
  if (w.state === 'refused') return t('It answered but refused the handshake: most often it has a different farm token.');
  if (w.state === 'connecting' && !w.cores) return t('Connecting...');
  const parts = [w.cores === 1 ? t('1 core') : t('{n} cores', { n: w.cores })];
  if (w.slots) parts.push(w.slots === 1 ? t('1 slot') : t('{n} slots', { n: w.slots }));
  if (w.devices.length) parts.push(w.devices.join(', '));
  if (w.jobs.length) parts.push(t('rendering {jobs}', { jobs: w.jobs.map((j) => `#${j}`).join(', ') }));
  return parts.join(' · ');
}

export function batchCounts(b: BatchStatus): string {
  const base = t('{done} of {total} done', { done: b.done, total: b.total });
  const extra: string[] = [];
  if (b.failed) extra.push(t('{n} failed', { n: b.failed }));
  if (b.cancelled) extra.push(t('{n} cancelled', { n: b.cancelled }));
  return extra.length ? `${base}, ${extra.join(', ')}` : base;
}

export function batchProgress(b: BatchStatus): number {
  if (!b.jobs.length) return b.total ? (b.done + b.failed + b.cancelled) / b.total : 0;
  const sum = b.jobs.reduce((acc, j) => acc + (j.state === 'done' || j.state === 'failed' || j.state === 'cancelled' ? 1 : j.progress), 0);
  return sum / b.jobs.length;
}

export function batchName(b: BatchStatus): string {
  return b.label || t('Batch {id}', { id: b.id });
}

export function seconds(v: number | null): string {
  if (v === null) return '';
  if (v < 60) return `${v.toFixed(1)} s`;
  const m = Math.floor(v / 60);
  return `${m} min ${Math.round(v - m * 60)} s`;
}
