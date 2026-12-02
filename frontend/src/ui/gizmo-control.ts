import { multiply, type Mat4 } from '../engine/raster/math';
import type { Workspace } from './context';
import { Gizmo, SET_TRANSFORM, type GizmoFrame, type GizmoTarget } from './gizmo';
import type { Mods } from './navigation';
import type { Overlay } from './overlay';
import type { RasterView } from './raster-view';
import { BARRIER, INTERACTION } from './view-camera';
import type { ViewState } from './view-state';
import type { Point } from './viewport-input';

const BEGIN_GROUP = 'history.begin_group';
const END_GROUP = 'history.end_group';

export class GizmoControl {
  readonly gizmo = new Gizmo();
  note = '';
  interacting: (active: boolean) => void = () => undefined;
  private chain: Promise<unknown> = Promise.resolve();
  private busy = false;
  private pending: { id: string; transform: unknown }[] | null = null;
  private pumpQueued = false;
  private grouped = false;
  private started = false;
  private baseWorlds = new Map<string, Mat4>();
  private readonly fns = new Set<() => void>();

  constructor(private readonly ws: Workspace, private readonly view: ViewState, private readonly raster: RasterView, private readonly overlay: Overlay) {
    this.gizmo.mode = view.gizmo;
    this.gizmo.space = view.space;
    view.onChange((what) => {
      if (what !== 'gizmo' && what !== 'space') return;
      this.gizmo.mode = view.gizmo;
      this.gizmo.space = view.space;
      overlay.invalidate();
    });
    overlay.add((ctx) => {
      const f = this.frame();
      if (f && this.enabled()) this.gizmo.draw(ctx, f, overlay.dpr);
    });
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  enabled(): boolean { return this.ws.canRun(SET_TRANSFORM) && this.gizmo.visible(); }

  frame(): GizmoFrame | null {
    const m = this.raster.renderer.matrices();
    if (!m || this.overlay.width <= 0) return null;
    return { m, width: this.overlay.width, height: this.overlay.height };
  }

  refresh(): void {
    if (this.gizmo.dragging) return;
    const summary = this.ws.client.summary;
    const graph = this.raster.graph;
    const selected = (summary?.selection ?? []).map(String);
    const free = graph.topmost(selected).filter((id) => !graph.locked(id));
    const targets: GizmoTarget[] = [];
    for (const id of free) {
      const placement = graph.placement(id);
      if (placement) targets.push({ id, placement });
    }
    const activeId = summary?.active !== null && summary?.active !== undefined ? String(summary.active) : selected[selected.length - 1];
    const active = targets.find((x) => x.id === activeId) ?? targets[0] ?? null;
    this.gizmo.setTargets(active, targets);
    const missing = free.length - targets.length;
    this.note = selected.length && !targets.length
      ? (free.length ? 'The engine does not report where this node sits, so it cannot be moved here' : 'The selection is locked')
      : missing > 0 ? 'Some selected nodes cannot be moved here' : '';
    this.overlay.invalidate();
    this.emit();
  }

  hit(p: Point): boolean {
    const f = this.frame();
    return !!f && this.enabled() && this.gizmo.hit(f, p.x, p.y) !== null;
  }

  hover(p: Point | null): void {
    const f = this.frame();
    if (!this.enabled()) return;
    if (this.gizmo.hover(p ? f : null, p?.x ?? 0, p?.y ?? 0)) this.overlay.invalidate();
  }

  start(p: Point): void {
    const f = this.frame();
    const h = f ? this.gizmo.hit(f, p.x, p.y) : null;
    if (!f || !h || !this.gizmo.begin(f, h, p.x, p.y)) return;
    this.raster.hold(true);
    this.baseWorlds = new Map(this.raster.instances.map((i) => [i.node, i.world]));
    this.started = false;
    this.overlay.invalidate();
  }

  move(p: Point, m: Mods): void {
    const f = this.frame();
    if (!f || !this.gizmo.move(f, p.x, p.y, m)) return;
    if (!this.started) {
      this.started = true;
      this.grouped = this.gizmo.targets().length > 1 && this.ws.canRun(BEGIN_GROUP) && this.ws.canRun(END_GROUP);
      if (this.grouped) this.enqueue(() => this.quiet(BEGIN_GROUP, {}));
      this.interacting(true);
      if (this.ws.canRun(INTERACTION)) this.enqueue(() => this.quiet(INTERACTION, { active: true }));
    }
    for (const tg of this.gizmo.targets()) {
      const delta = this.gizmo.deltaFor(tg.id);
      if (!delta) continue;
      for (const node of this.raster.graph.withDescendants([tg.id])) {
        const base = this.baseWorlds.get(node);
        if (base) this.raster.renderer.setWorld(node, multiply(delta, base));
      }
    }
    this.pending = this.gizmo.commands();
    this.pump();
    this.overlay.invalidate();
  }

  end(): void {
    if (!this.gizmo.dragging) return;
    if (!this.started) {
      this.gizmo.end();
      this.raster.hold(false);
      this.overlay.invalidate();
      return;
    }
    this.pending = this.gizmo.commands();
    this.gizmo.end();
    this.flush(true);
    if (this.grouped) this.enqueue(() => this.quiet(END_GROUP, {}));
    this.enqueue(() => this.quiet(BARRIER, {}));
    if (this.ws.canRun(INTERACTION)) this.enqueue(() => this.quiet(INTERACTION, { active: false }));
    this.interacting(false);
    this.enqueue(async () => {
      this.raster.hold(false);
      await this.ws.client.refresh();
    });
    this.overlay.invalidate();
  }

  private pump(): void {
    if (this.pumpQueued) return;
    this.pumpQueued = true;
    requestAnimationFrame(() => { this.pumpQueued = false; this.flush(false); });
  }

  private flush(force: boolean): void {
    if (!this.pending || (this.busy && !force)) return;
    const cmds = this.pending;
    this.pending = null;
    this.busy = true;
    this.enqueue(async () => {
      for (const c of cmds) {
        try { await this.ws.client.dispatch(SET_TRANSFORM, c); } catch (err) {
          this.ws.client.message(err instanceof Error ? err.message : String(err), 'error');
        }
      }
      this.busy = false;
      if (this.pending) this.pump();
    });
  }

  private enqueue(fn: () => Promise<unknown>): void {
    this.chain = this.chain.then(fn, fn);
  }

  private async quiet(name: string, args: Record<string, unknown>): Promise<void> {
    if (!this.ws.canRun(name)) return;
    try { await this.ws.client.dispatch(name, args); } catch { return; }
  }

  private emit(): void { for (const fn of this.fns) fn(); }
}
