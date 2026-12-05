import './present.css';
import type { ModuleContext } from '../../shell/app-shell';
import { registerCommands, registerMenu } from '../../shell/registry';
import { Presenter, TOGGLE } from './presenter';
import { Strip, STRIP_COMMANDS } from './strip';

export function mount(ctx: ModuleContext): void {
  const p = new Presenter(ctx, new Strip(ctx.slots.overlayRoot));
  const live = (): boolean => p.live;
  registerCommands([
    {
      id: TOGGLE, label: 'Presentation', group: 'View', keys: ['F5'],
      description: 'Show the picture alone on black, with the shots and configurations to step through. Esc leaves.',
      enabled: () => p.phase !== 'off' || p.canStart(), checked: () => p.live,
      run: () => p.toggle(),
    },
    { id: STRIP_COMMANDS.exit, label: 'Leave Presentation', group: 'View', keys: ['Escape'], palette: false, enabled: live, run: () => p.exit() },
    { id: STRIP_COMMANDS.next, label: 'Next Shot', group: 'View', keys: ['Right', 'PageDown'], palette: false, enabled: live, run: () => p.step(1) },
    { id: STRIP_COMMANDS.previous, label: 'Previous Shot', group: 'View', keys: ['Left', 'PageUp'], palette: false, enabled: live, run: () => p.step(-1) },
    {
      id: STRIP_COMMANDS.shot, label: 'Show Shot', group: 'View', palette: false, enabled: live,
      run: (args) => { if (typeof args?.id === 'string') p.shot(args.id); },
    },
    {
      id: STRIP_COMMANDS.choose, label: 'Show Configuration', group: 'View', palette: false, enabled: live,
      run: (args) => { if (typeof args?.option === 'string' && typeof args.choice === 'string') p.choose(args.option, args.choice); },
    },
    {
      id: STRIP_COMMANDS.fullscreen, label: 'Full Screen', group: 'View', keys: ['F11'], palette: false, enabled: live,
      checked: () => p.full.on, run: () => p.setFull(!p.full.on),
    },
  ]);
  registerMenu({ id: 'view', items: [{ command: TOGGLE, section: 3 }] });
}
