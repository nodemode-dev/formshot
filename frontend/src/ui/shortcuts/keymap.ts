import { api } from '../../shell/api';
import { isMac } from '../../shell/dom';
import {
  comboOf, commandForCombo, commands, defaultKeys, getCommand, resetCommandKeys, setCommandKeys, type CommandSpec,
} from '../../shell/registry';
import { PRESETS, presetById, type Preset } from './presets';

const SHORTCUTS_KEY = 'formshot.shortcuts';
const PRESET_KEY = 'formshot.shortcuts.preset';
const MAX_KEYS = 4;
const MODIFIER_KEYS = new Set(['Shift', 'Control', 'Alt', 'Meta', 'AltGraph', 'CapsLock', 'Fn', 'FnLock', 'Hyper', 'Super', 'OS']);
const NAMED = new Set(['Backspace', 'Delete', 'Enter', 'Escape', 'Space', 'Up', 'Down', 'Left', 'Right', 'Tab', 'Home', 'End', 'PageUp', 'PageDown', 'Insert']);
const MOD_ALIASES: Record<string, 'Alt' | 'Shift' | 'Mod'> = {
  alt: 'Alt', option: 'Alt', opt: 'Alt', shift: 'Shift', mod: 'Mod', ctrl: 'Mod', control: 'Mod', cmd: 'Mod', command: 'Mod', meta: 'Mod', cmdorctrl: 'Mod',
};
export const GROUP_ORDER = ['File', 'Edit', 'View', 'Transform', 'Navigation', 'Scene', 'Render', 'Window', 'Agent', 'App', 'Help'];
export const KEYMAP_FORMAT = 'formshot-keymap';

export function isModifierKey(e: KeyboardEvent): boolean { return MODIFIER_KEYS.has(e.key); }

export function foreignModifier(e: KeyboardEvent): boolean { return isMac ? e.ctrlKey : e.metaKey; }

export function chordOf(e: KeyboardEvent): string | null {
  if (isModifierKey(e) || foreignModifier(e)) return null;
  return comboOf(e);
}

export function normalizeChord(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const text = raw.trim();
  if (!text || text.length > 40) return null;
  const plus = text.endsWith('++') || text === '+';
  const parts = plus ? [...text.slice(0, text === '+' ? 0 : -2).split('+').filter((p) => p !== ''), '+'] : text.split('+');
  if (parts.some((p) => p === '')) return null;
  const keyRaw = parts.pop() as string;
  const mods = new Set<string>();
  for (const p of parts) {
    const m = MOD_ALIASES[p.toLowerCase()];
    if (!m || mods.has(m)) return null;
    mods.add(m);
  }
  let key: string;
  if (/^[a-z]$/i.test(keyRaw)) key = keyRaw.toUpperCase();
  else if (/^f([1-9]|1\d|2[0-4])$/i.test(keyRaw)) key = keyRaw.toUpperCase();
  else if (NAMED.has(keyRaw)) key = keyRaw;
  else if (keyRaw.length === 1 && /\S/.test(keyRaw)) key = keyRaw;
  else return null;
  return (mods.has('Alt') ? 'Alt+' : '') + (mods.has('Shift') ? 'Shift+' : '') + (mods.has('Mod') ? 'Mod+' : '') + key;
}

export const sameKeys = (a: readonly string[], b: readonly string[]): boolean => a.length === b.length && a.every((x, i) => x === b[i]);

export function listed(c: CommandSpec): boolean {
  return c.palette !== false || (c.keys?.length ?? 0) > 0 || defaultKeys(c.id).length > 0;
}

export function editable(): CommandSpec[] { return commands().filter(listed); }

export const keysOf = (id: string): string[] => [...(getCommand(id)?.keys ?? [])];

export function ownerOf(combo: string): CommandSpec | undefined { return commandForCombo(combo); }

function overrides(): Record<string, string[]> {
  try {
    const raw = JSON.parse(localStorage.getItem(SHORTCUTS_KEY) ?? 'null') as unknown;
    return raw && typeof raw === 'object' ? raw as Record<string, string[]> : {};
  } catch {
    return {};
  }
}

let saveError: ((err: unknown) => void) | null = null;
export function onSaveError(fn: (err: unknown) => void): void { saveError = fn; }

function mirror(): void {
  void api.post('/api/settings', { keys: overrides() }).catch((err: unknown) => saveError?.(err));
}

export function currentPreset(): Preset {
  try { return presetById(localStorage.getItem(PRESET_KEY)) ?? PRESETS[0]; } catch { return PRESETS[0]; }
}

function storePreset(p: Preset): void {
  try {
    if (p.id === PRESETS[0].id) localStorage.removeItem(PRESET_KEY);
    else localStorage.setItem(PRESET_KEY, p.id);
  } catch { return; }
}

export function presetTarget(p: Preset): Map<string, string[]> {
  const out = new Map<string, string[]>();
  for (const c of commands()) out.set(c.id, defaultKeys(c.id));
  const claimed = new Set<string>();
  for (const [id, keys] of Object.entries(p.bindings)) {
    if (!getCommand(id)) continue;
    out.set(id, [...keys]);
    for (const k of keys) claimed.add(k);
  }
  for (const [id, keys] of out) {
    if (id in p.bindings && getCommand(id)) continue;
    if (keys.some((k) => claimed.has(k))) out.set(id, keys.filter((k) => !claimed.has(k)));
  }
  return out;
}

export function presetChanged(): boolean {
  const target = presetTarget(currentPreset());
  return editable().some((c) => !sameKeys(c.keys ?? [], target.get(c.id) ?? []));
}

