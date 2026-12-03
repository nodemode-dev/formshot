import { api, ApiError } from '../../shell/api';
import { t } from '../../i18n';

export const COMMANDS = {
  probe: 'import.probe',
  start: 'import.start',
  status: 'import.status',
  cancel: 'import.cancel',
  direct: 'file.import',
  reimport: 'file.reimport',
  summary: 'scene.summary',
} as const;

export type Units = 'auto' | 'mm' | 'cm' | 'm' | 'in' | 'ft';
export type UpAxis = 'auto' | 'y' | 'z';
export type CadQuality = 'draft' | 'medium' | 'high' | 'ultra';
export const UNITS: readonly Units[] = ['auto', 'mm', 'cm', 'm', 'in', 'ft'];
export const CAD_QUALITIES: readonly CadQuality[] = ['draft', 'medium', 'high', 'ultra'];

export interface ImportOptions {
  units: Units;
  up_axis: UpAxis;
  stand_on_floor: boolean;
  center: boolean;
  frame: boolean;
  merge: boolean;
  cad_quality?: CadQuality;
}

export interface Probe {
  format: string;
  unitsDeclared: string;
  unitsGuess: string;
  unitGuessed: boolean;
  upAxis: string;
  size: [number, number, number] | null;
  triangles: number | null;
  meshes: number | null;
  nodes: number | null;
  materials: number | null;
  warnings: string[];
}

export type JobState = 'running' | 'done' | 'failed' | 'cancelled';

export interface Progress { stage: string; fraction: number | null }

export interface Outcome { state: 'done' | 'failed' | 'cancelled'; result: unknown; error: string }

const POLL_MS = 200;
const POLL_FAILURES = 5;

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const str = (v: unknown): string => (typeof v === 'string' ? v : '');
const count = (v: unknown): number | null => (typeof v === 'number' && Number.isFinite(v) ? v : Array.isArray(v) ? v.length : null);

function vec(v: unknown): [number, number, number] | null {
  if (!Array.isArray(v) || v.length < 3) return null;
  const n = v.slice(0, 3).map(Number);
  return n.every(Number.isFinite) ? [n[0], n[1], n[2]] : null;
}

export function parseProbe(raw: unknown): Probe {
  const o = obj(raw);
  const b = obj(o.bounds);
  const lo = vec(b.min), hi = vec(b.max);
  const warnings = Array.isArray(o.warnings) ? o.warnings.map((w) => (typeof w === 'string' ? w : str(obj(w).message))).filter(Boolean) : [];
  return {
    format: str(o.format),
    unitsDeclared: str(o.units_declared),
    unitsGuess: str(o.units_guess),
    unitGuessed: o.unit_guessed === true,
    upAxis: str(o.up_axis),
    size: lo && hi ? [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]] : null,
    triangles: count(o.triangles),
    meshes: count(o.meshes),
    nodes: count(o.nodes),
    materials: count(o.materials),
    warnings,
  };
}

export function errorText(err: unknown): string {
  if (err instanceof ApiError || err instanceof Error) return err.message;
  return String(err);
}

class Catalogue {
  state: 'unknown' | 'ready' | 'down' = 'unknown';
  reason = '';
  private names = new Set<string>();
  private loading: Promise<void> | null = null;
  private readonly fns = new Set<() => void>();

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }
  has(name: string): boolean { return this.names.has(name); }

  load(): Promise<void> {
    if (this.loading) return this.loading;
    this.loading = api.catalogue({ timeoutMs: 8000 }).then((cat) => {
      this.names = new Set(cat.commands.map((c) => c.name).filter((n) => typeof n === 'string'));
      this.state = 'ready';
      this.reason = '';
    }).catch((err: unknown) => {
      this.state = 'down';
      this.reason = errorText(err);
    }).finally(() => {
      this.loading = null;
      for (const fn of this.fns) fn();
    });
    return this.loading;
  }

  why(name: string): string {
    if (this.state === 'unknown') return t('Waiting for the engine');
    if (this.state === 'down') return this.reason || t('The engine is not available');
    if (!this.has(name)) return t('The engine has no command {name} yet', { name });
    return '';
  }

  canImport(): boolean { return this.state === 'ready' && (this.has(COMMANDS.start) || this.has(COMMANDS.direct)); }
  importReason(): string { return this.has(COMMANDS.start) ? '' : this.why(COMMANDS.direct); }
}

