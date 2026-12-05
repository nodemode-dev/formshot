import { t } from '../../i18n';
import { FORMATS, output } from '../render/output';
import { rendersFolder, store } from '../render/store';
import type { FarmFormat, JobsKind, SubmitArgs } from './service';

export interface Plan { jobs: JobsKind; frames: string; step: number }

const PLAN_KEY = 'formshot.farm.plan';
const KINDS: readonly JobsKind[] = ['current', 'shots', 'configs', 'frames'];
const FARM_FORMATS: readonly FarmFormat[] = ['png', 'jpeg', 'exr'];
const RANGE = /^\s*(\d+)\s*-\s*(\d+)\s*$/;

export const JOB_CHOICES: ReadonlyArray<readonly [JobsKind, string]> = [
  ['current', 'Current view'], ['shots', 'All shots'], ['configs', 'All configurations'], ['frames', 'Frame range'],
];

function readPlan(): Plan {
  const d: Plan = { jobs: 'current', frames: '1-24', step: 1 };
  try {
    const raw = JSON.parse(localStorage.getItem(PLAN_KEY) ?? 'null') as Partial<Plan> | null;
    if (!raw || typeof raw !== 'object') return d;
    return {
      jobs: KINDS.includes(raw.jobs as JobsKind) ? raw.jobs as JobsKind : d.jobs,
      frames: typeof raw.frames === 'string' ? raw.frames : d.frames,
      step: typeof raw.step === 'number' && raw.step >= 1 ? Math.round(raw.step) : d.step,
    };
  } catch {
    return d;
  }
}

class PlanStore {
  value: Plan = readPlan();
  private readonly fns = new Set<() => void>();

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  set(patch: Partial<Plan>): void {
    this.value = { ...this.value, ...patch };
    for (const fn of this.fns) fn();
    this.keep();
  }

  private keep(): void {
    try { localStorage.setItem(PLAN_KEY, JSON.stringify(this.value)); } catch { return; }
  }
}

export const plan = new PlanStore();

const absolute = (p: string): boolean => p.startsWith('/') || /^[a-zA-Z]:[\\/]/.test(p) || p.startsWith('\\\\');

export const farmFolder = (): string => output.value.folder.trim() || rendersFolder(store.path);

export function rangeProblem(frames: string): string {
  const m = RANGE.exec(frames);
  if (!m) return t('Write the frame range as first-last, such as 1-48.');
  if (Number(m[1]) > Number(m[2])) return t('The first frame comes after the last one.');
  return '';
}

export function planProblem(): string {
  if (!store.loaded) return store.error || t('Reading the Final Render settings...');
  if (!store.hasDocument) return t('Open or start a project first.');
  const f = output.value.format;
  if (!FARM_FORMATS.includes(f as FarmFormat)) return t('The farm writes PNG, JPEG or OpenEXR. Choose one of them under Image file in Final Render.');
  const folder = farmFolder();
  if (!folder) return t('Choose an output folder in Final Render first: this project has not been saved, so it has no folder of its own.');
  if (!absolute(folder)) return t('The output folder must be a full path, such as {example}.', { example: '/Users/me/Renders' });
  if (plan.value.jobs === 'frames') return rangeProblem(plan.value.frames);
  return '';
}

export function submitArgs(): SubmitArgs {
  const v = store.values;
  const p = plan.value;
  const args: SubmitArgs = {
    jobs: p.jobs, folder: farmFolder(), width: v.width, height: v.height, samples: v.samples, format: output.value.format as FarmFormat,
  };
  if (p.jobs === 'frames') {
    const m = RANGE.exec(p.frames);
    if (m) args.frames = `${m[1]}-${m[2]}`;
    if (p.step > 1) args.step = p.step;
  }
  return args;
}

export function planSummary(): string {
  const v = store.values;
  const fmt = FORMATS.find(([f]) => f === output.value.format)?.[1] ?? output.value.format;
  return t('{width} × {height}, {samples} samples, {format}, into {folder}', { width: v.width, height: v.height, samples: v.samples, format: fmt, folder: farmFolder() || '?' });
}
