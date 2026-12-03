import { api } from '../../shell/api';
import { q, setAttr, setClass, setHidden } from '../../shell/dom';
import { body, CMD, trackSignature, type TrackInfo } from './model';
import type { Timeline } from './panel';
import { cssColour, PAD_PX, viewRange } from './view';

const CURVES_KEY = 'formshot.timeline.curves';
const MAX_SAMPLES = 240;
const COMPONENT_VARS = ['--danger', '--ok', '--accent-color', '--warn'];

interface Curve { sig: string; times: number[]; series: number[][]; loading: boolean }

function numbers(v: unknown): number[] | null {
  if (typeof v === 'number') return [v];
  if (typeof v === 'boolean') return [v ? 1 : 0];
  if (Array.isArray(v) && v.every((x) => typeof x === 'number')) return v as number[];
  return null;
}

function unwrap(rows: number[][]): number[][] {
  const out = rows.map((r) => r.slice());
  for (let i = 1; i < out.length; i++) {
    for (let c = 0; c < out[i].length; c++) {
      const prev = out[i - 1][c];
      let v = out[i][c];
      while (v - prev > 180) v -= 360;
      while (v - prev < -180) v += 360;
      out[i][c] = v;
    }
  }
  return out;
}

export class Curves {
  private readonly shown: Set<string>;
  private readonly cache = new Map<string, Curve>();

  constructor(private readonly tl: Timeline) {
    let stored: string[] = [];
    try { stored = JSON.parse(localStorage.getItem(CURVES_KEY) ?? '[]') as string[]; } catch { stored = []; }
    this.shown = new Set(Array.isArray(stored) ? stored.map(String) : []);
    tl.lanes.onLane((lane, tr, changed) => this.lane(lane, tr, changed));
    tl.view.onResize(() => this.redrawAll());
    tl.view.lanes.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act="curve"]');
      const lane = b?.closest<HTMLElement>('.fsh-tl-lane');
      if (!b || !lane?.dataset.track) return;
      this.toggle(lane.dataset.track);
    });
  }

  toggle(track: string): void {
    if (this.shown.has(track)) this.shown.delete(track);
    else this.shown.add(track);
    try { localStorage.setItem(CURVES_KEY, JSON.stringify([...this.shown])); } catch { /* storage may be off */ }
    const lane = this.laneNode(track);
    const tr = this.tl.lanes.track(track);
    if (lane && tr) this.lane(lane, tr, true);
  }

  private laneNode(track: string): HTMLElement | null {
    return this.tl.view.lanes.querySelector<HTMLElement>(`.fsh-tl-lane[data-key="${CSS.escape(track)}"]`);
  }

  private lane(lane: HTMLElement, tr: TrackInfo, changed: boolean): void {
    const on = this.shown.has(tr.id);
    const btn = lane.querySelector<HTMLButtonElement>('button[data-act="curve"]');
    if (btn) setAttr(btn, 'aria-pressed', on ? 'true' : 'false');
    setClass(lane, 'is-curve', on);
    const canvas = q<HTMLCanvasElement>(lane, '.fsh-tl-curve');
    setHidden(canvas, !on);
    if (!on) return;
    const s = this.tl.store.status;
    const sig = `${trackSignature(tr)}|${s.start}|${s.end}|${s.fps}`;
    const have = this.cache.get(tr.id);
    if (have && have.sig === sig) { if (changed && !have.loading) this.draw(canvas, have); return; }
    void this.load(tr, sig);
  }

  private async load(tr: TrackInfo, sig: string): Promise<void> {
    const s = this.tl.store.status;
    const r = viewRange(s);
    const n = Math.max(2, Math.min(MAX_SAMPLES, Math.round((r.end - r.start) * s.fps) + 1));
    const times = Array.from({ length: n }, (_, i) => r.start + ((r.end - r.start) * i) / (n - 1));
    const entry: Curve = { sig, times, series: this.cache.get(tr.id)?.series ?? [], loading: true };
    this.cache.set(tr.id, entry);
    try {
      const o = body(await api.dispatch(CMD.sample, { target: tr.target, times }, { timeoutMs: 15000 }));
      if (this.cache.get(tr.id) !== entry) return;
      const raw = Array.isArray(o.euler_deg) ? o.euler_deg : Array.isArray(o.values) ? o.values : [];
      let rows = raw.map(numbers).filter((x): x is number[] => x !== null);
      if (Array.isArray(o.euler_deg)) rows = unwrap(rows);
      const width = rows[0]?.length ?? 0;
      entry.series = Array.from({ length: width }, (_, c) => rows.map((row) => row[c] ?? 0));
    } catch {
      entry.series = [];
    }
    entry.loading = false;
    const lane = this.laneNode(tr.id);
    if (lane && this.shown.has(tr.id)) this.draw(q<HTMLCanvasElement>(lane, '.fsh-tl-curve'), entry);
  }

  private redrawAll(): void {
    for (const lane of this.tl.view.lanes.querySelectorAll<HTMLElement>('.fsh-tl-lane.is-curve')) {
      const c = this.cache.get(lane.dataset.key ?? '');
      if (c && !c.loading) this.draw(q<HTMLCanvasElement>(lane, '.fsh-tl-curve'), c);
    }
  }

  private draw(canvas: HTMLCanvasElement, c: Curve): void {
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(1, Math.round(canvas.clientWidth * dpr));
    const h = Math.max(1, Math.round(canvas.clientHeight * dpr));
    if (canvas.width !== w) canvas.width = w;
    if (canvas.height !== h) canvas.height = h;
    const g = canvas.getContext('2d');
    if (!g) return;
    g.clearRect(0, 0, w, h);
    if (!c.series.length || c.times.length < 2) return;
    let lo = Infinity, hi = -Infinity;
    for (const s of c.series) for (const v of s) { if (v < lo) lo = v; if (v > hi) hi = v; }
    if (!Number.isFinite(lo)) return;
    if (hi - lo < 1e-9) { lo -= 1; hi += 1; }
    const pad = PAD_PX * dpr;
    const top = 8 * dpr, bottom = h - 8 * dpr;
    const t0 = c.times[0], t1 = c.times[c.times.length - 1];
    g.lineWidth = 1.5 * dpr;
    c.series.forEach((series, i) => {
      g.strokeStyle = c.series.length === 1 ? cssColour(canvas, '--text-secondary', '#aaa') : cssColour(canvas, COMPONENT_VARS[i % COMPONENT_VARS.length], '#aaa');
      g.globalAlpha = 0.85;
      g.beginPath();
      series.forEach((v, j) => {
        const x = pad + ((c.times[j] - t0) / (t1 - t0)) * (w - 2 * pad);
        const y = bottom - ((v - lo) / (hi - lo)) * (bottom - top);
        if (j === 0) g.moveTo(x, y); else g.lineTo(x, y);
      });
      g.stroke();
    });
    g.globalAlpha = 1;
  }
}
