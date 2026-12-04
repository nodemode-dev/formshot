import { el, escapeHtml, patchList, q, setAttr, setClass, setDisabled, setHidden, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { glyph } from './glyphs';
import { createdString, diffOf, VARIANT_CMD, type DiffView, type VariantSetView, type VariantView } from './model';
import { ShotsPopover } from './popover';
import { inlineName, type InlineName } from './rename';
import { action, type Section } from './shots';
import { sortable } from './sortable';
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
    await store.act(VARIANT_CMD.capture, { set: setId });
  };

  const addSet = async (): Promise<void> => {
    const parts = selectedParts();
    if (!parts.length || !ws.canRun(VARIANT_CMD.addSet)) return;
    const before = new Set(store.sets.map((s) => s.id));
    const reply = await store.act(VARIANT_CMD.addSet, { name: t('Variant set {n}', { n: store.sets.length + 1 }), parts });
    const id = createdString(reply) || store.sets.find((s) => !before.has(s.id))?.id || '';
    if (id) blockFor(id)?.querySelector<HTMLElement>('.fsh-var-capture')?.focus();
  };

  const names = new WeakMap<HTMLElement, InlineName>();
  const chipFor = (setId: string, id: string): HTMLElement | null => blockFor(setId)?.querySelector<HTMLElement>(`.fsh-var-chip[data-key="${CSS.escape(id)}"]`) ?? null;
  const renameSet = (setId: string): void => {
    const block = blockFor(setId);
    const set = setById(setId);
    if (!block || !set || !ws.canRun(VARIANT_CMD.setSet)) return;
    names.get(block)?.begin(store.shown(`variant.set.name.${setId}`, set.name));
  };
  const renameVariant = (setId: string, id: string): void => {
    const chip = chipFor(setId, id);
    const v = setById(setId)?.variants.find((x) => x.id === id);
    if (!chip || !v || !ws.canRun(VARIANT_CMD.set)) return;
    chip.dataset.editing = 'true';
    names.get(chip)?.begin(store.shown(`variant.name.${setId}.${id}`, v.name));
  };
  const moveVariant = (setId: string, id: string, index: number): void => {
    const set = setById(setId);
    if (!set || !ws.canRun(VARIANT_CMD.move)) return;
    const keys = store.ordered(`variant.order.${setId}`, set.variants).map((v) => v.id).filter((k) => k !== id);
    const at = Math.max(0, Math.min(keys.length, index));
    keys.splice(at, 0, id);
    store.hold(`variant.order.${setId}`, keys);
    void store.act(VARIANT_CMD.move, { set: setId, id, index: at });
  };
  const moveSet = (setId: string, by: number): void => {
    const keys = sets().map((s) => s.id);
    const from = keys.indexOf(setId);
    const at = from + by;
    if (from < 0 || at < 0 || at >= keys.length || !ws.canRun(VARIANT_CMD.move)) return;
    keys.splice(from, 1);
    keys.splice(at, 0, setId);
    store.hold('variants.order', keys);
    void store.act(VARIANT_CMD.move, { set: setId, index: at });
  };

  const setMenu = new ShotsPopover('fsh-shots-options', t('Variant set options'));
  setMenu.root.innerHTML = `<div class="fsh-shots-menu">
<button type="button" class="fsh-shots-menu-item" data-act="rename">${glyph('rename', 14)}<span>${escapeHtml(t('Rename set'))}</span></button>
<button type="button" class="fsh-shots-menu-item" data-act="capture">${glyph('capture', 14)}<span>${escapeHtml(t('Capture variant from the parts'))}</span></button>
<button type="button" class="fsh-shots-menu-item" data-act="up">${icon('chevronUp', 14)}<span>${escapeHtml(t('Move up'))}</span></button>
<button type="button" class="fsh-shots-menu-item" data-act="down">${icon('chevronDown', 14)}<span>${escapeHtml(t('Move down'))}</span></button>
<div class="fsh-shots-menu-rule" role="separator"></div>
<button type="button" class="fsh-shots-menu-item is-danger" data-act="remove">${icon('trash', 14)}<span>${escapeHtml(t('Remove set'))}</span></button>
</div>`;
  const variantMenu = new ShotsPopover('fsh-shots-options', t('Variant options'));
  variantMenu.root.innerHTML = `<div class="fsh-shots-menu">
<button type="button" class="fsh-shots-menu-item" data-act="rename">${glyph('rename', 14)}<span>${escapeHtml(t('Rename variant'))}</span><kbd>F2</kbd></button>
<button type="button" class="fsh-shots-menu-item" data-act="left">${icon('chevronLeft', 14)}<span>${escapeHtml(t('Move left'))}</span></button>
<button type="button" class="fsh-shots-menu-item" data-act="right">${icon('chevronRight', 14)}<span>${escapeHtml(t('Move right'))}</span></button>
<div class="fsh-shots-menu-rule" role="separator"></div>
<button type="button" class="fsh-shots-menu-item is-danger" data-act="remove">${icon('trash', 14)}<span>${escapeHtml(t('Remove variant'))}</span></button>
</div>`;
  let menuSet = '';
  let menuVariant = '';
  const enable = (pop: ShotsPopover, act: string, ok: boolean): void => setDisabled(q<HTMLButtonElement>(pop.root, `[data-act="${act}"]`), !ok);
  const paintMenus = (): void => {
    const set = setById(menuSet);
    if (setMenu.isOpen) {
      if (!set) setMenu.close();
      else {
        const at = sets().findIndex((s) => s.id === set.id);
        enable(setMenu, 'rename', ws.canRun(VARIANT_CMD.setSet));
        enable(setMenu, 'capture', ws.canRun(VARIANT_CMD.capture));
        enable(setMenu, 'up', at > 0 && ws.canRun(VARIANT_CMD.move));
        enable(setMenu, 'down', at < store.sets.length - 1 && ws.canRun(VARIANT_CMD.move));
        enable(setMenu, 'remove', ws.canRun(VARIANT_CMD.removeSet));
      }
    }
    if (variantMenu.isOpen) {
      const order = set ? store.ordered(`variant.order.${set.id}`, set.variants).map((v) => v.id) : [];
      const at = order.indexOf(menuVariant);
      if (at < 0) variantMenu.close();
      else {
        enable(variantMenu, 'rename', ws.canRun(VARIANT_CMD.set));
        enable(variantMenu, 'left', at > 0 && ws.canRun(VARIANT_CMD.move));
        enable(variantMenu, 'right', at < order.length - 1 && ws.canRun(VARIANT_CMD.move));
        enable(variantMenu, 'remove', ws.canRun(VARIANT_CMD.remove));
      }
    }
  };
  const openSetMenu = (setId: string, anchor: HTMLElement): void => {
    if (setMenu.isOpen && menuSet === setId) { setMenu.close(); return; }
    variantMenu.close();
    menuSet = setId;
    setMenu.open(anchor);
    paintMenus();
  };
  const openVariantMenu = (setId: string, id: string, anchor: HTMLElement): void => {
    setMenu.close();
    menuSet = setId;
    menuVariant = id;
    variantMenu.open(anchor);
    paintMenus();
  };
  setMenu.root.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act]');
    const id = menuSet;
    if (!b || b.disabled || !id) return;
    const act = b.dataset.act;
    if (act === 'up' || act === 'down') { moveSet(id, act === 'up' ? -1 : 1); return; }
    setMenu.close();
    if (act === 'rename') renameSet(id);
    else if (act === 'capture') void capture(id);
    else if (act === 'remove') void store.act(VARIANT_CMD.removeSet, { set: id });
  });
  variantMenu.root.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act]');
    const setId = menuSet, id = menuVariant;
    if (!b || b.disabled || !setId || !id) return;
    const act = b.dataset.act;
    const set = setById(setId);
    if ((act === 'left' || act === 'right') && set) {
      const at = store.ordered(`variant.order.${setId}`, set.variants).findIndex((v) => v.id === id);
      moveVariant(setId, id, at + (act === 'left' ? -1 : 1));
      return;
    }
    variantMenu.close();
    if (act === 'rename') renameVariant(setId, id);
    else if (act === 'remove') void store.act(VARIANT_CMD.remove, { set: setId, id });
  });

  const paintChip = (chip: HTMLElement, v: VariantView, set: VariantSetView): void => {
    const on = activeOf(set) === v.id;
    setAttr(chip, 'aria-selected', on ? 'true' : 'false');
    setAttr(chip, 'tabindex', on || (!activeOf(set) && set.variants[0]?.id === v.id) ? '0' : '-1');
    setClass(chip, 'is-stale', on && !v.applied && set.active === v.id);
    setText(q(chip, '.fsh-var-chip-name'), store.shown(`variant.name.${set.id}.${v.id}`, v.name));
    const a = v.swatches[0] ?? (v.swatch || NEUTRAL);
    const b = v.swatches[1] ?? a;
    const sw = q(chip, '.fsh-var-swatch');
    setStyleVar(sw, '--fsh-var-a', a);
    setStyleVar(sw, '--fsh-var-b', b);
    const tip = on && !v.applied ? t('{name} is chosen, but the parts have been changed since', { name: v.name }) : v.name;
    setTitle(chip, tip);
  };

  const createChip = (v: VariantView, set: VariantSetView): HTMLElement => {
    const chip = el(`<div class="fsh-var-chip" role="option"><span class="fsh-var-swatch"></span><span class="fsh-var-chip-name" data-no-i18n></span><input class="fsh-input fsh-var-chip-input" type="text" maxlength="80" spellcheck="false" hidden></div>`);
    const input = q<HTMLInputElement>(chip, '.fsh-var-chip-input');
    setAttr(input, 'aria-label', t('Variant name'));
    names.set(chip, inlineName(q(chip, '.fsh-var-chip-name'), input, (name) => {
      store.hold(`variant.name.${set.id}.${v.id}`, name);
      void store.act(VARIANT_CMD.set, { set: set.id, id: v.id, name });
    }));
    input.addEventListener('blur', () => { delete chip.dataset.editing; });
    paintChip(chip, v, set);
    return chip;
  };

  const paintSet = (block: HTMLElement, set: VariantSetView): void => {
    const name = store.shown(`variant.set.name.${set.id}`, set.name);
    setText(q(block, '.fsh-var-name'), name);
    setText(q(block, '.fsh-var-count'), set.covered === 1 ? t('1 part') : t('{n} parts', { n: set.covered }));
    const chips = q(block, '.fsh-var-chips');
    setAttr(chips, 'aria-label', name);
    const more = q<HTMLButtonElement>(block, '.fsh-var-more');
    setAttr(more, 'aria-label', t('Variant set options'));
    setTitle(more, t('Variant set options'));
    patchList(chips, store.ordered(`variant.order.${set.id}`, set.variants), { key: (v) => v.id, create: (v) => createChip(v, set), update: (c, v) => paintChip(c, v, set) });
    const none = q(block, '.fsh-var-none');
    setHidden(none, set.variants.length > 0);
    action(q<HTMLButtonElement>(block, '.fsh-var-capture'), 'Capture variant from the parts', ws.canRun(VARIANT_CMD.capture), ws.why(VARIANT_CMD.capture));
  };

  const createSet = (set: VariantSetView): HTMLElement => {
    const block = el(`<div class="fsh-var-set">
<div class="fsh-var-head">
<span class="fsh-var-label"><span class="fsh-var-name" data-no-i18n></span><input class="fsh-input fsh-var-name-input" type="text" maxlength="80" spellcheck="false" hidden></span>
<span class="fsh-var-count fsh-tabular" data-no-i18n></span>
<button type="button" class="fsh-icon-btn fsh-var-capture">${glyph('capture', 16)}</button>
<button type="button" class="fsh-icon-btn fsh-var-more" aria-haspopup="dialog">${icon('more', 16)}</button>
</div>
<div class="fsh-var-chips" role="listbox" aria-orientation="horizontal"></div>
<p class="fsh-var-none" hidden></p>
</div>`);
    setText(q(block, '.fsh-var-none'), t('No variants yet: dress the parts, then capture one.'));
    const input = q<HTMLInputElement>(block, '.fsh-var-name-input');
    setAttr(input, 'aria-label', t('Variant set name'));
    names.set(block, inlineName(q(block, '.fsh-var-name'), input, (name) => {
      store.hold(`variant.set.name.${set.id}`, name);
      void store.act(VARIANT_CMD.setSet, { set: set.id, name });
    }));
    const chips = q(block, '.fsh-var-chips');
    sortable(chips, {
      item: '.fsh-var-chip', axis: 'x', type: 'application/x-formshot-variant',
      onMove: (id, index) => moveVariant(set.id, id, index),
    });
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
    setHidden(hint, (store.loaded ? store.sets.length : store.remembered.sets) === 0);
    const parts = selectedParts();
    action(addBtn, 'Add set from selection', parts.length > 0 && ws.canRun(VARIANT_CMD.addSet),
      parts.length ? ws.why(VARIANT_CMD.addSet) : t('Select one or more parts or groups first'));
    paintMenus();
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
    const more = (e.target as HTMLElement).closest<HTMLElement>('.fsh-var-more');
    const moreSet = more?.closest<HTMLElement>('.fsh-var-set')?.dataset.key;
    if (more && moreSet) { openSetMenu(moreSet, more); return; }
    const hit = chipOf(e.target);
    if (!hit) return;
    hit.chip.focus();
    choose(hit.set, hit.variant);
  });
  setsHost.addEventListener('keydown', (e) => {
    const hit = chipOf(e.target);
    if (!hit || e.target !== hit.chip) return;
    if ((e.key === 'ArrowRight' || e.key === 'ArrowLeft') && e.altKey) {
      const set = setById(hit.set);
      const at = set ? store.ordered(`variant.order.${hit.set}`, set.variants).findIndex((v) => v.id === hit.variant) : -1;
      if (at >= 0) moveVariant(hit.set, hit.variant, at + (e.key === 'ArrowLeft' ? -1 : 1));
    } else if (e.key === 'F2') {
      renameVariant(hit.set, hit.variant);
    } else if (e.key === 'Delete' || e.key === 'Backspace') {
      if (ws.canRun(VARIANT_CMD.remove)) void store.act(VARIANT_CMD.remove, { set: hit.set, id: hit.variant });
    } else if (e.key === 'ContextMenu' || (e.key === 'F10' && e.shiftKey)) {
      openVariantMenu(hit.set, hit.variant, hit.chip);
    } else if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
      const next = (e.key === 'ArrowRight' ? hit.chip.nextElementSibling : hit.chip.previousElementSibling) as HTMLElement | null;
      if (next) { next.focus(); if (next.dataset.key) choose(hit.set, next.dataset.key); }
    } else if (e.key === 'Enter' || e.key === ' ') {
      choose(hit.set, hit.variant);
    } else return;
    e.preventDefault();
    e.stopPropagation();
  });

  setsHost.addEventListener('contextmenu', (e) => {
    const hit = chipOf(e.target);
    if (!hit || hit.chip.dataset.editing === 'true') return;
    e.preventDefault();
    hit.chip.focus();
    openVariantMenu(hit.set, hit.variant, hit.chip);
  });
  setsHost.addEventListener('dblclick', (e) => {
    const hit = chipOf(e.target);
    if (hit) { renameVariant(hit.set, hit.variant); return; }
    const label = (e.target as HTMLElement).closest<HTMLElement>('.fsh-var-name');
    const setId = label?.closest<HTMLElement>('.fsh-var-set')?.dataset.key;
    if (setId) renameSet(setId);
  });

  update();
  return { update, dispose: () => { window.clearTimeout(hintTimer); setMenu.dispose(); variantMenu.dispose(); } };
}