function applyTarget(target: Map<string, string[]>): void {
  resetCommandKeys();
  for (const [id, keys] of target) if (!sameKeys(keysOf(id), keys)) setCommandKeys(id, keys);
}

export function choosePreset(p: Preset): void {
  applyTarget(presetTarget(p));
  storePreset(p);
  mirror();
}

export function resetAll(): void {
  resetCommandKeys();
  storePreset(PRESETS[0]);
  mirror();
}

export interface Plan { id: string; next: string[]; owner: CommandSpec | null; combo: string; old: string | null }

export function planChord(id: string, slot: number, combo: string): Plan | null {
  const mine = keysOf(id);
  if (slot >= 0 && mine[slot] === combo) return null;
  if (mine.includes(combo)) return null;
  const old = slot >= 0 && slot < mine.length ? mine[slot] : null;
  const next = old !== null ? mine.map((k, i) => (i === slot ? combo : k)) : [...mine, combo].slice(0, MAX_KEYS);
  const owner = ownerOf(combo);
  return { id, next, owner: owner && owner.id !== id ? owner : null, combo, old };
}

export type Resolve = 'swap' | 'replace';

export function commitPlan(plan: Plan, how: Resolve = 'replace'): void {
  if (plan.owner) {
    const theirs = plan.owner.keys ?? [];
    const given = how === 'swap' && plan.old !== null ? theirs.map((k) => (k === plan.combo ? plan.old as string : k)) : theirs.filter((k) => k !== plan.combo);
    setCommandKeys(plan.owner.id, given);
  }
  setCommandKeys(plan.id, plan.next);
  mirror();
}

export function clearChord(id: string, slot: number): void {
  const mine = keysOf(id);
  if (slot < 0 || slot >= mine.length) return;
  setCommandKeys(id, mine.filter((_, i) => i !== slot));
  mirror();
}

export function resetTarget(id: string): string[] {
  const target = presetTarget(currentPreset()).get(id);
  return target ?? defaultKeys(id);
}

export function resetTakes(id: string): Array<{ combo: string; owner: CommandSpec }> {
  const out: Array<{ combo: string; owner: CommandSpec }> = [];
  for (const k of resetTarget(id)) {
    const o = ownerOf(k);
    if (o && o.id !== id) out.push({ combo: k, owner: o });
  }
  return out;
}

export function resetCommand(id: string): void {
  const target = resetTarget(id);
  for (const { combo, owner } of resetTakes(id)) setCommandKeys(owner.id, (owner.keys ?? []).filter((k) => k !== combo));
  setCommandKeys(id, target);
  mirror();
}

export function isDefault(id: string): boolean { return sameKeys(keysOf(id), resetTarget(id)); }

export function exportMap(): string {
  const bindings: Record<string, string[]> = {};
  for (const c of editable().sort((a, b) => a.id.localeCompare(b.id))) bindings[c.id] = [...(c.keys ?? [])];
  return JSON.stringify({ format: KEYMAP_FORMAT, version: 1, preset: currentPreset().id, bindings }, null, 2) + '\n';
}

export interface Skip { id: string; keys: string; reason: 'command' | 'chord' | 'twice' | 'many' | 'value' }
export interface ImportReport { applied: number; skipped: Skip[] }

export class KeymapFileError extends Error {}

export function importMap(text: string): ImportReport {
  let raw: unknown;
  try { raw = JSON.parse(text); } catch { throw new KeymapFileError('not json'); }
  const obj = raw && typeof raw === 'object' && !Array.isArray(raw) ? raw as Record<string, unknown> : null;
  if (!obj || obj.format !== KEYMAP_FORMAT || !obj.bindings || typeof obj.bindings !== 'object' || Array.isArray(obj.bindings)) throw new KeymapFileError('not a key map');
  const skipped: Skip[] = [];
  const wanted = new Map<string, string[]>();
  const claimed = new Map<string, string>();
  for (const [id, value] of Object.entries(obj.bindings as Record<string, unknown>)) {
    if (!Array.isArray(value)) { skipped.push({ id, keys: '', reason: 'value' }); continue; }
    const cmd = getCommand(id);
    if (!cmd || !listed(cmd)) { skipped.push({ id, keys: value.filter((v) => typeof v === 'string').join(', '), reason: 'command' }); continue; }
    const keys: string[] = [];
    for (const v of value) {
      const combo = normalizeChord(v);
      if (!combo) { skipped.push({ id, keys: typeof v === 'string' ? v : JSON.stringify(v), reason: 'chord' }); continue; }
      if (keys.includes(combo)) continue;
      if (claimed.has(combo)) { skipped.push({ id, keys: combo, reason: 'twice' }); continue; }
      if (keys.length >= MAX_KEYS) { skipped.push({ id, keys: combo, reason: 'many' }); continue; }
      keys.push(combo);
      claimed.set(combo, id);
    }
    wanted.set(id, keys);
  }
  const target = new Map<string, string[]>();
  for (const c of commands()) target.set(c.id, wanted.get(c.id) ?? (c.keys ?? []).filter((k) => !claimed.has(k) || claimed.get(k) === c.id));
  applyTarget(target);
  const p = typeof obj.preset === 'string' ? presetById(obj.preset) : undefined;
  storePreset(p ?? PRESETS[0]);
  mirror();
  return { applied: wanted.size, skipped };
}

export function groupOf(c: CommandSpec): string { return c.group || 'Other'; }

export function groupRank(g: string): number {
  const i = GROUP_ORDER.indexOf(g);
  return i < 0 ? GROUP_ORDER.length : i;
}
