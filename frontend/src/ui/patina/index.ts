import type { ModuleContext } from '../../shell/app-shell';
import { t } from '../../i18n';
import { PatinaWindow, type PatinaMaps, type PatinaShape } from '../../patina/patina-window';

export const PATINA_COMMAND = 'scene.patinaMaterials';
const MINE_COMMAND = 'scene.patinaMine';
const SLOW = { timeoutMs: 600000 };

interface Imported { keys?: string[]; created?: unknown[] }
interface Summary { selection?: (string | number)[] }

export function mount(ctx: ModuleContext): void {
  const { registry, api, events } = ctx;
  let win: PatinaWindow | null = null;
  const changed = (): void => { for (const type of ['document.changed', 'scene.changed']) events.emit({ type }); };

  const add = async (made: PatinaMaps): Promise<string> => {
    const out = await api.dispatch<Imported>('material.import_maps', { path: made.folder, projection: 'triplanar', name: made.title }, SLOW);
    const key = out.keys?.[0];
    if (!key) throw new Error(t('The material was not added.'));
    return key;
  };

  const toProject = async (made: PatinaMaps): Promise<string> => {
    await add(made);
    changed();
    return t('{name} is in the project.', { name: made.title });
  };

  const selected = async (): Promise<string[]> => ((await api.dispatch<Summary>('scene.summary')).selection ?? []).map(String);
  const needsParts = async (): Promise<string> => ((await selected()).length ? '' : t('Select one or more parts first.'));

  const toSelection = async (made: PatinaMaps): Promise<string> => {
    const nodes = await selected();
    if (!nodes.length) throw new Error(t('Select one or more parts first.'));
    await api.dispatch('history.begin_group', { label: `Apply ${made.title}` });
    try {
      await api.dispatch('material.assign', { ids: nodes, material: await add(made) }, SLOW);
      await api.dispatch('history.end_group');
    } catch (error) {
      await api.dispatch('history.abandon_group').catch(() => undefined);
      throw error;
    }
    changed();
    return t('{name} is on the selected parts.', { name: made.title });
  };

  const toScene = async (made: PatinaShape): Promise<string> => {
    await api.dispatch('file.import', { path: made.path, units: 'm', stand_on_floor: true, frame: true }, SLOW);
    changed();
    return t('{name} is in the scene.', { name: made.title });
  };

  const open = (tab: 'materials' | 'shapes', mine = false): void => {
    win ??= new PatinaWindow({
      overlay: () => document.getElementById('overlay-root') ?? document.body,
      request: (path, init) => fetch(api.url(path), init),
      toast: ctx.toast,
      t,
      materials: [
        { id: 'selection', label: 'Put on the selected parts', before: needsParts, run: toSelection },
        { id: 'project', label: 'Add to the project', run: toProject },
      ],
      shapes: [{ id: 'scene', label: 'Add to the scene', run: toScene }],
    });
    void win.open(tab, mine);
  };

  registry.registerCommands([
    {
      id: PATINA_COMMAND, label: 'FormMaterials...', group: 'Scene', icon: 'material',
      description: 'Bricks, boards, cloth, stone, rust and more, drawn from recipes you can change, with every map.',
      run: () => open('materials'),
    },
    {
      id: MINE_COMMAND, label: 'My Presets...', group: 'Scene', icon: 'material',
      description: 'The materials you made and saved yourself.',
      run: () => open('materials', true),
    },
    {
      id: 'scene.patinaShapes', label: 'FormMaterials Shapes...', group: 'Scene', icon: 'scene',
      description: 'Detailed models that FormMaterials builds, new or worn.',
      run: () => open('shapes'),
    },
  ]);
  registry.registerMenu({ id: 'scene', items: [{ command: PATINA_COMMAND, section: 3 }, { command: MINE_COMMAND, section: 3 }, { command: 'scene.patinaShapes', section: 3 }] });
}
