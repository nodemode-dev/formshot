export const UV_CMD = {
  layout: 'uv.layout',
  unwrap: 'uv.unwrap',
  relax: 'uv.relax',
  pack: 'uv.pack',
  symmetrize: 'uv.symmetrize',
  transform: 'uv.transform',
  addSet: 'uv.add_set',
  removeSet: 'uv.remove_set',
  copySet: 'uv.copy_set',
  exportLayout: 'uv.export_layout',
} as const;

export interface Stats {
  mean: number;
  worst: number;
  flipped: number;
  degenerate: number;
  overlap: number | null;
  outside: number;
  uvPerMetre: number;
  mmPerUv: number;
}

export interface Picture { mime: string; data: string; set: number | null; flipY: boolean }

export interface Layout {
  mesh: string;
  node: string | null;
  set: number;
  sets: number;
  maxSets: number;
  triangles: number;
  chartCount: number;
  users: { id: string; name: string }[];
  uvs: Float32Array;
  indices: Uint32Array;
  charts: Uint32Array;
  geo: Uint32Array;
  edges: Uint8Array;
  stretch: Float32Array;
  stats: Stats;
  picture: Picture | null;
  chartTris: Uint32Array[];
  bounds: Float64Array;
}

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const num = (v: unknown, d = 0): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const str = (v: unknown): string => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : '');

function bytes(b64: unknown): Uint8Array {
  if (typeof b64 !== 'string' || !b64) return new Uint8Array(0);
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

const f32 = (b64: unknown): Float32Array => { const b = bytes(b64); return new Float32Array(b.buffer, 0, b.length >> 2); };
const u32 = (b64: unknown): Uint32Array => { const b = bytes(b64); return new Uint32Array(b.buffer, 0, b.length >> 2); };

export function parseLayout(raw: unknown): Layout | null {
  const top = obj(raw);
  const o = Object.keys(obj(top.result)).length ? obj(top.result) : top;
  if (typeof o.mesh !== 'string') return null;
  const s = obj(o.stats);
  const pic = obj(o.picture);
  const layout: Layout = {
    mesh: o.mesh,
    node: o.node == null ? null : str(o.node),
    set: num(o.set),
    sets: num(o.sets),
    maxSets: num(o.max_sets, 4),
    triangles: num(o.triangles),
    chartCount: num(o.chart_count),
    users: Array.isArray(o.users) ? o.users.map((u) => ({ id: str(obj(u).id), name: str(obj(u).name) })) : [],
    uvs: f32(o.uvs_b64),
    indices: u32(o.indices_b64),
    charts: u32(o.charts_b64),
    geo: u32(o.geo_b64),
    edges: bytes(o.edges_b64),
    stretch: f32(o.stretch_b64),
    stats: {
      mean: num(s.mean, 1), worst: num(s.worst, 1), flipped: num(s.flipped), degenerate: num(s.degenerate),
      overlap: typeof s.overlap === 'number' ? s.overlap : null, outside: num(s.outside),
      uvPerMetre: num(s.uv_per_metre), mmPerUv: num(s.mm_per_uv),
    },
    picture: typeof pic.data_b64 === 'string' ? { mime: str(pic.mime), data: pic.data_b64, set: typeof pic.set === 'number' ? pic.set : null, flipY: pic.flip_y === true } : null,
    chartTris: [],
    bounds: new Float64Array(0),
  };
  index(layout);
  return layout;
}

function index(l: Layout): void {
  const n = l.chartCount;
  const counts = new Uint32Array(n);
  for (let t = 0; t < l.charts.length; t++) counts[l.charts[t]]++;
  l.chartTris = Array.from(counts, (c) => new Uint32Array(c));
  const fill = new Uint32Array(n);
  const b = new Float64Array(n * 4);
  for (let c = 0; c < n; c++) { b[4 * c] = Infinity; b[4 * c + 1] = Infinity; b[4 * c + 2] = -Infinity; b[4 * c + 3] = -Infinity; }
  for (let t = 0; t < l.charts.length; t++) {
    const c = l.charts[t];
    l.chartTris[c][fill[c]++] = t;
    if (!l.uvs.length) continue;
    for (let k = 0; k < 3; k++) {
      const v = l.indices[3 * t + k];
      const u = l.uvs[2 * v], w = l.uvs[2 * v + 1];
      if (u < b[4 * c]) b[4 * c] = u;
      if (w < b[4 * c + 1]) b[4 * c + 1] = w;
      if (u > b[4 * c + 2]) b[4 * c + 2] = u;
      if (w > b[4 * c + 3]) b[4 * c + 3] = w;
    }
  }
  l.bounds = b;
}

export function edgeKey(a: number, b: number): string {
  return a < b ? `${a}:${b}` : `${b}:${a}`;
}

export function pointInTri(px: number, py: number, ax: number, ay: number, bx: number, by: number, cx: number, cy: number): boolean {
  const d1 = (px - bx) * (ay - by) - (ax - bx) * (py - by);
  const d2 = (px - cx) * (by - cy) - (bx - cx) * (py - cy);
  const d3 = (px - ax) * (cy - ay) - (cx - ax) * (py - ay);
  const neg = d1 < 0 || d2 < 0 || d3 < 0;
  const pos = d1 > 0 || d2 > 0 || d3 > 0;
  return !(neg && pos);
}

export function chartAt(l: Layout, u: number, v: number): number {
  for (let c = l.chartCount - 1; c >= 0; c--) {
    const b = l.bounds;
    if (u < b[4 * c] || v < b[4 * c + 1] || u > b[4 * c + 2] || v > b[4 * c + 3]) continue;
    for (const t of l.chartTris[c]) {
      const i = l.indices, x = l.uvs;
      const a = i[3 * t], bb = i[3 * t + 1], cc = i[3 * t + 2];
      if (pointInTri(u, v, x[2 * a], x[2 * a + 1], x[2 * bb], x[2 * bb + 1], x[2 * cc], x[2 * cc + 1])) return c;
    }
  }
  return -1;
}

export function nearestCorner(l: Layout, u: number, v: number, radius: number): number {
  let best = -1, dist = radius * radius;
  const x = l.uvs, idx = l.indices;
  for (let c = 0; c < idx.length; c++) {
    const n = c % 3 === 2 ? c - 2 : c + 1;
    const a = idx[c], b = idx[n];
    const ax = x[2 * a], ay = x[2 * a + 1], bx = x[2 * b], by = x[2 * b + 1];
    const dx = bx - ax, dy = by - ay;
    const len = dx * dx + dy * dy;
    const t = len > 0 ? Math.max(0, Math.min(1, ((u - ax) * dx + (v - ay) * dy) / len)) : 0;
    const qx = ax + dx * t - u, qy = ay + dy * t - v;
    const d = qx * qx + qy * qy;
    if (d < dist) { dist = d; best = c; }
  }
  return best;
}

export function cornerEdge(l: Layout, c: number): [number, number] {
  const n = c % 3 === 2 ? c - 2 : c + 1;
  return [l.geo[l.indices[c]], l.geo[l.indices[n]]];
}
