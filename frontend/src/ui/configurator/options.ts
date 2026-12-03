import { el, patchList, q, setAttr, setClass, setDisabled, setHidden, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { blockingRules, ruleSentence, type Choice, type ConfigOption, type Moved } from './model';
import { problemList } from './rules';
import { CONFIG_CMD, rememberedShape, type ConfigStore } from './store';

export interface OptionsHost {
  moved(): readonly Moved[];
  picked(option: string, choice: string): void;
}

export interface OptionsView { update(): void; dispose(): void }

const NEVER = new Set(['never_chosen']);

export function mountOptions(host: HTMLElement, ws: Workspace, store: ConfigStore, page: OptionsHost): OptionsView {
  const root = el('<div class="fsh-cfg-options"></div>');
  const empty = el('<p class="fsh-cfg-empty" hidden></p>');
  host.append(root, empty);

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
    setDisabled(b as HTMLButtonElement, blocked || !ws.canRun(CONFIG_CMD.select));
    setTitle(b, chipTitle(o, c));
  };

  const paintOption = (sec: HTMLElement, o: ConfigOption): void => {
    setText(q(sec, '.fsh-cfg-opt-name'), o.name);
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
<div class="fsh-cfg-opt-head"><span class="fsh-cfg-opt-name" data-no-i18n></span><span class="fsh-cfg-moved" role="status" hidden></span></div>
<div class="fsh-cfg-chips" role="radiogroup"></div>
<ul class="fsh-cfg-problems" hidden></ul>
</section>`);
        sec.dataset.option = o.id;
        paintOption(sec, o);
        return sec;
      },
      update: paintOption,
    });
    const msg = s.options.length ? '' : t('No options yet. Turn on Edit to add the options a customer chooses from, such as Colour or Size.');
    setText(empty, msg);
    setHidden(empty, msg === '');
  };

  const select = (option: string, choice: string): void => {
    const o = store.state.options.find((x) => x.id === option);
    if (!o || o.current === choice) return;
    page.picked(option, choice);
  };

  root.addEventListener('click', (e) => {
    const chip = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-cfg-chip');
    const sec = chip?.closest<HTMLElement>('.fsh-cfg-opt');
    if (!chip || !sec || chip.disabled || !chip.dataset.key || !sec.dataset.option) return;
    select(sec.dataset.option, chip.dataset.key);
  });
  root.addEventListener('keydown', (e) => {
    const chip = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-cfg-chip');
    if (!chip || (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft')) return;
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
