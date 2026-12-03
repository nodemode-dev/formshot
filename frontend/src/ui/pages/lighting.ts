import '../lighting/lighting.css';
import type { NodeId } from '../../engine/types';
import { Edits } from '../lighting/edits';
import { mountIes } from '../lighting/ies';
import { mountLightEditor } from '../lighting/light-editor';
import { mountLights, type LightHost } from '../lighting/lights';
import { mountLinks } from '../lighting/links';
import { lightsOf, type LightView } from '../lighting/model';
import { engineNote, pageHead, section, type PageMount } from './page';

export const mountLightingPage: PageMount = (host, ws) => {
  const edits = new Edits(ws);
  pageHead(host, 'Lighting');
  const offNote = engineNote(host, ws);
  let currentKey: string | null = null;
  let selectionKey = '';
  let awaiting: { key: string; until: number } | null = null;
  const listeners: Array<() => void> = [];

  const page: LightHost = {
    current: (): LightView | null => (currentKey === null ? null : lightsOf(ws.client.summary).find((l) => l.key === currentKey) ?? null),
    pick: (key) => {
      if (key !== null && !lightsOf(ws.client.summary).some((l) => l.key === key)) { awaiting = { key, until: performance.now() + 4000 }; return; }
      awaiting = null;
      if (key === currentKey) return;
      currentKey = key;
      for (const fn of listeners) fn();
    },
  };

  const lights = mountLights(section(host, 'Lights'), ws, edits, page);
  const editor = mountLightEditor(section(host, 'Selected light'), ws, edits, page);
  const ies = mountIes(section(host, 'IES profile'), ws, edits, page);
  const links = mountLinks(section(host, 'Light and shadow links'), ws, edits, page);
  const parts = [lights, editor, ies, links];
  for (const p of parts) listeners.push(p.update);

  const follow = (): void => {
    const s = ws.client.summary;
    const all = lightsOf(s);
    const key = (s?.selection ?? []).map(String).join(',');
    if (key !== selectionKey) {
      selectionKey = key;
      const chosen = new Set(key ? key.split(',') : []);
      const active: NodeId | null = s?.active ?? null;
      const pickFrom = all.filter((l) => chosen.has(l.key));
      const first = pickFrom.find((l) => active !== null && l.key === String(active)) ?? pickFrom[0];
      if (first && first.key !== currentKey) { currentKey = first.key; }
    }
    if (awaiting && all.some((l) => l.key === awaiting?.key)) { currentKey = awaiting.key; awaiting = null; }
    else if (awaiting && performance.now() > awaiting.until) awaiting = null;
    if (currentKey !== null && !all.some((l) => l.key === currentKey)) currentKey = null;
    if (currentKey === null && all.length) currentKey = all[0].key;
    for (const p of parts) p.update();
  };

  follow();
  const offs = [ws.client.onSummary(follow), ws.client.onState(follow), ws.client.onCatalogue(follow)];
  return () => { offNote(); for (const off of offs) off(); for (const p of parts) p.dispose(); };
};
