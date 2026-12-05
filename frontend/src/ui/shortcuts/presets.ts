export interface Preset {
  id: string;
  label: string;
  description: string;
  bindings: Readonly<Record<string, readonly string[]>>;
}

export const PRESETS: readonly Preset[] = [
  {
    id: 'formshot',
    label: 'FormShot',
    description: 'The keys FormShot comes with.',
    bindings: {},
  },
  {
    id: 'number-views',
    label: 'Number row views',
    description: 'W, E and R pick the gizmo, the number row turns the camera to the standard views, 0 resets it and A frames everything.',
    bindings: {
      'gizmo.universal': ['Q'],
      'gizmo.move': ['W'],
      'gizmo.rotate': ['E'],
      'gizmo.scale': ['R'],
      'view.look.front': ['1'],
      'view.look.back': ['2'],
      'view.look.left': ['3'],
      'view.look.right': ['4'],
      'view.look.top': ['5'],
      'view.look.bottom': ['6'],
      'view.resetCamera': ['0'],
      'view.frameAll': ['A'],
      'view.frame': ['F'],
    },
  },
  {
    id: 'modelling',
    label: 'Modelling keys',
    description: 'G, R and S pick move, rotate and scale; 1, 3 and 7 look from the front, the right and the top, and with Ctrl (Command on a Mac) from the opposite side; the full stop frames the selection.',
    bindings: {
      'gizmo.universal': ['Q'],
      'gizmo.move': ['G'],
      'gizmo.rotate': ['R'],
      'gizmo.scale': ['S'],
      'view.look.front': ['1'],
      'view.look.back': ['Mod+1'],
      'view.look.right': ['3'],
      'view.look.left': ['Mod+3'],
      'view.look.top': ['7'],
      'view.look.bottom': ['Mod+7'],
      'view.frame': ['.'],
      'view.frameAll': ['Home'],
      'view.resetCamera': ['Shift+C'],
      'view.toggleLibrary': ['T'],
      'view.toggleInspector': ['N'],
    },
  },
];

export function presetById(id: string | null | undefined): Preset | undefined { return PRESETS.find((p) => p.id === id); }
