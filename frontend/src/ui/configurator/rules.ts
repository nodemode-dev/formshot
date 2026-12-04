import { el, escapeHtml, patchList, q, setAttr, setDisabled, setHidden, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { optionOf, ruleSentence, type Problem, type Rule, type RuleKind } from './model';
import { CONFIG_CMD, type ConfigStore } from './store';

export interface RulesView { update(): void; dispose(): void }

type Send = (name: string, args: Record<string, unknown>) => Promise<unknown>;

interface Item { key: string; text: string }

function fillSelect(select: HTMLSelectElement, items: readonly Item[]): void {
  const keep = select.value;
  patchList(select, items, {
    key: (i) => i.key,
    create: (i) => { const o = document.createElement('option'); o.value = i.key; o.textContent = i.text; return o; },
    update: (o, i) => { if (o.textContent !== i.text) o.textContent = i.text; },
  });
  if (items.some((i) => i.key === keep)) select.value = keep;
  else if (items.length) select.value = items[0].key;
}

export function problemList(list: HTMLElement, problems: readonly Problem[]): void {
  patchList(list, problems, {
    key: (p) => `${p.code}|${p.message}`,
    create: (p) => {
      const li = el(`<li class="fsh-cfg-problem">${icon('warning', 12)}<span class="fsh-cfg-problem-text" data-no-i18n></span></li>`);
      setText(q(li, '.fsh-cfg-problem-text'), p.message);
      return li;
    },
    update: () => undefined,
  });
  setHidden(list, problems.length === 0);
}

export function mountRules(host: HTMLElement, ws: Workspace, store: ConfigStore, send: Send): RulesView {
  const root = el(`<div class="fsh-cfg-rules">
<ul class="fsh-cfg-rule-list"></ul>
<p class="fsh-cfg-empty fsh-cfg-rules-empty" hidden></p>
<form class="fsh-cfg-rule-form fsh-cfg-edit-only" autocomplete="off">
<span class="fsh-cfg-rule-word">${escapeHtml(t('When'))}</span>
<select class="fsh-input fsh-cfg-rule-select" data-r="option"></select>
<span class="fsh-cfg-rule-word">${escapeHtml(t('is'))}</span>
<select class="fsh-input fsh-cfg-rule-select" data-r="choice"></select>
<span class="fsh-cfg-rule-word">,</span>
<select class="fsh-input fsh-cfg-rule-select" data-r="target"></select>
<select class="fsh-input fsh-cfg-rule-select" data-r="kind"><option value="requires">${escapeHtml(t('must be'))}</option><option value="excludes">${escapeHtml(t('cannot be'))}</option></select>
<span class="fsh-cfg-rule-targets" role="group"></span>
<button type="submit" class="fsh-btn is-sm fsh-cfg-rule-add">${icon('plus', 14)}<span>${escapeHtml(t('Add rule'))}</span></button>
</form>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-cfg-rule-list');
  const empty = q(root, '.fsh-cfg-rules-empty');
  const form = q<HTMLFormElement>(root, '.fsh-cfg-rule-form');
  const sel = (k: string): HTMLSelectElement => q<HTMLSelectElement>(form, `[data-r="${k}"]`);
  const optionSel = sel('option'), choiceSel = sel('choice'), targetSel = sel('target'), kindSel = sel('kind');
  const targets = q(form, '.fsh-cfg-rule-targets');
  const addBtn = q<HTMLButtonElement>(form, '.fsh-cfg-rule-add');
  setAttr(optionSel, 'aria-label', t('Option that triggers the rule'));
  setAttr(choiceSel, 'aria-label', t('Choice that triggers the rule'));
  setAttr(targetSel, 'aria-label', t('Option the rule restricts'));
  setAttr(kindSel, 'aria-label', t('Kind of rule'));
  setAttr(targets, 'aria-label', t('Choices the rule names'));
  const picked = new Set<string>();

  const paintRule = (li: HTMLElement, r: Rule): void => {
    setText(q(li, '.fsh-cfg-rule-text'), ruleSentence(store.state, r));
    problemList(q(li, '.fsh-cfg-problems'), store.problems.filter((p) => p.rule === r.id));
    const b = q<HTMLButtonElement>(li, '.fsh-cfg-rule-remove');
    setDisabled(b, !ws.canRun(CONFIG_CMD.removeRule));
  };

  const paintForm = (): void => {
    const s = store.state;
    const opts = s.options.filter((o) => o.choices.length > 0).map((o) => ({ key: o.id, text: o.name }));
    fillSelect(optionSel, opts);
    const trigger = optionOf(s, optionSel.value);
    fillSelect(choiceSel, (trigger?.choices ?? []).map((c) => ({ key: c.id, text: c.name })));
    fillSelect(targetSel, opts.filter((o) => o.key !== optionSel.value));
    const target = optionOf(s, targetSel.value);
    const choices = target?.choices ?? [];
    for (const k of [...picked]) if (!choices.some((c) => c.id === k)) picked.delete(k);
    patchList(targets, choices, {
      key: (c) => c.id,
      create: (c) => {
        const b = el('<button type="button" class="fsh-cfg-chip is-sm" role="checkbox"><span class="fsh-cfg-chip-name" data-no-i18n></span></button>');
        setText(q(b, '.fsh-cfg-chip-name'), c.name);
        return b;
      },
      update: (b, c) => setText(q(b, '.fsh-cfg-chip-name'), c.name),
    });
    for (const b of Array.from(targets.children) as HTMLElement[]) setAttr(b, 'aria-checked', picked.has(b.dataset.key ?? '') ? 'true' : 'false');
    const ok = ws.canRun(CONFIG_CMD.addRule) && !!trigger && !!choiceSel.value && !!target && picked.size > 0;
    setDisabled(addBtn, !ok);
    setTitle(addBtn, ok ? t('Add rule') : opts.length < 2 ? t('A rule links two options; add a second option first.') : t('Pick the choices the rule names.'));
  };

  const update = (): void => {
    const s = store.state;
    patchList(list, s.rules, {
      key: (r) => r.id,
      create: (r) => {
        const li = el(`<li class="fsh-cfg-rule"><div class="fsh-cfg-rule-row"><span class="fsh-cfg-rule-text" data-no-i18n></span><button type="button" class="fsh-icon-btn fsh-cfg-rule-remove fsh-cfg-edit-only">${icon('trash', 14)}</button></div><ul class="fsh-cfg-problems" hidden></ul></li>`);
        const b = q(li, '.fsh-cfg-rule-remove');
        setAttr(b, 'aria-label', t('Remove rule'));
        setTitle(b, t('Remove rule'));
        paintRule(li, r);
        return li;
      },
      update: paintRule,
    });
    const msg = store.loaded && !s.rules.length ? t('No rules: every combination of choices is allowed.') : '';
    setText(empty, msg);
    setHidden(empty, msg === '');
    paintForm();
  };

  list.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-cfg-rule-remove');
    const id = b?.closest<HTMLElement>('.fsh-cfg-rule')?.dataset.key;
    if (b && id) void send(CONFIG_CMD.removeRule, { rule: id });
  });
  for (const s of [optionSel, targetSel]) s.addEventListener('change', () => { if (s === targetSel) picked.clear(); paintForm(); });
  targets.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-cfg-chip');
    const k = b?.dataset.key;
    if (!k) return;
    if (picked.has(k)) picked.delete(k); else picked.add(k);
    paintForm();
  });
  form.addEventListener('submit', (e) => {
    e.preventDefault();
    if (addBtn.disabled) return;
    const target = optionOf(store.state, targetSel.value);
    const choices = (target?.choices ?? []).map((c) => c.id).filter((id) => picked.has(id));
    const kind: RuleKind = kindSel.value === 'excludes' ? 'excludes' : 'requires';
    void send(CONFIG_CMD.addRule, { kind, option: optionSel.value, choice: choiceSel.value, target: targetSel.value, choices }).then((out) => {
      if (out === undefined) return;
      picked.clear();
      paintForm();
    });
  });

  update();
  return { update, dispose: () => undefined };
}
