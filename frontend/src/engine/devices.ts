export const DEVICES_COMMAND = 'render.devices';
export const SET_DEVICE_COMMAND = 'render.set_device';
export const VIEWPORT_COMMAND = 'render.viewport';
export const STATUS_COMMAND = 'render.status';
export const REGION_COMMAND = 'render.region';

export interface Region { x: number; y: number; width: number; height: number }

export function regionArgs(r: Region | null): Record<string, unknown> {
  if (!r) return { clear: true };
  const c = (v: number): number => +Math.min(1, Math.max(0, v)).toFixed(5);
  return { x: c(r.x), y: c(r.y), width: c(r.width), height: c(r.height) };
}

export type Quality = 'smooth' | 'balanced' | 'sharp';
export const QUALITIES: readonly Quality[] = ['smooth', 'balanced', 'sharp'];
const BUDGET: Record<Quality, number> = { smooth: 16, balanced: 33, sharp: 66 };

export interface RenderDevice { id: string; name: string; kind: string; backend: string; rayQuery: boolean; available: boolean; reason: string }

export interface DeviceList { devices: RenderDevice[]; current: string; active: string }

export interface EngineView { device: string; backend: string; selected: string; note: string; quality: Quality | null; adaptive: boolean | null }

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const str = (v: unknown): string => (typeof v === 'string' ? v : '');

function inner(raw: unknown): Record<string, unknown> {
  const o = obj(raw);
  const r = obj(o.result);
  return Object.keys(r).length ? r : o;
}

export function parseDevices(raw: unknown): DeviceList {
  const o = inner(raw);
  const devices: RenderDevice[] = [];
  for (const d of Array.isArray(o.devices) ? o.devices : []) {
    const e = obj(d);
    const id = str(e.id);
    if (!id) continue;
    devices.push({
      id, name: str(e.name) || id, kind: str(e.kind), backend: str(e.backend), rayQuery: e.ray_query === true,
      available: e.available !== false, reason: str(e.reason),
    });
  }
  return { devices, current: str(o.current), active: str(o.active) || str(o.current) };
}

export function qualityOf(budgetMs: unknown): Quality | null {
  if (typeof budgetMs !== 'number' || !Number.isFinite(budgetMs)) return null;
  let best: Quality = 'balanced';
  for (const q of QUALITIES) if (Math.abs(BUDGET[q] - budgetMs) < Math.abs(BUDGET[best] - budgetMs)) best = q;
  return best;
}

export function parseEngineView(raw: unknown): EngineView {
  const o = inner(raw);
  return {
    device: str(o.device), backend: str(o.backend), selected: str(o.selected) || str(o.device), note: str(o.note),
    quality: qualityOf(o.budget_ms), adaptive: typeof o.adaptive === 'boolean' ? o.adaptive : null,
  };
}
