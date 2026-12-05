import { api } from '../../shell/api';
import { t } from '../../i18n';

export type WorkerState = 'connecting' | 'ready' | 'busy' | 'unreachable' | 'refused';
export type JobState = 'queued' | 'sending' | 'rendering' | 'done' | 'failed' | 'cancelled';
export type BatchState = 'running' | 'done' | 'failed' | 'cancelled';
export type JobsKind = 'current' | 'shots' | 'configs' | 'frames';
export type FarmFormat = 'png' | 'jpeg' | 'exr';

export interface WorkerInfo {
  address: string; name: string; version: string; state: WorkerState;
  cores: number; slots: number; devices: string[]; jobs: number[]; error: string;
}

export interface JobStatus {
  id: number; name: string; state: JobState; worker: string; progress: number;
  attempts: number; file: string; error: string; seconds: number | null;
}

export interface BatchStatus {
  id: number; label: string; state: BatchState; folder: string;
  total: number; done: number; failed: number; cancelled: number; jobs: JobStatus[];
}

export interface TokenStatus { exists: boolean; fingerprint: string; problem: string }

export interface SubmitArgs {
  jobs: JobsKind; frames?: string; step?: number; folder: string;
  width: number; height: number; samples: number; format: FarmFormat;
}

export const COMMANDS = {
  workers: 'farm.workers', add: 'farm.add_worker', remove: 'farm.remove_worker', token: 'farm.token',
  submit: 'farm.submit', status: 'farm.status', cancel: 'farm.cancel',
} as const;

type Obj = Record<string, unknown>;

const WORKER_STATES: readonly WorkerState[] = ['connecting', 'ready', 'busy', 'unreachable', 'refused'];
const JOB_STATES: readonly JobState[] = ['queued', 'sending', 'rendering', 'done', 'failed', 'cancelled'];
const BATCH_STATES: readonly BatchState[] = ['running', 'done', 'failed', 'cancelled'];

const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const str = (v: unknown): string => (typeof v === 'string' ? v : '');
const num = (v: unknown, d = 0): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const list = (v: unknown): unknown[] => (Array.isArray(v) ? v : []);
const oneOf = <T extends string>(v: unknown, all: readonly T[], d: T): T => (all.includes(v as T) ? v as T : d);

export function asWorker(raw: unknown): WorkerInfo | null {
  const w = obj(raw);
  const address = str(w.address);
  if (!address) return null;
  return {
    address,
    name: str(w.name),
    version: str(w.version),
    state: oneOf(w.state, WORKER_STATES, 'connecting'),
    cores: Math.max(0, Math.round(num(w.cores))),
    slots: Math.max(0, Math.round(num(w.slots))),
    devices: list(w.devices).filter((d): d is string => typeof d === 'string'),
    jobs: list(w.jobs).filter((j): j is number => typeof j === 'number'),
    error: str(w.error),
  };
}

function asJob(raw: unknown): JobStatus | null {
  const j = obj(raw);
  if (typeof j.id !== 'number') return null;
  return {
    id: j.id,
    name: str(j.name) || `#${j.id}`,
    state: oneOf(j.state, JOB_STATES, 'queued'),
    worker: str(j.worker),
    progress: Math.min(1, Math.max(0, num(j.progress))),
    attempts: Math.max(0, Math.round(num(j.attempts))),
    file: str(j.file),
    error: str(j.error),
    seconds: typeof j.seconds === 'number' && Number.isFinite(j.seconds) ? j.seconds : null,
  };
}

export function asBatch(raw: unknown): BatchStatus | null {
  const b = obj(raw);
  if (typeof b.id !== 'number') return null;
  const jobs = list(b.jobs).map(asJob).filter((j): j is JobStatus => j !== null);
  const count = (s: JobState): number => jobs.filter((j) => j.state === s).length;
  return {
    id: b.id,
    label: str(b.label),
    state: oneOf(b.state, BATCH_STATES, 'running'),
    folder: str(b.folder),
    total: Math.round(num(b.total, jobs.length)),
    done: Math.round(num(b.done, count('done'))),
    failed: Math.round(num(b.failed, count('failed'))),
    cancelled: Math.round(num(b.cancelled, count('cancelled'))),
    jobs,
  };
}

const TIMEOUT = { timeoutMs: 15000 };

export async function readWorkers(): Promise<WorkerInfo[]> {
  const raw = await api.dispatch<unknown>(COMMANDS.workers, {}, TIMEOUT);
  const items = Array.isArray(raw) ? raw : list(obj(raw).workers);
  return items.map(asWorker).filter((w): w is WorkerInfo => w !== null);
}

export async function addWorker(address: string): Promise<WorkerInfo | null> {
  const raw = await api.dispatch<unknown>(COMMANDS.add, { address }, TIMEOUT);
  return asWorker(obj(raw).worker ?? raw);
}

export async function removeWorker(address: string): Promise<void> {
  await api.dispatch<unknown>(COMMANDS.remove, { address }, TIMEOUT);
}

function asToken(raw: unknown): TokenStatus {
  const r = obj(raw);
  const s = 'status' in r ? obj(r.status) : r;
  return { exists: s.exists === true, fingerprint: str(s.fingerprint), problem: str(s.problem) };
}

export async function readToken(): Promise<TokenStatus> {
  return asToken(await api.dispatch<unknown>(COMMANDS.token, { action: 'status' }, TIMEOUT));
}

export async function tokenAction(action: 'create' | 'import' | 'export', path?: string): Promise<TokenStatus | null> {
  const args: Obj = { action };
  if (path !== undefined) args.path = path;
  const raw = obj(await api.dispatch<unknown>(COMMANDS.token, args, TIMEOUT));
  return 'exists' in raw || 'status' in raw ? asToken(raw) : null;
}

export async function submitBatch(args: SubmitArgs): Promise<number> {
  const raw = await api.dispatch<unknown>(COMMANDS.submit, { ...args }, { timeoutMs: 120000 });
  if (typeof raw === 'number') return raw;
  const r = obj(raw);
  const id = typeof r.batch === 'number' ? r.batch : typeof r.id === 'number' ? r.id : obj(r.batch).id;
  if (typeof id !== 'number') throw new Error(t('The engine answered without a batch id.'));
  return id;
}

export async function readBatches(): Promise<BatchStatus[]> {
  const raw = await api.dispatch<unknown>(COMMANDS.status, {}, TIMEOUT);
  const items = Array.isArray(raw) ? raw : 'batches' in obj(raw) ? list(obj(raw).batches) : [raw];
  return items.map(asBatch).filter((b): b is BatchStatus => b !== null);
}

export async function readBatch(id: number): Promise<BatchStatus | null> {
  return asBatch(await api.dispatch<unknown>(COMMANDS.status, { batch: id }, TIMEOUT));
}

export async function cancelBatch(id: number): Promise<void> {
  await api.dispatch<unknown>(COMMANDS.cancel, { batch: id }, TIMEOUT);
}
