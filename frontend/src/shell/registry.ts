import type { IconName } from './icons';
import { isMac } from './dom';

export type Disposer = () => void;
export type MountResult = void | Disposer;

export type PanelSlot = 'library' | 'viewport' | 'status';

export interface CommandSpec {
  id: string;
  label: string | (() => string);
  run: (args?: Record<string, unknown>) => unknown;
  keys?: string[];
  icon?: IconName;
  group?: string;
  description?: string;
  enabled?: () => boolean;
  checked?: () => boolean;
  palette?: boolean;
  allowInField?: boolean;
}

export interface PanelSpec {
  id: string;
  slot: PanelSlot;
  order?: number;
  title?: string;
  grow?: boolean;
  overlay?: boolean;
  hidden?: boolean;
  mount: (host: HTMLElement) => MountResult;
}

export interface InspectorPageSpec {
  id: string;
  title: string;
  icon: IconName;
  order?: number;
  when?: () => boolean;
  mount: (host: HTMLElement) => MountResult;
}

export interface SettingsPageSpec {
  id: string;
  title: string;
  icon?: IconName;
  order?: number;
  group?: string;
  keywords?: string[];
  mount: (host: HTMLElement) => MountResult;
}

export interface TopbarButtonSpec {
  id: string;
  command: string;
  zone: 'start' | 'end';
  icon?: IconName;
  label?: string;
  title?: string;
  order?: number;
  primary?: boolean;
}

export type MenuEntry =
  | { command: string; label?: string; section?: number; args?: Record<string, unknown> }
  | { label: string; items: MenuEntry[]; section?: number };

export interface MenuSpec {
  id: string;
  label?: string;
  order?: number;
  items: MenuEntry[];
}

export interface MergedMenu {
  id: string;
  label: string;
  order: number;
  items: MenuEntry[];
}

export type RegistryKind = 'commands' | 'menus' | 'panels' | 'inspector' | 'settings' | 'topbar' | 'state';

const SHORTCUTS_KEY = 'formshot.shortcuts';
const DEFAULT_ORDER = 100;

const listeners = new Map<RegistryKind, Set<() => void>>();
const pending = new Set<RegistryKind>();
let flushQueued = false;

function notify(kind: RegistryKind): void {
  pending.add(kind);
  if (flushQueued) return;
  flushQueued = true;
  queueMicrotask(() => {
    flushQueued = false;
    const kinds = [...pending];
    pending.clear();
    for (const k of kinds) for (const fn of listeners.get(k) ?? []) {
      try { fn(); } catch (err) { console.error(err); }
    }
  });
}

export function onRegistryChange(kind: RegistryKind, fn: () => void): Disposer {
  let set = listeners.get(kind);
  if (!set) { set = new Set(); listeners.set(kind, set); }
  set.add(fn);
  return () => { set?.delete(fn); };
}

export function refreshState(): void { notify('state'); }

class Bag<T extends { id: string; order?: number }> {
  private readonly map = new Map<string, T>();
  private seq = 0;
  private readonly at = new Map<string, number>();
  constructor(private readonly kind: RegistryKind) {}

  add(spec: T): Disposer {
    if (this.map.has(spec.id)) throw new Error(`duplicate ${this.kind} id: ${spec.id}`);
    this.map.set(spec.id, spec);
    this.at.set(spec.id, this.seq++);
    notify(this.kind);
    return () => {
      if (this.map.get(spec.id) !== spec) return;
      this.map.delete(spec.id);
      this.at.delete(spec.id);
      notify(this.kind);
    };
  }

  get(id: string): T | undefined { return this.map.get(id); }

  list(): T[] {
    return [...this.map.values()].sort((a, b) => (a.order ?? DEFAULT_ORDER) - (b.order ?? DEFAULT_ORDER) || (this.at.get(a.id) ?? 0) - (this.at.get(b.id) ?? 0));
  }
}

const panelBag = new Bag<PanelSpec>('panels');
const inspectorBag = new Bag<InspectorPageSpec>('inspector');
const settingsBag = new Bag<SettingsPageSpec>('settings');
const topbarBag = new Bag<TopbarButtonSpec>('topbar');

export const registerPanel = (spec: PanelSpec): Disposer => panelBag.add(spec);
export const panels = (slot?: PanelSlot): PanelSpec[] => panelBag.list().filter((p) => !slot || p.slot === slot);
export const getPanel = (id: string): PanelSpec | undefined => panelBag.get(id);

export const registerInspectorPage = (spec: InspectorPageSpec): Disposer => inspectorBag.add(spec);
export const inspectorPages = (): InspectorPageSpec[] => inspectorBag.list();

