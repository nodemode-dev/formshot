import { el, escapeHtml, patchList, q, setAttr, setClass, setDisabled, setHidden, setText, setTitle, setValue } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { blockingRules, ruleSentence, type Choice, type ConfigOption, type Moved } from './model';
import { problemList } from './rules';
import { CONFIG_CMD, rememberedShape, type ConfigStore } from './store';

export interface OptionsHost {
  moved(): readonly Moved[];
  picked(option: string, choice: string): void;
  editing(): boolean;
  editChoice(option: string, choice: string): void;
  send(name: string, args: Record<string, unknown>): Promise<unknown>;
}

export function newId(reply: unknown, before: readonly string[], after: readonly string[]): string | null {
  const id = reply && typeof reply === 'object' ? (reply as Record<string, unknown>).id : undefined;
  if (typeof id === 'string' && id) return id;
  return after.find((x) => !before.includes(x)) ?? null;
}

export interface OptionsView { update(): void; dispose(): void }

const NEVER = new Set(['never_chosen']);

export function mountOptions(host: HTMLElement, ws: Workspace, store: ConfigStore, page: OptionsHost): OptionsView {
  const root = el('<div class="fsh-cfg-options"></div>');
  const empty = el('<p class="fsh-cfg-empty" hidden></p>');
  const addBtn = el<HTMLButtonElement>(`<button type="button" class="fsh-btn is-sm fsh-cfg-add-option fsh-cfg-edit-only">${icon('plus', 14)}<span>${escapeHtml(t('Add option'))}</span></button>`);
  host.append(root, empty, addBtn);

  const shape = rememberedShape();
  for (let i = 0; i < shape.options; i++) {
    const chips = Array.from({ length: Math.max(1, shape.chips[i] ?? 2) }, () => '<span class="fsh-cfg-chip is-skeleton"></span>').join('');
    root.appendChild(el(`<section class="fsh-cfg-opt is-skeleton" data-key="skeleton-${i}" aria-hidden="true"><div class="fsh-cfg-opt-head"><span class="fsh-cfg-opt-name"></span></div><div class="fsh-cfg-chips">${chips}</div></section>`));
  }

  const never = (option: string, choice: string): string => {
    const p = store.problems.find((x) => x.option === option && x.choice === choice && NEVER.has(x.code));
    return p ? p.message : '';
  };

  const chipTitle = (o: ConfigOption, c: Choice): string => {
    const why = never(o.id, c.id);
    if (why) return t('This choice can never be made: {reason}', { reason: why });
    if (c.allowed) return c.name;
    const rules = blockingRules(store.state, o.id, c.id).map((r) => ruleSentence(store.state, r));
    return rules.length ? t('Choosing {name} moves other options to keep the rules: {rules}', { name: c.name, rules: rules.join('; ') }) : c.name;
  };

  const paintChip = (b: HTMLElement, o: ConfigOption, c: Choice): void => {
    const on = o.current === c.id;
    const blocked = never(o.id, c.id) !== '';
    setText(q(b, '.fsh-cfg-chip-name'), c.name);
    setAttr(b, 'aria-checked', on ? 'true' : 'false');
    setAttr(b, 'tabindex', on || (!o.current && o.choices[0]?.id === c.id) ? '0' : '-1');
    setClass(b, 'is-moves', !c.allowed && !blocked && !on);
    const editing = page.editing();
    setDisabled(b as HTMLButtonElement, !editing && (blocked || !ws.canRun(CONFIG_CMD.select)));
    setTitle(b, editing ? t('Edit {name}', { name: c.name }) : chipTitle(o, c));
  };

  const paintOption = (sec: HTMLElement, o: ConfigOption): void => {
    setText(q(sec, '.fsh-cfg-opt-name'), o.name);
    setValue(q<HTMLInputElement>(sec, '.fsh-cfg-opt-input'), o.name);
    const at = store.state.options.indexOf(o);
    const tool = (op: string): HTMLButtonElement => q<HTMLButtonElement>(sec, `.fsh-cfg-opt-tools [data-op="${op}"]`);
    setDisabled(tool('up'), at <= 0 || !ws.canRun(CONFIG_CMD.moveOption));
    setDisabled(tool('down'), at < 0 || at >= store.state.options.length - 1 || !ws.canRun(CONFIG_CMD.moveOption));
    setDisabled(tool('remove'), !ws.canRun(CONFIG_CMD.removeOption));
    setDisabled(q<HTMLButtonElement>(sec, '[data-op="add-choice"]'), !ws.canRun(CONFIG_CMD.addChoice));
    const moved = page.moved().find((m) => m.option === o.id);
    const badge = q(sec, '.fsh-cfg-moved');
    const to = moved ? o.choices.find((c) => c.id === moved.to)?.name ?? '' : '';
    setText(badge, moved ? t('Moved to {name}', { name: to }) : '');
    setHidden(badge, !moved);
    const chips = q(sec, '.fsh-cfg-chips');
    setAttr(chips, 'aria-label', o.name);
    patchList(chips, o.choices, {
      key: (c) => c.id,
      create: (c) => {
        const b = el('<button type="button" class="fsh-cfg-chip" role="radio"><span class="fsh-cfg-chip-name" data-no-i18n></span></button>');
        paintChip(b, o, c);
        return b;
      },
      update: (b, c) => paintChip(b, o, c),
    });
    setClass(sec, 'is-empty', o.choices.length === 0);
    const mine = store.problems.filter((p) => p.option === o.id && p.rule === null);
    problemList(q(sec, '.fsh-cfg-problems'), mine);
    for (const b of Array.from(chips.children) as HTMLElement[]) setClass(b, 'is-problem', mine.some((p) => p.choice === b.dataset.key));
  };

  const update = (): void => {
    const s = store.state;
    if (!store.loaded) return;
    patchList(root, s.options, {
      key: (o) => `o:${o.id}`,
      create: (o) => {
        const sec = el(`<section class="fsh-cfg-opt">
<div class="fsh-cfg-opt-head"><span class="fsh-cfg-opt-name fsh-cfg-view-only" data-no-i18n></span><span class="fsh-cfg-moved fsh-cfg-view-only" role="status" hidden></span>
<input class="fsh-input fsh-cfg-opt-input fsh-cfg-edit-only" type="text" spellcheck="false" autocomplete="off" maxlength="120" data-no-i18n>
<span class="fsh-cfg-opt-tools fsh-cfg-edit-only">
<button type="button" class="fsh-icon-btn" data-op="up">${icon('chevronUp', 14)}</button>
<button type="button" class="fsh-icon-btn" data-op="down">${icon('chevronDown', 14)}</button>
<button type="button" class="fsh-icon-btn" data-op="remove">${icon('trash', 14)}</button>
</span></div>
<div class="fsh-cfg-chips-row"><div class="fsh-cfg-chips" role="radiogroup"></div>
<button type="button" class="fsh-cfg-chip is-add fsh-cfg-edit-only" data-op="add-choice">${icon('plus', 12)}<span>${escapeHtml(t('Add choice'))}</span></button></div>
<ul class="fsh-cfg-problems" hidden></ul>
</section>`);
        sec.dataset.option = o.id;
        for (const [op, label] of [['up', 'Move option up'], ['down', 'Move option down'], ['remove', 'Remove option']] as const) {
          const b = q(sec, `.fsh-cfg-opt-tools [data-op="${op}"]`);
          setAttr(b, 'aria-label', t(label));
          setTitle(b, t(label));
        }
        setAttr(q(sec, '.fsh-cfg-opt-input'), 'aria-label', t('Option name'));
        const input = q<HTMLInputElement>(sec, '.fsh-cfg-opt-input');
        input.addEventListener('keydown', (e) => {
          if (e.key === 'Enter') { e.preventDefault(); input.blur(); }
          else if (e.key === 'Escape') { e.preventDefault(); input.value = store.state.options.find((x) => x.id === o.id)?.name ?? ''; input.blur(); }
          e.stopPropagation();
        });
        input.addEventListener('change', () => {
          const name = input.value.trim();
          const cur = store.state.options.find((x) => x.id === o.id);
          if (!cur || !name || name === cur.name) { input.value = cur?.name ?? ''; return; }
          void page.send(CONFIG_CMD.setOption, { option: o.id, name });
        });
        paintOption(sec, o);
        return sec;
      },
      update: paintOption,
    });
    const msg = s.options.length ? '' : t('No options yet. Turn on Edit options to add the options a customer chooses from, such as Colour or Size.');
    setText(empty, msg);
    setHidden(empty, msg === '');
    setDisabled(addBtn, !ws.canRun(CONFIG_CMD.addOption));
    if (focusOption) {
      const input = root.querySelector<HTMLInputElement>(`.fsh-cfg-opt[data-option="${CSS.escape(focusOption)}"] .fsh-cfg-opt-input`);
      if (input) { focusOption = null; input.focus(); input.select(); }
    }
  };

  const select = (option: string, choice: string): void => {
    const o = store.state.options.find((x) => x.id === option);
    if (!o || o.current === choice) return;
    page.picked(option, choice);
  };

  const ids = (): string[] => store.state.options.map((o) => o.id);
  let focusOption: string | null = null;

  const addChoice = async (option: string): Promise<void> => {
    const before = store.state.options.find((o) => o.id === option)?.choices.map((c) => c.id) ?? [];
    const out = await page.send(CONFIG_CMD.addChoice, { option });
    if (out === undefined) return;
    store.state = await store.fetchState();
    const after = store.state.options.find((o) => o.id === option)?.choices.map((c) => c.id) ?? [];
    update();
    const id = newId(out, before, after);
    if (id) page.editChoice(option, id);
  };

  const addOption = async (): Promise<void> => {
    const before = ids();
    const out = await page.send(CONFIG_CMD.addOption, {});
    if (out === undefined) return;
    store.state = await store.fetchState();
    focusOption = newId(out, before, ids());
    update();
  };

  const optionOp = (option: string, op: string): void => {
    const at = ids().indexOf(option);
    if (op === 'up' && at > 0) void page.send(CONFIG_CMD.moveOption, { option, index: at - 1 });
    else if (op === 'down' && at >= 0) void page.send(CONFIG_CMD.moveOption, { option, index: at + 1 });
    else if (op === 'remove') void page.send(CONFIG_CMD.removeOption, { option });
    else if (op === 'add-choice') void addChoice(option);
  };

  root.addEventListener('click', (e) => {
    const target = e.target as HTMLElement;
    const sec = target.closest<HTMLElement>('.fsh-cfg-opt');
    const option = sec?.dataset.option;
    if (!sec || !option) return;
    const opBtn = target.closest<HTMLButtonElement>('[data-op]');
    if (opBtn) { if (!opBtn.disabled) optionOp(option, opBtn.dataset.op ?? ''); return; }
    const chip = target.closest<HTMLButtonElement>('.fsh-cfg-chip');
    if (!chip || chip.disabled || !chip.dataset.key) return;
    if (page.editing()) page.editChoice(option, chip.dataset.key);
    else select(option, chip.dataset.key);
  });
  addBtn.addEventListener('click', () => void addOption());
  root.addEventListener('keydown', (e) => {
    const chip = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-cfg-chip');
    if (!chip || page.editing() || (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft')) return;
    const list = Array.from(chip.parentElement?.children ?? []) as HTMLButtonElement[];
    const live = list.filter((b) => b.classList.contains('fsh-cfg-chip') && !b.disabled);
    const at = live.indexOf(chip);
    const next = live[(at + (e.key === 'ArrowRight' ? 1 : live.length - 1)) % live.length];
    if (next && next !== chip) { next.focus(); next.click(); }
    e.preventDefault();
  });

  update();
  return { update, dispose: () => undefined };
}
