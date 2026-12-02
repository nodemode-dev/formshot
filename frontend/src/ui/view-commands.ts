import { registerCommands, registerMenu, type CommandSpec, type Disposer } from '../shell/registry';
import { NAV_PRESETS } from './navigation';
import type { StandardView, ViewportControls } from './viewport';
import { GIZMO_LABEL, GUIDE_LABEL, MODE_LABEL, VIEW_MODES, type GizmoMode, type GuideName, type ViewMode } from './view-state';

const GIZMO_SPECS: readonly (readonly [GizmoMode, string])[] = [['universal', 'Q'], ['move', 'W'], ['rotate', 'E'], ['scale', 'R']];
const GUIDE_SPECS: readonly (readonly [GuideName, string | null])[] = [['thirds', 'O'], ['center', null], ['safe', null]];

const LOOK_SPECS: readonly (readonly [Exclude<StandardView, 'home'>, string, string])[] = [
  ['front', 'Front View', 'Alt+Mod+1'], ['back', 'Back View', 'Alt+Mod+2'], ['left', 'Left View', 'Alt+Mod+3'],
  ['right', 'Right View', 'Alt+Mod+4'], ['top', 'Top View', 'Alt+Mod+5'], ['bottom', 'Bottom View', 'Alt+Mod+6'],
];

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
      enabled: () => vp.modeReady(mode), checked: () => vp.view.mode === mode,
      run: () => vp.setMode(mode),
    })),
  ];
  specs.push(
    { id: 'view.frameAll', label: 'Frame All', group: 'View', icon: 'fit', keys: ['Shift+F'], run: () => vp.frame(false) },
    { id: 'view.resetCamera', label: 'Reset Camera', group: 'View', keys: ['Home'], run: () => vp.look('home') },
    ...LOOK_SPECS.map(([which, label, key]): CommandSpec => ({ id: `view.look.${which}`, label, group: 'View', keys: [key], run: () => vp.look(which) })),
    ...NAV_PRESETS.map((p): CommandSpec => ({
      id: `view.navigation.${p.id}`, label: p.label, group: 'Navigation', description: p.compat || 'FormShot default',
      checked: () => vp.view.nav === p.id, run: () => vp.view.setNav(p.id),
    })),
  );
  const canMove = (): boolean => vp.canTransform();
  specs.push(
    ...GIZMO_SPECS.map(([mode, key]): CommandSpec => ({
      id: `gizmo.${mode}`, label: GIZMO_LABEL[mode], group: 'Transform', keys: [key],
      enabled: canMove, checked: () => vp.view.gizmo === mode, run: () => vp.view.setGizmo(mode),
    })),
    {
      id: 'gizmo.space', label: () => (vp.view.space === 'local' ? 'Use World Axes' : 'Use Local Axes'), group: 'Transform',
      enabled: canMove, run: () => vp.view.setSpace(vp.view.space === 'local' ? 'world' : 'local'),
    },
    {
      id: 'render.region', label: 'Render Region', group: 'Render', enabled: () => vp.canRegion(), checked: () => vp.regionMode() !== 'off',
      description: 'Drag a rectangle in the viewport to limit the path tracer to it. Needs the engine command render.region.',
      run: () => vp.toggleRegion(),
    },
    ...GUIDE_SPECS.map(([g, key]): CommandSpec => ({
      id: `view.guides.${g}`, label: GUIDE_LABEL[g], group: 'View', keys: key ? [key] : undefined,
      checked: () => vp.view.guide(g), run: () => vp.view.toggleGuide(g),
    })),
  );
  const offs: Disposer[] = [registerCommands(specs)];
  offs.push(registerMenu({
    id: 'view',
    items: [
      { command: 'view.frameAll', section: 1 },
      { label: 'Standard Views', section: 1, items: LOOK_SPECS.map(([which]) => ({ command: `view.look.${which}` })) },
      { label: 'Composition Guides', section: 2, items: GUIDE_SPECS.map(([g]) => ({ command: `view.guides.${g}` })) },
      { label: 'Navigation', section: 2, items: NAV_PRESETS.map((p) => ({ command: `view.navigation.${p.id}` })) },
    ],
  }));
  offs.push(registerMenu({
    id: 'scene',
    items: [{ label: 'Transform', section: 3, items: [...GIZMO_SPECS.map(([m]) => ({ command: `gizmo.${m}` })), { command: 'gizmo.space' }] }],
  }));
  return () => { for (const off of offs) off(); };
}
