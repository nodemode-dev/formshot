export type Vec3 = [number, number, number];
export type NodeId = string | number;
export type ChangeLevel = 'none' | 'display' | 'region' | 'full';
export type NodeKind = 'group' | 'part' | 'light' | 'cutaway' | 'other';

export interface NodeSummary {
  id: NodeId;
  name: string;
  kind: NodeKind;
  parent: NodeId | null;
  visible: boolean;
  locked: boolean;
  raw: Record<string, unknown>;
}

export interface DocumentSummary {
  title: string;
  path: string;
  dirty: boolean;
}

export interface SceneSummary {
  revision: number;
  document: DocumentSummary | null;
  nodes: NodeSummary[];
  selection: NodeId[];
  camera: Record<string, unknown> | null;
  environment: Record<string, unknown> | null;
  image: Record<string, unknown> | null;
  render: Record<string, unknown> | null;
  bounds: { min: Vec3; max: Vec3 } | null;
  canUndo: boolean | null;
  canRedo: boolean | null;
  cameras: Record<string, unknown>[];
  materials: Record<string, unknown>[];
  active: NodeId | null;
}

export type SummarySection = 'camera' | 'environment' | 'image' | 'render';

const KINDS: readonly NodeKind[] = ['group', 'part', 'light', 'cutaway'];

function obj(v: unknown): Record<string, unknown> | null {
  return v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null;
}

function idOf(v: unknown): NodeId | null {
  return typeof v === 'string' || typeof v === 'number' ? v : null;
}

export function vec3(v: unknown): Vec3 | null {
  if (!Array.isArray(v) || v.length < 3) return null;
  const out = v.slice(0, 3).map(Number);
  return out.every(Number.isFinite) ? [out[0], out[1], out[2]] : null;
}

function node(raw: unknown): NodeSummary | null {
  const o = obj(raw);
  const id = o ? idOf(o.id) : null;
  if (!o || id === null) return null;
  const kind = typeof o.kind === 'string' && (KINDS as readonly string[]).includes(o.kind) ? o.kind as NodeKind : 'other';
  return {
    id,
    name: typeof o.name === 'string' ? o.name : String(id),
    kind,
    parent: idOf(o.parent),
    visible: o.visible !== false,
    locked: o.locked === true,
    raw: o,
  };
}

export function parseSummary(raw: unknown): SceneSummary | null {
  const top = obj(raw);
  const o = obj(top?.result) ?? obj(top?.summary) ?? top;
  if (!o) return null;
  const doc = obj(o.document);
  const bounds = obj(o.bounds);
  const min = vec3(bounds?.min), max = vec3(bounds?.max);
  const nodes = Array.isArray(o.nodes) ? o.nodes.map(node).filter((n): n is NodeSummary => n !== null) : [];
  const selection = Array.isArray(o.selection) ? o.selection.map(idOf).filter((n): n is NodeId => n !== null) : [];
  return {
    revision: typeof o.revision === 'number' ? o.revision : 0,
    document: doc ? { title: typeof doc.title === 'string' ? doc.title : '', path: typeof doc.path === 'string' ? doc.path : '', dirty: doc.dirty === true } : null,
    nodes,
    selection,
    camera: obj(o.camera),
    environment: obj(o.environment),
    image: obj(o.image),
    render: obj(o.render),
    bounds: min && max ? { min, max } : null,
    canUndo: typeof o.can_undo === 'boolean' ? o.can_undo : null,
    canRedo: typeof o.can_redo === 'boolean' ? o.can_redo : null,
    cameras: Array.isArray(o.cameras) ? o.cameras.map(obj).filter((c): c is Record<string, unknown> => c !== null) : [],
    materials: Array.isArray(o.materials) ? o.materials.map(obj).filter((c): c is Record<string, unknown> => c !== null) : [],
    active: idOf(o.selection_active),
  };
}
