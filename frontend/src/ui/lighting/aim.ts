import { t } from '../../i18n';
import type { Workspace } from '../context';
import { ENV_CMD } from './env-store';
import { reflect } from './model';

const FRAME = '.fsh-ws-vp-frame';

type Vec3 = [number, number, number];

function vec3(v: unknown): Vec3 | null {
  return Array.isArray(v) && v.length >= 3 && v.slice(0, 3).every((x) => typeof x === 'number' && Number.isFinite(x)) ? [v[0], v[1], v[2]] : null;
}

export interface AimResult { direction: Vec3 | null; message: string }

export class AimMode {
  private done: ((r: AimResult | null) => void) | null = null;
  private swallowTimer: number | undefined;
  private readonly onDown = (e: PointerEvent): void => this.down(e);
  private readonly onSwallow = (e: Event): void => { if (this.inFrame(e)) { e.preventDefault(); e.stopPropagation(); } };
  private readonly onKey = (e: KeyboardEvent): void => {
    if (e.key !== 'Escape') return;
    e.preventDefault();
    e.stopPropagation();
    this.finish(null);
  };

  constructor(private readonly ws: Workspace, private readonly changed: () => void) {}

  get armed(): boolean { return this.done !== null; }

  available(): boolean { return this.ws.canRun(ENV_CMD.pick) && document.querySelector(FRAME) !== null; }

  start(): Promise<AimResult | null> {
    this.finish(null);
    return new Promise((resolve) => {
      this.done = resolve;
      window.clearTimeout(this.swallowTimer);
      window.addEventListener('pointerdown', this.onDown, true);
      window.addEventListener('pointerup', this.onSwallow, true);
      window.addEventListener('click', this.onSwallow, true);
      window.addEventListener('dblclick', this.onSwallow, true);
      window.addEventListener('keydown', this.onKey, true);
      this.changed();
    });
  }

  cancel(): void { this.finish(null); }

  private inFrame(e: Event): boolean {
    const frame = document.querySelector(FRAME);
    return frame !== null && e.target instanceof Node && frame.contains(e.target);
  }

  private down(e: PointerEvent): void {
    if (!this.inFrame(e)) return;
    e.preventDefault();
    e.stopPropagation();
    const done = this.done;
    if (e.button !== 0 || !done) { this.finish(null); return; }
    const frame = document.querySelector(FRAME) as HTMLElement;
    const r = frame.getBoundingClientRect();
    this.done = null;
    this.detach();
    this.resolve(e.clientX - r.left, e.clientY - r.top, Math.max(1, r.width), Math.max(1, r.height))
      .then(done)
      .catch((err: unknown) => done({ direction: null, message: err instanceof Error ? err.message : String(err) }));
  }

  private async resolve(x: number, y: number, width: number, height: number): Promise<AimResult> {
    const pick = await this.ws.client.dispatch<Record<string, unknown>>(ENV_CMD.pick, { x, y, width, height });
    const point = vec3(pick?.point), normal = vec3(pick?.normal);
    const eye = vec3(this.ws.client.summary?.camera?.position);
    if (!point || !normal || !eye) return { direction: null, message: t('Nothing under the pointer; click the product where the highlight should fall.') };
    const view: Vec3 = [point[0] - eye[0], point[1] - eye[1], point[2] - eye[2]];
    return { direction: reflect(view, normal), message: '' };
  }

  private detach(): void {
    window.removeEventListener('pointerdown', this.onDown, true);
    window.removeEventListener('keydown', this.onKey, true);
    this.swallowTimer = window.setTimeout(() => {
      if (this.done) return;
      window.removeEventListener('pointerup', this.onSwallow, true);
      window.removeEventListener('click', this.onSwallow, true);
      window.removeEventListener('dblclick', this.onSwallow, true);
    }, 400);
    this.changed();
  }

  private finish(r: AimResult | null): void {
    const done = this.done;
    this.done = null;
    this.detach();
    done?.(r);
  }
}
