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

const PARTS = 'cad.parts';
const SUMMARY = 'scene.summary';
const REFRESH_EVENTS = ['scene.changed', 'document.changed', 'history.changed', 'selection.changed', 'hello', 'resync', 'ui.import.done', 'ui.cad.retessellated'];
const DEBOUNCE_MS = 250;
const STALE_MS = 800;

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const idText = (v: unknown): string => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : '');

const baseName = (p: string): string => p.split(/[\\/]/).pop() ?? p;
const text = (v: unknown): string => (typeof v === 'string' ? v : '');

function readParts(reply: unknown): Map<string, CadPart> {
  const out = new Map<string, CadPart>();
  for (const raw of Array.isArray(obj(reply).parts) ? obj(reply).parts as unknown[] : []) {
    const p = obj(raw);
    const id = idText(p.id);
    const source = text(p.source);
    if (!id || !source) continue;
    const quality = text(p.quality);
    out.set(id, {
      id, name: text(p.name), source,
      file: baseName(text(p.path) || source), quality: parseQuality(quality), qualityText: quality, triangles: 0,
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
    try {
      this.parts = readParts(await api.dispatch(PARTS, {}, { timeoutMs: 15000 }));
      this.state = 'ready';
      this.error = '';
    } catch (err) {
      this.state = 'failed';
      this.error = err instanceof Error ? err.message : String(err);
      return;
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
