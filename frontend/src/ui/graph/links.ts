import type { SocketType } from './model';

const SVG_NS = 'http://www.w3.org/2000/svg';

export type Point = [number, number];

export function curve(a: Point, b: Point): string {
  const dx = Math.max(36, Math.abs(b[0] - a[0]) * 0.5);
  const r = (v: number): number => Math.round(v * 10) / 10;
  return `M${r(a[0])} ${r(a[1])}C${r(a[0] + dx)} ${r(a[1])} ${r(b[0] - dx)} ${r(b[1])} ${r(b[0])} ${r(b[1])}`;
}

interface Path { el: SVGPathElement; d: string; ty: string; a: Point; b: Point }

function bezierAt(a: Point, b: Point, t: number): Point {
  const dx = Math.max(36, Math.abs(b[0] - a[0]) * 0.5);
  const p1: Point = [a[0] + dx, a[1]], p2: Point = [b[0] - dx, b[1]];
  const u = 1 - t;
  const k0 = u * u * u, k1 = 3 * u * u * t, k2 = 3 * u * t * t, k3 = t * t * t;
  return [k0 * a[0] + k1 * p1[0] + k2 * p2[0] + k3 * b[0], k0 * a[1] + k1 * p1[1] + k2 * p2[1] + k3 * b[1]];
}

function segmentDistance(p: Point, a: Point, b: Point): number {
  const vx = b[0] - a[0], vy = b[1] - a[1];
  const len = vx * vx + vy * vy;
  const t = len > 0 ? Math.max(0, Math.min(1, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vy) / len)) : 0;
  return Math.hypot(p[0] - (a[0] + vx * t), p[1] - (a[1] + vy * t));
}

export class LinkLayer {
  private readonly paths = new Map<string, Path>();
  private readonly temp: SVGPathElement;
  private tempD = '';

  constructor(private readonly svg: SVGSVGElement) {
    this.temp = document.createElementNS(SVG_NS, 'path');
    this.temp.setAttribute('class', 'fsh-graph-link is-temp');
    this.temp.style.visibility = 'hidden';
    svg.appendChild(this.temp);
  }

  has(key: string): boolean { return this.paths.has(key); }
  keys(): string[] { return [...this.paths.keys()]; }

  set(key: string, a: Point, b: Point, ty: SocketType): void {
    const d = curve(a, b);
    let p = this.paths.get(key);
    if (!p) {
      const node = document.createElementNS(SVG_NS, 'path');
      node.setAttribute('class', `fsh-graph-link is-${ty}`);
      node.dataset.key = key;
      this.svg.insertBefore(node, this.temp);
      p = { el: node, d: '', ty, a, b };
      this.paths.set(key, p);
    }
    p.a = a;
    p.b = b;
    if (p.ty !== ty) { p.el.classList.replace(`is-${p.ty}`, `is-${ty}`); p.ty = ty; }
    if (p.d !== d) { p.d = d; p.el.setAttribute('d', d); }
  }

  nearest(at: Point, tolerance: number, skip: (key: string) => boolean): string | null {
    let best: string | null = null, bestD = tolerance;
    for (const [key, p] of this.paths) {
      if (skip(key)) continue;
      const x0 = Math.min(p.a[0], p.b[0]) - 40 - tolerance, x1 = Math.max(p.a[0], p.b[0]) + 40 + tolerance;
      const y0 = Math.min(p.a[1], p.b[1]) - tolerance, y1 = Math.max(p.a[1], p.b[1]) + tolerance;
      if (at[0] < x0 || at[0] > x1 || at[1] < y0 || at[1] > y1) continue;
      let prev = p.a;
      for (let i = 1; i <= 32; i++) {
        const next = bezierAt(p.a, p.b, i / 32);
        const d = segmentDistance(at, prev, next);
        if (d < bestD) { bestD = d; best = key; }
        prev = next;
      }
    }
    return best;
  }

  remove(key: string): void {
    const p = this.paths.get(key);
    if (!p) return;
    p.el.remove();
    this.paths.delete(key);
  }

  setClass(key: string, cls: string, on: boolean): void {
    const p = this.paths.get(key);
    if (p && p.el.classList.contains(cls) !== on) p.el.classList.toggle(cls, on);
  }

  showTemp(a: Point, b: Point, ty: SocketType, refused: boolean): void {
    const d = curve(a, b);
    if (d !== this.tempD) { this.tempD = d; this.temp.setAttribute('d', d); }
    const cls = `fsh-graph-link is-temp is-${ty}${refused ? ' is-refused' : ''}`;
    if (this.temp.getAttribute('class') !== cls) this.temp.setAttribute('class', cls);
    if (this.temp.style.visibility) this.temp.style.visibility = '';
  }

  hideTemp(): void {
    if (!this.temp.style.visibility) this.temp.style.visibility = 'hidden';
  }
}
