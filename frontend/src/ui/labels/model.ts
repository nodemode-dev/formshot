export type Vec3 = [number, number, number];

export interface LabelView {
  id: number;
  name: string;
  texture: string | null;
  path: string | null;
  imageSize: [number, number] | null;
  origin: Vec3;
  normal: Vec3;
  up: Vec3;
  size: [number, number];
  rotation: number;
  depth: number;
  opacity: number;
  twoSided: boolean;
  visible: boolean;
  roughness: number | null;
  metalness: number | null;
}

const num = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const opt = (v: unknown): number | null => (typeof v === 'number' && Number.isFinite(v) ? v : null);
const vec = (v: unknown, d: Vec3): Vec3 => (Array.isArray(v) && v.length === 3 ? [num(v[0], d[0]), num(v[1], d[1]), num(v[2], d[2])] : d);

function key(v: unknown): string | null {
  return typeof v === 'number' || (typeof v === 'string' && v !== '') ? String(v) : null;
}

export function parseLabels(reply: unknown): LabelView[] {
  const list = reply && typeof reply === 'object' ? (reply as { labels?: unknown }).labels : null;
  if (!Array.isArray(list)) return [];
  const out: LabelView[] = [];
  for (const raw of list) {
    if (!raw || typeof raw !== 'object') continue;
    const r = raw as Record<string, unknown>;
    const id = num(r.id, 0);
    if (id <= 0) continue;
    const size = Array.isArray(r.size) && r.size.length === 2 ? [num(r.size[0], 0.1), num(r.size[1], 0.1)] as [number, number] : [0.1, 0.1] as [number, number];
    const img = Array.isArray(r.image_size) && r.image_size.length === 2 ? [num(r.image_size[0], 0), num(r.image_size[1], 0)] as [number, number] : null;
    out.push({
      id,
      name: typeof r.name === 'string' ? r.name : '',
      texture: key(r.texture),
      path: typeof r.path === 'string' ? r.path : null,
      imageSize: img && img[0] > 0 && img[1] > 0 ? img : null,
      origin: vec(r.origin, [0, 0, 0]),
      normal: vec(r.normal, [0, 0, 1]),
      up: vec(r.up, [0, 1, 0]),
      size,
      rotation: num(r.rotation, 0),
      depth: num(r.depth, 0.01),
      opacity: num(r.opacity, 1),
      twoSided: r.two_sided === true,
      visible: r.visible !== false,
      roughness: opt(r.roughness),
      metalness: opt(r.metalness),
    });
  }
  return out;
}

export function fileName(path: string | null): string {
  if (!path) return '';
  const parts = path.split(/[\\/]/);
  return parts[parts.length - 1] || path;
}

export function baseName(path: string): string {
  return fileName(path).replace(/\.[^.]+$/, '');
}

const dot = (a: Vec3, b: Vec3): number => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const scale = (a: Vec3, s: number): Vec3 => [a[0] * s, a[1] * s, a[2] * s];
const sub = (a: Vec3, b: Vec3): Vec3 => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];

export function normalize(a: Vec3): Vec3 | null {
  const l = Math.hypot(a[0], a[1], a[2]);
  return l > 1e-9 && Number.isFinite(l) ? scale(a, 1 / l) : null;
}

function invert3(m: number[]): number[] | null {
  const [a, b, c, d, e, f, g, h, i] = m;
  const A = e * i - f * h, B = -(d * i - f * g), C = d * h - e * g;
  const det = a * A + b * B + c * C;
  if (!Number.isFinite(det) || Math.abs(det) < 1e-12) return null;
  const k = 1 / det;
  return [
    A * k, -(b * i - c * h) * k, (b * f - c * e) * k,
    B * k, (a * i - c * g) * k, -(a * f - c * d) * k,
    C * k, -(a * h - b * g) * k, (a * e - b * d) * k,
  ];
}

const mul3 = (m: number[], v: Vec3): Vec3 => [
  m[0] * v[0] + m[1] * v[1] + m[2] * v[2],
  m[3] * v[0] + m[4] * v[1] + m[5] * v[2],
  m[6] * v[0] + m[7] * v[1] + m[8] * v[2],
];

export interface Placement { origin: Vec3; normal: Vec3; up: Vec3 }

/** Object-space origin, normal and up of a world hit on a part whose world matrix is `world` (16 numbers,
 * row-major, translation in the last column). Up follows world +Y, or world -Z on faces that point up or down. */
export function placeFromHit(world: readonly number[], point: Vec3, normal: Vec3): Placement | null {
  if (world.length !== 16) return null;
  const lin = [world[0], world[1], world[2], world[4], world[5], world[6], world[8], world[9], world[10]];
  const inv = invert3(lin);
  if (!inv) return null;
  const t: Vec3 = [world[3], world[7], world[11]];
  const origin = mul3(inv, sub(point, t));
  const transposed = [lin[0], lin[3], lin[6], lin[1], lin[4], lin[7], lin[2], lin[5], lin[8]];
  const n = normalize(mul3(transposed, normal));
  if (!n) return null;
  let up: Vec3 | null = null;
  for (const w of [[0, 1, 0], [0, 0, -1], [1, 0, 0]] as Vec3[]) {
    const u = normalize(mul3(inv, w));
    if (!u) continue;
    const flat = normalize(sub(u, scale(n, dot(u, n))));
    if (flat && Math.abs(dot(u, n)) < 0.95) { up = flat; break; }
  }
  if (!up) return null;
  const round = (v: Vec3): Vec3 => [+v[0].toFixed(6), +v[1].toFixed(6), +v[2].toFixed(6)];
  return { origin: round(origin), normal: round(n), up: round(up) };
}
