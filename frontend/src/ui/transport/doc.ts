import { api } from '../../shell/api';

export type ShapeKind = 'plane' | 'box' | 'sphere' | 'cylinder';
export type CapMode = 'none' | 'part_material' | 'colour';

export interface CutShape { kind: ShapeKind; size: [number, number, number]; radius: number; height: number }
export interface CutCap { mode: CapMode; colour: [number, number, number] }

export interface CutawayInfo {
  id: string;
  enabled: boolean;
  invert: boolean;
  shape: CutShape;
  cap: CutCap;
  targets: string[];
}

const ROUTE = '/api/engine/snapshot';
const EXACT = 'file.snapshot';
const EOCD = 0x06054b50;

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const num = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const vec3 = (v: unknown, d: [number, number, number]): [number, number, number] =>
  Array.isArray(v) && v.length >= 3 && v.slice(0, 3).every((x) => typeof x === 'number') ? [v[0] as number, v[1] as number, v[2] as number] : d;

export function parseShape(v: unknown): CutShape {
  const o = obj(v);
  const kind: ShapeKind = o.kind === 'box' || o.kind === 'sphere' || o.kind === 'cylinder' ? o.kind : 'plane';
  return { kind, size: vec3(o.size, [0.2, 0.2, 0.2]), radius: num(o.radius, 0.1), height: num(o.height, 0.2) };
}

export function shapeArg(s: CutShape): Record<string, unknown> {
  switch (s.kind) {
    case 'box': return { kind: 'box', size: s.size };
    case 'sphere': return { kind: 'sphere', radius: s.radius };
    case 'cylinder': return { kind: 'cylinder', radius: s.radius, height: s.height };
    default: return { kind: 'plane' };
  }
}

export function capArg(c: CutCap): Record<string, unknown> {
  return c.mode === 'colour' ? { mode: 'colour', colour: c.colour } : { mode: c.mode };
}

export function parseCutaway(id: string, v: unknown): CutawayInfo {
  const o = obj(v);
  const cap = obj(o.cap);
  const mode: CapMode = cap.mode === 'none' || cap.mode === 'colour' ? cap.mode : 'part_material';
  return {
    id,
    enabled: o.enabled !== false,
    invert: o.invert === true,
    shape: parseShape(o.shape),
    cap: { mode, colour: vec3(cap.colour, [0.8, 0.8, 0.8]) },
    targets: Array.isArray(o.targets) ? o.targets.map(String) : [],
  };
}

function sceneJson(bytes: Uint8Array): unknown {
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let end = -1;
  for (let i = bytes.length - 22; i >= Math.max(0, bytes.length - 65557); i--) if (dv.getUint32(i, true) === EOCD) { end = i; break; }
  if (end < 0) throw new Error('not a project file');
  const count = dv.getUint16(end + 10, true);
  let p = dv.getUint32(end + 16, true);
  const text = new TextDecoder();
  for (let n = 0; n < count; n++) {
    const method = dv.getUint16(p + 10, true);
    const size = dv.getUint32(p + 20, true);
    const nameLen = dv.getUint16(p + 28, true), extra = dv.getUint16(p + 30, true), comment = dv.getUint16(p + 32, true);
    const local = dv.getUint32(p + 42, true);
    const name = text.decode(bytes.subarray(p + 46, p + 46 + nameLen));
    if (name === 'scene.json') {
      if (method !== 0) throw new Error('compressed scene');
      const start = local + 30 + dv.getUint16(local + 26, true) + dv.getUint16(local + 28, true);
      return JSON.parse(text.decode(bytes.subarray(start, start + size)));
    }
    p += 46 + nameLen + extra + comment;
  }
  throw new Error('no scene in the project file');
}

let routeMissing = false;

async function snapshotBytes(): Promise<Uint8Array> {
  if (!routeMissing) {
    const res = await fetch(api.url(ROUTE), { cache: 'no-store' });
    if (res.ok) return new Uint8Array(await res.arrayBuffer());
    if (res.status !== 404 && res.status !== 405) throw new Error(`${ROUTE} ${res.status}`);
    routeMissing = true;
  }
  const reply = obj(await api.dispatch(EXACT, {}, { timeoutMs: 60000 }));
  const b64 = obj('result' in reply ? reply.result : reply).fshot_b64;
  if (typeof b64 !== 'string') throw new Error('no project bytes');
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

export async function readCutaways(): Promise<Map<string, CutawayInfo>> {
  const scene = obj(sceneJson(await snapshotBytes()));
  const nodes = obj(scene.nodes);
  const out = new Map<string, CutawayInfo>();
  for (const [id, n] of Object.entries(nodes)) {
    const kind = obj(obj(n).kind);
    if (kind.type === 'cutaway' || 'cutaway' in kind) out.set(id, parseCutaway(id, kind.cutaway));
  }
  return out;
}
