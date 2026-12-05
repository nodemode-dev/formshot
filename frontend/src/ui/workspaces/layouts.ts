import type { ShellControls, Slots } from '../../shell/app-shell';
import { commandChecked, getCommand, runCommand } from '../../shell/registry';
import type { FullView, Layout } from './store';

export interface Builtin { id: string; name: string; layout: Layout }

export const BUILTINS: readonly Builtin[] = [
  { id: 'default', name: 'Default', layout: { library: true, inspector: true, libraryW: 280, inspectorW: 320, page: 'scene', timeline: false } },
  { id: 'dress', name: 'Dress', layout: { library: true, inspector: true, libraryW: 320, inspectorW: 340, page: 'material', timeline: false } },
  { id: 'lighting', name: 'Lighting', layout: { library: false, inspector: true, inspectorW: 360, page: 'lighting', timeline: false } },
  { id: 'shots', name: 'Shots', layout: { library: false, inspector: true, inspectorW: 340, page: 'snapshots', timeline: true } },
  { id: 'viewport', name: 'Viewport Only', layout: { library: false, inspector: false, timeline: false, dock: false } },
];

const TIMELINE = 'timeline.toggle';
const DOCK = 'view.dock';

function isOn(id: string): boolean {
  const cmd = getCommand(id);
  return cmd ? commandChecked(cmd) === true : false;
}

function setOn(id: string, want: boolean | undefined): void {
  if (want === undefined || !getCommand(id) || isOn(id) === want) return;
  runCommand(id);
}

export function activePage(slots: Slots): string | null {
  return slots.inspectorPage.querySelector<HTMLElement>(':scope > .fsh-ws-page:not([hidden])')?.dataset.page ?? null;
}

export function capture(shell: ShellControls, slots: Slots): Layout {
  return {
    library: shell.isOpen('library'),
    inspector: shell.isOpen('inspector'),
    libraryW: shell.width('library'),
    inspectorW: shell.width('inspector'),
    page: activePage(slots),
    timeline: isOn(TIMELINE),
    dock: isOn(DOCK),
  };
}

export function panelsOf(shell: ShellControls): FullView {
  return { library: shell.isOpen('library'), inspector: shell.isOpen('inspector'), timeline: isOn(TIMELINE), dock: isOn(DOCK) };
}

export function anyPanelOpen(shell: ShellControls): boolean {
  const p = panelsOf(shell);
  return p.library || p.inspector || p.timeline || p.dock;
}

export function applyLayout(shell: ShellControls, slots: Slots, layout: Layout): void {
  const before = document.activeElement;
  if (layout.libraryW !== undefined && layout.libraryW !== shell.width('library')) shell.setWidth('library', layout.libraryW);
  if (layout.inspectorW !== undefined && layout.inspectorW !== shell.width('inspector')) shell.setWidth('inspector', layout.inspectorW);
  if (layout.page && activePage(slots) !== layout.page) runCommand('inspector.page', { id: layout.page });
  if (layout.library !== undefined && shell.isOpen('library') !== layout.library) shell.setOpen('library', layout.library);
  if (layout.inspector !== undefined && shell.isOpen('inspector') !== layout.inspector) shell.setOpen('inspector', layout.inspector);
  setOn(TIMELINE, layout.timeline);
  setOn(DOCK, layout.dock);
  const now = document.activeElement;
  if (now === before) return;
  if (before instanceof HTMLElement && before.isConnected && before !== document.body) before.focus({ preventScroll: true });
  const moved = document.activeElement;
  if (moved !== before && moved === now && now instanceof HTMLElement && now !== document.body && !now.closest('#fsh-dock')) now.blur();
}
