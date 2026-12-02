import { el, escapeHtml, q, setAttr, setClass, setStyleVar, setValue } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { cssOf, fromHex, hexOf, lerpRgba } from './colour';
import type { Control, Edit } from './fields';
import { MAX_STOPS, type Rgb } from './model';

export interface Stop { position: number; colour: number[] }

function stopsOf(v: unknown): Stop[] {
  if (!Array.isArray(v)) return [];
  return v.map((s) => {
    const o = (s && typeof s === 'object' ? s : {}) as Record<string, unknown>;
    const c = Array.isArray(o.colour) ? o.colour.map(Number) : [0, 0, 0, 1];
    return { position: Number(o.position) || 0, colour: [c[0] ?? 0, c[1] ?? 0, c[2] ?? 0, c[3] ?? 1] };
  });
}

const round = (v: number): number => Math.round(v * 1000) / 1000;
const rgb = (c: number[]): Rgb => [c[0], c[1], c[2]];

export function sampleStops(stops: Stop[], at: number): number[] {
  if (!stops.length) return [0, 0, 0, 1];
  if (at <= stops[0].position) return [...stops[0].colour];
  for (let i = 1; i < stops.length; i++) {
    const a = stops[i - 1], b = stops[i];
    if (at <= b.position) return lerpRgba(a.colour, b.colour, b.position > a.position ? (at - a.position) / (b.position - a.position) : 0);
  }
  return [...stops[stops.length - 1].colour];
}

export class RampControl implements Control {
  readonly el: HTMLElement;
  private readonly bar: HTMLElement;
  private readonly track: HTMLElement;
  private readonly colour: HTMLInputElement;
  private readonly pos: HTMLInputElement;
  private readonly remove: HTMLButtonElement;
  private stops: Stop[] = [];
  private interpolation = 'linear';
  private active = 0;
  private dragging = false;

  constructor(private readonly edit: Edit) {
    this.el = el(`<div class="fsh-graph-ramp">
<div class="fsh-graph-ramp-bar" role="presentation"></div>
<div class="fsh-graph-ramp-track"></div>
<div class="fsh-graph-ramp-row">
<input class="fsh-graph-swatch" type="color" aria-label="${escapeHtml(t('Stop colour'))}">
<input class="fsh-input fsh-graph-ramp-pos" type="text" inputmode="decimal" spellcheck="false" data-no-i18n aria-label="${escapeHtml(t('Stop position'))}">
<button type="button" class="fsh-icon-btn fsh-graph-ramp-del" aria-label="${escapeHtml(t('Delete stop'))}" title="${escapeHtml(t('Delete stop'))}">${icon('trash', 14)}</button>
</div>
</div>`);
    this.bar = q(this.el, '.fsh-graph-ramp-bar');
    this.track = q(this.el, '.fsh-graph-ramp-track');
    this.colour = q<HTMLInputElement>(this.el, '.fsh-graph-swatch');
    this.pos = q<HTMLInputElement>(this.el, '.fsh-graph-ramp-pos');
    this.remove = q<HTMLButtonElement>(this.el, '.fsh-graph-ramp-del');
    this.bar.title = t('Click to add a stop');
    this.listen();
  }

  setInterpolation(mode: string): void {
    if (this.interpolation === mode) return;
    this.interpolation = mode;
    this.paint();
  }

  set(v: unknown): void {
    if (this.dragging) return;
    const next = stopsOf(v);
    if (!next.length) return;
    this.stops = next;
    this.active = Math.min(this.active, next.length - 1);
    this.paint();
  }

  private send(live: boolean): void {
    this.edit(this.stops.map((s) => ({ position: round(s.position), colour: s.colour.map((c) => Math.round(c * 1e5) / 1e5) })), live);
  }

  private sortKeep(): void {
    const cur = this.stops[this.active];
    this.stops.sort((a, b) => a.position - b.position);
    this.active = this.stops.indexOf(cur);
  }

