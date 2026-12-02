import { registerCommands, registerMenu, runCommand, refreshState } from '../../shell/registry';
import { toast } from '../../shell/toast';
import { confirmDialog } from '../../shell/dialog';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { APPLY, ASSIGN, FAVORITE, GET, REMOVE, applyPreset, selectedParts, type Preset, type Scope } from './data';
import { DetailsPopover } from './details';

export const TILE_MENU = 'context.library.tile';

export interface PanelLink {
  find(id: string): Preset | undefined;
  active(): Preset | null;
  reload(): void;
  repaint(id: string): void;
  rectOf(id: string): DOMRect | null;
  shelf(): string;
}

export interface LibraryActions {
  apply(preset: Preset, scope: Scope, nodes?: readonly string[]): Promise<boolean>;
  menu(preset: Preset, x: number, y: number): void;
  favorite(preset: Preset, on: boolean): Promise<void>;
  details(preset: Preset): void;
  remove(preset: Preset): Promise<void>;
}

const SCOPE_DONE: Record<Scope, string> = {
  part: 'Applied {name} to the selected parts',
  group: 'Applied {name} to their groups',
  same_material: 'Applied {name} to every part with the same material',
};

const DROP_DONE: Record<Scope, string> = {
  part: 'Applied {name} to {part}',
  group: 'Applied {name} to the group of {part}',
  same_material: 'Applied {name} to every part with the material of {part}',
};

export function libraryActions(ws: Workspace, panel: PanelLink): LibraryActions {
  let target: Preset | null = null;
  const details = new DetailsPopover(ws.ctx.slots.overlayRoot);

  const fromArgs = (args?: Record<string, unknown>): Preset | null => {
    const id = typeof args?.id === 'string' ? args.id : '';
    return (id ? panel.find(id) : undefined) ?? target ?? panel.active();
  };
  const canApply = (p: Preset | null): boolean => {
    if (!p) return false;
    if (!selectedParts(ws.client.summary).length) return false;
    return ws.canRun(p.material !== null ? ASSIGN : APPLY);
  };

  const actions: LibraryActions = {
    async apply(preset, scope, nodes) {
      const picked = nodes ?? selectedParts(ws.client.summary);
      try {
        const out = await applyPreset(ws, preset, picked, scope);
        if (!out.ok) { toast(out.message, 'error'); return false; }
      } catch (err) {
        toast(err instanceof Error ? err.message : String(err), 'error');
        return false;
      }
      const part = nodes?.length === 1 ? ws.client.summary?.nodes.find((n) => String(n.id) === nodes[0])?.name : undefined;
      ws.client.message(part ? t(DROP_DONE[scope], { name: preset.name, part }) : t(SCOPE_DONE[scope], { name: preset.name }));
      if (panel.shelf() === 'recent') panel.reload();
      return true;
    },
    menu(preset, x, y) {
      target = preset;
      refreshState();
      runCommand('menu.context', { id: TILE_MENU, x, y, args: { id: preset.id } });
    },
    async favorite(preset, on) {
      if (!ws.canRun(FAVORITE)) { toast(ws.why(FAVORITE), 'error'); return; }
      try {
        await ws.client.dispatch(FAVORITE, { id: preset.id, on });
      } catch (err) {
        toast(err instanceof Error ? err.message : String(err), 'error');
        return;
      }
      preset.favorite = on;
      panel.repaint(preset.id);
      if (panel.shelf() === 'favorites') panel.reload();
    },
    details(preset) {
      const rect = panel.rectOf(preset.id);
      details.open(preset, rect, ws.canRun(GET) ? ws.client.dispatch(GET, { id: preset.id }) : Promise.reject(new Error(ws.why(GET))));
    },
    async remove(preset) {
      if (!preset.user) return;
      if (!ws.canRun(REMOVE)) { toast(ws.why(REMOVE), 'error'); return; }
      const sure = await confirmDialog('Remove from Library', t('Remove {name} from your library? Documents that use it keep their material.', { name: preset.name }), { ok: 'Remove', danger: true });
      if (!sure) return;
      try {
        await ws.client.dispatch(REMOVE, { id: preset.id });
      } catch (err) {
        toast(err instanceof Error ? err.message : String(err), 'error');
        return;
      }
      panel.reload();
    },
  };

  registerCommands([
    {
      id: 'preset.apply', label: 'Apply to Selected Parts', group: 'Library', palette: false,
      enabled: () => canApply(fromArgs()),
      run: (args) => { const p = fromArgs(args); if (p) void actions.apply(p, 'part'); },
    },
    {
      id: 'preset.applyGroup', label: 'Apply to Their Groups', group: 'Library', palette: false,
      enabled: () => canApply(fromArgs()),
      run: (args) => { const p = fromArgs(args); if (p) void actions.apply(p, 'group'); },
    },
    {
      id: 'preset.applySameMaterial', label: 'Apply to Every Part with the Same Material', group: 'Library', palette: false,
      enabled: () => canApply(fromArgs()),
      run: (args) => { const p = fromArgs(args); if (p) void actions.apply(p, 'same_material'); },
    },
    {
      id: 'preset.favorite', label: 'Favorite', group: 'Library', palette: false,
      enabled: () => { const p = fromArgs(); return !!p && p.material === null && ws.canRun(FAVORITE); },
      checked: () => fromArgs()?.favorite === true,
      run: (args) => { const p = fromArgs(args); if (p) void actions.favorite(p, !p.favorite); },
    },
    {
      id: 'preset.details', label: 'Details', group: 'Library', palette: false,
      enabled: () => { const p = fromArgs(); return !!p && p.material === null; },
      run: (args) => { const p = fromArgs(args); if (p) actions.details(p); },
    },
    {
      id: 'preset.remove', label: 'Remove from Library', group: 'Library', palette: false,
      enabled: () => { const p = fromArgs(); return !!p && p.user && ws.canRun(REMOVE); },
      run: (args) => { const p = fromArgs(args); if (p) void actions.remove(p); },
    },
  ]);
  registerMenu({
    id: TILE_MENU,
    items: [
      { command: 'preset.apply', section: 0 },
      { command: 'preset.applyGroup', section: 0 },
      { command: 'preset.applySameMaterial', section: 0 },
      { command: 'preset.favorite', section: 1 },
      { command: 'preset.details', section: 1 },
      { command: 'preset.remove', section: 2 },
    ],
  });
  return actions;
}
