import './console.css';
import type { ModuleContext } from '../../shell/app-shell';
import { Console } from './panel';
import { fromLink, fromPlugin, fromTraffic } from './traffic';

export const CONSOLE_COMMANDS = {
  toggle: 'console.toggle',
  clear: 'console.clear',
  run: 'console.run',
} as const;

export function mount(ctx: ModuleContext): void {
  const con = new Console();
  ctx.registry.registerPanel({
    id: 'console',
    slot: 'viewport',
    order: 90,
    overlay: true,
    title: 'Console',
    mount: (host) => con.mount(host),
  });
  ctx.registry.registerCommands([
    {
      id: CONSOLE_COMMANDS.toggle, label: 'Console', group: 'View', icon: 'terminal', keys: ['Mod+`'], allowInField: true,
      description: 'Show or hide the console under the viewport: type engine commands and watch what scripts, plugins, live links and agents do.',
      checked: () => con.open,
      run: () => con.toggle(),
    },
    {
      id: CONSOLE_COMMANDS.clear, label: 'Clear the Console', group: 'View',
      description: 'Empty the console. Typed lines stay in its history.',
      run: () => con.clear(),
    },
    {
      id: CONSOLE_COMMANDS.run, label: 'Run in the Console', group: 'View', palette: false,
      description: 'Open the console and run lines in it, given as {"line": "scene.summary"}.',
      run: (args) => {
        const line = typeof args?.line === 'string' ? args.line : '';
        con.setOpen(true);
        if (line.trim()) void con.run(line);
      },
    },
  ]);
  ctx.registry.registerMenu({ id: 'view', items: [{ command: CONSOLE_COMMANDS.toggle, section: 1 }] });
  ctx.events.on('agent.traffic', (e) => con.push(fromTraffic(e, Date.now())));
  ctx.events.on('*', (e) => {
    if (e.type.startsWith('plugin.')) {
      const entry = fromPlugin(e, Date.now());
      if (entry) con.push(entry);
    } else if (e.type.startsWith('link.')) {
      con.push(fromLink(e, Date.now()));
    }
  });
}
