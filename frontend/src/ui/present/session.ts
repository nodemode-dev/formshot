import { api } from '../../shell/api';
import { canRun } from '../../shell/commands';
import { parseState, type ConfigState } from '../configurator/model';
import { shotsOf, type ShotView } from '../shots/model';

export const CMD = {
  summary: 'scene.summary',
  begin: 'history.begin_group',
  abandon: 'history.abandon_group',
  select: 'selection.set',
  clear: 'selection.clear',
  shots: 'shot.list',
  apply: 'shot.apply',
  config: 'config.get',
  choose: 'config.select',
  status: 'anim.status',
  seek: 'anim.seek',
} as const;

export const REQUIRED: readonly string[] = [CMD.summary, CMD.begin, CMD.abandon];

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const num = (v: unknown): number | null => (typeof v === 'number' && Number.isFinite(v) ? v : null);

function body(raw: unknown): Obj {
  const o = obj(raw);
  const r = obj(o.result);
  return Object.keys(r).length ? r : o;
}

export interface Before {
  selection: string[];
  depth: number;
  time: number | null;
  animated: boolean;
  aspect: number;
}

export interface Content {
  shots: ShotView[];
  config: ConfigState;
}

export interface Now {
  selection: string[];
  depth: number;
}

async function read(name: string): Promise<unknown> {
  return canRun(name) ? api.dispatch(name, {}, { timeoutMs: 15000 }) : null;
}

export async function readNow(): Promise<Now> {
  const s = body(await read(CMD.summary));
  const selection = Array.isArray(s.selection) ? s.selection.map(String) : [];
  return { selection, depth: num(obj(s.history).group_depth) ?? 0 };
}

export async function readTime(): Promise<{ animated: boolean; time: number | null }> {
  if (!canRun(CMD.status)) return { animated: false, time: null };
  try {
    const a = body(await read(CMD.status));
    return { animated: true, time: num(a.time) };
  } catch {
    return { animated: false, time: null };
  }
}

export async function readBefore(): Promise<Before> {
  const [raw, anim] = await Promise.all([read(CMD.summary), readTime()]);
  const s = body(raw);
  const r = obj(s.render);
  const w = num(r.width), h = num(r.height);
  return {
    selection: Array.isArray(s.selection) ? s.selection.map(String) : [],
    depth: num(obj(s.history).group_depth) ?? 0,
    time: anim.time,
    animated: anim.animated,
    aspect: w && h && w > 0 && h > 0 ? w / h : 16 / 9,
  };
}

export async function readContent(): Promise<Content> {
  const [shots, config] = await Promise.all([read(CMD.shots), read(CMD.config)]);
  return { shots: shotsOf(shots), config: parseState(config) };
}

export function sameIds(a: readonly string[], b: readonly string[]): boolean {
  if (a.length !== b.length) return false;
  const set = new Set(a);
  return b.every((x) => set.has(x));
}
