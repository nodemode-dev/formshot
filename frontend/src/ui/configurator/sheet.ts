import { el, escapeHtml, patchList, q, setAttr, setChecked, setDisabled, setHidden, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { runCommand } from '../../shell/registry';
import { events } from '../../shell/events';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { ACTION_KINDS, choiceOf, obj, optionOf, str, type Action, type ActionKind, type NodeRef } from './model';
import { problemList } from './rules';
import { CONFIG_CMD, type ConfigStore } from './store';
import { viewRect, viewWidth } from '../menu-fit';

const LISTS = { variants: 'variant.list', modelSets: 'model_set.list', shots: 'shot.list' } as const;

const KIND_LABELS: Record<ActionKind, string> = {
  variant: 'Select a material variant',
  model_set: 'Select a model set',
  shot: 'Apply a shot',
  show: 'Show nodes',
  hide: 'Hide nodes',
  material: 'Put a material on parts',
};

interface Named { id: string; name: string }
interface VariantSetInfo extends Named { variants: Named[] }
interface Lists { sets: VariantSetInfo[]; modelSets: Named[]; shots: Named[]; loaded: boolean; error: string }

interface Draft { uid: number; action: Action }

const named = (v: unknown): Named => { const o = obj(v); return { id: str(o.id), name: str(o.name) || str(o.id) }; };

function parseSets(raw: unknown): VariantSetInfo[] {
  const sets = obj(raw).sets;
  return (Array.isArray(sets) ? sets : []).map((s) => ({ ...named(s), variants: (Array.isArray(obj(s).variants) ? obj(s).variants as unknown[] : []).map(named) }));
}

const listOf = (raw: unknown, key: string): Named[] => { const v = obj(raw)[key]; return (Array.isArray(v) ? v : []).map(named); };

function fill(select: HTMLSelectElement, items: readonly Named[], value: string, missing: string): void {
  let rows = items.some((i) => i.id === value) || !value ? items : [{ id: value, name: missing }, ...items];
  if (!rows.length) rows = [{ id: '', name: t('None in this document') }];
  patchList(select, rows, {
    key: (i) => i.id,
    create: (i) => { const o = document.createElement('option'); o.value = i.id; o.textContent = i.name; return o; },
    update: (o, i) => { if (o.textContent !== i.name) o.textContent = i.name; },
  });
  if (select.value !== value && rows.some((i) => i.id === value)) select.value = value;
}

export class ChoiceSheet {
  readonly root: HTMLElement;
  private option = '';
  private choice = '';
  private drafts: Draft[] = [];
  private uid = 0;
  private lists: Lists = { sets: [], modelSets: [], shots: [], loaded: false, error: '' };
  private readonly nameInput: HTMLInputElement;
  private readonly list: HTMLElement;
  private readonly kindSelect: HTMLSelectElement;
  private readonly saveBtn: HTMLButtonElement;
  private readonly offs: Array<() => void> = [];
  private sending = false;
  private opened = 0;

  constructor(private readonly ws: Workspace, private readonly store: ConfigStore, private readonly send: (name: string, args: Record<string, unknown>) => Promise<unknown>) {
    const kinds = ACTION_KINDS.map((k) => `<option value="${k}">${escapeHtml(t(KIND_LABELS[k]))}</option>`).join('');
    this.root = el(`<section class="fsh-cfg-sheet" role="dialog" aria-modal="false" hidden>
<header class="fsh-cfg-sheet-head"><h2 class="fsh-cfg-sheet-title"></h2><button type="button" class="fsh-icon-btn fsh-cfg-sheet-x">${icon('close', 16)}</button></header>
<div class="fsh-cfg-sheet-body">
<ul class="fsh-cfg-problems fsh-cfg-sheet-problems" hidden></ul>
<label class="fsh-cfg-sheet-row"><span>${escapeHtml(t('Choice name'))}</span><input class="fsh-input fsh-cfg-sheet-name" type="text" maxlength="120" spellcheck="false" autocomplete="off" data-no-i18n></label>
<div class="fsh-cfg-sheet-order"><span class="fsh-cfg-sheet-label">${escapeHtml(t('Order'))}</span>
<button type="button" class="fsh-btn is-sm" data-move="-1">${icon('chevronLeft', 14)}<span>${escapeHtml(t('Move earlier'))}</span></button>
<button type="button" class="fsh-btn is-sm" data-move="1"><span>${escapeHtml(t('Move later'))}</span>${icon('chevronRight', 14)}</button></div>
<label class="fsh-cfg-sheet-check"><input type="checkbox" class="fsh-cfg-default"><span>${escapeHtml(t('Default choice of this option'))}</span></label>
<h3 class="fsh-cfg-sheet-sub">${escapeHtml(t('What choosing it does'))}</h3>
<ol class="fsh-cfg-actions"></ol>
<p class="fsh-cfg-empty fsh-cfg-actions-empty"></p>
<div class="fsh-cfg-sheet-add"><select class="fsh-input" aria-label="${escapeHtml(t('Kind of action'))}">${kinds}</select><button type="button" class="fsh-btn is-sm fsh-cfg-add-action">${icon('plus', 14)}<span>${escapeHtml(t('Add action'))}</span></button></div>
<p class="fsh-cfg-sheet-note" role="status" data-no-i18n></p>
</div>
<footer class="fsh-cfg-sheet-foot"><button type="button" class="fsh-btn is-danger fsh-cfg-remove-choice">${escapeHtml(t('Remove choice'))}</button><span class="fsh-cfg-gap"></span><button type="button" class="fsh-btn fsh-cfg-cancel">${escapeHtml(t('Cancel'))}</button><button type="button" class="fsh-btn is-primary fsh-cfg-save">${escapeHtml(t('Save'))}</button></footer>
</section>`);
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.root);
    this.nameInput = q<HTMLInputElement>(this.root, '.fsh-cfg-sheet-name');
    this.list = q(this.root, '.fsh-cfg-actions');
    this.kindSelect = q<HTMLSelectElement>(this.root, '.fsh-cfg-sheet-add select');
    this.saveBtn = q<HTMLButtonElement>(this.root, '.fsh-cfg-save');
    const x = q(this.root, '.fsh-cfg-sheet-x');
    setAttr(x, 'aria-label', t('Close'));
    x.addEventListener('click', () => this.close());
    q(this.root, '.fsh-cfg-cancel').addEventListener('click', () => this.close());
    this.saveBtn.addEventListener('click', () => void this.save());
    q(this.root, '.fsh-cfg-remove-choice').addEventListener('click', () => void this.remove());
    q(this.root, '.fsh-cfg-add-action').addEventListener('click', () => this.addAction(this.kindSelect.value as ActionKind));
    for (const b of Array.from(this.root.querySelectorAll<HTMLButtonElement>('[data-move]'))) b.addEventListener('click', () => void this.move(Number(b.dataset.move)));
    const def = q<HTMLInputElement>(this.root, '.fsh-cfg-default');
    def.addEventListener('change', () => void this.send(CONFIG_CMD.setOption, { option: this.option, default: def.checked ? this.choice : null }));
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.stopPropagation(); this.close(); }
      if (e.key === 'Enter' && e.target === this.nameInput) { e.preventDefault(); void this.save(); }
      e.stopPropagation();
    });
    this.list.addEventListener('click', (e) => this.onListClick(e));
    this.list.addEventListener('change', (e) => this.onListChange(e));
    this.offs.push(ws.client.onSummary(() => { if (this.isOpen) this.paint(); }), store.onChange(() => { if (this.isOpen) this.paint(); }));
  }

  get isOpen(): boolean { return !this.root.hidden; }

  open(option: string, choice: string, anchor: HTMLElement | null): void {
    const c = choiceOf(this.store.state, option, choice);
    if (!c) return;
    this.option = option;
    this.choice = choice;
    this.opened++;
    this.drafts = c.actions.map((a) => ({ uid: ++this.uid, action: structuredClone(a) }));
    this.nameInput.value = c.name;
    this.note('');
    const box = anchor ? viewRect(anchor) : null;
    const right = box ? Math.max(8, viewWidth() - box.left + 8) : 8;
    setStyleVar(this.root, '--fsh-cfg-sheet-right', `${Math.round(right)}px`);
    setHidden(this.root, false);
    this.paint();
    this.nameInput.focus();
    this.nameInput.select();
    void this.loadLists();
  }

  close(): void { setHidden(this.root, true); }

  dispose(): void { for (const off of this.offs) off(); this.root.remove(); }

  private note(text: string): void { setText(q(this.root, '.fsh-cfg-sheet-note'), text); }

  private async loadLists(): Promise<void> {
    const ask = async (name: string): Promise<unknown> => (this.ws.canRun(name) ? this.ws.client.dispatch(name, {}) : {});
    try {
      const [v, m, s] = await Promise.all([ask(LISTS.variants), ask(LISTS.modelSets), ask(LISTS.shots)]);
      this.lists = { sets: parseSets(v), modelSets: listOf(m, 'model_sets'), shots: listOf(s, 'shots'), loaded: true, error: '' };
    } catch (err) {
      this.lists = { ...this.lists, loaded: true, error: err instanceof Error ? err.message : String(err) };
    }
    if (this.isOpen) this.paint();
  }

  private nodeNames(nodes: readonly NodeRef[]): string {
    const byId = new Map((this.ws.client.summary?.nodes ?? []).map((n) => [String(n.id), n.name]));
    const names = nodes.map((n) => byId.get(String(n)) ?? t('missing node {id}', { id: String(n) }));
    if (!names.length) return t('No nodes yet');
    return names.length > 4 ? t('{names} and {n} more', { names: names.slice(0, 3).join(', '), n: names.length - 3 }) : names.join(', ');
  }

  private selection(): NodeRef[] { return [...(this.ws.client.summary?.selection ?? [])]; }

  private materials(): Named[] {
    const list = (this.ws.client.summary?.materials ?? []).map((m) => ({ id: str(m.key), name: str(m.name) || str(m.key) }));
    return [{ id: '', name: t('Default material') }, ...list];
  }

  private addAction(kind: ActionKind): void {
    const sel = this.selection();
    const first = this.lists.sets[0];
    const action: Action = kind === 'variant' ? { kind, set: first?.id ?? '', variant: first?.variants[0]?.id ?? '' }
      : kind === 'model_set' ? { kind, model_set: this.lists.modelSets[0]?.id ?? '' }
      : kind === 'shot' ? { kind, shot: this.lists.shots[0]?.id ?? '' }
      : kind === 'material' ? { kind, material: this.materials()[1]?.id ?? null, nodes: sel }
      : { kind, nodes: sel };
    this.drafts.push({ uid: ++this.uid, action });
    this.paint();
  }

  private rowHtml(a: Action): string {
    const nodes = `<div class="fsh-cfg-act-nodes"><span class="fsh-cfg-act-node-names" data-no-i18n></span><button type="button" class="fsh-btn is-sm" data-act="use-selection"></button></div>`;
    const select = (field: string, label: string): string => `<label class="fsh-cfg-act-field"><span>${escapeHtml(t(label))}</span><select class="fsh-input" data-field="${field}" data-no-i18n></select></label>`;
    let body = '';
    if (a.kind === 'variant') body = select('set', 'Variant set') + select('variant', 'Variant');
    else if (a.kind === 'model_set') body = select('model_set', 'Model set');
    else if (a.kind === 'shot') body = `${select('shot', 'Shot')}<button type="button" class="fsh-btn is-sm fsh-cfg-act-link" data-act="reveal">${escapeHtml(t('Show in Shots'))}</button>`;
    else if (a.kind === 'material') body = select('material', 'Material') + nodes;
    else body = nodes;
    return `<li class="fsh-cfg-act" data-kind="${a.kind}"><div class="fsh-cfg-act-head"><span class="fsh-cfg-act-kind">${escapeHtml(t(KIND_LABELS[a.kind]))}</span>
<button type="button" class="fsh-icon-btn" data-act="up">${icon('chevronUp', 14)}</button><button type="button" class="fsh-icon-btn" data-act="remove">${icon('trash', 14)}</button></div>${body}</li>`;
  }

  private paintRow(li: HTMLElement, d: Draft, i: number): void {
    const a = d.action;
    const field = (f: string): HTMLSelectElement | null => li.querySelector<HTMLSelectElement>(`select[data-field="${f}"]`);
    const missing = (id: string): string => t('Missing: {id}', { id });
    const loading = !this.lists.loaded;
    if (a.kind === 'variant' && !a.set && this.lists.sets[0]) a.set = this.lists.sets[0].id;
    if (a.kind === 'variant' && !a.variant) a.variant = this.lists.sets.find((x) => x.id === a.set)?.variants[0]?.id ?? '';
    if (a.kind === 'model_set' && !a.model_set) a.model_set = this.lists.modelSets[0]?.id ?? '';
    if (a.kind === 'shot' && !a.shot) a.shot = this.lists.shots[0]?.id ?? '';
    if (a.kind === 'variant') {
      const setSel = field('set'), varSel = field('variant');
      if (setSel) fill(setSel, this.lists.sets, a.set, missing(a.set));
      const set = this.lists.sets.find((s) => s.id === a.set);
      if (varSel) fill(varSel, set?.variants ?? [], a.variant, missing(a.variant));
    } else if (a.kind === 'model_set') {
      const s = field('model_set');
      if (s) fill(s, this.lists.modelSets, a.model_set, missing(a.model_set));
    } else if (a.kind === 'shot') {
      const s = field('shot');
      if (s) fill(s, this.lists.shots, a.shot, missing(a.shot));
    } else if (a.kind === 'material') {
      const s = field('material');
      if (s) fill(s, this.materials(), a.material === null ? '' : String(a.material), missing(String(a.material)));
    }
    for (const s of Array.from(li.querySelectorAll<HTMLSelectElement>('select'))) setDisabled(s, loading && s.dataset.field !== 'material');
    if (a.kind === 'show' || a.kind === 'hide' || a.kind === 'material') {
      setText(q(li, '.fsh-cfg-act-node-names'), this.nodeNames(a.nodes));
      const n = this.selection().length;
      const b = q<HTMLButtonElement>(li, '[data-act="use-selection"]');
      setText(b, n ? t('Use the selection ({n})', { n }) : t('Use the selection'));
      setDisabled(b, n === 0);
      setTitle(b, n ? t('Replace these nodes with the nodes selected in the scene') : t('Select nodes in the scene or the viewport first'));
    }
    const up = q<HTMLButtonElement>(li, '[data-act="up"]');
    setDisabled(up, i === 0);
    setAttr(up, 'aria-label', t('Run earlier'));
    setTitle(up, t('Run earlier'));
    const rm = q(li, '[data-act="remove"]');
    setAttr(rm, 'aria-label', t('Remove action'));
    setTitle(rm, t('Remove action'));
  }

  private paint(): void {
    const s = this.store.state;
    const o = optionOf(s, this.option);
    const c = choiceOf(s, this.option, this.choice);
    if (!o || !c) { this.close(); return; }
    setText(q(this.root, '.fsh-cfg-sheet-title'), t('{option}: {choice}', { option: o.name, choice: c.name }));
    problemList(q(this.root, '.fsh-cfg-sheet-problems'), this.store.problems.filter((p) => p.option === this.option && p.choice === this.choice));
    patchList(this.list, this.drafts, {
      key: (d) => String(d.uid),
      create: (d) => { const li = el(this.rowHtml(d.action)); return li; },
      update: () => undefined,
    });
    Array.from(this.list.children).forEach((li, i) => this.paintRow(li as HTMLElement, this.drafts[i], i));
    const empty = q(this.root, '.fsh-cfg-actions-empty');
    setText(empty, this.drafts.length ? '' : t('No actions: choosing it changes nothing in the scene.'));
    setHidden(empty, this.drafts.length > 0);
    const at = o.choices.findIndex((x) => x.id === c.id);
    const def = q<HTMLInputElement>(this.root, '.fsh-cfg-default');
    const implicit = !o.default && at === 0;
    setChecked(def, o.default === c.id || implicit);
    setDisabled(def, implicit || !this.ws.canRun(CONFIG_CMD.setOption));
    const move = (d: number): HTMLButtonElement => q<HTMLButtonElement>(this.root, `[data-move="${d}"]`);
    setDisabled(move(-1), at <= 0 || !this.ws.canRun(CONFIG_CMD.moveChoice));
    setDisabled(move(1), at >= o.choices.length - 1 || !this.ws.canRun(CONFIG_CMD.moveChoice));
    if (this.lists.error) this.note(this.lists.error);
    setDisabled(this.saveBtn, this.sending || !this.ws.canRun(CONFIG_CMD.setChoice));
  }

  private draftOf(target: EventTarget | null): { li: HTMLElement; d: Draft; i: number } | null {
    const li = (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-cfg-act');
    if (!li) return null;
    const i = this.drafts.findIndex((d) => String(d.uid) === li.dataset.key);
    return i < 0 ? null : { li, d: this.drafts[i], i };
  }

  private onListClick(e: Event): void {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('[data-act]');
    const hit = this.draftOf(e.target);
    if (!b || !hit || b.disabled) return;
    const a = hit.d.action;
    switch (b.dataset.act) {
      case 'remove': this.drafts.splice(hit.i, 1); break;
      case 'up': if (hit.i > 0) this.drafts.splice(hit.i - 1, 0, ...this.drafts.splice(hit.i, 1)); break;
      case 'use-selection': if (a.kind === 'show' || a.kind === 'hide' || a.kind === 'material') a.nodes = this.selection(); break;
      case 'reveal':
        if (a.kind === 'shot') { runCommand('inspector.page', { id: 'snapshots' }); events.emit({ type: 'ui.shots.reveal', kind: 'shot', id: a.shot }); }
        return;
      default: return;
    }
    this.paint();
  }

  private onListChange(e: Event): void {
    const s = e.target as HTMLSelectElement;
    const hit = this.draftOf(s);
    if (!hit || !(s instanceof HTMLSelectElement)) return;
    const a = hit.d.action;
    const v = s.value;
    if (a.kind === 'variant' && s.dataset.field === 'set') { a.set = v; a.variant = this.lists.sets.find((x) => x.id === v)?.variants[0]?.id ?? ''; }
    else if (a.kind === 'variant' && s.dataset.field === 'variant') a.variant = v;
    else if (a.kind === 'model_set') a.model_set = v;
    else if (a.kind === 'shot') a.shot = v;
    else if (a.kind === 'material') a.material = v === '' ? null : /^\d+$/.test(v) ? Number(v) : v;
    this.paint();
  }

  private problem(): string {
    for (const { action: a } of this.drafts) {
      if (a.kind === 'variant' && (!a.set || !a.variant)) return t('Pick a variant set and a variant, or remove that action.');
      if (a.kind === 'model_set' && !a.model_set) return t('Pick a model set, or remove that action.');
      if (a.kind === 'shot' && !a.shot) return t('Pick a shot, or remove that action.');
      if ((a.kind === 'show' || a.kind === 'hide' || a.kind === 'material') && !a.nodes.length) return t('Pick the nodes with Use the selection, or remove that action.');
    }
    return '';
  }

  private async save(): Promise<void> {
    if (this.sending) return;
    const c = choiceOf(this.store.state, this.option, this.choice);
    if (!c) { this.close(); return; }
    const why = this.problem();
    if (why) { this.note(why); return; }
    const name = this.nameInput.value.trim();
    const actions = this.drafts.map((d) => d.action);
    const args: Record<string, unknown> = { option: this.option, choice: this.choice };
    if (name && name !== c.name) args.name = name;
    if (JSON.stringify(actions) !== JSON.stringify(c.actions)) args.actions = actions;
    if (Object.keys(args).length === 2) { this.close(); return; }
    this.sending = true;
    this.paint();
    const was = this.opened;
    const out = await this.send(CONFIG_CMD.setChoice, args);
    this.sending = false;
    if (was !== this.opened) return;
    if (out !== undefined) this.close();
    else this.paint();
  }

  private async remove(): Promise<void> {
    const was = this.opened;
    const out = await this.send(CONFIG_CMD.removeChoice, { option: this.option, choice: this.choice });
    if (out !== undefined && was === this.opened) this.close();
  }

  private async move(delta: number): Promise<void> {
    const o = optionOf(this.store.state, this.option);
    const at = o?.choices.findIndex((c) => c.id === this.choice) ?? -1;
    if (at < 0) return;
    await this.send(CONFIG_CMD.moveChoice, { option: this.option, choice: this.choice, index: Math.max(0, at + delta) });
  }
}
