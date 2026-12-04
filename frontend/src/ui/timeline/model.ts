import type { SceneSummary } from '../../engine/types';
import { fieldLabel } from '../material/model';

export const CMD = {
  status: 'anim.status',
  seek: 'anim.seek',
  sample: 'anim.sample',
  set: 'anim.set',
  key: 'anim.key',
  setKey: 'anim.set_key',
  moveKey: 'anim.move_key',
  removeKey: 'anim.remove_key',
  removeTrack: 'anim.remove_track',
  addRig: 'anim.add_rig',
  setRig: 'anim.set_rig',
  removeRig: 'anim.remove_rig',
  turntable: 'anim.turntable',
  orbit: 'anim.orbit',
  cameraPath: 'anim.camera_path',
  barrier: 'history.barrier',
  begin: 'history.begin_group',
  end: 'history.end_group',
} as const;

export const TIME_EVENT = 'ui.anim.time';

export type Interp = 'step' | 'linear' | 'smooth' | 'ease';
export const INTERPS: readonly Interp[] = ['step', 'linear', 'smooth', 'ease'];
export const INTERP_LABEL: Record<Interp, string> = {
  step: 'Step (hold)',
  linear: 'Linear',
  smooth: 'Smooth curve',
  ease: 'Ease in and out',
};

export type TargetKind = 'transform' | 'camera' | 'material' | 'light' | 'visibility';

export interface Target {
  kind: TargetKind;
  node?: number | string;
  camera?: number;
  material?: number | string;
  field?: string;
  param?: string;
}

export interface KeyInfo { id: string; time: number; value: unknown; interpolation: Interp }

export interface TrackInfo {
  id: string;
  target: Target;
  kind: string;
  valid: boolean;
  keys: KeyInfo[];
  keyAtTime: string | null;
}

export type RigKind = 'turntable' | 'orbit' | 'camera_path';

export interface RigInfo {
  id: string;
  kind: RigKind;
  name: string;
  start: number;
  end: number;
  raw: Record<string, unknown>;
}

export interface AnimStatus {
  time: number | null;
  frame: number | null;
  start: number;
  end: number;
  fps: number;
  frames: number;
  moves: boolean;
  rigs: number;
  tracks: TrackInfo[];
}

export const EMPTY_STATUS: AnimStatus = { time: null, frame: null, start: 0, end: 5, fps: 30, frames: 151, moves: false, rigs: 0, tracks: [] };

type Json = Record<string, unknown>;
export const obj = (v: unknown): Json | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Json : null);
const num = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const str = (v: unknown, d = ''): string => (typeof v === 'string' ? v : d);

export function body(raw: unknown): Json {
  const o = obj(raw) ?? {};
  return obj(o.result) ?? o;
}

function interpOf(v: unknown): Interp {
  return typeof v === 'string' && (INTERPS as readonly string[]).includes(v) ? v as Interp : 'smooth';
}

function targetOf(v: unknown): Target | null {
  const o = obj(v);
  if (!o || typeof o.kind !== 'string') return null;
  const t: Target = { kind: o.kind as TargetKind };
  for (const k of ['node', 'camera', 'material', 'field', 'param'] as const) if (o[k] !== undefined) (t as unknown as Json)[k] = o[k];
  return t;
}

export function parseStatus(raw: unknown): AnimStatus {
  const o = body(raw);
  const tracks: TrackInfo[] = [];
  for (const r of Array.isArray(o.tracks) ? o.tracks : []) {
    const tr = obj(r);
    const target = targetOf(tr?.target);
    if (!tr || !target || typeof tr.id !== 'string') continue;
    const keys: KeyInfo[] = [];
    for (const k of Array.isArray(tr.keys) ? tr.keys : []) {
      const ko = obj(k);
      if (!ko || typeof ko.id !== 'string') continue;
      keys.push({ id: ko.id, time: num(ko.time, 0), value: ko.value, interpolation: interpOf(ko.interpolation) });
    }
    keys.sort((a, b) => a.time - b.time);
    tracks.push({ id: tr.id, target, kind: str(tr.kind), valid: tr.valid !== false, keys, keyAtTime: typeof tr.key_at_time === 'string' ? tr.key_at_time : null });
  }
  const fps = num(o.fps, 30);
  return {
    time: typeof o.time === 'number' ? o.time : null,
    frame: typeof o.frame === 'number' ? o.frame : null,
    start: num(o.start, 0),
    end: num(o.end, 5),
    fps: fps > 0 ? fps : 30,
    frames: num(o.frames, 1),
    moves: o.moves === true,
    rigs: num(o.rig_count, Array.isArray(o.rigs) ? o.rigs.length : num(o.rigs, 0)),
    tracks,
  };
}

