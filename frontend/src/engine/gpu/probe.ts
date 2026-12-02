import { t } from '../../i18n';
import { loadEngine, packagePresent, type WasmEngine } from './wasm';

export type GpuPreference = 'auto' | 'force' | 'off';

export const PREF_KEY = 'formshot.gpuview';
const SIDE_KEY = 'formshot.gpuview.maxSide';
const DEFAULT_MAX_SIDE = 1280;

export interface Refusal { kind: 'feature' | 'limit'; code: string; message: string }

export interface ProbeResult {
  ok: boolean;
  reason: string;
  engine: WasmEngine | null;
  adapter: string;
  refusals: Refusal[];
}

interface GpuAdapterInfoLike { vendor?: string; architecture?: string; device?: string; description?: string }
interface GpuAdapterLike { info?: GpuAdapterInfoLike; requestAdapterInfo?: () => Promise<GpuAdapterInfoLike> }
interface GpuLike { requestAdapter(opts?: Record<string, unknown>): Promise<GpuAdapterLike | null> }

export function preference(): GpuPreference {
  const url = new URLSearchParams(window.location.search).get('gpuview');
  const raw = url ?? (() => { try { return localStorage.getItem(PREF_KEY); } catch { return null; } })();
  return raw === 'force' || raw === 'off' ? raw : 'auto';
}

export function maxSide(): number {
  let v = NaN;
  try { v = Number(localStorage.getItem(SIDE_KEY)); } catch { v = NaN; }
  return Number.isFinite(v) && v >= 64 ? Math.min(8192, Math.floor(v)) : DEFAULT_MAX_SIDE;
}

export function parseRefusals(json: string): Refusal[] {
  try {
    const v: unknown = JSON.parse(json);
    if (!Array.isArray(v)) return [];
    return v.filter((r): r is Refusal => !!r && typeof r === 'object' && typeof (r as Refusal).code === 'string')
      .map((r) => ({ kind: r.kind === 'limit' ? 'limit' : 'feature', code: r.code, message: String(r.message ?? '') }));
  } catch {
    return [];
  }
}

export function refusalText(list: Refusal[]): string {
  return list.map((r) => r.message || r.code).join('; ');
}

function adapterName(info: GpuAdapterInfoLike | undefined): string {
  if (!info) return '';
  return [info.description, info.vendor, info.architecture, info.device].filter((s) => typeof s === 'string' && s).join(' ').trim();
}

let running: Promise<ProbeResult> | null = null;

async function run(): Promise<ProbeResult> {
  const fail = (reason: string, engine: WasmEngine | null = null, adapter = '', refusals: Refusal[] = []): ProbeResult => ({ ok: false, reason, engine, adapter, refusals });
  const pref = preference();
  if (pref === 'off') return fail(t('WebGPU in the window is turned off'));
  const gpu = (navigator as Navigator & { gpu?: GpuLike }).gpu;
  if (!gpu) return fail(t('This window has no WebGPU (navigator.gpu is missing)'));
  let adapter: GpuAdapterLike | null = null;
  try { adapter = await gpu.requestAdapter({ powerPreference: 'high-performance' }); } catch { adapter = null; }
  if (!adapter) return fail(t('WebGPU found no usable adapter'));
  let info = adapter.info;
  if (!info && adapter.requestAdapterInfo) { try { info = await adapter.requestAdapterInfo(); } catch { info = undefined; } }
  const name = adapterName(info);
  if (!packagePresent()) return fail(t('The browser engine package is not built (run ./formshot engine wasm)'), null, name);
  let engine: WasmEngine;
  try { engine = await loadEngine(); } catch (err) {
    return fail(t('The browser engine did not load: {reason}', { reason: err instanceof Error ? err.message : String(err) }), null, name);
  }
  const session = new engine.Session();
  const scene = session.scene();
  const refusals = parseRefusals(engine.scene_refusals(scene));
  scene.free();
  session.free();
  if (refusals.length && pref !== 'force') {
    return fail(t('The GPU engine refuses this work: {reason}', { reason: refusalText(refusals) }), engine, name, refusals);
  }
  return { ok: true, reason: '', engine, adapter: name, refusals };
}

export function probe(): Promise<ProbeResult> {
  running ??= run();
  return running;
}
