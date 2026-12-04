import { api } from '../../shell/api';
import { events } from '../../shell/events';
import { CHANGE_EVENTS, errorText } from '../render/store';

export interface Timeline { fps: number; frames: number; start: number; end: number; moves: boolean; rigs: number; tracks: number }

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const num = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);

export const resultOf = (v: unknown): Record<string, unknown> => {
  const o = obj(v);
  return 'result' in o && o.result && typeof o.result === 'object' ? obj(o.result) : o;
};

class TimelineStore {
  value: Timeline | null = null;
  error = '';
  private readonly fns = new Set<() => void>();
  private users = 0;
  private wired = false;
  private timer = 0;
  private seq = 0;

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }
  private changed(): void { for (const fn of this.fns) fn(); }

  use(on: boolean): void {
    this.users = Math.max(0, this.users + (on ? 1 : -1));
    if (!this.wired) {
      this.wired = true;
      for (const type of [...CHANGE_EVENTS, 'ui.dispatched']) events.on(type, () => { if (this.users > 0) this.schedule(200); });
    }
    if (on) this.schedule(0);
  }

  schedule(delay: number): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.read(), delay);
  }

  async read(): Promise<void> {
    const seq = ++this.seq;
    try {
      const s = resultOf(await api.dispatch<unknown>('anim.status', {}, { timeoutMs: 15000 }));
      if (seq !== this.seq) return;
      this.value = {
        fps: num(s.fps, 30),
        frames: Math.max(1, Math.round(num(s.frames, 1))),
        start: num(s.start, 0),
        end: num(s.end, 0),
        moves: s.moves === true,
        rigs: num(s.rig_count, Array.isArray(s.rigs) ? s.rigs.length : num(s.rigs, 0)),
        tracks: Array.isArray(s.tracks) ? s.tracks.length : 0,
      };
      this.error = '';
    } catch (err) {
      if (seq !== this.seq) return;
      this.error = errorText(err);
    }
    this.changed();
  }
}

export const timeline = new TimelineStore();
