import { registerCommands, runCommand } from '../../shell/registry';

export interface ShotsBridge {
  add(): Promise<void>;
  renderAll(): Promise<void>;
  canAdd(): boolean;
  canRender(): boolean;
}

const PAGE_COMMAND = 'inspector.snapshots';
let bridge: ShotsBridge | null = null;
let registered = false;

export function connectShots(b: ShotsBridge): () => void {
  bridge = b;
  return () => { if (bridge === b) bridge = null; };
}

function withPage(fn: (b: ShotsBridge) => Promise<void>): Promise<void> | undefined {
  runCommand(PAGE_COMMAND);
  return bridge ? fn(bridge) : undefined;
}

export function registerShotCommands(): void {
  if (registered) return;
  registered = true;
  registerCommands([
    {
      id: 'shots.new', label: 'New Shot', group: 'Render', icon: 'snapshot',
      description: 'Keep the current view as a named shot on the Shots page.',
      enabled: () => !bridge || bridge.canAdd(),
      run: () => withPage((b) => b.add()),
    },
    {
      id: 'shots.renderAll', label: 'Render All Shots', group: 'Render', icon: 'render',
      description: 'Queue one final render per shot with the Final Render output settings.',
      enabled: () => !bridge || bridge.canRender(),
      run: () => withPage((b) => b.renderAll()),
    },
  ]);
}