export const registerSettingsPage = (spec: SettingsPageSpec): Disposer => settingsBag.add(spec);
export const settingsPages = (): SettingsPageSpec[] => settingsBag.list();

export const registerTopbarButton = (spec: TopbarButtonSpec): Disposer => topbarBag.add(spec);
export const topbarButtons = (zone?: 'start' | 'end'): TopbarButtonSpec[] => topbarBag.list().filter((b) => !zone || b.zone === zone);

export const MENU_ORDER: Readonly<Record<string, number>> = { file: 10, edit: 20, view: 30, scene: 40, render: 50, window: 60, agent: 70, help: 90 };

const menuParts: Array<{ token: number; spec: MenuSpec }> = [];
let menuToken = 0;

export function registerMenu(spec: MenuSpec): Disposer {
  const token = menuToken++;
  menuParts.push({ token, spec });
  notify('menus');
  return () => {
    const i = menuParts.findIndex((p) => p.token === token);
    if (i < 0) return;
    menuParts.splice(i, 1);
    notify('menus');
  };
}

function sectionOf(e: MenuEntry): number { return e.section ?? 0; }

export function menus(): MergedMenu[] {
  const byId = new Map<string, MergedMenu>();
  for (const { spec } of menuParts) {
    let m = byId.get(spec.id);
    if (!m) { m = { id: spec.id, label: spec.label ?? spec.id, order: spec.order ?? MENU_ORDER[spec.id] ?? DEFAULT_ORDER, items: [] }; byId.set(spec.id, m); }
    if (spec.label) m.label = spec.label;
    if (spec.order !== undefined) m.order = spec.order;
    m.items.push(...spec.items);
  }
  for (const m of byId.values()) m.items = m.items.map((e, i) => ({ e, i })).sort((a, b) => sectionOf(a.e) - sectionOf(b.e) || a.i - b.i).map((x) => x.e);
  return [...byId.values()].sort((a, b) => a.order - b.order);
}

export const menuBarMenus = (): MergedMenu[] => menus().filter((m) => !m.id.startsWith('context.'));
export const getMenu = (id: string): MergedMenu | undefined => menus().find((m) => m.id === id);

const CODE_KEYS: Record<string, string> = {
  BracketLeft: '[', BracketRight: ']', Equal: '=', Minus: '-', NumpadAdd: '=', NumpadSubtract: '-',
  Backspace: 'Backspace', Delete: 'Delete', Enter: 'Enter', Escape: 'Escape', Space: 'Space',
  ArrowUp: 'Up', ArrowDown: 'Down', ArrowLeft: 'Left', ArrowRight: 'Right', Slash: '/', Tab: 'Tab',
  Comma: ',', Period: '.', Backquote: '`', Home: 'Home', End: 'End', PageUp: 'PageUp', PageDown: 'PageDown',
};

export function comboOf(e: KeyboardEvent): string {
  let key: string;
  if (/^Key[A-Z]$/.test(e.code)) key = e.code.slice(3);
  else if (/^Digit\d$/.test(e.code)) key = e.code.slice(5);
  else if (/^Numpad\d$/.test(e.code)) key = e.code.slice(6);
  else if (/^F\d{1,2}$/.test(e.code)) key = e.code;
  else if (e.code in CODE_KEYS) key = CODE_KEYS[e.code];
  else key = e.key;
  const mod = isMac ? e.metaKey : e.ctrlKey;
  return (e.altKey ? 'Alt+' : '') + (e.shiftKey ? 'Shift+' : '') + (mod ? 'Mod+' : '') + key;
}

const GLYPHS: Record<string, string> = {
  Mod: '⌘', Shift: '⇧', Alt: '⌥', Backspace: '⌫', Delete: '⌦', Enter: '↩',
  Up: '↑', Down: '↓', Left: '←', Right: '→', Escape: 'Esc',
};

export function formatKeys(combo: string): string {
  const parts = combo.endsWith('++') ? [...combo.slice(0, -2).split('+'), '+'] : combo.split('+');
  if (isMac) return parts.map((p) => GLYPHS[p] ?? p).join('');
  return parts.map((p) => (p === 'Mod' ? 'Ctrl' : p)).join('+');
}

const commandMap = new Map<string, CommandSpec>();
const byKey = new Map<string, CommandSpec>();
const defaults = new Map<string, string[]>();
const runListeners = new Set<(cmd: CommandSpec, args: Record<string, unknown> | undefined) => void>();

function savedKeys(): Record<string, string[]> {
  try {
    const raw = JSON.parse(localStorage.getItem(SHORTCUTS_KEY) ?? 'null');
    return raw && typeof raw === 'object' ? raw as Record<string, string[]> : {};
  } catch {
    return {};
  }
}

