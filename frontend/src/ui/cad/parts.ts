import { api } from '../../shell/api';
import { events } from '../../shell/events';
import { parseQuality, type Quality } from './quality';

export interface CadPart {
  id: string;
  name: string;
  source: string;
  file: string;
  quality: Quality | null;
  qualityText: string;
  triangles: number;
}

export interface SceneNode { id: string; name: string; kind: string; parent: string | null; triangles: number }

const SNAPSHOT_ROUTE = '/api/engine/snapshot';
const SNAPSHOT_COMMAND = 'file.snapshot';
const SUMMARY = 'scene.summary';
const SCENE_MEMBER = 'scene.json';
const REFRESH_EVENTS = ['scene.changed', 'document.changed', 'history.changed', 'selection.changed', 'hello', 'resync', 'ui.import.done', 'ui.cad.retessellated'];
const DEBOUNCE_MS = 250;
const STALE_MS = 800;

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const idText = (v: unknown): string => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : '');

function u16(b: Uint8Array, at: number): number { return b[at] | (b[at + 1] << 8); }
function u32(b: Uint8Array, at: number): number { return (b[at] | (b[at + 1] << 8) | (b[at + 2] << 16) | (b[at + 3] << 24)) >>> 0; }

export function zipMember(bytes: Uint8Array, wanted: string): Uint8Array | null {
  const stop = Math.max(0, bytes.length - 65557);
  let end = -1;
  for (let i = bytes.length - 22; i >= stop; i--) if (u32(bytes, i) === 0x06054b50) { end = i; break; }
  if (end < 0) return null;
  const count = u16(bytes, end + 10);
  let at = u32(bytes, end + 16);
  const names = new TextDecoder();
  for (let n = 0; n < count && at + 46 <= bytes.length; n++) {
    if (u32(bytes, at) !== 0x02014b50) return null;
    const method = u16(bytes, at + 10);
    const size = u32(bytes, at + 20);
    const nameLen = u16(bytes, at + 28), extraLen = u16(bytes, at + 30), commentLen = u16(bytes, at + 32);
    const local = u32(bytes, at + 42);
    const name = names.decode(bytes.subarray(at + 46, at + 46 + nameLen));
    if (name === wanted) {
      if (method !== 0 || u32(bytes, local) !== 0x04034b50) return null;
      const start = local + 30 + u16(bytes, local + 26) + u16(bytes, local + 28);
      return start + size <= bytes.length ? bytes.subarray(start, start + size) : null;
    }
    at += 46 + nameLen + extraLen + commentLen;
  }
  return null;
}

async function snapshot(): Promise<Uint8Array> {
  const res = await fetch(api.url(SNAPSHOT_ROUTE), { cache: 'no-store' });
  if (res.ok) return new Uint8Array(await res.arrayBuffer());
  const o = obj(await api.dispatch(SNAPSHOT_COMMAND, {}, { timeoutMs: 60000 }));
  const b64 = typeof o.fshot_b64 === 'string' ? o.fshot_b64 : '';
  const raw = atob(b64);
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out;
}

function nodeEntries(nodes: unknown): Array<[string, Obj]> {
  if (Array.isArray(nodes)) {
    return nodes.map((v): [string, Obj] => (Array.isArray(v) ? [idText(v[0]), obj(v[1])] : [idText(obj(v).id), obj(v)]));
  }
  return Object.entries(obj(nodes)).map(([k, v]) => [k, obj(v)]);
}

const baseName = (p: string): string => p.split(/[\\/]/).pop() ?? p;

function readParts(sceneJson: Uint8Array): Map<string, CadPart> {
  const doc = obj(JSON.parse(new TextDecoder().decode(sceneJson)));
  const out = new Map<string, CadPart>();
  for (const [id, n] of nodeEntries(doc.nodes ?? obj(doc.document).nodes)) {
    const meta = obj(n.metadata);
    const source = typeof meta['source.cad'] === 'string' ? meta['source.cad'] : '';
    if (!id || !source) continue;
    const path = typeof meta['source.path'] === 'string' ? meta['source.path'] : '';
    const text = typeof meta['cad.quality'] === 'string' ? meta['cad.quality'] : '';
    out.set(id, {
      id, name: typeof n.name === 'string' ? n.name : '', source,
      file: baseName(path || source), quality: parseQuality(text), qualityText: text, triangles: 0,
    });
  }
  return out;
}

