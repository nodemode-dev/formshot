import { t } from '../../i18n';

export type NodeRef = string | number;

export type Action =
  | { kind: 'variant'; set: string; variant: string }
  | { kind: 'model_set'; model_set: string }
  | { kind: 'shot'; shot: string }
  | { kind: 'show'; nodes: NodeRef[] }
  | { kind: 'hide'; nodes: NodeRef[] }
  | { kind: 'material'; material: NodeRef | null; nodes: NodeRef[] };

export type ActionKind = Action['kind'];
export const ACTION_KINDS: readonly ActionKind[] = ['variant', 'model_set', 'shot', 'show', 'hide', 'material'];

export interface Choice { id: string; name: string; actions: Action[]; allowed: boolean }
export interface ConfigOption { id: string; name: string; current: string | null; default: string | null; choices: Choice[] }
export type RuleKind = 'requires' | 'excludes';
export interface Rule { id: string; kind: RuleKind; option: string; choice: string; target: string; choices: string[] }

export interface ConfigState {
  options: ConfigOption[];
  rules: Rule[];
  name: string;
  valid: boolean;
}

export interface Problem { code: string; message: string; option: string | null; choice: string | null; rule: string | null }

export interface Count { total: number; complete: boolean }

type Obj = Record<string, unknown>;
export const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
export const str = (v: unknown): string => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : '');
const strOrNull = (v: unknown): string | null => (typeof v === 'string' && v ? v : null);
const ref = (v: unknown): NodeRef | null => (typeof v === 'string' || typeof v === 'number' ? v : null);
const refs = (v: unknown): NodeRef[] => (Array.isArray(v) ? v.map(ref).filter((r): r is NodeRef => r !== null) : []);

export function parseAction(raw: unknown): Action | null {
  const o = obj(raw);
  switch (o.kind) {
    case 'variant': return { kind: 'variant', set: str(o.set), variant: str(o.variant) };
    case 'model_set': return { kind: 'model_set', model_set: str(o.model_set) };
    case 'shot': return { kind: 'shot', shot: str(o.shot) };
    case 'show': return { kind: 'show', nodes: refs(o.nodes) };
    case 'hide': return { kind: 'hide', nodes: refs(o.nodes) };
    case 'material': return { kind: 'material', material: ref(o.material), nodes: refs(o.nodes) };
    default: return null;
  }
}

export function parseState(raw: unknown): ConfigState {
  const o = obj(raw);
  const options: ConfigOption[] = (Array.isArray(o.options) ? o.options : []).map((x) => {
    const op = obj(x);
    const choices: Choice[] = (Array.isArray(op.choices) ? op.choices : []).map((c) => {
      const ch = obj(c);
      const actions = (Array.isArray(ch.actions) ? ch.actions : []).map(parseAction).filter((a): a is Action => a !== null);
      return { id: str(ch.id), name: str(ch.name), actions, allowed: ch.allowed !== false };
    });
    return { id: str(op.id), name: str(op.name), current: strOrNull(op.current), default: strOrNull(op.default), choices };
  });
  const rules: Rule[] = (Array.isArray(o.rules) ? o.rules : []).map((x) => {
    const r = obj(x);
    return {
      id: str(r.id), kind: r.kind === 'excludes' ? 'excludes' : 'requires', option: str(r.option), choice: str(r.choice),
      target: str(r.target), choices: Array.isArray(r.choices) ? r.choices.map(str) : [],
    };
  });
  const conf = obj(o.configuration);
  return { options, rules, name: str(conf.name), valid: o.valid !== false };
}

export function parseProblems(raw: unknown): Problem[] {
  const o = obj(raw);
  return (Array.isArray(o.problems) ? o.problems : []).map((x) => {
    const p = obj(x);
    return { code: str(p.code), message: str(p.message), option: strOrNull(p.option), choice: strOrNull(p.choice), rule: strOrNull(p.rule) };
  });
}

export function parseCount(raw: unknown): Count {
  const o = obj(raw);
  return { total: typeof o.total === 'number' ? o.total : 0, complete: o.complete !== false };
}

export function optionOf(s: ConfigState, id: string): ConfigOption | undefined {
  return s.options.find((o) => o.id === id);
}

export function choiceOf(s: ConfigState, option: string, choice: string): Choice | undefined {
  return optionOf(s, option)?.choices.find((c) => c.id === choice);
}

export function orList(names: readonly string[]): string {
  if (names.length === 0) return '';
  if (names.length === 1) return names[0];
  return t('{list} or {last}', { list: names.slice(0, -1).join(', '), last: names[names.length - 1] });
}

const optName = (s: ConfigState, id: string): string => optionOf(s, id)?.name || id;
const chName = (s: ConfigState, option: string, id: string): string => choiceOf(s, option, id)?.name || id;

export function ruleSentence(s: ConfigState, r: Rule): string {
  const vars = {
    option: optName(s, r.option),
    choice: chName(s, r.option, r.choice),
    target: optName(s, r.target),
    choices: orList(r.choices.map((c) => chName(s, r.target, c))),
  };
  return r.kind === 'requires'
    ? t('When {option} is {choice}, {target} must be {choices}', vars)
    : t('When {option} is {choice}, {target} cannot be {choices}', vars);
}

function breaks(r: Rule, triggerOn: boolean, targetChoice: string | null): boolean {
  if (!triggerOn || targetChoice === null) return false;
  const inList = r.choices.includes(targetChoice);
  return r.kind === 'requires' ? !inList : inList;
}

export function blockingRules(s: ConfigState, option: string, choice: string): Rule[] {
  const cur = (id: string): string | null => optionOf(s, id)?.current ?? null;
  return s.rules.filter((r) => {
    if (r.option === option && r.choice === choice) return breaks(r, true, cur(r.target));
    if (r.target === option) return breaks(r, cur(r.option) === r.choice, choice);
    return false;
  });
}

export interface Moved { option: string; from: string | null; to: string | null }

export function movedOptions(before: ConfigState, after: ConfigState, picked: string): Moved[] {
  const out: Moved[] = [];
  for (const o of after.options) {
    if (o.id === picked) continue;
    const was = optionOf(before, o.id)?.current ?? null;
    if (was !== o.current) out.push({ option: o.id, from: was, to: o.current });
  }
  return out;
}

export function nodeList(v: readonly NodeRef[]): string { return v.map(String).join(','); }
