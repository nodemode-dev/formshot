import { axisOf, compose, decompose, fromRowMajor, identity, invert, multiply, rotation, type Mat4, type Quat, type Trs } from './raster/math';
import type { RasterInstance } from './raster/scene-data';
import type { NodeSummary, SceneSummary, Vec3 } from './types';

export interface Placement { world: Mat4; parentWorld: Mat4; local: Trs; axes: [Vec3, Vec3, Vec3] }

const key = (v: unknown): string => String(v);

function vec(v: unknown, d: Vec3): Vec3 {
  return Array.isArray(v) && v.length >= 3 && v.slice(0, 3).every((x) => typeof x === 'number' && Number.isFinite(x)) ? [v[0], v[1], v[2]] : d;
}

function quat(v: unknown): Quat {
  return Array.isArray(v) && v.length >= 4 && v.slice(0, 4).every((x) => typeof x === 'number' && Number.isFinite(x)) ? [v[0], v[1], v[2], v[3]] : [0, 0, 0, 1];
}

export function trsOf(raw: unknown): Trs | null {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const o = raw as Record<string, unknown>;
  if (!('translation' in o) && !('rotation' in o) && !('scale' in o)) return null;
  return { translation: vec(o.translation, [0, 0, 0]), rotation: quat(o.rotation), scale: vec(o.scale, [1, 1, 1]) };
}

export function trsArgs(t: Trs): { translation: Vec3; rotation: Quat; scale: Vec3 } {
  const r = (v: number): number => +v.toFixed(7);
  return { translation: [r(t.translation[0]), r(t.translation[1]), r(t.translation[2])], rotation: [r(t.rotation[0]), r(t.rotation[1]), r(t.rotation[2]), r(t.rotation[3])], scale: [r(t.scale[0]), r(t.scale[1]), r(t.scale[2])] };
}

export class SceneGraph {
  readonly byId = new Map<string, NodeSummary>();
  readonly children = new Map<string, string[]>();
  private readonly instanceWorld = new Map<string, Mat4>();
  private readonly worlds = new Map<string, Mat4 | null>();

  constructor(summary: SceneSummary | null, instances: readonly RasterInstance[]) {
    for (const n of summary?.nodes ?? []) {
      const id = key(n.id);
      this.byId.set(id, n);
      if (n.parent !== null) {
        const p = key(n.parent);
        const list = this.children.get(p) ?? [];
        list.push(id);
        this.children.set(p, list);
      }
    }
    for (const i of instances) this.instanceWorld.set(i.node, i.world);
  }

  parentOf(id: string): string | null {
    const p = this.byId.get(id)?.parent;
    return p === null || p === undefined ? null : key(p);
  }

  withDescendants(ids: Iterable<string>): Set<string> {
    const out = new Set<string>();
    const walk = (id: string): void => {
      if (out.has(id)) return;
      out.add(id);
      for (const c of this.children.get(id) ?? []) walk(c);
    };
    for (const id of ids) walk(id);
    return out;
  }

  topmost(ids: Iterable<string>): string[] {
    const set = new Set(ids);
    return [...set].filter((id) => {
      for (let p = this.parentOf(id); p !== null; p = this.parentOf(p)) if (set.has(p)) return false;
      return true;
    });
  }

  locked(id: string): boolean {
    for (let n: string | null = id; n !== null; n = this.parentOf(n)) if (this.byId.get(n)?.locked) return true;
    return false;
  }

  local(id: string): Trs | null {
    const raw = this.byId.get(id)?.raw;
    if (!raw) return null;
    const trs = trsOf(raw.trs);
    if (trs) return trs;
    const m = Array.isArray(raw.transform) ? fromRowMajor(raw.transform as number[]) : null;
    return m ? decompose(m) : trsOf(raw.transform);
  }

  world(id: string): Mat4 | null {
    if (this.worlds.has(id)) return this.worlds.get(id) ?? null;
    this.worlds.set(id, null);
    const raw = this.byId.get(id)?.raw.world;
    let w: Mat4 | null = Array.isArray(raw) ? fromRowMajor(raw as number[]) : null;
    w ??= this.instanceWorld.get(id) ?? null;
    if (!w) {
      const local = this.local(id);
      const parent = this.parentOf(id);
      const pw = parent === null ? identity() : this.world(parent);
      if (local && pw) w = multiply(pw, compose(local));
    }
    this.worlds.set(id, w);
    return w;
  }

  placement(id: string): Placement | null {
    const world = this.world(id);
    if (!world) return null;
    const parent = this.parentOf(id);
    const local = this.local(id);
    let parentWorld: Mat4 | null = parent === null ? identity() : this.world(parent);
    if (!parentWorld && local) {
      const inv = invert(compose(local));
      parentWorld = inv ? multiply(world, inv) : null;
    }
    if (!parentWorld) return null;
    let own = local;
    if (!own) {
      const inv = invert(parentWorld);
      if (!inv) return null;
      own = decompose(multiply(inv, world));
    }
    const r = multiply(rotation(decompose(parentWorld).rotation), rotation(own.rotation));
    const axes: [Vec3, Vec3, Vec3] = [axisOf(r, 0), axisOf(r, 1), axisOf(r, 2)];
    return { world, parentWorld, local: own, axes };
  }
}
