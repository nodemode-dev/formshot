import { api } from '../../shell/api';
import { events } from '../../shell/events';
import type { Workspace } from '../context';
import { body, CMD, frameOf, hasAnimation, lastFrame, shownTime, snapTime, TIME_EVENT, timeOfFrame } from './model';
import type { TimelineStore } from './store';

const LOOP_KEY = 'formshot.timeline.loop';
const STREAM_PATIENCE_MS = 1500;
const STREAM_WAIT_MAX_MS = 4000;

export class Player {
  playing = false;
  loop: boolean;
  private wanted: { time: number | null } | null = null;
  private inflight = false;
  private sentAt = 0;
  private picture = true;
  private latency = 0;
  private timer: number | undefined;
  private raf = 0;
  private base = 0;
  private began = 0;
  private lastWanted: number | null = null;
  private emitted: number | null | undefined = undefined;
  private readonly fns = new Set<() => void>();

  constructor(private readonly ws: Workspace, private readonly store: TimelineStore) {
    let stored: string | null = null;
    try { stored = localStorage.getItem(LOOP_KEY); } catch { stored = null; }
    this.loop = stored !== 'off';
    ws.render.onFrame(() => {
      if (this.inflight) return;
      if (!this.picture && this.sentAt > 0) this.latency = performance.now() - this.sentAt;
      this.picture = true;
      this.pump();
    });
    store.onChange((what) => {
      if (what !== 'status') return;
      const t = store.status.time;
      if (!this.inflight && this.wanted === null && t !== this.emitted) this.announce(t);
      if (this.playing && !hasAnimation(store.status)) this.pause();
    });
  }

  onChange(fn: () => void): () => void {
    this.fns.add(fn);
    return () => { this.fns.delete(fn); };
  }

  private changed(): void {
    for (const fn of this.fns) fn();
  }

  displayTime(): number {
    const shown = shownTime(this.store.status);
    return (this.inflight || this.wanted) && this.lastWanted !== null ? this.lastWanted : shown;
  }

  get canPlay(): boolean { return this.ws.canRun(CMD.seek) && hasAnimation(this.store.status); }

  setLoop(on: boolean): void {
    this.loop = on;
    try { localStorage.setItem(LOOP_KEY, on ? 'on' : 'off'); } catch { return; }
    this.changed();
  }

  toggle(): void {
    if (this.playing) this.pause();
    else this.play();
  }

  play(): void {
    if (this.playing || !this.canPlay) return;
    const s = this.store.status;
    let from = this.lastWanted ?? shownTime(s);
    if (frameOf(s, from) >= lastFrame(s) || from < s.start) from = s.start;
    this.playing = true;
    this.base = from;
    this.began = performance.now();
    this.lastWanted = null;
    this.changed();
    this.tick();
  }

  pause(): void {
    if (!this.playing) return;
    this.playing = false;
    cancelAnimationFrame(this.raf);
    this.raf = 0;
    this.changed();
  }

  step(delta: number): void {
    this.pause();
    const s = this.store.status;
    const last = lastFrame(s);
    let f = frameOf(s, this.lastWanted ?? shownTime(s)) + delta;
    if (f < 0) f = this.loop ? last : 0;
    if (f > last) f = this.loop ? 0 : last;
    this.seek(timeOfFrame(s, f));
  }

  toStart(): void { this.pause(); this.seek(this.store.status.start); }

  toEnd(): void { this.pause(); this.seek(timeOfFrame(this.store.status, lastFrame(this.store.status))); }

  scrub(time: number): void {
    this.pause();
    this.seek(snapTime(this.store.status, time));
  }

  seek(time: number | null): void {
    if (!this.ws.canRun(CMD.seek)) return;
    this.lastWanted = time;
    this.wanted = { time };
    this.pump();
  }

  private tick(): void {
    this.raf = 0;
    if (!this.playing) return;
    const s = this.store.status;
    const period = (lastFrame(s) + 1) / s.fps;
    let t = this.base + (performance.now() - this.began) / 1000;
    let finished = false;
    if (t >= s.start + period) {
      if (this.loop && period > 0) t = s.start + ((t - s.start) % period);
      else { t = timeOfFrame(s, lastFrame(s)); finished = true; }
    }
    const snapped = timeOfFrame(s, Math.min(lastFrame(s), Math.floor((t - s.start) * s.fps + 1e-6)));
    if (snapped !== this.lastWanted) this.seek(snapped);
    if (finished) { this.pause(); return; }
    this.raf = requestAnimationFrame(() => this.tick());
  }

  private patience(): number {
    const interval = 1000 / Math.max(1, this.store.status.fps);
    const streamed = !this.ws.render.isSuspended && this.ws.render.running;
    if (!streamed) return interval;
    const wait = this.latency > 0 ? this.latency * 1.25 : STREAM_PATIENCE_MS;
    return Math.max(interval, Math.min(STREAM_WAIT_MAX_MS, wait));
  }

  private pump(): void {
    if (this.inflight || !this.wanted) return;
    const wait = this.sentAt + this.patience() - performance.now();
    if (!this.picture && wait > 0) {
      window.clearTimeout(this.timer);
      this.timer = window.setTimeout(() => this.pump(), wait);
      return;
    }
    const { time } = this.wanted;
    this.wanted = null;
    this.inflight = true;
    this.picture = false;
    this.sentAt = performance.now();
    void api.dispatch(CMD.seek, { time }, { timeoutMs: 15000 }).then((raw) => {
      const o = body(raw);
      const shown = typeof o.time === 'number' ? o.time : null;
      this.store.setTimeShown(shown, typeof o.frame === 'number' ? o.frame : null);
      this.announce(shown);
      if (o.change !== 'none') this.ws.render.kick();
      else this.picture = true;
    }, () => {
      this.picture = true;
      this.store.schedule(0);
    }).finally(() => {
      this.inflight = false;
      this.pump();
    });
  }

  private announce(time: number | null): void {
    this.emitted = time;
    events.emit({ type: TIME_EVENT, time });
  }
}
