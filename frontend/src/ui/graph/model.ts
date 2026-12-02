export type SocketType = 'float' | 'colour' | 'vector' | 'normal';
export type Rgb = [number, number, number];
export type SocketValue = number | Rgb;
export type SocketRef = [number, string];

export interface SocketSpec { name: string; ty: SocketType; default: Rgb }
export interface SettingSpec { name: string; kind: string; values: string[] }
export interface KindSpec {
  id: string;
  label: string;
  inputs: SocketSpec[];
  outputs: SocketSpec[];
  settings: SettingSpec[];
  procedural: boolean;
}
export interface MaterialInputSpec { name: string; colour: boolean; graph: boolean }

export interface Catalogue {
  kinds: KindSpec[];
  byId: Map<string, KindSpec>;
  inputs: MaterialInputSpec[];
}

export interface GNode {
  id: number;
  kind: string;
  settings: Record<string, unknown>;
  inputs: Record<string, SocketValue>;
  position: [number, number];
  label: string;
}

export interface GLink { from: SocketRef; to: SocketRef }

export interface Graph {
  nodes: Map<number, GNode>;
  links: GLink[];
  outputs: Map<string, SocketRef>;
}

export const OUTPUT_NODE = 0;
export const MAX_NODES = 256;
export const MAX_STOPS = 16;

const ENUM_DEFAULTS: Readonly<Record<string, string>> = { filter: 'trilinear' };
const TYPES: readonly SocketType[] = ['float', 'colour', 'vector', 'normal'];
const RESERVED = new Set(['kind', 'inputs', 'position', 'label']);

const obj = (v: unknown): Record<string, unknown> | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null);
const num = (v: unknown, d = 0): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);

function rgbOf(v: unknown, d: Rgb = [0, 0, 0]): Rgb {
  return Array.isArray(v) && v.length >= 3 ? [num(v[0], d[0]), num(v[1], d[1]), num(v[2], d[2])] : [...d];
}

function socketSpec(v: unknown): SocketSpec | null {
  const o = obj(v);
  if (!o || typeof o.name !== 'string') return null;
  const ty = TYPES.includes(o.ty as SocketType) ? o.ty as SocketType : 'float';
  return { name: o.name, ty, default: rgbOf(o.default) };
}

export function parseCatalogue(raw: unknown): Catalogue {
  const o = obj(raw) ?? {};
  const kinds: KindSpec[] = [];
  for (const k of Array.isArray(o.kinds) ? o.kinds : []) {
    const ko = obj(k);
    if (!ko || typeof ko.id !== 'string') continue;
    const list = (v: unknown): SocketSpec[] => (Array.isArray(v) ? v.map(socketSpec).filter((s): s is SocketSpec => s !== null) : []);
    const settings: SettingSpec[] = [];
    for (const s of Array.isArray(ko.settings) ? ko.settings : []) {
      const so = obj(s);
      if (!so || typeof so.name !== 'string') continue;
      settings.push({ name: so.name, kind: typeof so.kind === 'string' ? so.kind : 'enum', values: Array.isArray(so.values) ? so.values.map(String) : [] });
    }
    kinds.push({ id: ko.id, label: typeof ko.label === 'string' ? ko.label : ko.id, inputs: list(ko.inputs), outputs: list(ko.outputs), settings, procedural: ko.procedural === true });
  }
  const inputs: MaterialInputSpec[] = [];
  for (const i of Array.isArray(o.inputs) ? o.inputs : []) {
    const io = obj(i);
    if (io && typeof io.name === 'string') inputs.push({ name: io.name, colour: io.colour === true, graph: io.graph !== false });
  }
  return { kinds, byId: new Map(kinds.map((k) => [k.id, k])), inputs };
}

export function emptyGraph(): Graph {
  return { nodes: new Map(), links: [], outputs: new Map() };
}

function refOf(v: unknown): SocketRef | null {
  return Array.isArray(v) && v.length === 2 && typeof v[1] === 'string' && Number.isFinite(Number(v[0])) ? [Number(v[0]), v[1]] : null;
}

export function parseGraph(raw: unknown): Graph {
  const g = emptyGraph();
  const o = obj(raw);
  if (!o) return g;
  for (const [key, value] of Object.entries(obj(o.nodes) ?? {})) {
    const n = obj(value);
    const id = Number(key);
    if (!n || !Number.isInteger(id) || id <= 0 || typeof n.kind !== 'string') continue;
    const settings: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(n)) if (!RESERVED.has(k)) settings[k] = v;
    const inputs: Record<string, SocketValue> = {};
    for (const [k, v] of Object.entries(obj(n.inputs) ?? {})) {
      if (typeof v === 'number') inputs[k] = v;
      else if (Array.isArray(v)) inputs[k] = rgbOf(v);
    }
    const p = Array.isArray(n.position) ? n.position : [];
    g.nodes.set(id, { id, kind: n.kind, settings, inputs, position: [num(p[0]), num(p[1])], label: typeof n.label === 'string' ? n.label : '' });
  }
  for (const l of Array.isArray(o.links) ? o.links : []) {
    const lo = obj(l);
    const from = refOf(lo?.from), to = refOf(lo?.to);
    if (from && to) g.links.push({ from, to });
  }
  for (const [k, v] of Object.entries(obj(o.outputs) ?? {})) {
    const r = refOf(v);
    if (r) g.outputs.set(k, r);
  }
  return g;
}

export function nodeJson(n: GNode): Record<string, unknown> {
  return { ...n.settings, kind: n.kind, inputs: { ...n.inputs }, position: [Math.round(n.position[0]), Math.round(n.position[1])], label: n.label };
}

