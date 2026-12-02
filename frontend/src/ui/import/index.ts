import type { ModuleContext } from '../../shell/app-shell';
import { catalogue } from './engine';

export function mount(ctx: ModuleContext): void {
  const reload = (): void => { void catalogue.load(); };
  ctx.events.on('hello', reload);
  ctx.events.on('resync', reload);
  catalogue.onChange(() => ctx.registry.refreshState());
  reload();
}
