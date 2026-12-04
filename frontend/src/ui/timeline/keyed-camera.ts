import './keyed-camera.css';
import { el, q, setAttr, setClass } from '../../shell/dom';
import { events } from '../../shell/events';
import { getCommand, runCommand } from '../../shell/registry';
import { t } from '../../i18n';
import { TIME_EVENT } from './model';
import type { Timeline } from './panel';

const INTERACTION = 'render.interaction';

/**
 * Navigating the viewport while the shown time puts the active camera under keys or a camera rig. The engine renders
 * the keyed camera at that time, so the streamed picture would not move; the view switches to Material Preview (the
 * raster draws the navigated camera and the posed parts) for as long as the view differs from the keys, and offers
 * Key camera here (keys position, target and focal length at the shown time) or Back to the keyed view. Changing the
 * time also goes back: the camera is then where its keys put it, and the streamed picture returns. A camera rig (orbit,
 * path) is applied after the keys, so keying would not hold the view there: under a rig only Back is offered.
 */
export class KeyedCamera {
  private readonly node: HTMLElement;
  private moved = false;
  private restore: string | null = null;
  private shownTime: number | null = null;

  constructor(private readonly tl: Timeline) {
    this.node = el(`<div class="fsh-ws-island fsh-tl-camoffer" role="status" aria-hidden="true">
<span class="fsh-tl-camoffer-text"></span>
<button type="button" class="fsh-btn is-sm is-primary" data-act="key"></button>
<button type="button" class="fsh-btn is-sm is-ghost" data-act="back"></button>
</div>`);
    q(this.node, '.fsh-tl-camoffer-text').textContent = t('The view has left the keyed camera.');
    q(this.node, '[data-act="key"]').textContent = t('Key camera here');
    q(this.node, '[data-act="back"]').textContent = t('Back to the keyed view');
    this.node.title = t('The keys decide the camera at this time, so the view shows Material Preview until you key it here or change the time.');
    q(this.node, '[data-act="key"]').addEventListener('click', () => void this.keyHere());
    q(this.node, '[data-act="back"]').addEventListener('click', () => this.back());
    tl.ws.client.onDispatch((n) => {
      if (n.name !== INTERACTION || n.args.active !== true) return;
      const by = this.driven();
      if (by) this.leave(by);
    });
    events.on(TIME_EVENT, (e) => {
      const time = typeof e.time === 'number' ? e.time : null;
      if (time === this.shownTime) return;
      this.shownTime = time;
      if (this.moved) this.back();
    });
  }

  /** What moves the active camera at the time shown: a camera rig (which wins over keys), keys, or nothing. */
  driven(): 'rig' | 'keys' | null {
    const s = this.tl.store.status;
    if (s.time === null) return null;
    const active = this.tl.ws.client.summary?.camera?.index;
    const index = typeof active === 'number' ? active : 0;
    if (this.tl.store.rigs.some((r) => (r.kind === 'orbit' || r.kind === 'camera_path') && (typeof r.raw.camera === 'number' ? r.raw.camera : index) === index)) return 'rig';
    return s.tracks.some((tr) => tr.target.kind === 'camera' && (tr.target.camera ?? 0) === index && tr.keys.length > 0) ? 'keys' : null;
  }

  private place(): void {
    if (this.node.isConnected) return;
    const frame = document.querySelector('.fsh-ws-vp');
    if (frame) frame.appendChild(this.node);
  }

  private leave(by: 'rig' | 'keys'): void {
    this.place();
    q(this.node, '.fsh-tl-camoffer-text').textContent = by === 'rig' ? t('A camera rig moves this camera at this time.') : t('The view has left the keyed camera.');
    setClass(q(this.node, '[data-act="key"]'), 'is-absent', by === 'rig');
    if (!this.moved) {
      this.moved = true;
      const mode = getMode();
      this.restore = mode === 'rendered' ? mode : null;
      if (this.restore) runCommand('view.mode', { mode: 'material' });
    }
    setClass(this.node, 'is-on', true);
    setAttr(this.node, 'aria-hidden', null);
  }

  back(): void {
    if (!this.moved) return;
    this.moved = false;
    setClass(this.node, 'is-on', false);
    setAttr(this.node, 'aria-hidden', 'true');
    if (this.restore) runCommand('view.mode', { mode: this.restore });
    this.restore = null;
  }

  private async keyHere(): Promise<void> {
    await this.tl.keying.keyCamera();
    this.back();
  }
}

function getMode(): string {
  const mode = getCommand('view.mode')?.run({});
  return typeof mode === 'string' ? mode : '';
}