export function graphJson(g: Graph): Record<string, unknown> {
  const nodes: Record<string, unknown> = {};
  for (const id of [...g.nodes.keys()].sort((a, b) => a - b)) nodes[String(id)] = nodeJson(g.nodes.get(id) as GNode);
  const links = [...g.links].sort((a, b) => cmpRef(a.to, b.to) || cmpRef(a.from, b.from)).map((l) => ({ from: [...l.from], to: [...l.to] }));
  const outputs: Record<string, unknown> = {};
  for (const k of [...g.outputs.keys()].sort()) outputs[k] = [...(g.outputs.get(k) as SocketRef)];
  return { nodes, links, outputs };
}

function cmpRef(a: SocketRef, b: SocketRef): number {
  return a[0] - b[0] || (a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0);
}

export function stable(v: unknown): string {
  if (Array.isArray(v)) return '[' + v.map(stable).join(',') + ']';
  const o = obj(v);
  if (o) return '{' + Object.keys(o).sort().map((k) => JSON.stringify(k) + ':' + stable(o[k])).join(',') + '}';
  if (typeof v === 'number') return String(Math.fround(v));
  return JSON.stringify(v ?? null);
}

export const nodeSig = (n: GNode): string => stable(nodeJson(n));
export const graphSig = (g: Graph): string => stable(graphJson(g));

export function cloneGraph(g: Graph): Graph {
  return parseGraph(JSON.parse(JSON.stringify(graphJson(g))));
}

export function cloneNode(n: GNode, id = n.id): GNode {
  return { id, kind: n.kind, settings: JSON.parse(JSON.stringify(n.settings)) as Record<string, unknown>, inputs: JSON.parse(JSON.stringify(n.inputs)) as Record<string, SocketValue>, position: [n.position[0], n.position[1]], label: n.label };
}

export const linkKey = (l: GLink): string => `${l.from[0]}:${l.from[1]}>${l.to[0]}:${l.to[1]}`;
export const outputKey = (input: string, r: SocketRef): string => `${r[0]}:${r[1]}>out:${input}`;

export function nextId(g: Graph): number {
  let max = 0;
  for (const id of g.nodes.keys()) max = Math.max(max, id);
  return max + 1;
}

export function converts(from: SocketType, to: SocketType): boolean {
  if (from === to) return true;
  if ((from === 'normal' && to === 'vector') || (from === 'vector' && to === 'normal')) return true;
  return from !== 'normal' && to !== 'normal';
}

export function outputType(cat: Catalogue, n: GNode, socket: string): SocketType | null {
  if (n.kind === 'constant' && socket === 'value') return Array.isArray(n.settings.value) ? 'colour' : 'float';
  return cat.byId.get(n.kind)?.outputs.find((s) => s.name === socket)?.ty ?? null;
}

export function inputSpec(cat: Catalogue, n: GNode, socket: string): SocketSpec | null {
  return cat.byId.get(n.kind)?.inputs.find((s) => s.name === socket) ?? null;
}

export function materialInputType(cat: Catalogue, input: string): SocketType {
  if (input === 'normal') return 'normal';
  return cat.inputs.find((i) => i.name === input)?.colour ? 'colour' : 'float';
}

export function linkInto(g: Graph, node: number, socket: string): GLink | undefined {
  return g.links.find((l) => l.to[0] === node && l.to[1] === socket);
}

export function reaches(g: Graph, from: number, target: number): boolean {
  const seen = new Set<number>();
  const stack = [from];
  while (stack.length) {
    const id = stack.pop() as number;
    if (id === target) return true;
    if (seen.has(id)) continue;
    seen.add(id);
    for (const l of g.links) if (l.from[0] === id) stack.push(l.to[0]);
  }
  return false;
}

export function defaultSetting(s: SettingSpec): unknown {
  switch (s.kind) {
    case 'enum': return ENUM_DEFAULTS[s.name] && s.values.includes(ENUM_DEFAULTS[s.name]) ? ENUM_DEFAULTS[s.name] : s.values[0] ?? '';
    case 'u32': return 0;
    case 'bool': return false;
    case 'texture': return null;
    case 'projection': return { kind: 'uv', set: 0 };
    case 'transform': return { offset: [0, 0], scale: [1, 1], rotation: 0, space: 'object' };
    case 'colour_space': return null;
    case 'rgba': return [0.5, 0.5, 0.5, 1];
    case 'stops': return [{ position: 0, colour: [0, 0, 0, 1] }, { position: 1, colour: [1, 1, 1, 1] }];
    case 'value': return 0;
    default: return null;
  }
}

export function newNode(spec: KindSpec, id: number, position: [number, number]): GNode {
  const settings: Record<string, unknown> = {};
  for (const s of spec.settings) settings[s.name] = defaultSetting(s);
  return { id, kind: spec.id, settings, inputs: {}, position, label: '' };
}

export function inputValue(spec: SocketSpec, n: GNode): SocketValue {
  const v = n.inputs[spec.name];
  if (v !== undefined) return v;
  return spec.ty === 'colour' ? [...spec.default] : spec.default[0];
}

export function removeNodes(g: Graph, ids: ReadonlySet<number>): void {
  for (const id of ids) g.nodes.delete(id);
  g.links = g.links.filter((l) => !ids.has(l.from[0]) && !ids.has(l.to[0]));
  for (const [k, r] of [...g.outputs]) if (ids.has(r[0])) g.outputs.delete(k);
}
