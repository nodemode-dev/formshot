export type ViewMode = 'rendered' | 'solid' | 'wireframe' | 'material';
export type GizmoMode = 'universal' | 'move' | 'rotate' | 'scale';
export type GizmoSpace = 'world' | 'local';
export type GuideName = 'thirds' | 'center' | 'safe';

export const VIEW_MODES: readonly ViewMode[] = ['rendered', 'material', 'solid', 'wireframe'];
export const MODE_LABEL: Record<ViewMode, string> = { rendered: 'Rendered', material: 'Material Preview', solid: 'Solid', wireframe: 'Wireframe' };
export const GIZMO_LABEL: Record<GizmoMode, string> = { universal: 'Universal', move: 'Move', rotate: 'Rotate', scale: 'Scale' };
export const GUIDE_LABEL: Record<GuideName, string> = { thirds: 'Rule of Thirds', center: 'Centre Lines', safe: 'Safe Frame' };

const KEY = 'formshot.viewport';

interface Stored { mode: ViewMode; gizmo: GizmoMode; space: GizmoSpace; guides: GuideName[]; nav: string; outlines: boolean }

const DEFAULTS: Stored = { mode: 'rendered', gizmo: 'universal', space: 'world', guides: [], nav: 'formshot', outlines: true };

function load(): Stored {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) ?? '{}') as Partial<Stored>;
    return {
      mode: VIEW_MODES.includes(raw.mode as ViewMode) ? raw.mode as ViewMode : DEFAULTS.mode,
      gizmo: raw.gizmo && raw.gizmo in GIZMO_LABEL ? raw.gizmo : DEFAULTS.gizmo,
      space: raw.space === 'local' ? 'local' : 'world',
      guides: Array.isArray(raw.guides) ? raw.guides.filter((g): g is GuideName => g in GUIDE_LABEL) : [],
      nav: typeof raw.nav === 'string' ? raw.nav : DEFAULTS.nav,
      outlines: raw.outlines !== false,
    };
  } catch {
    return { ...DEFAULTS };
  }
}

function save(s: Stored): boolean {
  try { localStorage.setItem(KEY, JSON.stringify(s)); } catch { return false; }
  return true;
}

export class ViewState {
  private s: Stored = load();
  private readonly fns = new Set<(what: keyof Stored) => void>();

  get mode(): ViewMode { return this.s.mode; }
  get gizmo(): GizmoMode { return this.s.gizmo; }
  get space(): GizmoSpace { return this.s.space; }
  get nav(): string { return this.s.nav; }
  get outlines(): boolean { return this.s.outlines; }
  get raster(): boolean { return this.s.mode !== 'rendered'; }
  guide(name: GuideName): boolean { return this.s.guides.includes(name); }

  onChange(fn: (what: keyof Stored) => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  setMode(mode: ViewMode): void { this.put('mode', mode); }
  setGizmo(gizmo: GizmoMode): void { this.put('gizmo', gizmo); }
  setSpace(space: GizmoSpace): void { this.put('space', space); }
  setNav(nav: string): void { this.put('nav', nav); }
  setOutlines(on: boolean): void { this.put('outlines', on); }
  toggleGuide(name: GuideName): void {
    const on = this.s.guides.includes(name);
    this.put('guides', on ? this.s.guides.filter((g) => g !== name) : [...this.s.guides, name]);
  }

  private put<K extends keyof Stored>(key: K, value: Stored[K]): void {
    if (this.s[key] === value) return;
    this.s = { ...this.s, [key]: value };
    save(this.s);
    for (const fn of this.fns) fn(key);
  }
}
