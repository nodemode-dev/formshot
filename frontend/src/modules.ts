import type { ShellModule } from './shell/app-shell';
import { mount as workspace } from './ui/workspace';
import { mount as settings } from './shell/settings';
import { mount as menu } from './shell/topbar';
import { mount as dock } from './shell/dock-adapter';
import { mount as home } from './shell/home';
import { mount as importer } from './ui/import/index';
import { mount as handoff } from './ui/handoff/index';
import { mount as cad } from './ui/cad/index';
import { mount as render } from './ui/render/index';
import { mount as uv } from './ui/uv/index';
import { mount as shortcuts } from './ui/shortcuts/index';
import { mount as workspaces } from './ui/workspaces/index';
import { mount as present } from './ui/present/index';
import { mount as exchange } from './ui/exchange/index';
import { mount as scriptConsole } from './ui/console/index';
import { mount as plugins } from './ui/plugins/index';
import { mount as farm } from './ui/farm/index';
import { mount as lightGroups } from './ui/lightgroups/index';
import { mount as hdri } from './ui/hdri/index';
import { mount as patina } from './ui/patina/index';

export const MODULES: readonly ShellModule[] = [
  { id: 'workspace', mount: workspace },
  { id: 'settings', mount: settings },
  { id: 'menu', mount: menu },
  { id: 'dock', mount: dock },
  { id: 'home', mount: home },
  { id: 'import', mount: importer },
  { id: 'handoff', mount: handoff },
  { id: 'cad', mount: cad },
  { id: 'render', mount: render },
  { id: 'uv', mount: uv },
  { id: 'shortcuts', mount: shortcuts },
  { id: 'workspaces', mount: workspaces },
  { id: 'present', mount: present },
  { id: 'exchange', mount: exchange },
  { id: 'console', mount: scriptConsole },
  { id: 'plugins', mount: plugins },
  { id: 'farm', mount: farm },
  { id: 'lightgroups', mount: lightGroups },
  { id: 'hdri', mount: hdri },
  { id: 'patina', mount: patina },
];
