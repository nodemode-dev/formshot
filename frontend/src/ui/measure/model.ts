import type { Vec3 } from '../../engine/types';

export const LIST = 'measure.list';
export const PICK = 'measure.pick';
export const VIEW_PICK = 'view.pick';
export const ADD_DISTANCE = 'measure.add_distance';
export const ADD_SIZE = 'measure.add_size';
export const ADD_ANGLE = 'measure.add_angle';
export const SET = 'measure.set';
export const REMOVE = 'measure.remove';
export const CLEAR = 'measure.clear';

export type MeasureKind = 'distance' | 'size' | 'angle';
export type ToolMode = MeasureKind;

export interface SizeText { width: string; height: string; depth: string }

export interface MeasureItem {
  id: string;
  name: string;
  kind: MeasureKind;
  visible: boolean;
  text: string;
  ok: boolean;
  points: Vec3[];
  size: SizeText | null;
  labelHidden: boolean;
  missing: string[];
}

export interface MeasureList {
  unit: string;
  precision: number;
  items: MeasureItem[];
}

export interface PickedPoint { node: string; point: Vec3 }

const vec = (v: unknown): Vec3 | null =>
  Array.isArray(v) && v.length >= 3 && v.slice(0, 3).every((n) => typeof n === 'number' && Number.isFinite(n)) ? [v[0], v[1], v[2]] : null;

const str = (v: unknown): string => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : '');

function kindOf(v: unknown): MeasureKind | null {
  return v === 'distance' || v === 'size' || v === 'angle' ? v : null;
}

function itemOf(v: unknown): MeasureItem | null {
  if (!v || typeof v !== 'object') return null;
  const r = v as Record<string, unknown>;
  const kind = kindOf(r.kind);
  const id = str(r.id);
  if (!kind || !id) return null;
  const points = Array.isArray(r.points) ? r.points.map(vec).filter((p): p is Vec3 => p !== null) : [];
  const size = r.size && typeof r.size === 'object' ? (r.size as Record<string, unknown>).text : null;
  const st = size && typeof size === 'object' ? size as Record<string, unknown> : null;
  const label = r.label && typeof r.label === 'object' ? r.label as Record<string, unknown> : {};
  return {
    id,
    name: str(r.name) || id,
    kind,
    visible: r.visible !== false,
    text: str(r.text),
    ok: r.ok === true,
    points,
    size: st ? { width: str(st.width), height: str(st.height), depth: str(st.depth) } : null,
    labelHidden: label.hidden === true,
    missing: Array.isArray(r.missing) ? r.missing.map(str) : [],
  };
}

export function parseList(v: unknown): MeasureList | null {
  if (!v || typeof v !== 'object') return null;
  const r = v as Record<string, unknown>;
  const items = Array.isArray(r.measurements) ? r.measurements.map(itemOf).filter((m): m is MeasureItem => m !== null) : [];
  return { unit: str(r.unit) || 'm', precision: typeof r.precision === 'number' ? r.precision : 1, items };
}

export function pickedOf(v: unknown): PickedPoint | null {
  if (!v || typeof v !== 'object') return null;
  const r = v as Record<string, unknown>;
  const node = str(r.node);
  const point = vec(r.point);
  return node && point ? { node, point } : null;
}

export const NEEDED: Record<ToolMode, number> = { distance: 2, angle: 3, size: 1 };