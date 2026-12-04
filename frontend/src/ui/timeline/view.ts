import { el, q, setAttr, setClass, setHidden, setStyleVar } from '../../shell/dom';
import { frameOf, hasAnimation, lastFrame, type AnimStatus } from './model';
import type { Timeline } from './panel';

export const PAD_PX = 10;
const TICK_MIN_PX = 56;
const STEPS = [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 1200, 3000, 6000];

export function viewRange(s: AnimStatus): { start: number; end: number } {
  const end = s.end > s.start ? s.end : s.start + 1 / s.fps;
  return { start: s.start, end };
}

export function fraction(s: AnimStatus, time: number): number {
  const r = viewRange(s);
  return (time - r.start) / (r.end - r.start);
}

export function timeAt(s: AnimStatus, track: HTMLElement, clientX: number): number {
  const box = track.getBoundingClientRect();
  const w = Math.max(1, box.width - 2 * PAD_PX);
  const r = viewRange(s);
  return r.start + ((clientX - box.left - PAD_PX) / w) * (r.end - r.start);
}

export function cssColour(node: Element, name: string, fallback: string): string {
  const v = getComputedStyle(node).getPropertyValue(name).trim();
  return v || fallback;
}

export class TrackView {
  readonly scroll: HTMLElement;
  readonly ruler: HTMLElement;
  readonly rigRows: HTMLElement;
  readonly lanes: HTMLElement;
  private readonly canvas: HTMLCanvasElement;
  private readonly cursor: HTMLElement;
  private readonly empty: HTMLElement;
  private scrubbing = false;
  private drawn = '';
  private readonly resizeFns = new Set<() => void>();

  constructor(private readonly tl: Timeline) {
    const root = el(`<div class="fsh-tl-scroll">
<div class="fsh-tl-row fsh-tl-rulerrow">
  <div class="fsh-tl-corner"></div>
  <div class="fsh-tl-ruler" role="slider" tabindex="0" aria-label="Current frame" aria-valuemin="0"><canvas class="fsh-tl-ticks" aria-hidden="true"></canvas><div class="fsh-tl-cursor" aria-hidden="true"><span class="fsh-tl-cursor-cap"></span></div></div>
</div>
<div class="fsh-tl-rigs"></div>
<div class="fsh-tl-lanes"></div>
<div class="fsh-tl-empty"><p>Nothing moves yet. Key the selected parts or the camera at this frame, then at another frame; or add a turntable from the Rigs menu.</p></div>
</div>`);
    tl.body.appendChild(root);
    this.scroll = root;
    this.ruler = q(root, '.fsh-tl-ruler');
    this.rigRows = q(root, '.fsh-tl-rigs');
    this.lanes = q(root, '.fsh-tl-lanes');
    this.canvas = q<HTMLCanvasElement>(root, '.fsh-tl-ticks');
    this.cursor = q(root, '.fsh-tl-cursor');
    this.empty = q(root, '.fsh-tl-empty');
    setStyleVar(root, '--fsh-tl-pad', `${PAD_PX}px`);
    new ResizeObserver(() => {
      setStyleVar(root, '--fsh-tl-view-h', `${root.clientHeight}px`);
      this.drawTicks(true);
      for (const fn of this.resizeFns) fn();
    }).observe(root);
    this.listen();
    tl.store.onChange(() => this.paint());
    this.paint();
  }

  onResize(fn: () => void): void { this.resizeFns.add(fn); }

  paint(): void {
    const s = this.tl.store.status;
    const now = this.tl.player.displayTime();
    if (!this.scrubbing) this.placeCursor(now);
    setHidden(this.empty, hasAnimation(s) || !this.tl.store.loaded);
    setAttr(this.ruler, 'aria-valuemax', String(lastFrame(s)));
    setAttr(this.ruler, 'aria-valuenow', String(frameOf(s, now)));
    this.drawTicks(false);
  }

  placeCursor(time: number): void {
    const f = fraction(this.tl.store.status, time);
    setStyleVar(this.scroll, '--fsh-tl-now', String(Math.round(f * 100000) / 100000));
    setClass(this.cursor, 'is-out', f < -0.0001 || f > 1.0001);
  }

  private drawTicks(force: boolean): void {
    const s = this.tl.store.status;
    const c = this.canvas;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(1, Math.round(this.ruler.clientWidth * dpr));
    const h = Math.max(1, Math.round(this.ruler.clientHeight * dpr));
    const key = `${w}x${h}:${s.start}:${s.end}:${s.fps}`;
    if (!force && key === this.drawn) return;
    this.drawn = key;
    if (c.width !== w) c.width = w;
    if (c.height !== h) c.height = h;
    const g = c.getContext('2d');
    if (!g) return;
    g.clearRect(0, 0, w, h);
    const frames = lastFrame(s);
    const inner = w - 2 * PAD_PX * dpr;
    const perFrame = frames > 0 ? inner / frames : inner;
    const step = STEPS.find((n) => n * perFrame >= TICK_MIN_PX * dpr) ?? STEPS[STEPS.length - 1];
    const minor = STEPS.find((n) => n * perFrame >= 6 * dpr && step % n === 0) ?? step;
    g.font = `${10 * dpr}px ${cssColour(this.ruler, '--mono', 'monospace')}`;
    g.textBaseline = 'top';
    const faint = cssColour(this.ruler, '--text-faint', '#777');
    const line = cssColour(this.ruler, '--line-2', '#444');
    for (let f = 0; f <= frames; f += minor) {
      const x = Math.round(PAD_PX * dpr + (frames > 0 ? f / frames : 0) * inner) + 0.5;
      const major = f % step === 0;
      g.strokeStyle = major ? faint : line;
      g.beginPath();
      g.moveTo(x, h);
      g.lineTo(x, h - (major ? 8 : 4) * dpr);
      g.stroke();
      if (major) {
        g.fillStyle = faint;
        g.fillText(String(f), x + 3 * dpr, 3 * dpr);
      }
    }
  }

  private listen(): void {
    let pointer = -1;
    const at = (e: PointerEvent): number => timeAt(this.tl.store.status, this.ruler, e.clientX);
    const move = (e: PointerEvent): void => {
      const s = this.tl.store.status;
      const t = Math.min(s.end, Math.max(s.start, at(e)));
      const f = Math.round((t - s.start) * s.fps);
      const snapped = s.start + f / s.fps;
      this.placeCursor(snapped);
      this.tl.player.scrub(snapped);
    };
    this.ruler.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 || !hasAnimation(this.tl.store.status)) return;
      pointer = e.pointerId;
      this.ruler.setPointerCapture(e.pointerId);
      this.scrubbing = true;
      setClass(this.scroll, 'is-scrubbing', true);
      this.ruler.focus({ preventScroll: true });
      e.preventDefault();
      move(e);
    });
    this.ruler.addEventListener('pointermove', (e) => { if (e.pointerId === pointer) move(e); });
    const end = (e: PointerEvent): void => {
      if (e.pointerId !== pointer) return;
      pointer = -1;
      this.scrubbing = false;
      setClass(this.scroll, 'is-scrubbing', false);
    };
    this.ruler.addEventListener('pointerup', end);
    this.ruler.addEventListener('pointercancel', end);
  }
}
