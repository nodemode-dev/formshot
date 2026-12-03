import { t } from '../../i18n';
import type { WasmEngine, WasmScene, WasmViewport } from './wasm';

export const CHECK_WIDTH = 32;
export const CHECK_HEIGHT = 18;
export const CHECK_SAMPLES = 64;
const CPU_STEP = 4;
const STORE_KEY = 'formshot.gpuview.selfcheck';
const FORCE_PARAM = 'gpuview-check';

export interface CheckVerdict {
  ok: boolean;
  rel?: number;
  mad?: number;
  mean?: number;
  worst?: number;
  nonfinite?: number;
  tolerance?: number;
  reason?: string;
}

export interface CheckOutcome {
  sceneClass: string;
  ran: boolean;
  ok: boolean;
  reason: string;
  verdict: CheckVerdict | null;
  gpuMs: number;
  cpuMs: number;
  totalMs: number;
}

interface Failure { reason: string; sceneClass: string; at: string }

interface MachineRecord { passed: string[]; failed: Failure | null }

type Store = Record<string, MachineRecord>;

function readStore(): Store {
  try {
    const v: unknown = JSON.parse(localStorage.getItem(STORE_KEY) || '{}');
    return v && typeof v === 'object' && !Array.isArray(v) ? v as Store : {};
  } catch {
    return {};
  }
}

function writeStore(s: Store): void {
  try { localStorage.setItem(STORE_KEY, JSON.stringify(s)); } catch { return; }
}

function machineKey(version: string, adapter: string): string {
  return `${version}|${adapter || 'webgpu'}`;
}

function record(version: string, adapter: string): MachineRecord {
  const r = readStore()[machineKey(version, adapter)];
  return { passed: Array.isArray(r?.passed) ? r.passed.filter((x) => typeof x === 'string') : [], failed: r?.failed && typeof r.failed.reason === 'string' ? r.failed : null };
}

function save(version: string, adapter: string, r: MachineRecord): void {
  const s = readStore();
  s[machineKey(version, adapter)] = r;
  writeStore(s);
}

function forced(): string {
  return new URLSearchParams(window.location.search).get(FORCE_PARAM) ?? '';
}

let seenVersion = '';

export function checkFailure(version: string, adapter: string): string {
  seenVersion = version;
  if (forced() === 'reset') { save(version, adapter, { passed: [], failed: null }); return ''; }
  return record(version, adapter).failed?.reason ?? '';
}

export function checkNote(): string {
  if (!seenVersion) return '';
  const s = readStore();
  const hit = Object.entries(s).filter(([k, r]) => k.startsWith(`${seenVersion}|`) && r?.failed && typeof r.failed.reason === 'string').map(([, r]) => r.failed as Failure)
    .sort((a, b) => (a.at < b.at ? 1 : -1))[0];
  return hit ? t('WebGPU in the window is off on this computer: {reason}', { reason: hit.reason }) : '';
}

export function needsCheck(engine: WasmEngine, viewport: WasmViewport, scene: WasmScene, version: string, adapter: string): string {
  if (!engine.CpuCheck || !engine.scene_check_class || !viewport.self_check) return '';
  const cls = engine.scene_check_class(scene);
  const f = forced();
  if (f === 'mismatch' || f === 'always') return cls;
  return record(version, adapter).passed.includes(cls) ? '' : cls;
}

const pause = (): Promise<void> => new Promise((r) => window.setTimeout(r, 0));

function spoil(gpu: Float32Array): Float32Array {
  const out = new Float32Array(gpu.length);
  for (let i = 0; i < gpu.length; i += 1) out[i] = (i / 3) % 4 === 0 ? gpu[i] * 6 : gpu[i] * 0.4;
  return out;
}

export async function runCheck(engine: WasmEngine, viewport: WasmViewport, scene: WasmScene, sceneClass: string, version: string, adapter: string): Promise<CheckOutcome> {
  const begun = performance.now();
  const out: CheckOutcome = { sceneClass, ran: false, ok: true, reason: '', verdict: null, gpuMs: 0, cpuMs: 0, totalMs: 0 };
  if (!engine.CpuCheck || !viewport.self_check) return out;
  out.ran = true;
  const cpu = new engine.CpuCheck(scene, CHECK_WIDTH, CHECK_HEIGHT, CHECK_SAMPLES);
  try {
    let got: Float32Array | null = null;
    let gpuError = '';
    const gpuWork = viewport.self_check(scene, CHECK_WIDTH, CHECK_HEIGHT, CHECK_SAMPLES).then((g) => {
      got = g;
      out.gpuMs = Math.round(performance.now() - begun);
    }, (e: unknown) => { gpuError = e instanceof Error ? e.message : String(e); });
    while (!cpu.finished()) {
      cpu.step(CPU_STEP);
      await pause();
    }
    out.cpuMs = Math.round(cpu.seconds() * 1000);
    await gpuWork;
    const gpu = got as Float32Array | null;
    if (!gpu) {
      out.ok = false;
      out.reason = t('The GPU self-check did not finish: {reason}', { reason: gpuError || 'no result' });
    } else {
      const v = JSON.parse(cpu.compare(forced() === 'mismatch' ? spoil(gpu) : gpu)) as CheckVerdict;
      out.verdict = v;
      out.ok = v.ok === true;
      if (!out.ok) {
        const pct = typeof v.rel === 'number' && Number.isFinite(v.rel) ? (v.rel * 100).toFixed(1) : '?';
        out.reason = t('The GPU path tracer drew a test view {percent}% away from the reference renderer', { percent: pct });
      }
    }
  } finally {
    cpu.free();
  }
  out.totalMs = Math.round(performance.now() - begun);
  const r = record(version, adapter);
  if (out.ok) {
    if (!r.passed.includes(sceneClass)) r.passed.push(sceneClass);
  } else {
    r.failed = { reason: out.reason, sceneClass, at: new Date().toISOString() };
  }
  save(version, adapter, r);
  return out;
}
