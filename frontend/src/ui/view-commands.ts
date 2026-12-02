import { registerCommands, type CommandSpec, type Disposer } from '../shell/registry';
import type { ViewportControls } from './viewport';
import { MODE_LABEL, VIEW_MODES, type ViewMode } from './view-state';

const MENU_ID: Record<ViewMode, string> = { rendered: 'view.mode.render', material: 'view.mode.material', solid: 'view.mode.solid', wireframe: 'view.mode.wireframe' };

function modeArg(args?: Record<string, unknown>): ViewMode | null {
  const m = args?.mode;
  if (m === 'render') return 'rendered';
  return typeof m === 'string' && (VIEW_MODES as readonly string[]).includes(m) ? m as ViewMode : null;
}

export function registerViewCommands(vp: ViewportControls): Disposer {
  const specs: CommandSpec[] = [
    {
      id: 'view.mode', label: 'Viewport Mode', group: 'View', palette: false,
      run: (args) => {
        const mode = modeArg(args);
        if (!mode) return vp.view.mode;
        vp.setMode(mode);
        return vp.view.mode;
      },
    },
    ...VIEW_MODES.map((mode): CommandSpec => ({
      id: MENU_ID[mode], label: MODE_LABEL[mode], group: 'View', icon: mode === 'rendered' ? 'render' : undefined,
      enabled: () => vp.modeReady(mode), checked: () => vp.view.mode === mode, description: vp.modeNote(mode),
      run: () => vp.setMode(mode),
    })),
  ];
  const offs: Disposer[] = [registerCommands(specs)];
  return () => { for (const off of offs) off(); };
}
