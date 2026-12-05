import type { ModuleContext } from '../../shell/app-shell';
import type { CommandSpec } from '../../shell/registry';
import { t } from '../../i18n';
import { catalogue } from '../import/engine';
import { fileSources, mountDrops, pathSources } from './drop';
import { desktop, documentTitle } from './files';
import { MAP_EXTS, MATERIAL_COMMANDS, MaterialImport, type MaterialSource } from './material';
import { MODEL_COMMANDS, ModelExport } from './model';
import { SPIN_COMMANDS, SpinExport } from './spin';
import { WEB_COMMANDS, WebExport } from './web';

const PICK_EXTS: readonly string[] = ['mtlx', 'zip', ...MAP_EXTS];

async function pickMaterialPaths(): Promise<string[] | null> {
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const picked = await invoke<string | string[] | null>('plugin:dialog|open', {
      options: { multiple: true, directory: false, title: t('Import Material'), filters: [{ name: t('MaterialX documents, ZIP archives and maps'), extensions: [...PICK_EXTS] }] },
    });
    if (picked === null) return [];
    return Array.isArray(picked) ? picked : [picked];
  } catch {
    return null;
  }
}

function pickMaterialFiles(): Promise<File[]> {
  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.multiple = true;
    input.accept = PICK_EXTS.map((x) => `.${x}`).join(',');
    input.hidden = true;
    let done = false;
    const finish = (files: File[]): void => { if (done) return; done = true; input.remove(); resolve(files); };
    input.addEventListener('change', () => finish(Array.from(input.files ?? [])));
    input.addEventListener('cancel', () => finish([]));
    document.body.appendChild(input);
    input.click();
  });
}

export function mount(ctx: ModuleContext): void {
  const { registry, events } = ctx;
  let model: ModelExport | null = null;
  let web: WebExport | null = null;
  let spin: SpinExport | null = null;
  let material: MaterialImport | null = null;

  catalogue.onChange(() => registry.refreshState());

  const withDocument = async (open: () => void): Promise<void> => {
    if (catalogue.state === 'unknown') await catalogue.load();
    const d = await documentTitle();
    if (!d.open) { ctx.toast(t('Open or start a project first.'), 'error'); return; }
    open();
  };

  const importMaterials = (sources: MaterialSource[]): void => {
    if (!sources.length) { ctx.toast(t('Nothing to import: FormShot imports MaterialX documents, ZIP archives of maps and PBR maps.'), 'error'); return; }
    void withDocument(() => {
      material ??= new MaterialImport({
        imported: (name, keys) => {
          for (const type of ['document.changed', 'scene.changed']) events.emit({ type });
          events.emit({ type: 'ui.exchange.materials', name, keys });
        },
      });
      material.start(sources);
    });
  };

  const runImportMaterial = async (args?: Record<string, unknown>): Promise<void> => {
    const a = args ?? {};
    const given = Array.isArray(a.paths) ? a.paths.filter((p): p is string => typeof p === 'string') : typeof a.path === 'string' && a.path ? [a.path] : [];
    if (given.length) { importMaterials(pathSources(given)); return; }
    if (desktop()) {
      const picked = await pickMaterialPaths();
      if (picked !== null) { if (picked.length) importMaterials(pathSources(picked)); return; }
    }
    const files = await pickMaterialFiles();
    if (!files.length) return;
    importMaterials(fileSources(files.map((file) => ({ file, rel: file.name }))));
  };

  const specs: CommandSpec[] = [
    {
      id: 'file.exportScene', label: 'Export Scene...', group: 'File', icon: 'export',
      description: 'Write the scene as a model file: GLB, OBJ, STL, PLY, USD or USDZ, with what each format carries.',
      enabled: () => catalogue.state !== 'ready' || catalogue.has(MODEL_COMMANDS.model),
      run: () => withDocument(() => { model ??= new ModelExport(); model.open(); }),
    },
    {
      id: 'file.exportWeb', label: 'Export Web Configurator...', group: 'File',
      description: 'Write a folder with a page that shows the product and its configurations in any browser.',
      enabled: () => catalogue.state !== 'ready' || catalogue.has(WEB_COMMANDS.run),
      run: () => withDocument(() => { web ??= new WebExport(); web.open(); }),
    },
    {
      id: 'file.exportSpin', label: 'Export Spin Viewer...', group: 'File',
      description: 'Render views around the product and write a folder with a page that turns it as you drag.',
      enabled: () => catalogue.state !== 'ready' || catalogue.has(SPIN_COMMANDS.run),
      run: () => withDocument(() => { spin ??= new SpinExport(); spin.open(); }),
    },
    {
      id: 'file.importMaterial', label: 'Import Material...', group: 'File', icon: 'import',
      description: 'Add materials from a MaterialX document or a PBR texture set (a folder, a ZIP archive or one map of the set).',
      enabled: () => catalogue.state !== 'ready' || catalogue.has(MATERIAL_COMMANDS.probe),
      run: runImportMaterial,
    },
  ];
  for (const spec of specs) {
    const existing = registry.getCommand(spec.id);
    if (existing) Object.assign(existing, { ...spec });
    else registry.registerCommand(spec);
  }
  registry.registerMenu({ id: 'file', items: [
    { command: 'file.importMaterial', section: 2 },
    { command: 'file.exportWeb', section: 3 },
    { command: 'file.exportSpin', section: 3 },
  ] });

  mountDrops({
    viewport: () => ctx.slots.viewport.getBoundingClientRect(),
    materials: importMaterials,
    models: (paths) => { void registry.callCommand('file.import', { paths }); },
  });
}
