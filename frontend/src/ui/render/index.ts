import './render.css';
import type { ModuleContext } from '../../shell/app-shell';
import { el, inTauri } from '../../shell/dom';
import { mountDenoise } from './denoise';
import { mountFormat, mountNaming } from './output';
import { mountPasses } from './passes';
import { mountSize } from './size';
import { store } from './store';
import { RenderWindow } from './window';

const OPEN = 'render.window';
const QUEUE = 'render.queue';

export function mount(ctx: ModuleContext): void {
  const { registry } = ctx;
  const win = new RenderWindow();
  mountSize(win.settings);
  mountFormat(win.settings);
  const naming = mountNaming(win.settings, {
    vars: () => ({ project: 'Untitled', camera: 'Camera', width: store.values.width, height: store.values.height, samples: store.values.samples }),
    defaultFolder: () => '',
    openFolder: () => undefined,
    canOpen: () => false,
    inDesktop: inTauri(),
  });
  mountPasses(win.settings);
  mountDenoise(win.settings);
  store.onChange(naming.paint);

  win.foot.append(el('<p class="fsh-render-status" role="status"></p>'));

  win.onOpen((open) => { store.setActive(open); registry.refreshState(); });

  registry.registerCommands([
    {
      id: OPEN, label: 'Final Render...', group: 'Render', icon: 'export',
      description: 'Output size, samples, passes, file format and denoiser for final renders, and the render queue.',
      checked: () => win.isOpen && win.tab === 'settings',
      run: () => win.toggle('settings'),
    },
    {
      id: QUEUE, label: 'Render Queue...', group: 'Render', icon: 'list',
      description: 'Final renders waiting, running and done.',
      checked: () => win.isOpen && win.tab === 'queue',
      run: () => win.toggle('queue'),
    },
  ]);
  registry.registerMenu({ id: 'render', items: [{ command: OPEN, section: 2 }] });
  registry.registerTopbarButton({ id: 'render-window', command: OPEN, zone: 'end', icon: 'export', title: 'Final Render...', order: 95 });
}
