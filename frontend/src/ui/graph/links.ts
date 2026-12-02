import type { SocketType } from './model';

const SVG_NS = 'http://www.w3.org/2000/svg';

export type Point = [number, number];

export function curve(a: Point, b: Point): string {
  const dx = Math.max(36, Math.abs(b[0] - a[0]) * 0.5);
  const r = (v: number): number => Math.round(v * 10) / 10;
  return `M${r(a[0])} ${r(a[1])}C${r(a[0] + dx)} ${r(a[1])} ${r(b[0] - dx)} ${r(b[1])} ${r(b[0])} ${r(b[1])}`;
}

interface Path { el: SVGPathElement; d: string; ty: string }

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
      p = { el: node, d: '', ty };
      this.paths.set(key, p);
    }
    if (p.ty !== ty) { p.el.classList.replace(`is-${p.ty}`, `is-${ty}`); p.ty = ty; }
    if (p.d !== d) { p.d = d; p.el.setAttribute('d', d); }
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
