import { el, escapeHtml, patchList, q, setAttr, setClass, setHidden, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { glyph } from './glyphs';
import { createdString, diffOf, VARIANT_CMD, type DiffView, type VariantSetView, type VariantView } from './model';
import { action, type Section } from './shots';
import type { ShotsStore } from './store';

const PART_KINDS = new Set(['part', 'group']);
const NEUTRAL = '#8a8a8a';

export function mountVariants(host: HTMLElement, ws: Workspace, store: ShotsStore): Section {
  const root = el(`<div class="fsh-shots-block">
<div class="fsh-shots-tools" role="toolbar">
<button type="button" class="fsh-btn is-sm fsh-var-add">${icon('plus', 14)}<span>${escapeHtml(t('Add set from selection'))}</span></button>
<span class="fsh-shots-gap"></span>
</div>
<div class="fsh-var-sets"></div>
<p class="fsh-var-hint" role="status" data-no-i18n></p>
<p class="fsh-shots-empty" hidden></p>
</div>`);
  host.appendChild(root);
  const setsHost = q(root, '.fsh-var-sets');
  const empty = q(root, '.fsh-shots-empty');
  const addBtn = q<HTMLButtonElement>(root, '.fsh-var-add');
  setAttr(q(root, '.fsh-shots-tools'), 'aria-label', t('Variant set actions'));
  setStyleVar(setsHost, '--fsh-shots-reserve', String(store.remembered.sets));
  setClass(setsHost, 'is-reserved', store.remembered.sets > 0);

  const sets = (): VariantSetView[] => store.ordered('variants.order', store.sets);
  const setById = (id: string): VariantSetView | undefined => store.sets.find((s) => s.id === id);
  const blockFor = (id: string): HTMLElement | null => setsHost.querySelector<HTMLElement>(`:scope > [data-key="${CSS.escape(id)}"]`);

  const selectedParts = (): Array<string | number> => {
    const s = ws.client.summary;
    if (!s) return [];
    const kinds = new Map(s.nodes.map((n) => [String(n.id), n.kind]));
    return s.selection.filter((id) => PART_KINDS.has(kinds.get(String(id)) ?? ''));
  };

  const activeOf = (set: VariantSetView): string | null => store.shown(`variant.active.${set.id}`, set.active);

  const choose = (setId: string, variant: string): void => {
    const set = setById(setId);
    if (!set || !ws.canRun(VARIANT_CMD.select)) return;
    if (activeOf(set) === variant && set.variants.find((v) => v.id === variant)?.applied) return;
    store.hold(`variant.active.${setId}`, variant);
    void store.act(VARIANT_CMD.select, { set: setId, variant });
  };

  const capture = async (setId: string): Promise<void> => {
    const set = setById(setId);
    if (!set || !ws.canRun(VARIANT_CMD.capture)) return;
    await store.act(VARIANT_CMD.capture, { set: setId, name: t('Variant {n}', { n: set.variants.length + 1 }) });
  };

  const addSet = async (): Promise<void> => {
    const parts = selectedParts();
    if (!parts.length || !ws.canRun(VARIANT_CMD.addSet)) return;
    const before = new Set(store.sets.map((s) => s.id));
    const reply = await store.act(VARIANT_CMD.addSet, { name: t('Variant set {n}', { n: store.sets.length + 1 }), parts });
    const id = createdString(reply) || store.sets.find((s) => !before.has(s.id))?.id || '';
    if (id) blockFor(id)?.querySelector<HTMLElement>('.fsh-var-capture')?.focus();
  };

  const paintChip = (chip: HTMLElement, v: VariantView, set: VariantSetView): void => {
    const on = activeOf(set) === v.id;
    setAttr(chip, 'aria-selected', on ? 'true' : 'false');
    setAttr(chip, 'tabindex', on || (!activeOf(set) && set.variants[0]?.id === v.id) ? '0' : '-1');
    setClass(chip, 'is-stale', on && !v.applied && set.active === v.id);
    setText(q(chip, '.fsh-var-chip-name'), v.name);
    const a = v.swatches[0] ?? (v.swatch || NEUTRAL);
    const b = v.swatches[1] ?? a;
    const sw = q(chip, '.fsh-var-swatch');
    setStyleVar(sw, '--fsh-var-a', a);
    setStyleVar(sw, '--fsh-var-b', b);
    const tip = on && !v.applied ? t('{name} is chosen, but the parts have been changed since', { name: v.name }) : v.name;
    setTitle(chip, tip);
  };

  const createChip = (v: VariantView, set: VariantSetView): HTMLElement => {
    const chip = el(`<div class="fsh-var-chip" role="option"><span class="fsh-var-swatch"></span><span class="fsh-var-chip-name" data-no-i18n></span></div>`);
    paintChip(chip, v, set);
    return chip;
  };

  const paintSet = (block: HTMLElement, set: VariantSetView): void => {
    setText(q(block, '.fsh-var-name'), set.name);
    setText(q(block, '.fsh-var-count'), set.covered === 1 ? t('1 part') : t('{n} parts', { n: set.covered }));
    const chips = q(block, '.fsh-var-chips');
    setAttr(chips, 'aria-label', set.name);
    patchList(chips, set.variants, { key: (v) => v.id, create: (v) => createChip(v, set), update: (c, v) => paintChip(c, v, set) });
    const none = q(block, '.fsh-var-none');
    setHidden(none, set.variants.length > 0);
    action(q<HTMLButtonElement>(block, '.fsh-var-capture'), 'Capture variant from the parts', ws.canRun(VARIANT_CMD.capture), ws.why(VARIANT_CMD.capture));
  };

  const createSet = (set: VariantSetView): HTMLElement => {
    const block = el(`<div class="fsh-var-set">
<div class="fsh-var-head">
<span class="fsh-var-name" data-no-i18n></span>
<span class="fsh-var-count fsh-tabular" data-no-i18n></span>
<button type="button" class="fsh-icon-btn fsh-var-capture">${glyph('capture', 16)}</button>
</div>
<div class="fsh-var-chips" role="listbox" aria-orientation="horizontal"></div>
<p class="fsh-var-none" hidden></p>
</div>`);
    setText(q(block, '.fsh-var-none'), t('No variants yet: dress the parts, then capture one.'));
    paintSet(block, set);
    return block;
  };

  const update = (): void => {
    patchList(setsHost, sets(), { key: (s) => s.id, create: createSet, update: paintSet });
    if (store.loaded) setClass(setsHost, 'is-reserved', false);
    const ready = ws.client.state === 'ready' && store.loaded;
    const msg = !ws.client.has(VARIANT_CMD.list) && ws.client.state === 'ready' ? t('This engine has no material variants yet.')
      : !ready || store.sets.length ? ''
      : t('No variant sets yet. Select the parts that change between looks, then Add set from selection.');
    setText(empty, msg);
    setHidden(empty, msg === '');
    const parts = selectedParts();
    action(addBtn, 'Add set from selection', parts.length > 0 && ws.canRun(VARIANT_CMD.addSet),
      parts.length ? ws.why(VARIANT_CMD.addSet) : t('Select one or more parts or groups first'));
  };

  const chipOf = (target: EventTarget | null): { chip: HTMLElement; set: string; variant: string } | null => {
    const chip = (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-var-chip');
    const block = chip?.closest<HTMLElement>('.fsh-var-set');
    if (!chip || !block || !chip.dataset.key || !block.dataset.key) return null;
    return { chip, set: block.dataset.key, variant: chip.dataset.key };
  };

  const hint = q(root, '.fsh-var-hint');
  const diffs = new Map<string, Promise<DiffView | null>>();
  let hinting = '';
  let hintTimer: number | undefined;
  const sayHint = (text: string): void => { setText(hint, text); setTitle(hint, text); };
  const describe = (name: string, d: DiffView): string => {
    if (!d.changes.length) return d.skipped ? t('{name}: nothing changes; {n} parts are skipped.', { name, n: d.skipped }) : t('{name}: nothing changes, the parts already wear it.', { name });
    const list = d.changes.map((c) => t('{part} from {from} to {to}', { part: c.part, from: c.from || t('Default material'), to: c.to || t('Default material') })).join(', ');
    const head = d.changes.length === 1 ? t('{name} changes one part:', { name }) : t('{name} changes {n} parts:', { name, n: d.changes.length });
    return `${head} ${list}${d.skipped ? `; ${t('{n} skipped', { n: d.skipped })}` : ''}`;
  };
  const showHint = (setId: string, variant: string): void => {
    window.clearTimeout(hintTimer);
    const v = setById(setId)?.variants.find((x) => x.id === variant);
    if (!v || !ws.client.has(VARIANT_CMD.diff)) return;
    const key = `${ws.client.summary?.revision ?? -1}|${setId}|${variant}`;
    hinting = key;
    let p = diffs.get(key);
    if (!p) {
      if (diffs.size > 64) diffs.clear();
      p = ws.client.dispatch(VARIANT_CMD.diff, { set: setId, variant }).then(diffOf).catch(() => null);
      diffs.set(key, p);
    }
    void p.then((d) => { if (hinting === key && d) sayHint(describe(v.name, d)); });
  };
  const clearHint = (): void => {
    window.clearTimeout(hintTimer);
    hintTimer = window.setTimeout(() => { hinting = ''; sayHint(''); }, 250);
  };
  setsHost.addEventListener('pointerover', (e) => { const hit = chipOf(e.target); if (hit) showHint(hit.set, hit.variant); });
  setsHost.addEventListener('pointerout', (e) => { if (!chipOf(e.relatedTarget) && !chipOf(document.activeElement)) clearHint(); });
  setsHost.addEventListener('focusin', (e) => { const hit = chipOf(e.target); if (hit) showHint(hit.set, hit.variant); });
  setsHost.addEventListener('focusout', (e) => { if (!chipOf(e.relatedTarget)) clearHint(); });

  addBtn.addEventListener('click', () => { void addSet(); });
  setsHost.addEventListener('click', (e) => {
    const cap = (e.target as HTMLElement).closest<HTMLElement>('.fsh-var-capture');
    const block = cap?.closest<HTMLElement>('.fsh-var-set');
    if (cap && block?.dataset.key) { void capture(block.dataset.key); return; }
    const hit = chipOf(e.target);
    if (!hit) return;
    hit.chip.focus();
    choose(hit.set, hit.variant);
  });
  setsHost.addEventListener('keydown', (e) => {
    const hit = chipOf(e.target);
    if (!hit || e.target !== hit.chip) return;
    if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
      const next = (e.key === 'ArrowRight' ? hit.chip.nextElementSibling : hit.chip.previousElementSibling) as HTMLElement | null;
      if (next) { next.focus(); if (next.dataset.key) choose(hit.set, next.dataset.key); }
    } else if (e.key === 'Enter' || e.key === ' ') {
      choose(hit.set, hit.variant);
    } else return;
    e.preventDefault();
    e.stopPropagation();
  });

  update();
  return { update, dispose: () => { window.clearTimeout(hintTimer); } };
}
