import { mountLabelTool } from './labels/tool';
import { mountMeasure } from './measure';
import { looksLikeTrackpad, modsOf, navAction, preset, type Mods, type NavAction } from './navigation';
import type { ViewCamera } from './view-camera';
import type { ViewState } from './view-state';

const DRAG_SLOP_PX = 3;
const WHEEL_IDLE_MS = 220;
const TRACKPAD_ORBIT = 0.9;

export interface Point { x: number; y: number }

export interface InputHooks {
  frame(): DOMRect;
  pointAt(p: Point): [number, number, number] | null;
  gizmoHit(p: Point): boolean;
  gizmoStart(p: Point, m: Mods): void;
  gizmoMove(p: Point, m: Mods): void;
  gizmoEnd(): void;
  hover(p: Point | null): void;
  click(p: Point, m: Mods, double: boolean): void;
  box(a: Point, b: Point, m: Mods): void;
  boxPreview(a: Point | null, b: Point | null): void;
  navigating(on: boolean): void;
  regionArmed?(): boolean;
  region?(a: Point, b: Point): void;
  pickArmed?(): boolean;
  pick?(p: Point): void;
}

type Drag =
  | { kind: 'nav'; action: NavAction; last: Point; start: Point; moved: boolean; button: number; mods: Mods; dollyPoint: [number, number, number] | null }
  | { kind: 'gizmo' }
  | { kind: 'grab'; grab: ViewportGrab }
  | { kind: 'select'; start: Point; last: Point; moved: boolean; mods: Mods; box: boolean; region?: boolean };