export const catalogue = new Catalogue();

export async function probe(path: string): Promise<Probe> {
  return parseProbe(await api.dispatch(COMMANDS.probe, { path }, { timeoutMs: 120000 }));
}

function args(path: string, o: ImportOptions): Obj {
  const out: Obj = { path, units: o.units, up_axis: o.up_axis, stand_on_floor: o.stand_on_floor, center: o.center, frame: o.frame, merge: o.merge };
  if (o.cad_quality) out.cad_quality = o.cad_quality;
  const template = document.querySelector<HTMLSelectElement>('.fsh-imp select[data-o="template"]')?.value;
  if (template) out.template = template;
  return out;
}

const sleep = (ms: number): Promise<void> => new Promise((r) => window.setTimeout(r, ms));

export class ImportJob {
  private job: unknown = null;
  private cancelAsked = false;
  readonly cancellable: boolean;

  constructor(private readonly path: string, private readonly options: ImportOptions, private readonly onProgress: (p: Progress) => void) {
    this.cancellable = catalogue.has(COMMANDS.start) && catalogue.has(COMMANDS.cancel);
  }

  async run(): Promise<Outcome> {
    if (!catalogue.has(COMMANDS.start)) return this.direct();
    let started: Obj;
    try {
      started = obj(await api.dispatch(COMMANDS.start, args(this.path, this.options)));
    } catch (err) {
      return { state: 'failed', result: null, error: errorText(err) };
    }
    this.job = started.job ?? null;
    if (this.job === null) return { state: 'failed', result: null, error: t('The engine did not start an import job') };
    if (this.cancelAsked) void this.sendCancel();
    let failures = 0;
    for (;;) {
      await sleep(POLL_MS);
      let s: Obj;
      try {
        s = obj(await api.dispatch(COMMANDS.status, { job: this.job }, { timeoutMs: 15000 }));
        failures = 0;
      } catch (err) {
        if (++failures >= POLL_FAILURES) return { state: 'failed', result: null, error: errorText(err) };
        continue;
      }
      const state = str(s.state) as JobState;
      const fraction = typeof s.fraction === 'number' && Number.isFinite(s.fraction) ? Math.min(1, Math.max(0, s.fraction)) : null;
      this.onProgress({ stage: str(s.stage), fraction });
      if (state === 'done') return { state, result: s.result ?? null, error: '' };
      if (state === 'cancelled') return { state, result: null, error: '' };
      if (state === 'failed') return { state, result: null, error: str(s.error) || str(obj(s.error).message) || t('The import failed') };
    }
  }

  cancel(): void {
    if (!this.cancellable || this.cancelAsked) return;
    this.cancelAsked = true;
    if (this.job !== null) void this.sendCancel();
  }

  private async sendCancel(): Promise<void> {
    try { await api.dispatch(COMMANDS.cancel, { job: this.job }); } catch { return; }
  }

  private async direct(): Promise<Outcome> {
    this.onProgress({ stage: 'importing', fraction: null });
    try {
      const result = await api.dispatch(COMMANDS.direct, args(this.path, this.options), { timeoutMs: 600000 });
      return { state: 'done', result, error: '' };
    } catch (err) {
      return { state: 'failed', result: null, error: errorText(err) };
    }
  }
}

export interface ResultCounts { parts: number | null; triangles: number | null; warnings: string[] }

export function resultCounts(raw: unknown): ResultCounts {
  const o = obj(raw);
  const report = obj(o.report);
  const pick = (...vals: unknown[]): number | null => { for (const v of vals) { const n = count(v); if (n !== null) return n; } return null; };
  const w = Array.isArray(report.warnings) ? report.warnings : Array.isArray(o.warnings) ? o.warnings : [];
  return {
    parts: pick(o.parts, o.meshes, o.created, report.meshes),
    triangles: pick(o.triangles, report.triangles),
    warnings: w.map((x) => (typeof x === 'string' ? x : str(obj(x).message))).filter(Boolean),
  };
}
