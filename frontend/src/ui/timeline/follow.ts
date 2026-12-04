import type { Workspace } from '../context';
import type { Timeline } from './panel';

/**
 * What the rest of the window does when the timeline plays or shows another time. Playing switches the streamed
 * viewport to its cheaper preview (RenderLoop.setPlayback).
 */
export function followTime(ws: Workspace, tl: Timeline): void {
  let playing = false;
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
}
