import type { ModuleContext } from '../../shell/app-shell';
import type { UvEditor } from './editor';

export const OPEN_UV_EDITOR = 'view.uvEditor';

export function mount(ctx: ModuleContext): void {
  let editor: UvEditor | null = null;
  let loading: Promise<UvEditor> | null = null;
  const get = (): Promise<UvEditor> => {
    if (editor) return Promise.resolve(editor);
    loading ??= import('./editor').then(({ UvEditor: Editor }) => (editor = new Editor(ctx)));
    return loading;
  };
  ctx.registry.registerCommands([{
    id: OPEN_UV_EDITOR, label: 'UV Editor...', group: 'View', icon: 'grid',
    description: 'Unwrap, relax, pack and arrange the UV layout of the selected part, with seams, stretch and texel density.',
    checked: () => editor?.open ?? false,
    run: () => get().then((e) => (e.open ? e.close() : e.show())),
  }]);
  ctx.registry.registerMenu({ id: 'view', items: [{ command: OPEN_UV_EDITOR, section: 3 }] });
}
