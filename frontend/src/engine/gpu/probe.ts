import { t } from '../../i18n';
import { getCommand } from '../../shell/registry';
import { checkFailure } from './selfcheck';
import { loadEngine, packagePresent, type WasmEngine } from './wasm';

export type GpuPreference = 'auto' | 'force' | 'off';
export type ViewportEngineChoice = 'auto' | 'window' | 'streamed';

export const PREF_KEY = 'formshot.gpuview';
export const ENGINE_KEY = 'formshot.viewportEngine';
const FAILED_KEY = 'formshot.viewportEngine.failed';
const SIDE_KEY = 'formshot.gpuview.maxSide';
const GUARD_KEY = 'formshot.viewportEngine.guardMs';
const DEFAULT_MAX_SIDE = 1280;
const DEFAULT_GUARD_MS = 45000;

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

function stored(key: string): string | null {
  try { return localStorage.getItem(key); } catch { return null; }
}

function choiceOf(raw: unknown): ViewportEngineChoice | null {
  if (raw === 'auto' || raw === 'window' || raw === 'streamed') return raw;
  if (raw === 'force') return 'window';
  if (raw === 'off') return 'streamed';
  return null;
}

export function viewportEngineChoice(): ViewportEngineChoice {
  const url = choiceOf(new URLSearchParams(window.location.search).get('gpuview'));
  if (url) return url;
  let setting: unknown;
  try { setting = getCommand('settings.get')?.run({ key: ENGINE_KEY }); } catch { setting = undefined; }
  return choiceOf(setting) ?? choiceOf(stored(ENGINE_KEY)) ?? choiceOf(stored(PREF_KEY)) ?? 'auto';
}

export function preference(): GpuPreference {
  const c = viewportEngineChoice();
  return c === 'window' ? 'force' : c === 'streamed' ? 'off' : 'auto';
}

export function guardMs(): number {
  const v = Number(stored(GUARD_KEY));
  return Number.isFinite(v) && v >= 1000 ? Math.min(600000, Math.floor(v)) : DEFAULT_GUARD_MS;
}

export function failedEarlier(): string | null {
  try { return sessionStorage.getItem(FAILED_KEY); } catch { return null; }
}

export function rememberFailure(reason: string): void {
  try { sessionStorage.setItem(FAILED_KEY, reason || 'failed'); } catch { return; }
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
  const earlier = failedEarlier();
  if (earlier && pref !== 'force') return fail(t('WebGPU in the window failed earlier in this session: {reason}', { reason: earlier }));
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
  const failedCheck = checkFailure(engine.version(), name);
  if (failedCheck && pref !== 'force') return fail(t('WebGPU in the window is off on this computer: {reason}', { reason: failedCheck }), engine, name);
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
