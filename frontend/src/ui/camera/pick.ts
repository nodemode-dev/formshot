import { t } from '../../i18n';
import { refreshState } from '../../shell/registry';
import type { Workspace } from '../context';
import { CMD, isObj } from './model';
import type { CameraStore } from './store';

export const ARM_COMMAND = 'camera.armPickFocus';
const FRAME_SELECTOR = '.fsh-ws-vp-frame';
const PICKING_CLASS = 'fsh-cam-picking';

const clamp01 = (v: number): number => Math.min(1, Math.max(0, v));
const fmt = (v: number): string => (v >= 10 ? v.toFixed(1) : v.toFixed(2));

export class FocusPicker {
  armed = false;
  busy = false;
  private readonly fns = new Set<() => void>();

  constructor(private readonly ws: Workspace, private readonly store: CameraStore) {}

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  available(): boolean { return this.ws.canRun(CMD.pickFocus); }

  toggle(): void {
    if (this.armed) this.disarm();
    else this.arm();
  }

  arm(): void {
    if (this.armed) return;
    if (!this.available()) { this.ws.client.message(this.ws.why(CMD.pickFocus), 'error'); return; }
    this.armed = true;
    window.addEventListener('pointerdown', this.down, true);
    window.addEventListener('keydown', this.key, true);
    document.documentElement.classList.add(PICKING_CLASS);
    this.ws.client.message(t('Click a part in the viewport to focus on it. Escape cancels.'));
    this.changed();
  }

  disarm(): void {
    if (!this.armed) return;
    this.armed = false;
    window.removeEventListener('pointerdown', this.down, true);
    window.removeEventListener('keydown', this.key, true);
    document.documentElement.classList.remove(PICKING_CLASS);
    this.changed();
  }

  dispose(): void {
    this.disarm();
    this.fns.clear();
  }

  private changed(): void {
    for (const fn of this.fns) fn();
    refreshState();
  }

  private readonly key = (e: KeyboardEvent): void => {
    if (e.key !== 'Escape') return;
    e.preventDefault();
    e.stopPropagation();
    this.disarm();
  };

  private readonly down = (e: PointerEvent): void => {
    const target = e.target as Element | null;
    if (target?.closest('[data-cam-pick]')) return;
    const frame = this.ws.ctx.slots.viewport.querySelector<HTMLElement>(FRAME_SELECTOR);
    if (!frame || !target || !frame.contains(target) || e.button !== 0) { this.disarm(); return; }
    e.preventDefault();
    e.stopPropagation();
    const r = frame.getBoundingClientRect();
    if (r.width <= 0 || r.height <= 0) { this.disarm(); return; }
    const x = clamp01((e.clientX - r.left) / r.width);
    const y = clamp01((e.clientY - r.top) / r.height);
    this.disarm();
    void this.pick(x, y);
  };

  async pick(x: number, y: number): Promise<void> {
    this.busy = true;
    this.changed();
    const release = this.store.hold();
    let reply: unknown;
    try {
      reply = await this.ws.run(CMD.pickFocus, { x: +x.toFixed(5), y: +y.toFixed(5) });
    } finally {
      release();
      this.busy = false;
      this.changed();
    }
    if (!isObj(reply)) return;
    if (reply.ok === false) {
      this.ws.ctx.toast(typeof reply.reason === 'string' ? reply.reason : t('Nothing to focus on there'));
      return;
    }
    const d = typeof reply.focus_distance === 'number' ? reply.focus_distance : null;
    const part = typeof reply.part === 'string' ? reply.part : '';
    if (d !== null) this.ws.client.message(part ? t('Focused at {d} m on {part}', { d: fmt(d), part }) : t('Focused at {d} m', { d: fmt(d) }));
    if (typeof reply.note === 'string' && reply.note) this.ws.ctx.toast(reply.note);
  }
}
