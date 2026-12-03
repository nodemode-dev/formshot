import type { Workspace } from '../context';
import { domeOf, isObj, pictureOf, pinOf, type DomeView, type PictureView, type PinView } from './model';

export type PictureRole = 'backplate' | 'background';

export const ENV_CMD = {
  set: 'environment.set',
  addPin: 'environment.add_pin',
  setPin: 'environment.set_pin',
  removePin: 'environment.remove_pin',
  setImage: 'environment.set_image',
  loadImage: 'environment.load_image',
  capture: 'studio.capture',
  list: 'studio.list',
  apply: 'studio.apply',
  pick: 'view.pick',
} as const;

const READ_DELAY_MS = 120;

export class EnvStore {
  pins: PinView[] = [];
  dome: DomeView | null = null;
  pictures: Record<PictureRole, PictureView | null> = { backplate: null, background: null };
  rotation = 0;
  private readonly fns = new Set<() => void>();
  private readonly mirror: Record<PictureRole, PictureView | null> = { backplate: null, background: null };
  private fromSummary = false;
  private readRevision = -1;
  private timer: number | undefined;
  private reading = false;

  private readonly offs: Array<() => void>;

  constructor(private readonly ws: Workspace) {
    this.offs = [ws.client.onSummary(() => this.sync()), ws.client.onState(() => this.sync())];
    this.sync();
  }

  dispose(): void { window.clearTimeout(this.timer); for (const off of this.offs) off(); this.fns.clear(); }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  pin(key: string | null): PinView | null { return key === null ? null : this.pins.find((p) => p.key === key) ?? null; }

  remember(role: PictureRole, view: PictureView | null): void {
    this.mirror[role] = view;
    if (!this.fromSummary) { this.pictures = { ...this.mirror }; this.emit(); }
  }

  patchMirror(role: PictureRole, values: Partial<PictureView>): void {
    const cur = this.mirror[role];
    if (cur) this.remember(role, { ...cur, ...values });
  }

  private sync(): void {
    const env = this.ws.client.summary?.environment ?? null;
    const deg = typeof env?.rotation_deg === 'number' ? env.rotation_deg : 0;
    this.rotation = (deg * Math.PI) / 180;
    this.fromSummary = !!env && ('pins' in env || 'dome' in env || 'backplate' in env || 'background_image' in env);
    if (this.fromSummary && env) {
      this.pins = Array.isArray(env.pins) ? env.pins.map(pinOf).filter((p): p is PinView => p !== null) : [];
      this.dome = domeOf(env.dome);
      this.pictures = { backplate: pictureOf(env.backplate), background: pictureOf(env.background_image) };
      this.emit();
      return;
    }
    this.pictures = { ...this.mirror };
    const rev = this.ws.client.summary?.revision ?? -1;
    if (rev !== this.readRevision && this.ws.canRun(ENV_CMD.capture)) {
      window.clearTimeout(this.timer);
      this.timer = window.setTimeout(() => { void this.read(rev); }, READ_DELAY_MS);
    }
    this.emit();
  }

  private async read(rev: number): Promise<void> {
    if (this.reading) return;
    this.reading = true;
    try {
      const out = await this.ws.client.dispatch<Record<string, unknown>>(ENV_CMD.capture, { name: 'read' });
      const env = isObj(out) && isObj(out.preset) && isObj(out.preset.environment) ? out.preset.environment : null;
      this.readRevision = rev;
      if (!env || this.fromSummary) return;
      this.pins = Array.isArray(env.pins) ? env.pins.map(pinOf).filter((p): p is PinView => p !== null) : [];
      const dome = domeOf(env.dome);
      const b = this.ws.client.summary?.bounds;
      const r = b ? Math.hypot(b.max[0] - b.min[0], b.max[1] - b.min[1], b.max[2] - b.min[2]) / 2 : 1;
      this.dome = dome ? { ...dome, radius: +(dome.radius * (r || 1)).toFixed(4), height: +(dome.height * (r || 1)).toFixed(4) } : null;
      this.emit();
    } catch {
      this.readRevision = rev;
    } finally {
      this.reading = false;
    }
  }

  private emit(): void { for (const fn of this.fns) fn(); }
}