  private paint(): void {
    const parts: string[] = [];
    for (let i = 0; i < this.stops.length; i++) {
      const s = this.stops[i], pct = `${(s.position * 100).toFixed(2)}%`, c = cssOf(rgb(s.colour));
      if (this.interpolation === 'constant' && i > 0) parts.push(`${cssOf(rgb(this.stops[i - 1].colour))} ${pct}`);
      parts.push(`${c} ${pct}`);
    }
    const bg = this.stops.length === 1 ? cssOf(rgb(this.stops[0].colour)) : `linear-gradient(to right, ${parts.join(', ')})`;
    if (this.bar.style.background !== bg) this.bar.style.background = bg;
    const handles = this.track.children;
    while (handles.length < this.stops.length) {
      const b = el(`<button type="button" class="fsh-graph-ramp-stop"></button>`);
      this.track.appendChild(b);
    }
    while (handles.length > this.stops.length) (this.track.lastElementChild as Element).remove();
    this.stops.forEach((s, i) => {
      const h = handles[i] as HTMLElement;
      if (h.dataset.index !== String(i)) h.dataset.index = String(i);
      setStyleVar(h, '--fsh-graph-at', `${s.position * 100}%`);
      setStyleVar(h, '--fsh-graph-stop', cssOf(rgb(s.colour)));
      setClass(h, 'is-active', i === this.active);
      setAttr(h, 'aria-label', t('Stop {n} at {pos}', { n: i + 1, pos: s.position.toFixed(3) }));
      setAttr(h, 'tabindex', i === this.active ? '0' : '-1');
    });
    const a = this.stops[this.active];
    if (a) {
      if (document.activeElement !== this.colour) setValue(this.colour, hexOf(rgb(a.colour)));
      setValue(this.pos, a.position.toFixed(3));
    }
    this.remove.disabled = this.stops.length <= 1;
  }

  private at(clientX: number): number {
    const r = this.track.getBoundingClientRect();
    return Math.min(1, Math.max(0, (clientX - r.left) / Math.max(1, r.width)));
  }

  private add(position: number): void {
    if (this.stops.length >= MAX_STOPS) return;
    const s = { position: round(position), colour: sampleStops(this.stops, position) };
    this.stops.push(s);
    this.active = this.stops.length - 1;
    this.sortKeep();
    this.paint();
    this.send(false);
  }

  private drop(): void {
    if (this.stops.length <= 1) return;
    this.stops.splice(this.active, 1);
    this.active = Math.max(0, this.active - 1);
    this.paint();
    this.send(false);
    (this.track.children[this.active] as HTMLElement | undefined)?.focus();
  }

  private listen(): void {
    this.bar.addEventListener('pointerdown', (e) => {
      if (e.button !== 0) return;
      e.stopPropagation();
      this.add(this.at(e.clientX));
    });
    let pointer = -1, moved = false;
    this.track.addEventListener('pointerdown', (e) => {
      const h = (e.target as HTMLElement).closest<HTMLElement>('.fsh-graph-ramp-stop');
      e.stopPropagation();
      if (!h || e.button !== 0) { if (!h && e.button === 0) this.add(this.at(e.clientX)); return; }
      this.active = Number(h.dataset.index);
      pointer = e.pointerId;
      moved = false;
      h.focus();
      this.paint();
      try { this.track.setPointerCapture(e.pointerId); } catch { pointer = -1; return; }
      this.dragging = true;
    });
    this.track.addEventListener('pointermove', (e) => {
      if (e.pointerId !== pointer) return;
      moved = true;
      this.stops[this.active].position = round(this.at(e.clientX));
      this.sortKeep();
      this.paint();
      this.send(true);
    });
    const end = (e: PointerEvent): void => {
      if (e.pointerId !== pointer) return;
      pointer = -1;
      this.dragging = false;
      if (moved) this.send(false);
    };
    this.track.addEventListener('pointerup', end);
    this.track.addEventListener('pointercancel', end);
    this.track.addEventListener('keydown', (e) => {
      const h = (e.target as HTMLElement).closest<HTMLElement>('.fsh-graph-ramp-stop');
      if (!h) return;
      const step = e.shiftKey ? 0.1 : 0.01;
      if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
        const s = this.stops[this.active];
        s.position = round(Math.min(1, Math.max(0, s.position + (e.key === 'ArrowLeft' ? -step : step))));
        this.sortKeep();
        this.paint();
        this.send(false);
        (this.track.children[this.active] as HTMLElement).focus();
      } else if (e.key === 'Delete' || e.key === 'Backspace') this.drop();
      else if (e.key === 'Insert' || e.key === '+') this.add(Math.min(1, this.stops[this.active].position + 0.1));
      else return;
      e.preventDefault();
      e.stopPropagation();
    });
    this.colour.addEventListener('input', () => { this.recolour(); this.send(true); });
    this.colour.addEventListener('change', () => { this.recolour(); this.send(false); });
    const setPos = (): void => {
      const v = parseFloat(this.pos.value.replace(',', '.'));
      if (!Number.isFinite(v)) { this.paint(); return; }
      this.stops[this.active].position = round(Math.min(1, Math.max(0, v)));
      this.sortKeep();
      this.paint();
      this.send(false);
    };
    this.pos.addEventListener('change', setPos);
    this.pos.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); setPos(); } e.stopPropagation(); });
    this.remove.addEventListener('click', () => this.drop());
  }

  private recolour(): void {
    const s = this.stops[this.active];
    if (!s) return;
    const c = fromHex(this.colour.value);
    s.colour = [c[0], c[1], c[2], s.colour[3] ?? 1];
    this.paint();
  }
}
