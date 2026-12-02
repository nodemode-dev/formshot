export type NavAction = 'orbit' | 'pan' | 'dolly';
export type Button = 0 | 1 | 2;

export interface Mods { alt: boolean; shift: boolean; mod: boolean }

interface Binding { button: Button; alt?: boolean; shift?: boolean; mod?: boolean; action: NavAction }

export interface NavPreset {
  id: string;
  label: string;
  compat: string;
  bindings: readonly Binding[];
  leftSelects: boolean;
}

export const NAV_PRESETS: readonly NavPreset[] = [
  {
    id: 'formshot', label: 'Left-drag orbit', compat: '', leftSelects: false,
    bindings: [
      { button: 0, action: 'orbit' }, { button: 1, action: 'pan' }, { button: 2, action: 'pan' },
      { button: 2, alt: true, action: 'dolly' }, { button: 1, alt: true, action: 'dolly' },
    ],
  },
  {
    id: 'middle-orbit', label: 'Middle-drag orbit, Shift pans', compat: 'Blender', leftSelects: true,
    bindings: [{ button: 1, action: 'orbit' }, { button: 1, shift: true, action: 'pan' }, { button: 1, mod: true, action: 'dolly' }],
  },
  {
    id: 'alt-drag', label: 'Alt with left, middle or right drag', compat: 'Maya, Cinema 4D', leftSelects: true,
    bindings: [{ button: 0, alt: true, action: 'orbit' }, { button: 1, alt: true, action: 'pan' }, { button: 2, alt: true, action: 'dolly' }],
  },
  {
    id: 'alt-middle', label: 'Alt and middle-drag orbit, middle pans', compat: '3ds Max', leftSelects: true,
    bindings: [{ button: 1, alt: true, action: 'orbit' }, { button: 1, action: 'pan' }, { button: 1, alt: true, mod: true, action: 'dolly' }],
  },
  {
    id: 'middle-ctrl', label: 'Middle-drag orbit, Ctrl pans, Shift zooms', compat: 'SolidWorks', leftSelects: true,
    bindings: [{ button: 1, action: 'orbit' }, { button: 1, mod: true, action: 'pan' }, { button: 1, shift: true, action: 'dolly' }],
  },
  {
    id: 'shift-middle', label: 'Shift and middle-drag orbit, middle pans', compat: 'Fusion 360', leftSelects: true,
    bindings: [{ button: 1, shift: true, action: 'orbit' }, { button: 1, action: 'pan' }],
  },
  {
    id: 'right-orbit', label: 'Right-drag orbit, Shift pans', compat: 'Rhino', leftSelects: true,
    bindings: [{ button: 2, action: 'orbit' }, { button: 2, shift: true, action: 'pan' }, { button: 2, mod: true, action: 'dolly' }],
  },
];

export function preset(id: string): NavPreset {
  return NAV_PRESETS.find((p) => p.id === id) ?? NAV_PRESETS[0];
}

export function modsOf(e: MouseEvent | WheelEvent): Mods {
  return { alt: e.altKey, shift: e.shiftKey, mod: e.ctrlKey || e.metaKey };
}

export function navAction(p: NavPreset, button: number, m: Mods): NavAction | null {
  const hit = p.bindings.find((b) => b.button === button && !!b.alt === m.alt && !!b.shift === m.shift && !!b.mod === m.mod);
  return hit ? hit.action : null;
}

export function looksLikeTrackpad(e: WheelEvent): boolean {
  if (e.deltaMode !== 0) return false;
  if (e.deltaX !== 0) return true;
  return !Number.isInteger(e.deltaY) || Math.abs(e.deltaY) < 8;
}
