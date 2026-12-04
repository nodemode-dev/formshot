import { el, patchList, setAttr, setHidden, setPressed, setTitle } from '../shell/dom';
import { setIcon } from '../shell/icons';
import {
  inspectorPages, onRegistryChange, registerCommands, registerInspectorPage, type InspectorPageSpec,
} from '../shell/registry';
import { t } from '../i18n';
import type { Workspace } from './context';
import { mountCameraPage } from './pages/camera';
import { mountConfiguratorPage } from './pages/configurator';
import { mountEnvironmentPage } from './pages/environment';
import { mountImagePage } from './pages/image';
import { mountLightingPage } from './pages/lighting';
import { mountMaterialPage } from './pages/material';
import type { PageMount } from './pages/page';
import { mountScenePage } from './pages/scene';
import { mountShotsPage } from './pages/shots';

const PAGE_KEY = 'formshot.inspectorPage';

interface OwnPage { id: string; title: string; command: string; icon: InspectorPageSpec['icon']; order: number; mount: PageMount }

const PAGES: readonly OwnPage[] = [
  { id: 'scene', title: 'Scene', command: 'Scene Page', icon: 'scene', order: 10, mount: mountScenePage },
  { id: 'material', title: 'Material', command: 'Material Page', icon: 'material', order: 20, mount: mountMaterialPage },
  { id: 'environment', title: 'Environment', command: 'Environment Page', icon: 'environment', order: 30, mount: mountEnvironmentPage },
  { id: 'lighting', title: 'Lighting', command: 'Lighting Page', icon: 'light', order: 40, mount: mountLightingPage },
  { id: 'camera', title: 'Camera', command: 'Camera Page', icon: 'camera', order: 50, mount: mountCameraPage },
  { id: 'image', title: 'Image', command: 'Image Page', icon: 'image', order: 60, mount: mountImagePage },
  { id: 'snapshots', title: 'Shots', command: 'Shots Page', icon: 'snapshot', order: 70, mount: mountShotsPage },
  { id: 'configurator', title: 'Configurator', command: 'Configurator Page', icon: 'sliders', order: 75, mount: mountConfiguratorPage },
];

function storedPage(): string {
  try { return localStorage.getItem(PAGE_KEY) ?? 'scene'; } catch { return 'scene'; }
}

function savePage(id: string): void {
  try { localStorage.setItem(PAGE_KEY, id); } catch { return; }
}

export function mountInspector(ws: Workspace): void {
  const { ctx } = ws;
  const rail = ctx.slots.rail;
  const pageSlot = ctx.slots.inspectorPage;
  const hosts = new Map<string, HTMLElement>();
  let active = storedPage();

  for (const p of PAGES) {
    registerInspectorPage({ id: p.id, title: p.title, icon: p.icon, order: p.order, mount: (host) => p.mount(host, ws) });
  }

  const visiblePages = (): InspectorPageSpec[] => inspectorPages().filter((p) => !p.when || p.when());

  const show = (): void => {
    const pages = visiblePages();
    if (!pages.some((p) => p.id === active) && pages.length) active = pages[0].id;
    for (const p of pages) {
      if (p.id !== active || hosts.has(p.id)) continue;
      const host = el(`<div class="fsh-ws-page" data-page="${p.id}"></div>`);
      pageSlot.appendChild(host);
      hosts.set(p.id, host);
      try { p.mount(host); } catch (err) { console.error(`inspector page ${p.id} failed to mount`, err); }
    }
    for (const [id, host] of hosts) setHidden(host, id !== active);
    paintRail();
  };

  const paintRail = (): void => {
    const open = ctx.shell.isOpen('inspector');
    patchList(rail, inspectorPages().filter((p) => !p.when || p.when()), {
      key: (p) => p.id,
      create: (p) => {
        const b = el('<button class="fsh-ws-rail-btn" type="button" data-cmd="inspector.page"></button>');
        b.dataset.cmdArgs = JSON.stringify({ id: p.id });
        setIcon(b, p.icon);
        return b;
      },
      update: (b, p) => { setIcon(b, p.icon); },
    });
    const pages = visiblePages();
    for (const b of Array.from(rail.children) as HTMLElement[]) {
      const p = pages.find((x) => x.id === b.dataset.key);
      const title = p ? t(p.title) : '';
      setTitle(b, title);
      setAttr(b, 'aria-label', title);
      setPressed(b, open && b.dataset.key === active);
    }
  };

  const activate = (id: string): void => {
    const open = ctx.shell.isOpen('inspector');
    if (id === active && open) { ctx.shell.setOpen('inspector', false); return; }
    active = id;
    savePage(id);
    if (!open) ctx.shell.setOpen('inspector', true);
    show();
  };

  registerCommands([
    {
      id: 'inspector.page', label: 'Inspector Page', group: 'View', palette: false,
      run: (args?: Record<string, unknown>) => { if (typeof args?.id === 'string') activate(args.id); },
    },
    ...PAGES.map((p) => ({
      id: `inspector.${p.id}`, label: p.command, group: 'View', icon: p.icon,
      run: () => { if (active !== p.id || !ctx.shell.isOpen('inspector')) activate(p.id); },
    })),
  ]);

  onRegistryChange('inspector', show);
  ctx.shell.onLayout(paintRail);
  ctx.onReady(show);
  show();
}
