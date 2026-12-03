import '../shots/shots.css';
import { connectShots, registerShotCommands } from '../shots/commands';
import { SHOT_CMD } from '../shots/model';
import { mountModelSets } from '../shots/models';
import { mountShots, type Section } from '../shots/shots';
import { ShotsStore } from '../shots/store';
import { mountVariants } from '../shots/variants';
import { engineNote, pageHead, section, type PageMount } from './page';

registerShotCommands();

export const mountShotsPage: PageMount = (host, ws) => {
  pageHead(host, 'Shots');
  const offNote = engineNote(host, ws);
  const store = new ShotsStore(ws, () => !host.hidden && host.isConnected);

  const shots = mountShots(section(host, 'Shots'), ws, store);
  const variants = mountVariants(section(host, 'Material variants'), ws, store);
  const models = mountModelSets(section(host, 'Model sets'), ws, store);
  const parts: Section[] = [shots, variants, models];
  const paint = (): void => { for (const p of parts) p.update(); };

  const offBridge = connectShots({
    add: () => shots.add(),
    renderAll: async () => { if (!store.loaded) await store.reload(); await shots.renderAll(); },
    canAdd: () => ws.canRun(SHOT_CMD.add),
    canRender: () => ws.canRun(SHOT_CMD.render) && (!store.loaded || store.shots.length > 0),
  });

  const follow = (): void => { store.follow(); paint(); };
  const seen = new MutationObserver(() => store.wake());
  seen.observe(host, { attributes: true, attributeFilter: ['hidden'] });
  const offs = [store.onChange(paint), ws.client.onSummary(follow), ws.client.onState(follow), ws.client.onCatalogue(() => { store.schedule(0); paint(); })];
  follow();
  return () => {
    offNote();
    offBridge();
    seen.disconnect();
    for (const off of offs) off();
    for (const p of parts) p.dispose();
    store.dispose();
  };
};
