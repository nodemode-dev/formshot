import './handoff.css';
import type { ModuleContext } from '../../shell/app-shell';
import { browse } from './browse';
import { appName } from './describe';
import { Prompt } from './prompt';
import { service, type Offer, type SyncLink } from './service';
import { settingsPage } from './settings';

const SETTINGS_PAGE = 'handoff';

export function mount(ctx: ModuleContext): void {
  const said = (offer: object, mode: string): string => {
    const o = offer as { title?: unknown; app?: unknown; app_name?: unknown };
    const vars = { title: String(o.title ?? ''), app: appName({ app: String(o.app ?? ''), app_name: String(o.app_name ?? '') }) };
    return mode === 'new' ? ctx.t('Opened {title} from {app} as a new document', vars) : ctx.t('Added {title} from {app}', vars);
  };
  const prompt = new Prompt({
    opened: (offer, mode) => ctx.toast(said(offer, mode)),
    failed: (message) => ctx.toast(message, 'error'),
  });
  const sync = async (): Promise<void> => {
    try {
      const reply = await service.offers();
      prompt.set(reply.offers);
    } catch {
      return;
    }
  };
  ctx.events.on('handoff.offered', (e) => { if (e.offer && typeof e.offer === 'object') prompt.add(e.offer as Offer); });
  ctx.events.on('handoff.withdrawn', (e) => prompt.withdraw(String(e.id ?? '')));
  ctx.events.on('handoff.opened', (e) => { if (e.auto === true) ctx.toast(said(e, String(e.mode ?? 'add'))); });
  ctx.events.on('handoff.synced', (e) => ctx.toast(ctx.t('Updated {title} from {app}', { title: String(e.title ?? ''), app: appName({ app: String(e.app ?? ''), app_name: String(e.app_name ?? '') }) })));
  ctx.events.on('handoff.sync', (e) => {
    const link = e.link as SyncLink | undefined;
    if (!link || !link.on) return;
    if (link.state === 'error') ctx.toast(ctx.t('Could not update {title}: {reason}', { title: link.title, reason: link.error ?? '' }), 'error');
    if (link.state === 'missing') ctx.toast(ctx.t('The source of {title} was removed; its parts stay as they are', { title: link.title }));
  });
  ctx.events.on('hello', () => void sync());
  ctx.events.on('resync', () => void sync());
  ctx.onReady(() => void sync());

  ctx.registry.registerCommand({
    id: 'handoff.browse', label: 'Open a Hand-off...', group: 'File', icon: 'import',
    description: 'Open what FormSculpt, FormFabric, FormSurface or FormCAD handed over',
    run: () => browse({
      opened: (o, mode) => ctx.toast(said(o, mode)),
      onSync: (fn) => ctx.events.on('handoff.sync', (e) => { if (e.link && typeof e.link === 'object') fn(e.link as SyncLink); }),
    }),
  });
  ctx.registry.registerCommand({ id: 'handoff.settings', label: 'Hand-off Settings', group: 'File', palette: false, run: () => ctx.registry.runCommand('app.settings', { page: SETTINGS_PAGE }) });
  ctx.registry.registerMenu({ id: 'file', items: [{ command: 'handoff.browse', section: 3 }] });
  ctx.registry.registerSettingsPage({
    id: SETTINGS_PAGE, title: 'Hand-offs', icon: 'import', order: 60, group: 'Files',
    keywords: ['FormSculpt', 'FormSurface', 'FormFabric', 'FormCAD', 'GoF', 'hand-off', 'send to'],
    mount: settingsPage,
  });
}