export function attachInput(target: HTMLElement, camera: ViewCamera, view: ViewState, given: InputHooks): void {
  const hooks = withTool(target, camera, view, given);
  let drag: Drag | null = null;
  let pointer = -1;
  let wheelTimer: number | undefined;
  let wheeling = false;
  const touches = new Map<number, Point>();
  let gesture: { span: number; mid: Point } | null = null;

  const local = (e: { clientX: number; clientY: number }): Point => {
    const r = hooks.frame();
    return { x: e.clientX - r.left, y: e.clientY - r.top };
  };
  const height = (): number => hooks.frame().height || target.clientHeight;

  const beginInteraction = (): void => { camera.hold(true); camera.interaction(true); hooks.navigating(true); };
  const endInteraction = (): void => { camera.hold(false); camera.interaction(false); hooks.navigating(false); };

  const touchFrame = (): { span: number; mid: Point } => {
    const pts = [...touches.values()];
    const a = pts[0], b = pts[1] ?? pts[0];
    return { span: Math.hypot(a.x - b.x, a.y - b.y), mid: { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 } };
  };

  target.addEventListener('pointerdown', (e) => {
    const held = document.activeElement;
    if (held instanceof HTMLElement && held !== document.body && !target.contains(held)) held.blur();
    if (e.pointerType === 'touch') {
      touches.set(e.pointerId, local(e));
      target.setPointerCapture(e.pointerId);
      if (touches.size === 2) {
        if (drag?.kind === 'nav') drag = null;
        pointer = -1;
        gesture = touchFrame();
        beginInteraction();
        return;
      }
    }
    if (pointer !== -1) return;
    const p = local(e);
    const m = modsOf(e);
    const nav = preset(view.nav);
    if (e.button === 0 && hooks.pickArmed?.()) {
      e.preventDefault();
      hooks.pick?.(p);
      return;
    }
    const grab = e.button === 0 && !hooks.regionArmed?.() ? [...grabs].find((g) => g.hit(p, m)) : undefined;
    if (grab) {
      e.preventDefault();
      pointer = e.pointerId;
      target.setPointerCapture(e.pointerId);
      drag = { kind: 'grab', grab };
      return;
    }
    if (e.button === 0 && hooks.gizmoHit(p)) {
      e.preventDefault();
      pointer = e.pointerId;
      target.setPointerCapture(e.pointerId);
      drag = { kind: 'gizmo' };
      hooks.gizmoStart(p, m);
      return;
    }
    if (e.button === 0 && hooks.regionArmed?.()) {
      e.preventDefault();
      pointer = e.pointerId;
      target.setPointerCapture(e.pointerId);
      drag = { kind: 'select', start: p, last: p, moved: false, mods: m, box: true, region: true };
      return;
    }
    const action = camera.editable ? navAction(nav, e.button, m) : null;
    if (action) {
      e.preventDefault();
      pointer = e.pointerId;
      target.setPointerCapture(e.pointerId);
      camera.sync();
      drag = { kind: 'nav', action, start: p, last: p, moved: false, button: e.button, mods: m, dollyPoint: null };
      return;
    }
    if (e.button !== 0) return;
    e.preventDefault();
    pointer = e.pointerId;
    target.setPointerCapture(e.pointerId);
    drag = { kind: 'select', start: p, last: p, moved: false, mods: m, box: nav.leftSelects || m.shift || m.mod };
  });

  target.addEventListener('pointermove', (e) => {
    if (e.pointerType === 'touch' && touches.has(e.pointerId)) {
      touches.set(e.pointerId, local(e));
      if (gesture && touches.size >= 2) {
        const next = touchFrame();
        camera.panBy(next.mid.x - gesture.mid.x, next.mid.y - gesture.mid.y, height());
        if (next.span > 1 && gesture.span > 1) camera.zoomBy(Math.log(gesture.span / next.span) / 0.0015);
        gesture = next;
        return;
      }
    }
    const p = local(e);
    if (e.pointerId !== pointer || !drag) { if (pointer === -1) hooks.hover(p); return; }
    if (drag.kind === 'gizmo') { hooks.gizmoMove(p, modsOf(e)); return; }
    if (drag.kind === 'grab') { drag.grab.move(p, modsOf(e)); return; }
    if (!drag.moved && Math.hypot(p.x - drag.start.x, p.y - drag.start.y) < DRAG_SLOP_PX) return;
    if (drag.kind === 'select') {
      drag.moved = true;
      drag.last = p;
      if (drag.box) hooks.boxPreview(drag.start, p);
      return;
    }
    if (!drag.moved) {
      drag.moved = true;
      beginInteraction();
      if (drag.action === 'dolly') drag.dollyPoint = hooks.pointAt(drag.start);
    }
    const dx = p.x - drag.last.x, dy = p.y - drag.last.y;
    drag.last = p;
    if (drag.action === 'orbit') camera.orbitBy(dx, dy);
    else if (drag.action === 'pan') camera.panBy(dx, dy, height());
    else if (drag.dollyPoint) camera.dollyTo(drag.dollyPoint, -dy * 4 + dx * 2);
    else camera.zoomBy(-dy * 4 + dx * 2);
  });

  const end = (e: PointerEvent, cancelled: boolean): void => {
    if (touches.delete(e.pointerId)) {
      if (gesture && touches.size < 2) { gesture = null; endInteraction(); }
    }
    if (e.pointerId !== pointer || !drag) return;
    const d = drag;
    drag = null;
    pointer = -1;
    if (d.kind === 'gizmo') { hooks.gizmoEnd(); return; }
    if (d.kind === 'grab') { d.grab.end(cancelled); return; }
    if (d.kind === 'nav') {
      if (d.moved) endInteraction();
      else if (!cancelled && d.button === 0) hooks.click(d.start, d.mods, false);
      return;
    }
    if (cancelled) { hooks.boxPreview(null, null); return; }
    if (d.region) { hooks.boxPreview(null, null); if (d.moved) hooks.region?.(d.start, d.last); return; }
    if (d.moved && d.box) { hooks.boxPreview(null, null); hooks.box(d.start, d.last, d.mods); return; }
    if (!d.moved) hooks.click(d.start, d.mods, false);
  };
  target.addEventListener('pointerup', (e) => end(e, false));
  target.addEventListener('pointercancel', (e) => end(e, true));
  target.addEventListener('pointerleave', () => { if (pointer === -1) hooks.hover(null); });
  target.addEventListener('dblclick', (e) => { if (e.button === 0) hooks.click(local(e), modsOf(e), true); });
  target.addEventListener('auxclick', (e) => { if (e.button === 1) e.preventDefault(); });
  target.addEventListener('contextmenu', (e) => {
    const nav = preset(view.nav);
    if (nav.bindings.some((b) => b.button === 2)) e.preventDefault();
  });

  target.addEventListener('wheel', (e) => {
    if (!camera.editable) return;
    e.preventDefault();
    if (!wheeling) { wheeling = true; camera.sync(); beginInteraction(); }
    window.clearTimeout(wheelTimer);
    wheelTimer = window.setTimeout(() => { wheeling = false; endInteraction(); }, WHEEL_IDLE_MS);
    const unit = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? 400 : 1;
    const dy = e.deltaY * unit, dx = e.deltaX * unit;
    if (e.altKey) { camera.fieldOfViewBy(dy); return; }
    if (e.ctrlKey && !e.metaKey) {
      const point = hooks.pointAt(local(e));
      if (point) camera.dollyTo(point, dy * 4);
      else camera.zoomBy(dy * 4);
      return;
    }
    if (looksLikeTrackpad(e)) {
      if (e.shiftKey) camera.panBy(-dx, -dy, height());
      else camera.orbitBy(-dx * TRACKPAD_ORBIT, -dy * TRACKPAD_ORBIT);
      return;
    }
    camera.zoomBy(dy);
  }, { passive: false });

  type GestureLike = Event & { scale?: number };
  let lastScale = 1;
  target.addEventListener('gesturestart', (e) => { e.preventDefault(); lastScale = (e as GestureLike).scale ?? 1; });
  target.addEventListener('gesturechange', (e) => {
    e.preventDefault();
    const s = (e as GestureLike).scale ?? 1;
    if (s > 0 && lastScale > 0) camera.zoomBy(Math.log(lastScale / s) / 0.0015);
    lastScale = s;
  });
}

export interface ViewportGrab {
  hit(p: Point, m: Mods): boolean;
  move(p: Point, m: Mods): void;
  end(cancelled: boolean): void;
}

const grabs = new Set<ViewportGrab>();

export function addViewportGrab(grab: ViewportGrab): () => void {
  grabs.add(grab);
  return () => { grabs.delete(grab); };
}

export interface ViewportTool {
  click(p: Point, m: Mods, double: boolean): boolean;
  hover?(p: Point | null): void;
}

export interface ViewportSession {
  readonly target: HTMLElement;
  readonly camera: ViewCamera;
  readonly view: ViewState;
  frame(): DOMRect;
  setTool(tool: ViewportTool | null): void;
}

function withTool(target: HTMLElement, camera: ViewCamera, view: ViewState, hooks: InputHooks): InputHooks {
  let tool: ViewportTool | null = null;
  mountMeasure({ target, camera, view, frame: () => hooks.frame(), setTool: (next) => { tool = next; } });
  mountLabelTool({ target, camera, view, frame: () => hooks.frame(), setTool: () => undefined });
  return {
    ...hooks,
    click: (p, m, double) => { if (!tool?.click(p, m, double)) hooks.click(p, m, double); },
    hover: (p) => { hooks.hover(p); tool?.hover?.(p); },
  };
}
