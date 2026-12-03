import { el, patchList, q, setAttr, setClass, setDisabled, setHidden, setStyleVar, setText, setTitle } from '../../shell/dom';
import { setIcon } from '../../shell/icons';
import { t } from '../../i18n';
import type { NodeId, NodeKind, NodeSummary } from '../../engine/types';
import type { Workspace } from '../context';
import { setGlyph, type GlyphName } from '../glyphs';
import type { IconName } from '../../shell/icons';
import { engineNote, pageHead, type PageMount } from './page';
import { mountCutaways } from '../transport/cutaways';

export const SCENE_COMMANDS = {
  select: 'selection.set',
  visible: 'node.set_visible',
  locked: 'node.set_locked',
  rename: 'node.rename',
} as const;

const KIND_GLYPH: Record<NodeKind, GlyphName | IconName> = { group: 'group', part: 'part', light: 'light', cutaway: 'cutaway', other: 'part' };
const KIND_LABEL: Record<NodeKind, string> = { group: 'Group', part: 'Part', light: 'Light', cutaway: 'Cutaway', other: 'Node' };

interface TreeRow { node: NodeSummary; depth: number; selected: boolean }

const keyOf = (id: NodeId): string => String(id);

function treeOrder(nodes: NodeSummary[], selection: readonly NodeId[]): TreeRow[] {
  const known = new Set(nodes.map((n) => keyOf(n.id)));
  const chosen = new Set(selection.map(keyOf));
  const under = new Map<string, NodeSummary[]>();
  for (const n of nodes) {
    const p = n.parent !== null && known.has(keyOf(n.parent)) ? keyOf(n.parent) : '';
    const list = under.get(p) ?? [];
    list.push(n);
    under.set(p, list);
  }
  const out: TreeRow[] = [];
  const seen = new Set<string>();
  const walk = (parent: string, depth: number): void => {
    for (const n of under.get(parent) ?? []) {
      const k = keyOf(n.id);
      if (seen.has(k)) continue;
      seen.add(k);
      out.push({ node: n, depth, selected: chosen.has(k) });
      walk(k, depth + 1);
    }
  };
  walk('', 0);
  for (const n of nodes) if (!seen.has(keyOf(n.id))) out.push({ node: n, depth: 0, selected: chosen.has(keyOf(n.id)) });
  return out;
}

