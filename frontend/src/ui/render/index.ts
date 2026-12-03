import './render.css';
import type { ModuleContext } from '../../shell/app-shell';
import { el, inTauri } from '../../shell/dom';
import { mountDenoise } from './denoise';
import { mountFormat, mountNaming, output } from './output';
import { mountPasses } from './passes';
import { mountSize } from './size';
import { rendersFolder, store } from './store';
import { RenderWindow } from './window';

const OPEN = 'render.window';
const QUEUE = 'render.queue';
const SIZE = 'render.outputSize';

export function mount(ctx: ModuleContext): void {
  const { registry } = ctx;
  const win = new RenderWindow();
  const size = mountSize(win.settings);
  mountFormat(win.settings);
  const cameraName = (): string => {
    const c = output.value.camera;
    const hit = /^\d+$/.test(c) ? store.cameras.find((x) => String(x.index) === c) : store.cameras.find((x) => x.active);
    return hit?.name ?? 'Camera';
  };
  const naming = mountNaming(win.settings, {
    vars: () => ({ project: store.title || 'Untitled', camera: cameraName(), width: store.values.width, height: store.values.height, samples: store.values.samples }),
    defaultFolder: () => rendersFolder(store.path),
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
    {
      id: SIZE, label: 'Output Size...', group: 'Render', icon: 'image',
      description: 'Width, height and samples of final renders, in the Final Render window.',
      run: () => { win.open('settings'); size.focus(); },
    },
  ]);
  registry.registerMenu({ id: 'render', items: [{ command: OPEN, section: 2 }, { command: SIZE, section: 2 }] });
  registry.registerTopbarButton({ id: 'render-window', command: OPEN, zone: 'end', icon: 'export', title: 'Final Render...', order: 95 });
}
