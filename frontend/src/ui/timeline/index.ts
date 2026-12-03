import './timeline.css';
import { registerPanel } from '../../shell/registry';
import type { Workspace } from '../context';
import { Timeline } from './panel';

export function mountTimeline(ws: Workspace): Timeline {
  const timeline = new Timeline(ws);
  registerPanel({
    id: 'timeline',
    slot: 'viewport',
    order: 20,
    title: 'Timeline',
    mount: (host) => timeline.mount(host),
  });
  return timeline;
}
