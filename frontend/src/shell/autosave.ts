import { api } from './api';
import type { ModuleContext } from './app-shell';
import { toast } from './toast';
import { discardedRevision, unsavedQuestionOpen } from './unsaved';
import { parseSummary } from '../engine/types';
import type { EngineClient } from '../engine/client';

const QUIET_MS = 3000;
const LONGEST_MS = 30000;

export function startAutosave(ctx: ModuleContext, client: EngineClient): void {
  let on = false;
  let timer = 0;
  let seen = -1;
  let since = 0;
  let saving = false;

  const arm = (): void => {
    if (!since) since = Date.now();
    window.clearTimeout(timer);
    timer = window.setTimeout(() => { void save(); }, Math.max(0, Math.min(QUIET_MS, since + LONGEST_MS - Date.now())));
  };

  const save = async (): Promise<void> => {
    if (!on) return;
    if (saving || unsavedQuestionOpen()) { since = 0; arm(); return; }
    saving = true;
    try {
      const raw = await api.dispatch<{ history?: { group_depth?: number } }>('scene.summary', {});
      const now = parseSummary(raw);
      if (!now?.document?.dirty || !now.document.path || now.revision === discardedRevision()) { since = 0; return; }
      if ((raw.history?.group_depth ?? 0) > 0) { since = 0; arm(); return; }
      since = 0;
      if (unsavedQuestionOpen()) { arm(); return; }
      await client.dispatch('file.save', {});
      await client.refresh();
      ctx.events.emit({ type: 'ui.workspace.saved' });
    } catch (err) {
      since = 0;
      toast(err instanceof Error ? err.message : String(err), 'error');
    } finally {
      saving = false;
    }
  };

  const changed = (): void => {
    const s = client.summary;
    if (!s?.document?.dirty) { seen = s?.revision ?? -1; since = 0; window.clearTimeout(timer); return; }
    if (s.revision === seen) return;
    seen = s.revision;
    arm();
  };

  client.onSummary(changed);
  ctx.events.on('ui.settings.changed', (e) => {
    if (e.id !== 'autosave') return;
    on = e.value === true;
    if (on) { seen = -1; changed(); }
  });
  ctx.onReady(() => {
    void api.get<{ autosave?: unknown }>('/api/settings').then((s) => {
      on = s.autosave !== false;
      seen = -1;
      changed();
    }).catch(() => undefined);
  });
}
