import './timeline.css';
import { refreshState, registerCommands, registerMenu, registerPanel } from '../../shell/registry';
import type { Workspace } from '../context';
import { followTime } from './follow';
import { CMD } from './model';
import { Timeline } from './panel';

export const TIMELINE_COMMANDS = {
  toggle: 'timeline.toggle',
  play: 'timeline.play',
  turntable: 'timeline.addTurntable',
} as const;

export function mountTimeline(ws: Workspace): Timeline {
  const timeline = new Timeline(ws);
  registerPanel({
    id: 'timeline',
    slot: 'viewport',
    order: 20,
    title: 'Timeline',
    mount: (host) => timeline.mount(host),
  });
  registerCommands([
    {
      id: TIMELINE_COMMANDS.toggle, label: 'Timeline', group: 'View',
      description: 'Show or hide the timeline under the viewport: keys, rigs and playback.',
      checked: () => timeline.open,
      run: () => { timeline.setOpen(!timeline.open); if (timeline.open) timeline.focus(); },
    },
    {
      id: TIMELINE_COMMANDS.play, label: 'Play Animation', group: 'Animation',
      description: 'Play or pause the animation in the viewport.',
      enabled: () => timeline.player.canPlay,
      checked: () => timeline.player.playing,
      run: () => timeline.player.toggle(),
    },
    {
      id: TIMELINE_COMMANDS.turntable, label: 'Add Turntable', group: 'Animation',
      description: 'Turn the product, or the selected part, about its centre as a seamless loop.',
      enabled: () => ws.canRun(CMD.turntable),
      run: () => { timeline.setOpen(true); requestAnimationFrame(() => timeline.rigs.openTurntable()); },
    },
  ]);
  registerMenu({ id: 'view', items: [{ command: TIMELINE_COMMANDS.toggle, section: 1 }] });
  timeline.player.onChange(refreshState);
  timeline.store.onChange(refreshState);
  followTime(ws, timeline);
  return timeline;
}
