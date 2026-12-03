import { t } from '../../i18n';
import type { Workspace } from '../context';
import { placeFromHit, type Placement, type Vec3 } from './model';

const FRAME = '.fsh-ws-vp-frame';

export interface PlaceResult { placement: Placement | null; message: string }

function vec3(v: unknown): Vec3 | null {
  return Array.isArray(v) && v.length === 3 && v.every((x) => typeof x === 'number' && Number.isFinite(x)) ? [v[0], v[1], v[2]] : null;
}

async function resolveHit(ws: Workspace, material: string, x: number, y: number, width: number, height: number): Promise<PlaceResult> {
  const pick = await ws.client.dispatch<Record<string, unknown>>('view.pick', { x, y, width, height });
  const node = pick?.node;
  const point = vec3(pick?.point), normal = vec3(pick?.normal);
  if ((typeof node !== 'string' && typeof node !== 'number') || !point || !normal) {
    return { placement: null, message: t('Nothing under the pointer; click a part that wears this material.') };
  }
  const scene = await ws.client.dispatch<{ instances?: unknown }>('scene.meshes', {});
  const list = Array.isArray(scene?.instances) ? scene.instances as Array<Record<string, unknown>> : [];
  const inst = list.find((i) => String(i.node) === String(node));
  if (!inst || !Array.isArray(inst.world)) return { placement: null, message: t('The picked part could not be read.') };
  if (String(inst.material ?? '') !== material) {
    return { placement: null, message: t('That part does not wear this material.') };
  }
  const placement = placeFromHit(inst.world as number[], point, normal);
  return placement ? { placement, message: '' } : { placement: null, message: t('The picked part could not be read.') };
}

/** One click in the viewport frame, taken before the viewport's own selection handling. Resolves with the hit's
 * placement in the part's object space, or a message; `cancel` ends it without a result. */
export class PlaceMode {
  private done: ((r: PlaceResult | null) => void) | null = null;
  private readonly onDown = (e: PointerEvent): void => this.down(e);
  private readonly onSwallow = (e: Event): void => { if (this.inFrame(e)) { e.preventDefault(); e.stopPropagation(); } };
  private readonly onKey = (e: KeyboardEvent): void => {
    if (e.key !== 'Escape') return;
    e.preventDefault();
    e.stopPropagation();
    this.finish(null);
  };

  constructor(private readonly ws: Workspace) {}

  get armed(): boolean { return this.done !== null; }

  available(): boolean {
    return this.ws.canRun('view.pick') && this.ws.canRun('scene.meshes') && document.querySelector(FRAME) !== null;
  }

  start(material: string): Promise<PlaceResult | null> {
    this.finish(null);
    return new Promise((resolve) => {
      this.done = (r) => resolve(r);
      this.material = material;
      window.addEventListener('pointerdown', this.onDown, true);
      window.addEventListener('pointerup', this.onSwallow, true);
      window.addEventListener('click', this.onSwallow, true);
      window.addEventListener('dblclick', this.onSwallow, true);
      window.addEventListener('keydown', this.onKey, true);
    });
  }

  cancel(): void { this.finish(null); }

  private material = '';

  private inFrame(e: Event): boolean {
    const frame = document.querySelector(FRAME);
    return frame !== null && e.target instanceof Node && frame.contains(e.target);
  }

  private down(e: PointerEvent): void {
    if (!this.inFrame(e)) return;
    e.preventDefault();
    e.stopPropagation();
    if (e.button !== 0) { this.finish(null); return; }
    const frame = document.querySelector(FRAME) as HTMLElement;
    const r = frame.getBoundingClientRect();
    const material = this.material;
    const done = this.done;
    this.detach();
    this.done = null;
    if (!done) return;
    resolveHit(this.ws, material, e.clientX - r.left, e.clientY - r.top, Math.max(1, r.width), Math.max(1, r.height))
      .then(done)
      .catch((err: unknown) => done({ placement: null, message: err instanceof Error ? err.message : String(err) }));
  }

  private detach(): void {
    window.removeEventListener('pointerdown', this.onDown, true);
    window.removeEventListener('keydown', this.onKey, true);
    window.clearTimeout(this.swallowTimer);
    this.swallowTimer = window.setTimeout(() => {
      if (this.done) return;
      window.removeEventListener('pointerup', this.onSwallow, true);
      window.removeEventListener('click', this.onSwallow, true);
      window.removeEventListener('dblclick', this.onSwallow, true);
    }, 400);
  }

  private swallowTimer: number | undefined;

  private finish(r: PlaceResult | null): void {
    const done = this.done;
    this.done = null;
    this.detach();
    done?.(r);
  }
}