function bind(cmd: CommandSpec): void {
  for (const k of cmd.keys ?? []) {
    const had = byKey.get(k);
    if (had && had !== cmd) had.keys = (had.keys ?? []).filter((x) => x !== k);
    byKey.set(k, cmd);
  }
}

export function registerCommand(spec: CommandSpec): Disposer {
  if (commandMap.has(spec.id)) throw new Error(`duplicate command: ${spec.id}`);
  const cmd: CommandSpec = { ...spec, keys: [...(spec.keys ?? [])] };
  defaults.set(cmd.id, [...(cmd.keys ?? [])]);
  const saved = savedKeys()[cmd.id];
  if (Array.isArray(saved)) cmd.keys = saved.filter((k) => typeof k === 'string');
  commandMap.set(cmd.id, cmd);
  bind(cmd);
  notify('commands');
  return () => {
    if (commandMap.get(cmd.id) !== cmd) return;
    commandMap.delete(cmd.id);
    for (const k of cmd.keys ?? []) if (byKey.get(k) === cmd) byKey.delete(k);
    notify('commands');
  };
}

export function registerCommands(specs: CommandSpec[]): Disposer {
  const offs = specs.map(registerCommand);
  return () => { for (const off of offs) off(); };
}

export const getCommand = (id: string): CommandSpec | undefined => commandMap.get(id);
export const commands = (): CommandSpec[] => [...commandMap.values()];
export const commandForCombo = (combo: string): CommandSpec | undefined => byKey.get(combo);
export const commandLabel = (cmd: CommandSpec): string => (typeof cmd.label === 'function' ? cmd.label() : cmd.label);
export const commandEnabled = (cmd: CommandSpec): boolean => (cmd.enabled ? cmd.enabled() : true);
export const commandChecked = (cmd: CommandSpec): boolean | undefined => (cmd.checked ? cmd.checked() : undefined);
export const keyLabel = (cmd: CommandSpec): string => (cmd.keys && cmd.keys.length ? formatKeys(cmd.keys[0]) : '');
export const defaultKeys = (id: string): string[] => [...(defaults.get(id) ?? [])];

export function setCommandKeys(id: string, keys: string[]): void {
  const cmd = commandMap.get(id);
  if (!cmd) return;
  for (const k of cmd.keys ?? []) if (byKey.get(k) === cmd) byKey.delete(k);
  cmd.keys = [...keys];
  bind(cmd);
  persistKeys();
  notify('commands');
}

export function resetCommandKeys(): void {
  byKey.clear();
  for (const cmd of commandMap.values()) { cmd.keys = defaultKeys(cmd.id); bind(cmd); }
  try { localStorage.removeItem(SHORTCUTS_KEY); } catch { return; }
  notify('commands');
}

function persistKeys(): void {
  const out: Record<string, string[]> = {};
  for (const [id, cmd] of commandMap) {
    const d = defaults.get(id) ?? [], k = cmd.keys ?? [];
    if (d.length !== k.length || d.some((x, i) => x !== k[i])) out[id] = [...k];
  }
  try { localStorage.setItem(SHORTCUTS_KEY, JSON.stringify(out)); } catch { return; }
}

export function onCommandRun(fn: (cmd: CommandSpec, args: Record<string, unknown> | undefined) => void): Disposer {
  runListeners.add(fn);
  return () => { runListeners.delete(fn); };
}

export function runCommand(id: string, args?: Record<string, unknown>): boolean {
  const cmd = commandMap.get(id);
  if (!cmd || !commandEnabled(cmd)) return false;
  try {
    const out = cmd.run(args);
    if (out instanceof Promise) out.catch((err: unknown) => console.error(`command ${id} failed`, err));
  } catch (err) {
    console.error(`command ${id} failed`, err);
    return false;
  }
  for (const fn of runListeners) fn(cmd, args);
  notify('state');
  return true;
}

export async function callCommand(id: string, args?: Record<string, unknown>): Promise<{ ran: boolean; result?: unknown }> {
  const cmd = commandMap.get(id);
  if (!cmd || !commandEnabled(cmd)) return { ran: false };
  const result = await cmd.run(args);
  for (const fn of runListeners) fn(cmd, args);
  notify('state');
  return { ran: true, result };
}

export const registry = {
  registerPanel, registerInspectorPage, registerSettingsPage, registerTopbarButton, registerMenu, registerCommand, registerCommands,
  panels, getPanel, inspectorPages, settingsPages, topbarButtons, menus, menuBarMenus, getMenu,
  commands, getCommand, commandForCombo, commandLabel, commandEnabled, commandChecked, keyLabel, defaultKeys,
  setCommandKeys, resetCommandKeys, runCommand, callCommand, onCommandRun, onRegistryChange, refreshState, comboOf, formatKeys,
};

export type Registry = typeof registry;
