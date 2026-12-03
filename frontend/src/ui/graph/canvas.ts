import { el, q, setStyleVar } from '../../shell/dom';

export interface View { x: number; y: number; z: number }
export interface Rect { x: number; y: number; w: number; h: number }

export const MIN_ZOOM = 0.2;
export const MAX_ZOOM = 2.5;
const GRID = 24;
const SVG_NS = 'http://www.w3.org/2000/svg';

const clampZoom = (z: number): number => Math.min(MAX_ZOOM, Math.max(MIN_ZOOM, z));

export class GraphCanvas {
  readonly host: HTMLElement;
  readonly layer: HTMLElement;
  readonly nodes: HTMLElement;
  readonly links: SVGSVGElement;
  readonly band: HTMLElement;
  view: View = { x: 0, y: 0, z: 1 };
  spaceHeld = false;
  onView: (() => void) | null = null;
  private panning = -1;
  private panFrom = { x: 0, y: 0, vx: 0, vy: 0 };
  private readonly touches = new Map<number, { x: number; y: number }>();
  private pinch: { d: number; cx: number; cy: number } | null = null;

  constructor(parent: HTMLElement, label: string) {
    this.host = el(`<div class="fsh-graph-canvas" tabindex="0" role="application"><div class="fsh-graph-layer"><div class="fsh-graph-nodes"></div></div><div class="fsh-graph-band" hidden></div></div>`);
    this.host.setAttribute('aria-label', label);
    this.layer = q(this.host, '.fsh-graph-layer');
    this.nodes = q(this.host, '.fsh-graph-nodes');
    this.band = q(this.host, '.fsh-graph-band');
    this.links = document.createElementNS(SVG_NS, 'svg');
    this.links.classList.add('fsh-graph-links');
    this.links.setAttribute('aria-hidden', 'true');
    this.layer.insertBefore(this.links, this.nodes);
    parent.appendChild(this.host);
    this.apply();
    this.listen();
  }

  toCanvas(clientX: number, clientY: number): [number, number] {
    const r = this.host.getBoundingClientRect();
    return [(clientX - r.left - this.view.x) / this.view.z, (clientY - r.top - this.view.y) / this.view.z];
  }

  setView(v: View): void {
    const z = clampZoom(v.z);
    if (v.x === this.view.x && v.y === this.view.y && z === this.view.z) return;
    this.view = { x: v.x, y: v.y, z };
    this.apply();
    this.onView?.();
  }

  zoomAt(clientX: number, clientY: number, factor: number): void {
    const r = this.host.getBoundingClientRect();
    const px = clientX - r.left, py = clientY - r.top;
    const z = clampZoom(this.view.z * factor);
    const k = z / this.view.z;
    this.setView({ x: px - (px - this.view.x) * k, y: py - (py - this.view.y) * k, z });
  }

  zoomCentre(factor: number): void {
    const r = this.host.getBoundingClientRect();
    this.zoomAt(r.left + r.width / 2, r.top + r.height / 2, factor);
  }

  frame(box: Rect | null, size?: { w: number; h: number }): void {
    const w = size?.w ?? this.host.clientWidth, h = size?.h ?? this.host.clientHeight;
    if (!box || w <= 0 || h <= 0) { this.setView({ x: w / 2, y: h / 2, z: 1 }); return; }
    const pad = 48;
    const z = clampZoom(Math.min(1, (w - pad * 2) / Math.max(1, box.w), (h - pad * 2) / Math.max(1, box.h)));
    this.setView({ x: Math.round(w / 2 - (box.x + box.w / 2) * z), y: Math.round(h / 2 - (box.y + box.h / 2) * z), z });
  }

  private apply(): void {
    const { x, y, z } = this.view;
    const tr = `translate(${x}px, ${y}px) scale(${z})`;
    if (this.layer.style.transform !== tr) this.layer.style.transform = tr;
    const step = GRID * z;
    setStyleVar(this.host, '--fsh-graph-grid', `${step}px`);
    setStyleVar(this.host, '--fsh-graph-gx', `${x % (step * 4)}px`);
    setStyleVar(this.host, '--fsh-graph-gy', `${y % (step * 4)}px`);
  }

  private listen(): void {
    const h = this.host;
    h.addEventListener('pointerdown', (e) => {
      if (e.pointerType === 'touch') {
        this.touches.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (this.touches.size === 2) { this.beginPinch(); e.preventDefault(); e.stopPropagation(); return; }
      }
      const pan = e.button === 1 || (e.button === 0 && this.spaceHeld);
      if (!pan) return;
      this.panning = e.pointerId;
      this.panFrom = { x: e.clientX, y: e.clientY, vx: this.view.x, vy: this.view.y };
      h.setPointerCapture(e.pointerId);
      h.classList.add('is-panning');
      e.preventDefault();
      e.stopPropagation();
    }, true);
    h.addEventListener('pointermove', (e) => {
      if (this.touches.has(e.pointerId)) {
        this.touches.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (this.pinch) { this.movePinch(); e.stopPropagation(); return; }
      }
      if (e.pointerId !== this.panning) return;
      this.setView({ x: this.panFrom.vx + e.clientX - this.panFrom.x, y: this.panFrom.vy + e.clientY - this.panFrom.y, z: this.view.z });
      e.stopPropagation();
    }, true);
    const end = (e: PointerEvent): void => {
      this.touches.delete(e.pointerId);
      if (this.touches.size < 2) this.pinch = null;
      if (e.pointerId !== this.panning) return;
      this.panning = -1;
      h.classList.remove('is-panning');
      e.stopPropagation();
    };
    h.addEventListener('pointerup', end, true);
    h.addEventListener('pointercancel', end, true);
    h.addEventListener('auxclick', (e) => { if (e.button === 1) e.preventDefault(); });
    h.addEventListener('wheel', (e) => {
      if ((e.target as HTMLElement).closest('.fsh-graph-scroll')) return;
      e.preventDefault();
      const legacy = (e as WheelEvent & { wheelDeltaY?: number }).wheelDeltaY;
      const mouse = e.deltaMode !== 0 || (e.deltaX === 0 && typeof legacy === 'number' && legacy !== 0 && legacy % 120 === 0);
      if (e.ctrlKey || e.metaKey || (mouse && !e.shiftKey)) {
        const d = e.deltaMode === 1 ? e.deltaY * 33 : e.deltaY;
        this.zoomAt(e.clientX, e.clientY, Math.exp(-d * (e.ctrlKey && !mouse ? 0.01 : 0.0015)));
        return;
      }
      const dx = e.shiftKey && e.deltaX === 0 ? e.deltaY : e.deltaX;
      const dy = e.shiftKey && e.deltaX === 0 ? 0 : e.deltaY;
      this.setView({ x: this.view.x - dx, y: this.view.y - dy, z: this.view.z });
    }, { passive: false });
  }

  private beginPinch(): void {
    const [a, b] = [...this.touches.values()];
    this.pinch = { d: Math.hypot(a.x - b.x, a.y - b.y), cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2 };
  }

  private movePinch(): void {
    const p = this.pinch;
    if (!p) return;
    const [a, b] = [...this.touches.values()];
    const d = Math.hypot(a.x - b.x, a.y - b.y), cx = (a.x + b.x) / 2, cy = (a.y + b.y) / 2;
    this.setView({ x: this.view.x + cx - p.cx, y: this.view.y + cy - p.cy, z: this.view.z });
    if (p.d > 0 && d > 0) this.zoomAt(cx, cy, d / p.d);
    this.pinch = { d, cx, cy };
  }
}
