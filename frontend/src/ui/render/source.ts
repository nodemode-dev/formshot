import './source.css';
import { api } from '../../shell/api';
import { events } from '../../shell/events';
import { q, setAttr, setClass, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { Check } from './fields';
import { CHANGE_EVENTS } from './store';

/** The hook other modules run (through the registry) to render their own source with the Final Render options. */
export const RENDER_SOURCE = 'render.source';

/**
 * Something other than the open document rendered with the window's options: a set of shots, every configuration,
 * an animation. `command` is the source's own engine command; it gets the window's options (render.queue_add's
 * arguments) with `args` on top. `name` turns the window's file name template into the source's (adding `{shot}` or
 * `{config}`), `done` turns the reply into the sentence the window shows.
 */
export interface RenderSource {
  kind: string;
  label: string;
  command: string;
  args?: Record<string, unknown>;
  name?: (template: string, camera: unknown) => string;
  done?: (reply: unknown) => string;
}

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});

export function sourceOf(v: unknown): RenderSource | null {
  const o = obj(v);
  if (typeof o.command !== 'string' || !o.command || typeof o.label !== 'string') return null;
  return {
    kind: typeof o.kind === 'string' ? o.kind : 'other',
    label: o.label,
    command: o.command,
    args: obj(o.args),
    name: typeof o.name === 'function' ? o.name as RenderSource['name'] : undefined,
    done: typeof o.done === 'function' ? o.done as RenderSource['done'] : undefined,
  };
}

const MEASURE_KEY = 'formshot.render.measurements';
const MEASURE_COMMANDS = /^(measure\.|history\.|file\.|scene\.remove|scene\.duplicate)/;

class Measured {
  visible = 0;
  wanted: boolean;
  private readonly fns = new Set<() => void>();
  private active = false;
  private wired = false;
  private timer = 0;
  private seq = 0;

  constructor() {
    let raw: string | null = null;
    try { raw = localStorage.getItem(MEASURE_KEY); } catch { raw = null; }
    this.wanted = raw === 'on';
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }
  private changed(): void { for (const fn of this.fns) fn(); }

  /** True when the next render should draw measurements: asked for, and the document has visible ones. */
  get on(): boolean { return this.wanted && this.visible > 0; }

  want(on: boolean): void {
    this.wanted = on;
    try { localStorage.setItem(MEASURE_KEY, on ? 'on' : 'off'); } catch { this.changed(); return; }
    this.changed();
  }

  setActive(on: boolean): void {
    this.active = on;
    if (!this.wired) {
      this.wired = true;
      for (const type of CHANGE_EVENTS) events.on(type, () => { if (this.active) this.schedule(150); });
      events.on('ui.dispatched', (e) => { if (this.active && typeof e.name === 'string' && MEASURE_COMMANDS.test(e.name)) this.schedule(60); });
    }
    if (on) this.schedule(0);
  }

  async read(): Promise<number> {
    const seq = ++this.seq;
    try {
      const reply = obj(await api.dispatch<unknown>('measure.list', {}, { timeoutMs: 15000 }));
      const list = Array.isArray(reply.measurements) ? reply.measurements : [];
      const n = list.filter((m) => obj(m).visible !== false).length;
      if (seq === this.seq && n !== this.visible) { this.visible = n; this.changed(); }
    } catch {
      if (seq === this.seq && this.visible !== 0) { this.visible = 0; this.changed(); }
    }
    return this.visible;
  }

  private schedule(ms: number): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.read(), ms);
  }
}

export const measured = new Measured();

/** "Draw measurements" beside the image file checks; its place is kept (visibility) when there is nothing to draw. */
export function mountMeasureOption(settings: HTMLElement): void {
  const check = new Check('Draw measurements', (on) => measured.want(on), 'fsh-render-measure');
  q(settings, '.fsh-render-checks').appendChild(check.el);
  const paint = (): void => {
    const has = measured.visible > 0;
    check.set(measured.wanted);
    check.disable(!has);
    setClass(check.el, 'is-absent', !has);
    setAttr(check.el, 'aria-hidden', has ? null : 'true');
    setTitle(check.el, t('Draws the visible measurements into the picture, as the viewport shows them.'));
  };
  paint();
  measured.onChange(paint);
}