export function parseRigs(animation: unknown): RigInfo[] {
  const a = obj(animation);
  const out: RigInfo[] = [];
  for (const r of Array.isArray(a?.rigs) ? a.rigs : []) {
    const o = obj(r);
    if (!o || typeof o.id !== 'string') continue;
    const kind = o.kind === 'orbit' || o.kind === 'camera_path' ? o.kind : 'turntable';
    out.push({ id: o.id, kind, name: str(o.name, o.id), start: num(o.start, 0), end: num(o.end, 0), raw: o });
  }
  return out;
}

export function hasAnimation(s: AnimStatus): boolean {
  return s.tracks.length > 0 || s.rigs > 0;
}

export function frameOf(s: AnimStatus, time: number): number {
  return Math.round((time - s.start) * s.fps + 1e-6);
}

export function timeOfFrame(s: AnimStatus, frame: number): number {
  return s.start + frame / s.fps;
}

export function lastFrame(s: AnimStatus): number {
  return Math.max(0, Math.round((s.end - s.start) * s.fps + 1e-6));
}

export function snapTime(s: AnimStatus, time: number): number {
  const f = Math.min(lastFrame(s), Math.max(0, frameOf(s, time)));
  return timeOfFrame(s, f);
}

export function shownTime(s: AnimStatus): number {
  return s.time ?? s.start;
}

export function seconds(v: number): string {
  return `${v.toFixed(2)} s`;
}

export function sameTarget(a: Target, b: Target): boolean {
  return a.kind === b.kind && String(a.node ?? '') === String(b.node ?? '') && String(a.camera ?? '') === String(b.camera ?? '')
    && String(a.material ?? '') === String(b.material ?? '') && (a.field ?? '') === (b.field ?? '') && (a.param ?? '') === (b.param ?? '');
}

export const TRANSFORM_FIELD: Record<string, string> = { translation: 'Position', rotation: 'Rotation', scale: 'Scale' };
export const CAMERA_FIELD: Record<string, string> = {
  position: 'Camera position', target: 'Look-at point', orientation: 'Camera orientation', focal_length: 'Focal length',
  fov: 'Field of view', focus_distance: 'Focus distance', aperture: 'f-number',
};
export const LIGHT_FIELD: Record<string, string> = {
  power: 'Light power', colour: 'Light colour', temperature: 'Temperature', spread: 'Spread angle', visible: 'Seen by the camera',
};

export function fieldText(t: Target): string {
  switch (t.kind) {
    case 'transform': return TRANSFORM_FIELD[t.field ?? ''] ?? t.field ?? '';
    case 'camera': return CAMERA_FIELD[t.field ?? ''] ?? t.field ?? '';
    case 'light': return LIGHT_FIELD[t.field ?? ''] ?? t.field ?? '';
    case 'material': return fieldLabel(t.param ?? '');
    case 'visibility': return 'Visibility';
  }
  return '';
}

export function objectName(t: Target, summary: SceneSummary | null): string {
  if (t.kind === 'camera') {
    const c = summary?.cameras.find((x) => x.index === t.camera);
    return typeof c?.name === 'string' ? c.name : `#${String(t.camera ?? '')}`;
  }
  if (t.kind === 'material') {
    const m = summary?.materials.find((x) => String(x.key) === String(t.material));
    return typeof m?.name === 'string' ? m.name : `#${String(t.material ?? '')}`;
  }
  const n = summary?.nodes.find((x) => String(x.id) === String(t.node));
  return n?.name ?? `#${String(t.node ?? '')}`;
}

export function trackSignature(tr: TrackInfo): string {
  return JSON.stringify([tr.target, tr.valid, tr.keys]);
}

export function rigSignature(r: RigInfo): string {
  return JSON.stringify(r.raw);
}

export function rigKindLabel(k: RigKind): string {
  return k === 'turntable' ? 'Turntable rig' : k === 'orbit' ? 'Camera orbit' : 'Camera path';
}
