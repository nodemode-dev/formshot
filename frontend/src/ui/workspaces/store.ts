import type { Api } from '../../shell/api';

export interface Layout {
  library?: boolean;
  inspector?: boolean;
  libraryW?: number;
  inspectorW?: number;
  page?: string | null;
  timeline?: boolean;
  dock?: boolean;
}

export interface UserWorkspace { id: string; name: string; layout: Layout }

export interface FullView { library: boolean; inspector: boolean; timeline: boolean; dock: boolean }

export interface WorkspaceState {
  rev: number;
  active: string | null;
  user: UserWorkspace[];
  full: FullView | null;
}

export interface SectionState { rev: number; pages: Record<string, string[]> }

export const WORKSPACES_KEY = 'formshot.workspaces';
export const SECTIONS_KEY = 'formshot.sectionOrder';
const PUSH_DELAY_MS = 300;
const SERVICE_WAIT_MS = 400;

const bool = (v: unknown): boolean | undefined => (typeof v === 'boolean' ? v : undefined);
const num = (v: unknown): number | undefined => (typeof v === 'number' && Number.isFinite(v) ? Math.round(v) : undefined);
const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});

export function cleanLayout(raw: unknown): Layout {
  const o = obj(raw);
  const out: Layout = {};
  const put = <K extends keyof Layout>(k: K, v: Layout[K] | undefined): void => { if (v !== undefined) out[k] = v; };
  put('library', bool(o.library));
  put('inspector', bool(o.inspector));
  put('libraryW', num(o.libraryW));
  put('inspectorW', num(o.inspectorW));
  put('page', typeof o.page === 'string' ? o.page.slice(0, 60) : undefined);
  put('timeline', bool(o.timeline));
  put('dock', bool(o.dock));
  return out;
}

function cleanFull(raw: unknown): FullView | null {
  const o = obj(raw);
  if (!Object.keys(o).length) return null;
  return { library: o.library === true, inspector: o.inspector === true, timeline: o.timeline === true, dock: o.dock === true };
}

function cleanWorkspaces(raw: unknown): WorkspaceState {
  const o = obj(raw);
  const user: UserWorkspace[] = [];
  for (const w of Array.isArray(o.user) ? o.user : []) {
    const r = obj(w);
    if (typeof r.id !== 'string' || typeof r.name !== 'string' || !r.id || user.some((u) => u.id === r.id)) continue;
    user.push({ id: r.id.slice(0, 40), name: r.name.slice(0, 80), layout: cleanLayout(r.layout) });
  }
  return { rev: num(o.rev) ?? 0, active: typeof o.active === 'string' ? o.active : null, user, full: cleanFull(o.full) };
}

function cleanSections(raw: unknown): SectionState {
  const o = obj(raw);
  const pages: Record<string, string[]> = {};
  for (const [k, v] of Object.entries(obj(o.pages))) {
    if (Array.isArray(v)) pages[k.slice(0, 60)] = v.filter((x): x is string => typeof x === 'string').slice(0, 100);
  }
  return { rev: num(o.rev) ?? 0, pages };
}

function readLocal(key: string): unknown {
  try { return JSON.parse(localStorage.getItem(key) ?? 'null'); } catch { return null; }
}

function writeLocal(key: string, value: unknown): void {
  try { localStorage.setItem(key, JSON.stringify(value)); } catch { return; }
}

class Synced<T extends { rev: number }> {
  value: T;
  private timer = 0;
  private readonly listeners = new Set<() => void>();

  constructor(private readonly key: string, private readonly clean: (raw: unknown) => T, private api: Api | null = null) {
    this.value = clean(readLocal(key));
  }

  bind(api: Api): void { this.api = api; }

  onChange(fn: () => void): void { this.listeners.add(fn); }

  set(next: Omit<T, 'rev'>): void {
    this.value = { ...next, rev: Date.now() } as T;
    writeLocal(this.key, this.value);
    this.schedulePush();
    for (const fn of this.listeners) fn();
  }

  adopt(raw: unknown): boolean {
    if (typeof raw !== 'string') return false;
    let parsed: unknown;
    try { parsed = JSON.parse(raw); } catch { return false; }
    const remote = this.clean(parsed);
    if (remote.rev > this.value.rev) {
      this.value = remote;
      writeLocal(this.key, remote);
      for (const fn of this.listeners) fn();
      return true;
    }
    if (remote.rev < this.value.rev && this.value.rev > 0) this.schedulePush();
    return false;
  }

  private schedulePush(): void {
    if (!this.api) return;
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => {
      void this.api?.post('/api/settings', { ui: { [this.key]: JSON.stringify(this.value) } }).catch(() => undefined);
    }, PUSH_DELAY_MS);
  }
}

export const workspaces = new Synced<WorkspaceState>(WORKSPACES_KEY, cleanWorkspaces);
export const sections = new Synced<SectionState>(SECTIONS_KEY, cleanSections);

export async function syncWithService(api: Api): Promise<void> {
  workspaces.bind(api);
  sections.bind(api);
  const read = api.get<Record<string, unknown>>('/api/settings').then((s) => {
    const ui = obj(obj(s).ui);
    workspaces.adopt(ui[WORKSPACES_KEY] ?? JSON.stringify({ rev: -1 }));
    sections.adopt(ui[SECTIONS_KEY] ?? JSON.stringify({ rev: -1 }));
  }).catch(() => undefined);
  await Promise.race([read, new Promise((r) => window.setTimeout(r, SERVICE_WAIT_MS))]);
}
