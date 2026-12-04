import type { Workspace } from '../context';
import type { Timeline } from './panel';

/** What the rest of the window does when the timeline plays or shows another time. */
export function followTime(ws: Workspace, tl: Timeline): void {
  let playing = false;
  tl.player.onChange(() => {
    if (playing === tl.player.playing) return;
    playing = tl.player.playing;
    ws.render.setPlayback(playing);
  });
}
