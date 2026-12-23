import '../../styles/material.css';
import { el, setHidden, setText } from '../../shell/dom';
import type { NodeSummary } from '../../engine/types';
import type { Workspace } from '../context';
import { Edits } from '../material/edits';
import { mountLook } from '../character/look';
import { mountLabels } from '../labels';
import { mountGraph } from '../material/graph';
import { mountLibraryHook } from '../material/library';
import { mountList, type ListHost } from '../material/list';
import { mountParams } from '../material/params';
import { mountSlots } from '../material/slots';
import { MaterialStore } from '../material/store';
import { Swatches } from '../material/swatch';
import { engineNote, pageHead, section, type PageMount } from './page';

function partsUnder(nodes: readonly NodeSummary[], ids: ReadonlyArray<string | number>): string[] {
  const kids = new Map<string, NodeSummary[]>();
  for (const n of nodes) {
    if (n.parent === null) continue;
    const p = String(n.parent);
    const list = kids.get(p) ?? [];
    list.push(n);
    kids.set(p, list);
  }
  const byId = new Map(nodes.map((n) => [String(n.id), n]));
  const out: string[] = [];
  const seen = new Set<string>();
  const walk = (n: NodeSummary): void => {
    const k = String(n.id);
    if (seen.has(k)) return;
    seen.add(k);
    if (n.kind === 'part') out.push(k);
    for (const c of kids.get(k) ?? []) walk(c);
  };
  for (const id of ids) { const n = byId.get(String(id)); if (n) walk(n); }
  return out;
}

const AWAIT_MS = 4000;

export const mountMaterialPage: PageMount = (host, ws) => {
  const store = new MaterialStore(ws);
  const edits = new Edits(ws, store);
  const swatches = new Swatches(ws, store);
  pageHead(host, 'Material');
  const offNote = engineNote(host, ws);
  const status = el('<p class="fsh-ws-note fsh-mat-status" role="status" hidden></p>');
  host.appendChild(status);

  let current: string | null = null;
  let selectionKey = '';
  let parts: string[] = [];
  let selected = new Set<string>();
  const listeners = new Set<() => void>();

  let awaiting: { key: string; until: number } | null = null;
  const page: ListHost = {
    current: () => current,
    pick: (key) => {
      if (key !== null && !store.row(key)) awaiting = { key, until: performance.now() + AWAIT_MS };
      if (key === current) return;
      current = key;
      for (const fn of listeners) fn();
    },
    selectionParts: () => parts,
    selectionMaterials: () => selected,
  };

  const listHost = section(host, 'Materials');
  const list = mountList(listHost, ws, store, edits, swatches, page);
  listeners.add(list.update);

  const paramsHost = section(host, 'Parameters');
  const none = el('<p class="fsh-mat-none">Pick or create a material to edit it.</p>');
  paramsHost.appendChild(none);
  const texHost = section(host, 'Textures');
  const slots = mountSlots(texHost, ws, store, edits, { current: () => current });
  const params = mountParams(paramsHost, ws, store, edits, { current: () => current, slotButton: (f) => slots.button(f) });
  listeners.add(params.update);
  listeners.add(slots.update);

  const look = mountLook(section(host, 'Character look'), ws, store, { current: () => (current !== null && store.row(current) ? current : null) });
  listeners.add(look.update);
  const offLookParts = ws.client.onSummary(look.update);

  const graph = mountGraph(section(host, 'Graph'), ws, store, { current: () => current });
  listeners.add(graph.update);

  const labelsHost = el('<div class="fsh-mat-labels"></div>');
  section(host, 'Labels').appendChild(labelsHost);
  const labels = mountLabels(labelsHost, ws);
  let labelsFor: string | null | undefined;
  const showLabels = (): void => {
    const key = current !== null && store.row(current) ? current : null;
    if (key === labelsFor) return;
    labelsFor = key;
    labels.show(key);
  };
  listeners.add(showLabels);

  const library = mountLibraryHook(section(host, 'Library'), ws, store, { current: () => current });
  listeners.add(library.update);
  const paintNone = (): void => setHidden(none, current !== null && store.row(current) !== null);
  listeners.add(paintNone);

  const follow = (): void => {
    const s = ws.client.summary;
    const nodes = s?.nodes ?? [];
    const key = (s?.selection ?? []).map(String).join(',');
    parts = partsUnder(nodes, s?.selection ?? []);
    const byId = new Map(nodes.map((n) => [String(n.id), n]));
    selected = new Set(parts.map((p) => byId.get(p)?.raw.material).filter((m): m is string | number => typeof m === 'string' || typeof m === 'number').map(String));
    if (awaiting && (store.row(awaiting.key) || performance.now() > awaiting.until)) awaiting = null;
    if (current !== null && !store.row(current) && awaiting?.key !== current) page.pick(store.rows[0]?.key ?? null);
    if (current === null && store.rows.length) page.pick(store.rows[0].key);
    if (key !== selectionKey) {
      selectionKey = key;
      const active = s?.active !== null && s?.active !== undefined ? String(s.active) : null;
      const first = active && parts.includes(active) ? active : parts[0];
      const m = first ? byId.get(first)?.raw.material : undefined;
      if (typeof m === 'string' || typeof m === 'number') page.pick(String(m));
    }
  };

  const paintStatus = (): void => {
    setText(status, store.error);
    setHidden(status, store.error === '');
  };

  const visible = (): void => store.setVisible(!host.hidden && ws.ctx.shell.isOpen('inspector'));
  const watch = new MutationObserver(visible);
  watch.observe(host, { attributes: true, attributeFilter: ['hidden'] });
  const offLayout = ws.ctx.shell.onLayout(visible);
  visible();

  follow();
  paintStatus();
  paintNone();
  showLabels();
  const offs = [store.onChange(follow), store.onChange(paintStatus), store.onChange(paintNone), ws.client.onSummary(follow)];
  return () => { watch.disconnect(); offLayout(); offNote(); offLookParts(); list.dispose(); params.dispose(); slots.dispose(); look.dispose(); graph.dispose(); library.dispose(); for (const off of offs) off(); };
};
