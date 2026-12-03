import { t } from '../../i18n';
import { refreshState } from '../../shell/registry';
import type { Workspace } from '../context';
import { armViewportPick } from '../viewport';
import { CMD, isObj } from './model';
import type { CameraStore } from './store';

export const ARM_COMMAND = 'camera.armPickFocus';

const clamp01 = (v: number): number => Math.min(1, Math.max(0, v));
const fmt = (v: number): string => (v >= 10 ? v.toFixed(1) : v.toFixed(2));

export class FocusPicker {
  armed = false;
  busy = false;
  private release: (() => void) | null = null;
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
    this.release = armViewportPick({
      pick: (hit) => { this.settle(); void this.pick(clamp01(hit.x), clamp01(hit.y), hit.part); },
      cancel: () => this.settle(),
    });
    this.ws.client.message(t('Click a part in the viewport to focus on it. Escape cancels.'));
    this.changed();
  }

  disarm(): void {
    if (!this.armed) return;
    const release = this.release;
    this.settle();
    release?.();
  }

  dispose(): void {
    this.disarm();
    this.fns.clear();
  }

  private settle(): void {
    if (!this.armed) return;
    this.armed = false;
    this.release = null;
    this.changed();
  }

  private changed(): void {
    for (const fn of this.fns) fn();
    refreshState();
  }

  async pick(x: number, y: number, hitPart = ''): Promise<void> {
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
    const part = typeof reply.part === 'string' && reply.part ? reply.part : hitPart;
    if (d !== null) this.ws.client.message(part ? t('Focused at {d} m on {part}', { d: fmt(d), part }) : t('Focused at {d} m', { d: fmt(d) }));
    if (typeof reply.note === 'string' && reply.note) this.ws.ctx.toast(reply.note);
  }
}
