import { events } from '../../shell/events';
import type { Workspace } from '../context';
import { KeyedCamera } from './keyed-camera';
import { TIME_EVENT } from './model';
import type { Timeline } from './panel';

const POSE_STREAMED_MS = 500;
const POSE_RASTER_MS = 120;

/**
 * What the rest of the window does when the timeline plays or shows another time. Playing switches the streamed
 * viewport to its cheaper preview (RenderLoop.setPlayback). A shown time re-reads the scene summary (posed world and
 * bounds at that time; its revision moves with the time), and with it the raster's scene.meshes (posed instances),
 * so the selection outline, the gizmo and the raster view modes follow the time; while playing at most every
 * POSE_STREAMED_MS (streamed picture) or POSE_RASTER_MS (raster modes).
 */
export function followTime(ws: Workspace, tl: Timeline): void {
  let playing = false;
  let timer = 0;
  const samples = (): number => {
    const s = ws.client.summary?.render?.samples;
    return typeof s === 'number' && Number.isFinite(s) ? s : 0;
  };
  tl.player.onChange(() => {
    if (playing === tl.player.playing) return;
    playing = tl.player.playing;
    ws.render.setPlayback(playing, samples());
  });
  ws.client.onSummary(() => ws.render.followSamples(samples()));
  new KeyedCamera(tl);
  events.on(TIME_EVENT, () => {
    if (!tl.player.playing) { window.clearTimeout(timer); timer = 0; ws.client.scheduleRefresh(0); return; }
    if (timer) return;
    timer = window.setTimeout(() => { timer = 0; ws.client.scheduleRefresh(0); }, ws.render.isSuspended ? POSE_RASTER_MS : POSE_STREAMED_MS);
  });
}