export type IndexState = 'unknown' | 'ready' | 'failed';

class CadIndex {
  state: IndexState = 'unknown';
  error = '';
  parts = new Map<string, CadPart>();
  nodes = new Map<string, SceneNode>();
  selection: string[] = [];
  private signature = '';
  private loadedAt = -Infinity;
  private timer = 0;
  private running: Promise<void> | null = null;
  private again = false;
  private readonly fns = new Set<() => void>();
  private wired = false;

  onChange(fn: () => void): () => void {
    this.fns.add(fn);
    this.wire();
    return () => { this.fns.delete(fn); };
  }

  private wire(): void {
    if (this.wired) return;
    this.wired = true;
    for (const type of REFRESH_EVENTS) events.on(type, () => this.schedule());
    this.schedule();
  }

  schedule(delay = DEBOUNCE_MS): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.refresh(), delay);
  }

  touch(): void {
    if (!this.running && performance.now() - this.loadedAt > STALE_MS) this.schedule(0);
  }

  refresh(): Promise<void> {
    if (this.running) { this.again = true; return this.running; }
    this.running = this.load().finally(() => {
      this.running = null;
      this.loadedAt = performance.now();
      for (const fn of this.fns) fn();
      if (this.again) { this.again = false; void this.refresh(); }
    });
    return this.running;
  }

  private async load(): Promise<void> {
    let summary: Obj;
    try {
      summary = obj(await api.dispatch(SUMMARY, {}, { timeoutMs: 15000 }));
    } catch (err) {
      this.state = 'failed';
      this.error = err instanceof Error ? err.message : String(err);
      return;
    }
    const nodes = new Map<string, SceneNode>();
    for (const raw of Array.isArray(summary.nodes) ? summary.nodes : []) {
      const n = obj(raw);
      const id = idText(n.id);
      if (!id) continue;
      nodes.set(id, { id, name: typeof n.name === 'string' ? n.name : '', kind: typeof n.kind === 'string' ? n.kind : '', parent: idText(n.parent) || null, triangles: typeof n.triangles === 'number' ? n.triangles : 0 });
    }
    this.nodes = nodes;
    this.selection = (Array.isArray(summary.selection) ? summary.selection : []).map(idText).filter(Boolean);
    const sig = [...nodes.values()].filter((n) => n.kind === 'part').map((n) => `${n.id}:${n.triangles}`).join(',') + `|${idText(obj(summary.document).path)}`;
    if (sig !== this.signature || this.state !== 'ready') {
      try {
        const scene = zipMember(await snapshot(), SCENE_MEMBER);
        if (!scene) throw new Error('scene.json is not in the project snapshot');
        this.parts = readParts(scene);
        this.signature = sig;
        this.state = 'ready';
        this.error = '';
      } catch (err) {
        this.state = 'failed';
        this.error = err instanceof Error ? err.message : String(err);
        return;
      }
    }
    for (const p of this.parts.values()) p.triangles = nodes.get(p.id)?.triangles ?? 0;
    for (const id of [...this.parts.keys()]) if (!nodes.has(id)) this.parts.delete(id);
  }

  under(ids: readonly string[]): CadPart[] {
    if (!ids.length) return [];
    const chosen = new Set(ids);
    const inside = (id: string): boolean => {
      for (let cur: string | null = id, guard = 0; cur && guard < 4096; cur = this.nodes.get(cur)?.parent ?? null, guard++) if (chosen.has(cur)) return true;
      return false;
    };
    return [...this.parts.values()].filter((p) => inside(p.id));
  }

  selected(): CadPart[] { return this.under(this.selection); }
  all(): CadPart[] { return [...this.parts.values()]; }
}

export const cadIndex = new CadIndex();