export const mountScenePage: PageMount = (host, ws) => {
  const { client } = ws;
  pageHead(host, 'Scene');
  const offNote = engineNote(host, ws);
  const doc = el('<p class="fsh-ws-doc" data-no-i18n></p>');
  host.appendChild(doc);
  const tree = el('<div class="fsh-ws-tree" role="tree" aria-label="Scene"></div>');
  const empty = el('<p class="fsh-ws-empty" hidden></p>');
  host.append(tree, empty);
  const byKey = new Map<string, NodeSummary>();
  let renaming: string | null = null;

  const paintRow = (row: HTMLElement, r: TreeRow): void => {
    const n = r.node;
    setStyleVar(row, '--fsh-ws-depth', String(r.depth));
    setAttr(row, 'aria-selected', r.selected ? 'true' : 'false');
    setAttr(row, 'aria-level', String(r.depth + 1));
    setClass(row, 'is-hidden', !n.visible);
    setClass(row, 'is-locked', n.locked);
    setGlyph(q(row, '.fsh-ws-tree-kind'), KIND_GLYPH[n.kind], 14);
    setTitle(q(row, '.fsh-ws-tree-kind'), t(KIND_LABEL[n.kind]));
    if (renaming !== keyOf(n.id)) setText(q(row, '.fsh-ws-tree-name'), n.name);
    const eye = q<HTMLButtonElement>(row, '.fsh-ws-tree-eye');
    setIcon(eye, n.visible ? 'eye' : 'eyeOff');
    setAttr(eye, 'aria-pressed', n.visible ? 'false' : 'true');
    const eyeLabel = n.visible ? t('Hide') : t('Show');
    setTitle(eye, ws.canRun(SCENE_COMMANDS.visible) ? eyeLabel : ws.why(SCENE_COMMANDS.visible));
    setAttr(eye, 'aria-label', eyeLabel);
    setDisabled(eye, !ws.canRun(SCENE_COMMANDS.visible));
    const lock = q<HTMLButtonElement>(row, '.fsh-ws-tree-lock');
    setIcon(lock, n.locked ? 'lock' : 'unlock');
    setAttr(lock, 'aria-pressed', n.locked ? 'true' : 'false');
    const lockLabel = n.locked ? t('Unlock') : t('Lock');
    setTitle(lock, ws.canRun(SCENE_COMMANDS.locked) ? lockLabel : ws.why(SCENE_COMMANDS.locked));
    setAttr(lock, 'aria-label', lockLabel);
    setDisabled(lock, !ws.canRun(SCENE_COMMANDS.locked));
  };

  const update = (): void => {
    const s = client.summary;
    const rows = s ? treeOrder(s.nodes, s.selection) : [];
    byKey.clear();
    for (const r of rows) byKey.set(keyOf(r.node.id), r.node);
    patchList(tree, rows, {
      key: (r) => keyOf(r.node.id),
      create: (r) => {
        const row = el(`<div class="fsh-ws-tree-row" role="treeitem" tabindex="-1">
<span class="fsh-ws-tree-kind"></span>
<span class="fsh-ws-tree-name" data-no-i18n></span>
<input class="fsh-input fsh-ws-tree-rename" type="text" spellcheck="false" autocomplete="off" data-no-i18n hidden>
<button class="fsh-icon-btn fsh-ws-tree-eye" type="button"></button>
<button class="fsh-icon-btn fsh-ws-tree-lock" type="button"></button>
</div>`);
        paintRow(row, r);
        return row;
      },
      update: paintRow,
    });
    const title = s?.document ? `${s.document.title || t('Untitled')}${s.document.dirty ? ' ·' : ''}` : '';
    setText(doc, title);
    setHidden(doc, title === '');
    const msg = client.state !== 'ready' ? '' : !s ? t('The engine does not report the scene yet') : rows.length === 0 ? t('The scene is empty') : '';
    setText(empty, msg);
    setHidden(empty, msg === '');
  };

  const rowOf = (target: EventTarget | null): HTMLElement | null => (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-ws-tree-row') ?? null;
  const idOf = (row: HTMLElement): NodeId | null => byKey.get(row.dataset.key ?? '')?.id ?? null;

  const select = (row: HTMLElement, add: boolean): void => {
    const id = idOf(row);
    if (id === null || !ws.canRun(SCENE_COMMANDS.select)) return;
    const current = client.summary?.selection ?? [];
    let ids: NodeId[] = [id];
    if (add) ids = current.some((x) => keyOf(x) === keyOf(id)) ? current.filter((x) => keyOf(x) !== keyOf(id)) : [...current, id];
    void ws.run(SCENE_COMMANDS.select, { ids }).then(() => client.scheduleRefresh(0));
  };

  const beginRename = (row: HTMLElement): void => {
    const n = byKey.get(row.dataset.key ?? '');
    if (!n || !ws.canRun(SCENE_COMMANDS.rename)) return;
    renaming = keyOf(n.id);
    const input = q<HTMLInputElement>(row, '.fsh-ws-tree-rename');
    input.value = n.name;
    setClass(row, 'is-renaming', true);
    setHidden(input, false);
    input.focus();
    input.select();
  };

  const endRename = (row: HTMLElement, commit: boolean): void => {
    const input = q<HTMLInputElement>(row, '.fsh-ws-tree-rename');
    const n = byKey.get(row.dataset.key ?? '');
    renaming = null;
    setHidden(input, true);
    setClass(row, 'is-renaming', false);
    const name = input.value.trim();
    if (commit && n && name && name !== n.name) {
      setText(q(row, '.fsh-ws-tree-name'), name);
      void ws.run(SCENE_COMMANDS.rename, { id: n.id, name });
    } else if (n) setText(q(row, '.fsh-ws-tree-name'), n.name);
  };

  tree.addEventListener('click', (e) => {
    const row = rowOf(e.target);
    if (!row) return;
    const n = byKey.get(row.dataset.key ?? '');
    const btn = (e.target as HTMLElement).closest('button');
    if (n && btn?.classList.contains('fsh-ws-tree-eye')) { void ws.run(SCENE_COMMANDS.visible, { id: n.id, visible: !n.visible }); return; }
    if (n && btn?.classList.contains('fsh-ws-tree-lock')) { void ws.run(SCENE_COMMANDS.locked, { id: n.id, locked: !n.locked }); return; }
    if ((e.target as HTMLElement).closest('input')) return;
    row.focus();
    select(row, e.shiftKey || e.metaKey || e.ctrlKey);
  });
  tree.addEventListener('dblclick', (e) => {
    const row = rowOf(e.target);
    if (row && (e.target as HTMLElement).closest('.fsh-ws-tree-name')) beginRename(row);
  });
  tree.addEventListener('keydown', (e) => {
    const input = (e.target as HTMLElement).closest<HTMLInputElement>('.fsh-ws-tree-rename');
    const row = rowOf(e.target);
    if (!row) return;
    if (input) {
      if (e.key === 'Enter') { endRename(row, true); row.focus(); }
      else if (e.key === 'Escape') { endRename(row, false); row.focus(); }
      e.stopPropagation();
      return;
    }
    if (e.key === 'F2') beginRename(row);
    else if (e.key === 'Enter' || e.key === ' ') select(row, e.shiftKey);
    else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      const next = (e.key === 'ArrowDown' ? row.nextElementSibling : row.previousElementSibling) as HTMLElement | null;
      next?.focus();
    } else return;
    e.preventDefault();
    e.stopPropagation();
  });
  tree.addEventListener('focusout', (e) => {
    const input = (e.target as HTMLElement).closest('.fsh-ws-tree-rename');
    const row = rowOf(e.target);
    if (input && row && renaming === row.dataset.key) endRename(row, true);
  });

  update();
  const offCutaways = mountCutaways(host, ws);
  const offs = [client.onSummary(update), client.onState(update), client.onCatalogue(update), offCutaways];
  return () => { offNote(); for (const off of offs) off(); };
};
