import { el, escapeHtml, patchList, q, setAttr, setChecked, setDisabled, setHidden, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { NodeSummary } from '../../engine/types';
import type { Workspace } from '../context';
import { setGlyph } from '../glyphs';
import type { Edits } from './edits';
import { glyph } from './glyphs';
import { LIGHT_CMD, type LightHost, type Section } from './lights';
import { LINK_LISTS, type LinkList } from './model';
import { Popover } from './popover';
import { action } from './rows';

const LIST_LABELS: Record<LinkList, string> = {
  include: 'Lights only',
  exclude: 'Never lights',
  shadow_include: 'Shadows only from',
  shadow_exclude: 'No shadows from',
};

interface Chip { key: string; name: string }
interface PickRow { node: NodeSummary; depth: number; on: boolean }

function linkable(nodes: readonly NodeSummary[]): PickRow[] {
  const byParent = new Map<string, NodeSummary[]>();
  const known = new Set(nodes.map((n) => String(n.id)));
  for (const n of nodes) {
    if (n.kind !== 'part' && n.kind !== 'group') continue;
    const p = n.parent !== null && known.has(String(n.parent)) ? String(n.parent) : '';
    const list = byParent.get(p) ?? [];
    list.push(n);
    byParent.set(p, list);
  }
  const out: PickRow[] = [];
  const walk = (parent: string, depth: number): void => {
    for (const n of byParent.get(parent) ?? []) { out.push({ node: n, depth, on: false }); walk(String(n.id), depth + 1); }
  };
  walk('', 0);
  return out;
}

export function mountLinks(host: HTMLElement, ws: Workspace, edits: Edits, page: LightHost): Section {
  const root = el(`<div class="fsh-lit-links"><p class="fsh-ws-hint">${escapeHtml(t('A group stands for every part inside it. With every list empty the light reaches and shadows every part.'))}</p></div>`);
  host.appendChild(root);
  const pop = new Popover('fsh-lit-picker', t('Pick parts'));
  pop.root.innerHTML = `<p class="fsh-lit-pop-title"></p><div class="fsh-lit-pick-list" role="group"></div><p class="fsh-lit-pop-empty" hidden>${escapeHtml(t('The scene has no parts yet.'))}</p>`;
  const pickTitle = q(pop.root, '.fsh-lit-pop-title');
  const pickList = q(pop.root, '.fsh-lit-pick-list');
  const pickEmpty = q(pop.root, '.fsh-lit-pop-empty');
  let picking: LinkList | null = null;

  const blocks = new Map<LinkList, { root: HTMLElement; count: HTMLElement; chips: HTMLElement; add: HTMLButtonElement; pick: HTMLButtonElement; clear: HTMLButtonElement }>();
  for (const list of LINK_LISTS) {
    const b = el(`<div class="fsh-lit-link" data-list="${list}">
<div class="fsh-lit-link-head"><span class="fsh-lit-link-label">${escapeHtml(t(LIST_LABELS[list]))}</span><span class="fsh-lit-link-count fsh-tabular" data-no-i18n></span>
<button type="button" class="fsh-icon-btn fsh-lit-link-add">${glyph('selection')}</button>
<button type="button" class="fsh-icon-btn fsh-lit-link-pick" aria-haspopup="dialog">${glyph('pick')}</button>
<button type="button" class="fsh-icon-btn fsh-lit-link-clear">${glyph('unlink')}</button></div>
<div class="fsh-lit-chips"></div>
</div>`);
    root.appendChild(b);
    const parts = {
      root: b,
      count: q(b, '.fsh-lit-link-count'),
      chips: q(b, '.fsh-lit-chips'),
      add: q<HTMLButtonElement>(b, '.fsh-lit-link-add'),
      pick: q<HTMLButtonElement>(b, '.fsh-lit-link-pick'),
      clear: q<HTMLButtonElement>(b, '.fsh-lit-link-clear'),
    };
    setAttr(parts.add, 'aria-label', t('Add the selected parts'));
    setAttr(parts.pick, 'aria-label', t('Pick parts'));
    setAttr(parts.clear, 'aria-label', t('Empty this list'));
    blocks.set(list, parts);
    parts.add.addEventListener('click', () => {
      const l = page.current();
      const sel = (ws.client.summary?.selection ?? []).filter((id) => {
        const n = ws.client.summary?.nodes.find((x) => String(x.id) === String(id));
        return n && (n.kind === 'part' || n.kind === 'group');
      });
      if (l && sel.length) void edits.once(LIGHT_CMD.links, { ids: [l.id], list, op: 'add', nodes: sel });
    });
    parts.clear.addEventListener('click', () => {
      const l = page.current();
      if (l) void edits.once(LIGHT_CMD.links, { ids: [l.id], list, op: 'clear' });
    });
    parts.pick.addEventListener('click', () => {
      if (pop.isOpen && picking === list) { pop.close(); return; }
      picking = list;
      paintPicker();
      pop.open(parts.pick);
    });
    parts.chips.addEventListener('click', (e) => {
      const chip = (e.target as HTMLElement).closest<HTMLElement>('.fsh-lit-chip');
      const l = page.current();
      if (!chip || !l || !(e.target as HTMLElement).closest('button')) return;
      void edits.once(LIGHT_CMD.links, { ids: [l.id], list, op: 'remove', nodes: [chip.dataset.key] });
    });
  }

  pickList.addEventListener('change', (e) => {
    const input = e.target as HTMLInputElement;
    const row = input.closest<HTMLElement>('.fsh-lit-pick-row');
    const l = page.current();
    if (!row || !l || !picking) return;
    void edits.once(LIGHT_CMD.links, { ids: [l.id], list: picking, op: input.checked ? 'add' : 'remove', nodes: [row.dataset.key] });
  });

  function paintPicker(): void {
    const l = page.current();
    if (!picking || !l) return;
    setText(pickTitle, t(LIST_LABELS[picking]));
    const members = new Set(l.links[picking]);
    const rows = linkable(ws.client.summary?.nodes ?? []).map((r) => ({ ...r, on: members.has(String(r.node.id)) }));
    patchList(pickList, rows, {
      key: (r) => String(r.node.id),
      create: (r) => {
        const row = el(`<label class="fsh-lit-pick-row"><input type="checkbox"><span class="fsh-lit-pick-kind"></span><span class="fsh-lit-pick-name" data-no-i18n></span></label>`);
        paintPick(row, r);
        return row;
      },
      update: paintPick,
    });
    setHidden(pickEmpty, rows.length > 0);
  }

  function paintPick(row: HTMLElement, r: PickRow): void {
    setStyleVar(row, '--fsh-lit-depth', String(r.depth));
    setGlyph(q(row, '.fsh-lit-pick-kind'), r.node.kind === 'group' ? 'group' : 'part', 14);
    setText(q(row, '.fsh-lit-pick-name'), r.node.name);
    const input = q<HTMLInputElement>(row, 'input');
    setChecked(input, r.on);
    setDisabled(input, !ws.canRun(LIGHT_CMD.links));
  }

  const update = (): void => {
    const l = page.current();
    setHidden(root, !l);
    if (!l) { pop.close(); return; }
    const names = new Map((ws.client.summary?.nodes ?? []).map((n) => [String(n.id), n.name]));
    const selected = (ws.client.summary?.selection ?? []).some((id) => {
      const n = ws.client.summary?.nodes.find((x) => String(x.id) === String(id));
      return n && (n.kind === 'part' || n.kind === 'group');
    });
    const ok = ws.canRun(LIGHT_CMD.links) && !l.locked;
    const why = l.locked ? t('This light is locked') : ws.why(LIGHT_CMD.links);
    for (const list of LINK_LISTS) {
      const b = blocks.get(list);
      if (!b) continue;
      const chips: Chip[] = l.links[list].map((k) => ({ key: k, name: names.get(k) ?? t('Missing node {id}', { id: k }) }));
      setText(b.count, chips.length ? String(chips.length) : '');
      patchList(b.chips, chips, {
        key: (c) => c.key,
        create: (c) => {
          const chip = el(`<span class="fsh-lit-chip"><span class="fsh-lit-chip-name" data-no-i18n></span><button type="button" class="fsh-lit-chip-x">${icon('close', 12)}</button></span>`);
          setText(q(chip, '.fsh-lit-chip-name'), c.name);
          setAttr(q(chip, 'button'), 'aria-label', t('Remove {name} from the list', { name: c.name }));
          return chip;
        },
        update: (chip, c) => setText(q(chip, '.fsh-lit-chip-name'), c.name),
      });
      setHidden(b.chips, chips.length === 0);
      action(b.add, 'Add the selected parts', ok && selected, why || (selected ? '' : t('Select parts in the viewport or the scene first')));
      action(b.pick, 'Pick parts', ok, why);
      action(b.clear, 'Empty this list', ok && chips.length > 0, why || (chips.length ? '' : t('The list is empty')));
      setTitle(b.count, chips.length ? t('{n} nodes', { n: chips.length }) : '');
    }
    if (pop.isOpen) paintPicker();
  };

  update();
  return { update, dispose: () => pop.dispose() };
}
