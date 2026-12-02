import type { ModuleContext } from './app-shell';
import { api, ApiError } from './api';
import { confirmDialog } from './dialog';
import { el, inTauri, isMac, patchList, q, setAttr, setChecked, setClass, setDisabled, setHidden, setText, setTitle, setValue } from './dom';
import { hasIcon, icon } from './icons';
import { language, languages, setLanguage, t } from '../i18n';
import { isLang } from '../i18n/langs';
import { comboOf, commandChecked, commandEnabled, commandForCombo, commandLabel, commands, defaultKeys, formatKeys, getCommand, resetCommandKeys, runCommand, setCommandKeys, type CommandSpec } from './registry';
import { DEFAULT_ACCENT, THEMES, currentAccent, currentTheme, motionPref, setAccent, setAccentIntensity, setMotion, setTheme, type Motion } from './themes';
import { toast } from './toast';

export type PageId = 'general' | 'interface' | 'workspace' | 'keyboard' | 'rendering' | 'agents' | 'about';
export type Value = string | number | boolean;
export type Store = 'local' | 'service' | 'render' | 'prefs' | 'live';
export type Control = 'toggle' | 'select' | 'segment' | 'number' | 'slider' | 'text' | 'command' | 'action' | 'note' | 'block';
export type Block = 'themes' | 'accent' | 'folders' | 'reset' | 'shortcuts' | 'programs' | 'mcp' | 'about' | 'notices' | 'device';
export type Option = readonly [value: string, label: string, off?: string];

export interface PageDef { id: PageId; title: string; icon: string; order: number }

export interface SettingDef {
  id: string;
  page: PageId;
  group: string;
  label: string;
  description?: string;
  control: Control;
  def?: Value;
  store?: Store;
  key?: string;
  options?: readonly Option[] | (() => readonly Option[]);
  literal?: boolean;
  min?: number;
  max?: number;
  step?: number;
  unit?: string;
  placeholder?: string;
  button?: string;
  command?: string;
  block?: Block;
  off?: string | (() => string | null);
  read?: () => Value;
  apply?: (v: Value) => void;
}

export interface Row { el: HTMLElement; sync(): void }

export interface BlockEnv {
  ctx: ModuleContext;
  sync(): void;
  onClose(fn: () => void): void;
  isOpen(): boolean;
}

export const PREFS_KEY = 'formshot.prefs';
export const RAIL_KEY = 'formshot.prefsRailCollapsed';
const SHORTCUTS_KEY = 'formshot.shortcuts';
const UI_STORE = 'nodemode_ui_settings';
const MCP_ADDRESS = 'http://127.0.0.1:8300/mcp';
const ACCENTS = ['#f97316', '#ef4444', '#ec4899', '#a855f7', '#6366f1', '#3b82f6', '#14b8a6', '#22c55e', '#eab308'];
const PROGRAMS: ReadonlyArray<readonly [string, string]> = [['claude', 'Claude Code'], ['codex', 'Codex'], ['cursor', 'Cursor'], ['antigravity', 'Antigravity']];

const svgOf = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const LOCAL_ICONS: Record<string, string> = {
  interface: svgOf('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 9h18"/><path d="M6.5 6.5h.01M9 6.5h.01"/><path d="M7 13h10M7 16h6"/>'),
  workspace: svgOf('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M9 4v16M9 12h12"/>'),
  keyboard: svgOf('<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6.5 10h.01M10 10h.01M13.5 10h.01M17 10h.01M7.5 14h9"/>'),
  fold: svgOf('<path d="M11 6l-6 6 6 6M19 6l-6 6 6 6"/>'),
};

export function pageIcon(name: string, size = 16): string {
  if (hasIcon(name)) return icon(name, size);
  return `<span class="fsh-icon" style="width:${size}px;height:${size}px" aria-hidden="true">${LOCAL_ICONS[name] ?? LOCAL_ICONS.interface}</span>`;
}

export const PAGES: readonly PageDef[] = [
  { id: 'general', title: 'General', icon: 'sliders', order: 10 },
  { id: 'interface', title: 'Interface', icon: 'interface', order: 20 },
  { id: 'workspace', title: 'Workspace', icon: 'workspace', order: 30 },
  { id: 'keyboard', title: 'Keyboard Shortcuts', icon: 'keyboard', order: 40 },
  { id: 'rendering', title: 'Rendering', icon: 'render', order: 50 },
  { id: 'agents', title: 'Agent Programs', icon: 'terminal', order: 75 },
  { id: 'about', title: 'About', icon: 'info', order: 990 },
];

function readIntensity(): number {
  try {
    const raw = JSON.parse(localStorage.getItem(UI_STORE) ?? 'null') as { intensity?: unknown } | null;
    const v = raw && typeof raw.intensity === 'number' ? raw.intensity : 1;
    return Number.isFinite(v) ? v : 1;
  } catch {
    return 1;
  }
}

const menusOff = (): string | null => (isMac && inTauri() ? null : 'Only for the macOS desktop app');

function engineViewport(args: Record<string, unknown>): void {
  void api.dispatch('render.viewport', args).catch(() => undefined);
}

export const SETTINGS: readonly SettingDef[] = [
  { id: 'homeAtLaunch', page: 'general', group: 'Startup', label: 'Show Home screen at launch', control: 'toggle', def: true, store: 'local' },
  { id: 'homeOnLastClose', page: 'general', group: 'Startup', label: 'Show Home screen when the last project closes', control: 'toggle', def: true, store: 'local' },
  { id: 'updateAtStart', page: 'general', group: 'Startup', label: 'Look for updates at start', control: 'toggle', def: false, store: 'local', off: 'Not available yet' },
  { id: 'autosave', page: 'general', group: 'Saving', label: 'Save projects as you work', control: 'toggle', def: true, store: 'service' },
  { id: 'author', page: 'general', group: 'Saving', label: 'Author', control: 'text', def: '', store: 'service', placeholder: 'Your name, written into exported files' },
  { id: 'folders', page: 'general', group: 'Folders', label: 'Folders', control: 'block', block: 'folders' },
  { id: 'reset', page: 'general', group: 'Reset', label: 'Reset', control: 'block', block: 'reset' },

  { id: 'theme', page: 'interface', group: 'Theme', label: 'Theme', control: 'block', block: 'themes' },
  { id: 'accent', page: 'interface', group: 'Theme', label: 'Accent', control: 'block', block: 'accent' },
  { id: 'accentIntensity', page: 'interface', group: 'Theme', label: 'Accent intensity (%)', control: 'slider', def: 100, min: 0, max: 150, step: 5, store: 'live',
    read: () => Math.round(readIntensity() * 100), apply: (v) => setAccentIntensity(Number(v) / 100) },
  { id: 'themeNote', page: 'interface', group: 'Theme', label: 'Theme and accent are shared with the other Form apps on this device.', control: 'note' },
  { id: 'language', page: 'interface', group: 'Language and Motion', label: 'Language', control: 'select', def: 'en', store: 'live', literal: true,
    options: () => languages().map(([code, name]) => [code, name] as const), read: () => language(), apply: (v) => { if (isLang(v) && v !== language()) setLanguage(v); },
    description: 'FormShot reloads in the new language.' },
  { id: 'motion', page: 'interface', group: 'Language and Motion', label: 'Animations', control: 'segment', def: 'system', store: 'live',
    options: [['system', 'Follow the system'], ['reduce', 'Reduced'], ['full', 'Full']], read: () => motionPref(), apply: (v) => setMotion(v as Motion) },

  { id: 'showLibrary', page: 'workspace', group: 'Panels', label: 'Show the Library', control: 'command', command: 'view.toggleLibrary' },
  { id: 'showInspector', page: 'workspace', group: 'Panels', label: 'Show the Inspector', control: 'command', command: 'view.toggleInspector' },
  { id: 'showDock', page: 'workspace', group: 'Panels', label: 'Show the agent dock', control: 'command', command: 'view.dock' },
  { id: 'menusInWindow', page: 'workspace', group: 'Window', label: 'Menus in the window', control: 'command', command: 'view.menusInWindow', off: menusOff,
    description: 'The macOS desktop app otherwise keeps its menus in the system menu bar.' },

  { id: 'shortcuts', page: 'keyboard', group: 'Shortcuts', label: 'Shortcuts', control: 'block', block: 'shortcuts' },

  { id: 'renderDevice', page: 'rendering', group: 'Device', label: 'Render device', control: 'block', block: 'device', def: 'cpu', store: 'render', key: 'device',
    description: 'Where previews and final renders are drawn. The choice belongs to this computer and is never saved in the project.' },
  { id: 'viewportQuality', page: 'rendering', group: 'Viewport', label: 'Viewport quality', control: 'segment', def: 'balanced', store: 'render', key: 'viewportQuality',
    options: [['smooth', 'Smooth'], ['balanced', 'Balanced'], ['sharp', 'Sharp']], apply: (v) => engineViewport({ quality: v }),
    description: 'How long a viewport frame may take while the camera moves: smooth stays fluid, sharp keeps more detail.' },
  { id: 'adaptiveSampling', page: 'rendering', group: 'Viewport', label: 'Adaptive sampling', control: 'toggle', def: true, store: 'render', key: 'adaptiveSampling',
    apply: (v) => engineViewport({ adaptive: v === true }),
    description: 'Spends samples where the viewport is still noisy and stops where it is clean.' },
  { id: 'renderSamples', page: 'rendering', group: 'Quality', label: 'Default samples', control: 'number', def: 128, min: 1, max: 65536, step: 1, store: 'render', key: 'samples',
    description: 'How many samples a new render takes before it stops.' },
  { id: 'viewportDenoise', page: 'rendering', group: 'Quality', label: 'Denoise the viewport', control: 'toggle', def: true, store: 'render', key: 'viewportDenoise',
    description: 'Smooths the viewport preview while it refines.' },

  { id: 'mcp', page: 'agents', group: 'Connection', label: 'MCP address', control: 'block', block: 'mcp' },
  { id: 'claudeBin', page: 'agents', group: 'Claude Code', label: 'Program', control: 'text', def: '', store: 'prefs', placeholder: 'Found automatically; or the full path to claude' },
  { id: 'claudeFolder', page: 'agents', group: 'Claude Code', label: 'Starts in folder', control: 'text', def: '', store: 'prefs', placeholder: 'The FormShot Agent folder' },
  { id: 'claudeFirstMessage', page: 'agents', group: 'Claude Code', label: 'First message', control: 'text', def: '', store: 'prefs', placeholder: 'Sent when Claude Code opens, if set' },
  { id: 'programs', page: 'agents', group: 'Other Programs', label: 'Found on this computer', control: 'block', block: 'programs' },
  { id: 'codexBin', page: 'agents', group: 'Other Programs', label: 'Codex', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program' },
  { id: 'cursorBin', page: 'agents', group: 'Other Programs', label: 'Cursor', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program' },
  { id: 'antigravityBin', page: 'agents', group: 'Other Programs', label: 'Antigravity', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program' },
  { id: 'externalEditor', page: 'agents', group: 'Other Apps', label: 'External image editor', control: 'text', def: '', store: 'prefs', placeholder: 'The default app for PNG files' },

  { id: 'about', page: 'about', group: 'FormShot', label: 'FormShot', control: 'block', block: 'about' },
  { id: 'checkUpdates', page: 'about', group: 'Updates', label: 'Check for updates', control: 'action', button: 'Check Now', command: 'help.checkUpdates',
    off: () => (getCommand('help.checkUpdates') ? null : 'Only in the desktop app') },
  { id: 'notices', page: 'about', group: 'Notices', label: 'Third-party notices', control: 'block', block: 'notices' },
];

const BY_ID = new Map(SETTINGS.map((d) => [d.id, d]));
const PERSISTED: ReadonlySet<Store> = new Set<Store>(['local', 'service', 'render']);

let cache: Record<string, Value> | null = null;
const dirty = new Set<string>();

function local(): Record<string, Value> {
  if (cache) return cache;
  try {
    const raw = JSON.parse(localStorage.getItem(PREFS_KEY) ?? 'null') as unknown;
    cache = raw && typeof raw === 'object' && !Array.isArray(raw) ? raw as Record<string, Value> : {};
  } catch {
    cache = {};
  }
  return cache;
}

function remember(id: string, v: Value, persist: boolean): void {
  const next = { ...local(), [id]: v };
  cache = next;
  if (!persist) return;
  try { localStorage.setItem(PREFS_KEY, JSON.stringify(next)); } catch { return; }
}

export function optionsOf(def: SettingDef): readonly Option[] {
  return typeof def.options === 'function' ? def.options() : def.options ?? [];
}

export function offReason(def: SettingDef): string | null {
  return typeof def.off === 'function' ? def.off() : def.off ?? null;
}

function coerce(def: SettingDef, v: unknown): Value {
  const d = def.def ?? '';
  switch (def.control) {
    case 'toggle': return typeof v === 'boolean' ? v : d;
    case 'number':
    case 'slider': {
      const n = typeof v === 'number' ? v : typeof v === 'string' && v.trim() ? Number(v) : Number.NaN;
      if (!Number.isFinite(n)) return d;
      const step = def.step ?? 1;
      const snapped = Math.round(n / step) * step;
      return Math.min(def.max ?? Infinity, Math.max(def.min ?? -Infinity, Number(snapped.toFixed(6))));
    }
    case 'select':
    case 'segment': {
      const s = String(v ?? '');
      return optionsOf(def).some(([value, , off]) => value === s && !off) ? s : d;
    }
    default: return typeof v === 'string' ? v : d;
  }
}

export function readSetting(id: string): Value | undefined {
  const def = BY_ID.get(id);
  if (!def || !def.store) return undefined;
  if (def.read) return coerce(def, def.read());
  return coerce(def, local()[id]);
}

export function allSettings(): Record<string, Value> {
  const out: Record<string, Value> = {};
  for (const def of SETTINGS) {
    if (!def.store) continue;
    const v = readSetting(def.id);
    if (v !== undefined) out[def.id] = v;
  }
  return out;
}

function renderPatch(): Record<string, Value> {
  const out: Record<string, Value> = {};
  for (const d of SETTINGS) if (d.store === 'render') out[d.key ?? d.id] = readSetting(d.id) as Value;
  return out;
}

function errText(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

async function persist(def: SettingDef, v: Value): Promise<void> {
  const key = def.key ?? def.id;
  if (def.store === 'service') await api.post('/api/settings', { [key]: v });
  else if (def.store === 'render') await api.post('/api/settings', { render: renderPatch() });
  else if (def.store === 'prefs') await api.cmd('prefs.set', { values: { [key]: v } });
}

let announce: (id: string, value: Value) => void = () => undefined;

export function onSettingChange(fn: (id: string, value: Value) => void): void { announce = fn; }

export function writeSetting(id: string, raw: unknown): Value | undefined {
  const def = BY_ID.get(id);
  if (!def || !def.store || offReason(def)) return undefined;
  const v = coerce(def, raw);
  if (def.store !== 'live') remember(id, v, PERSISTED.has(def.store));
  dirty.add(id);
  def.apply?.(v);
  announce(id, v);
  void persist(def, v).catch((err: unknown) => toast(t('Could not save the preference: {error}', { error: errText(err) }), 'error'));
  return v;
}

export async function loadRemote(): Promise<boolean> {
  dirty.clear();
  const [s, p] = await Promise.allSettled([
    api.get<Record<string, unknown>>('/api/settings'),
    api.cmd<Record<string, unknown>>('prefs.get'),
  ]);
  const take = (def: SettingDef, raw: unknown): void => {
    if (raw === undefined || dirty.has(def.id)) return;
    remember(def.id, coerce(def, raw), PERSISTED.has(def.store ?? 'live'));
  };
  const settings = s.status === 'fulfilled' && s.value && typeof s.value === 'object' ? s.value : null;
  const render = settings && settings.render && typeof settings.render === 'object' ? settings.render as Record<string, unknown> : {};
  const prefs = p.status === 'fulfilled' && p.value && typeof p.value === 'object' ? p.value : null;
  for (const def of SETTINGS) {
    const key = def.key ?? def.id;
    if (def.store === 'service' && settings) take(def, settings[key]);
    else if (def.store === 'render' && settings) take(def, render[key]);
    else if (def.store === 'prefs' && prefs) take(def, prefs[key]);
  }
  return s.status === 'fulfilled';
}

function shortcutOverrides(): Record<string, string[]> {
  try {
    const raw = JSON.parse(localStorage.getItem(SHORTCUTS_KEY) ?? 'null') as unknown;
    return raw && typeof raw === 'object' ? raw as Record<string, string[]> : {};
  } catch {
    return {};
  }
}

function saveKeys(): void {
  void api.post('/api/settings', { keys: shortcutOverrides() }).catch((err: unknown) => toast(t('Could not save the preference: {error}', { error: errText(err) }), 'error'));
}

async function copy(text: string): Promise<void> {
  if (!text) return;
  try {
    await navigator.clipboard.writeText(text);
    toast('Copied');
  } catch {
    toast('The clipboard is not available', 'error');
  }
}

function label(def: SettingDef): string {
  return def.literal && def.control !== 'select' ? def.label : t(def.label);
}

function fieldHead(def: SettingDef): string {
  return `<span class="fsh-settings-text"><span class="fsh-settings-name"${def.literal ? ' translate="no"' : ''}></span><span class="fsh-settings-desc" hidden></span></span>`;
}

function paintHead(root: HTMLElement, def: SettingDef): void {
  setText(q(root, '.fsh-settings-name'), label(def));
  const desc = q(root, '.fsh-settings-desc');
  const off = offReason(def);
  const text = [def.description ? t(def.description) : '', off ? t(off) : ''].filter(Boolean).join(' ');
  setText(desc, text);
  setHidden(desc, !text);
  setClass(root, 'is-off', !!off);
}

function toggleRow(def: SettingDef, get: () => boolean, set: (on: boolean) => void, hide: () => boolean = () => false, disabled: () => boolean = () => false): Row {
  const root = el(`<label class="fsh-settings-field is-toggle">${fieldHead(def)}<span class="fsh-settings-switch"><input type="checkbox" role="switch"><span class="fsh-settings-track" aria-hidden="true"></span></span></label>`);
  const box = q<HTMLInputElement>(root, 'input');
  box.setAttribute('aria-label', label(def));
  box.addEventListener('change', () => set(box.checked));
  return {
    el: root,
    sync: () => {
      paintHead(root, def);
      setHidden(root, hide());
      setDisabled(box, !!offReason(def) || disabled());
      setChecked(box, get());
    },
  };
}

function selectRow(def: SettingDef): Row {
  const root = el(`<label class="fsh-settings-field">${fieldHead(def)}<select class="fsh-input fsh-settings-select"></select></label>`);
  const sel = q<HTMLSelectElement>(root, 'select');
  if (def.literal) sel.setAttribute('translate', 'no');
  sel.setAttribute('aria-label', label(def));
  for (const [value, text, off] of optionsOf(def)) {
    const o = document.createElement('option');
    o.value = value;
    o.textContent = def.literal ? text : off ? `${t(text)} (${t(off)})` : t(text);
    o.disabled = !!off;
    sel.appendChild(o);
  }
  sel.addEventListener('change', () => { writeSetting(def.id, sel.value); });
  return { el: root, sync: () => { paintHead(root, def); setDisabled(sel, !!offReason(def)); setValue(sel, String(readSetting(def.id))); } };
}

function segmentRow(def: SettingDef): Row {
  const root = el(`<div class="fsh-settings-field">${fieldHead(def)}<div class="fsh-settings-seg" role="radiogroup"></div></div>`);
  const group = q(root, '.fsh-settings-seg');
  group.setAttribute('aria-label', label(def));
  const buttons = optionsOf(def).map(([value, text, off]) => {
    const b = el<HTMLButtonElement>('<button type="button" role="radio"></button>');
    b.dataset.value = value;
    setText(b, t(text));
    if (off) { b.disabled = true; b.title = t(off); }
    group.appendChild(b);
    return b;
  });
  group.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-value]');
    if (b && !b.disabled) { writeSetting(def.id, b.dataset.value); paint(); }
  });
  group.addEventListener('keydown', (e) => {
    if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
    e.preventDefault();
    const live = buttons.filter((b) => !b.disabled);
    const at = live.findIndex((b) => b.dataset.value === String(readSetting(def.id)));
    const next = live[(at + (e.key === 'ArrowRight' ? 1 : live.length - 1)) % live.length];
    if (!next) return;
    writeSetting(def.id, next.dataset.value);
    paint();
    next.focus();
  });
  const paint = (): void => {
    const v = String(readSetting(def.id));
    for (const b of buttons) {
      const on = b.dataset.value === v;
      setClass(b, 'is-active', on);
      setAttr(b, 'aria-checked', String(on));
      const stop = on ? 0 : -1;
      if (b.tabIndex !== stop) b.tabIndex = stop;
    }
  };
  return { el: root, sync: () => { paintHead(root, def); paint(); } };
}

function numberRow(def: SettingDef): Row {
  const unit = def.unit ? `<span class="fsh-settings-unit"></span>` : '';
  const root = el(`<label class="fsh-settings-field">${fieldHead(def)}<span class="fsh-settings-num"><input class="fsh-input fsh-tabular" type="number" min="${def.min ?? ''}" max="${def.max ?? ''}" step="${def.step ?? 1}">${unit}</span></label>`);
  const box = q<HTMLInputElement>(root, 'input');
  box.setAttribute('aria-label', label(def));
  if (def.unit) setText(q(root, '.fsh-settings-unit'), t(def.unit));
  box.addEventListener('change', () => { const v = writeSetting(def.id, box.value); box.value = String(v ?? readSetting(def.id)); });
  return { el: root, sync: () => { paintHead(root, def); setDisabled(box, !!offReason(def)); setValue(box, String(readSetting(def.id))); } };
}

function sliderRow(def: SettingDef): Row {
  const root = el(`<div class="fsh-settings-field">${fieldHead(def)}<span class="fsh-settings-slider"><input type="range" min="${def.min ?? 0}" max="${def.max ?? 100}" step="${def.step ?? 1}"><input class="fsh-input fsh-tabular" type="number" min="${def.min ?? 0}" max="${def.max ?? 100}" step="${def.step ?? 1}"></span></div>`);
  const range = q<HTMLInputElement>(root, 'input[type="range"]');
  const box = q<HTMLInputElement>(root, 'input[type="number"]');
  range.setAttribute('aria-label', label(def));
  box.setAttribute('aria-label', label(def));
  const fill = (): void => {
    const lo = Number(range.min), span = Number(range.max) - lo;
    const pct = span > 0 ? Math.min(100, Math.max(0, ((range.valueAsNumber - lo) / span) * 100)) : 0;
    range.style.setProperty('--fsh-settings-pct', `${pct}%`);
  };
  range.addEventListener('input', () => { const v = writeSetting(def.id, range.value); box.value = String(v ?? range.value); fill(); });
  box.addEventListener('change', () => { const v = writeSetting(def.id, box.value); range.value = box.value = String(v ?? readSetting(def.id)); fill(); });
  return {
    el: root,
    sync: () => {
      paintHead(root, def);
      const v = String(readSetting(def.id));
      setValue(range, v);
      setValue(box, v);
      fill();
    },
  };
}

function textRow(def: SettingDef): Row {
  const root = el(`<label class="fsh-settings-field">${fieldHead(def)}<input class="fsh-input fsh-settings-textbox" type="text" spellcheck="false" data-no-i18n></label>`);
  const box = q<HTMLInputElement>(root, 'input');
  box.setAttribute('aria-label', label(def));
  if (def.placeholder) box.placeholder = t(def.placeholder);
  box.addEventListener('change', () => { writeSetting(def.id, box.value.trim()); });
  return { el: root, sync: () => { paintHead(root, def); setDisabled(box, !!offReason(def)); setValue(box, String(readSetting(def.id))); } };
}

function commandRow(def: SettingDef): Row {
  const id = def.command ?? '';
  const cmd = (): CommandSpec | undefined => getCommand(id);
  return toggleRow(def, () => { const c = cmd(); return !!c && commandChecked(c) === true; }, () => { runCommand(id); },
    () => !cmd(), () => { const c = cmd(); return !c || !commandEnabled(c); });
}

function actionRow(def: SettingDef): Row {
  const root = el(`<div class="fsh-settings-field">${fieldHead(def)}<button class="fsh-btn is-sm" type="button"></button></div>`);
  const b = q<HTMLButtonElement>(root, 'button');
  setText(b, t(def.button ?? 'Open...'));
  if (def.command) b.dataset.cmd = def.command;
  return { el: root, sync: () => { paintHead(root, def); setDisabled(b, !!offReason(def) || (!!def.command && !getCommand(def.command))); } };
}

function noteRow(def: SettingDef): Row {
  const root = el('<p class="fsh-settings-note"></p>');
  setText(root, t(def.label));
  return { el: root, sync: () => undefined };
}

function themesBlock(): Row {
  const root = el('<div class="fsh-settings-field is-top"><span class="fsh-settings-text"><span class="fsh-settings-name"></span></span><div class="fsh-settings-themes"><div class="fsh-settings-theme-grid" role="group"></div><div class="fsh-settings-theme-name"></div></div></div>');
  setText(q(root, '.fsh-settings-name'), t('Theme'));
  const grid = q(root, '.fsh-settings-theme-grid');
  grid.setAttribute('aria-label', t('Theme'));
  const name = q(root, '.fsh-settings-theme-name');
  for (const [id, text, , colors] of THEMES) {
    const b = el<HTMLButtonElement>('<button class="fsh-settings-swatch" type="button" aria-pressed="false"><span class="fsh-settings-swatch-ink"></span></button>');
    b.dataset.themeId = id;
    b.title = t(text);
    b.setAttribute('aria-label', t(text));
    b.style.background = colors[1];
    b.style.borderColor = colors[3];
    (b.firstElementChild as HTMLElement).style.background = colors[5];
    grid.appendChild(b);
  }
  grid.addEventListener('click', (e) => {
    const id = (e.target as HTMLElement).closest<HTMLElement>('[data-theme-id]')?.dataset.themeId;
    if (id) setTheme(id);
  });
  return {
    el: root,
    sync: () => {
      const active = currentTheme(), accent = currentAccent();
      for (const b of Array.from(grid.children) as HTMLElement[]) {
        const id = b.dataset.themeId ?? '';
        const on = id === active;
        setClass(b, 'is-active', on);
        setAttr(b, 'aria-pressed', String(on));
        const border = on ? accent : THEMES.find(([k]) => k === id)?.[3][3] ?? '';
        if (b.dataset.border !== border) { b.dataset.border = border; b.style.borderColor = border; }
      }
      setText(name, t(THEMES.find(([k]) => k === active)?.[1] ?? ''));
    },
  };
}

function accentBlock(): Row {
  const root = el('<div class="fsh-settings-field"><span class="fsh-settings-text"><span class="fsh-settings-name"></span></span><div class="fsh-settings-accents"></div></div>');
  setText(q(root, '.fsh-settings-name'), t('Accent'));
  const row = q(root, '.fsh-settings-accents');
  for (const hex of ACCENTS) {
    const b = el<HTMLButtonElement>('<button class="fsh-settings-accent" type="button" aria-pressed="false"></button>');
    b.dataset.accent = hex;
    b.style.background = hex;
    b.title = hex === DEFAULT_ACCENT ? t('Default accent') : hex;
    b.setAttribute('aria-label', b.title);
    row.appendChild(b);
  }
  const custom = el<HTMLLabelElement>('<label class="fsh-settings-accent-custom"><input type="color"></label>');
  const color = q<HTMLInputElement>(custom, 'input');
  custom.title = t('Custom accent color');
  color.setAttribute('aria-label', custom.title);
  row.appendChild(custom);
  row.addEventListener('click', (e) => {
    const hex = (e.target as HTMLElement).closest<HTMLElement>('[data-accent]')?.dataset.accent;
    if (hex) setAccent(hex);
  });
  color.addEventListener('input', () => setAccent(color.value));
  return {
    el: root,
    sync: () => {
      const c = currentAccent().toLowerCase();
      let preset = false;
      for (const b of Array.from(row.querySelectorAll<HTMLElement>('[data-accent]'))) {
        const on = b.dataset.accent === c;
        preset ||= on;
        setClass(b, 'is-active', on);
        setAttr(b, 'aria-pressed', String(on));
      }
      setClass(custom, 'is-active', !preset);
      if (color.value !== c) color.value = c;
    },
  };
}

function pathRow(text: string): { el: HTMLElement; set(v: string, hint: string): void } {
  const root = el('<div class="fsh-settings-field"><span class="fsh-settings-text"><span class="fsh-settings-name"></span></span><span class="fsh-settings-path"><input class="fsh-input" type="text" readonly spellcheck="false" data-no-i18n><button class="fsh-btn is-sm" type="button"></button></span></div>');
  setText(q(root, '.fsh-settings-name'), t(text));
  const box = q<HTMLInputElement>(root, 'input');
  box.setAttribute('aria-label', t(text));
  const b = q<HTMLButtonElement>(root, 'button');
  setText(b, t('Copy'));
  b.addEventListener('click', () => void copy(box.value));
  return {
    el: root,
    set: (v, hint) => {
      setValue(box, v);
      if (box.placeholder !== hint) box.placeholder = hint;
      setTitle(box, v);
      setDisabled(b, !v);
    },
  };
}

function foldersBlock(env: BlockEnv): Row {
  const root = el('<div class="fsh-settings-stack"></div>');
  const data = pathRow('Data folder');
  const projects = pathRow('Projects folder');
  const note = el('<p class="fsh-settings-note"></p>');
  setText(note, t('Settings, Chat pictures, logs and the agent folder live in the data folder. Projects are kept in the projects folder.'));
  root.append(data.el, projects.el, note);
  let asked = false;
  let state: 'idle' | 'done' | 'failed' = 'idle';
  let found = { data: '', projects: '' };
  const paint = (): void => {
    const hint = state === 'failed' ? t('The FormShot service is not reachable') : state === 'idle' ? t('Asking the service...') : '';
    data.set(found.data, hint);
    projects.set(found.projects, hint);
  };
  env.onClose(() => { asked = false; });
  return {
    el: root,
    sync: () => {
      paint();
      if (asked || !env.isOpen()) return;
      asked = true;
      void api.health().then((h) => {
        found = { data: typeof h.data === 'string' ? h.data : '', projects: typeof h.projects === 'string' ? h.projects : '' };
        state = 'done';
        paint();
      }, () => { state = 'failed'; paint(); });
    },
  };
}

function resetBlock(): Row {
  const root = el('<div class="fsh-settings-field">' + '<span class="fsh-settings-text"><span class="fsh-settings-name"></span><span class="fsh-settings-desc"></span></span><button class="fsh-btn is-sm fsh-settings-danger" type="button"></button></div>');
  setText(q(root, '.fsh-settings-name'), t('Reset all preferences'));
  setText(q(root, '.fsh-settings-desc'), t('Every preference kept in this window, the theme, the panel layout and the keyboard shortcuts go back to how FormShot comes. Projects are kept.'));
  const b = q<HTMLButtonElement>(root, 'button');
  setText(b, t('Reset All Preferences...'));
  b.addEventListener('click', () => {
    void confirmDialog('Reset all preferences?', 'Every preference kept in this window, the theme, the panel layout and the keyboard shortcuts go back to how FormShot comes. Projects are kept. FormShot reloads.', { ok: 'Reset', danger: true }).then((ok) => {
      if (!ok) return;
      try {
        const keys: string[] = [];
        for (let i = 0; i < localStorage.length; i++) {
          const k = localStorage.key(i);
          if (k && (k.startsWith('formshot.') || k === UI_STORE)) keys.push(k);
        }
        for (const k of keys) localStorage.removeItem(k);
      } catch { return; }
      location.reload();
    });
  });
  return { el: root, sync: () => undefined };
}

function shortcutsBlock(env: BlockEnv): Row {
  const root = el(`<div class="fsh-settings-keys">
<div class="fsh-settings-keys-bar"><span class="fsh-settings-keys-find">${icon('search', 14)}<input class="fsh-input" type="search" spellcheck="false"></span><button class="fsh-btn is-sm" type="button" data-a="reset"></button></div>
<p class="fsh-settings-note"></p>
<div class="fsh-settings-keys-list" role="list"></div>
<p class="fsh-settings-note fsh-settings-keys-empty" hidden></p>
</div>`);
  const find = q<HTMLInputElement>(root, 'input');
  find.placeholder = t('Find a command');
  find.setAttribute('aria-label', t('Find a command'));
  setText(q(root, '[data-a="reset"]'), t('Reset All'));
  setText(q(root, '.fsh-settings-note'), t('Click a shortcut, then press the new keys. Escape cancels, Backspace clears.'));
  const empty = q(root, '.fsh-settings-keys-empty');
  setText(empty, t('No command matches.'));
  const list = q(root, '.fsh-settings-keys-list');
  let recording = '';
  let release: (() => void) | null = null;

  const same = (a: readonly string[], b: readonly string[]): boolean => a.length === b.length && a.every((x, i) => x === b[i]);
  const items = (): CommandSpec[] => commands()
    .filter((c) => c.palette !== false || (c.keys?.length ?? 0) > 0 || defaultKeys(c.id).length > 0)
    .sort((a, b) => (a.group ?? '').localeCompare(b.group ?? '') || t(commandLabel(a)).localeCompare(t(commandLabel(b))));

  const stop = (): void => { release?.(); };
  const record = (id: string): void => {
    stop();
    recording = id;
    const grab = (e: KeyboardEvent): void => {
      if (['Shift', 'Control', 'Alt', 'Meta'].includes(e.key)) return;
      e.preventDefault();
      e.stopPropagation();
      if (e.key === 'Escape') { stop(); return; }
      if ((e.key === 'Backspace' || e.key === 'Delete') && !e.shiftKey && !e.altKey && !e.ctrlKey && !e.metaKey) setCommandKeys(id, []);
      else {
        const combo = comboOf(e);
        const owner = commandForCombo(combo);
        setCommandKeys(id, [combo]);
        if (owner && owner.id !== id) toast(t('{keys} was moved from {command}', { keys: formatKeys(combo), command: t(commandLabel(owner)) }));
      }
      saveKeys();
      stop();
    };
    window.addEventListener('keydown', grab, true);
    release = () => {
      window.removeEventListener('keydown', grab, true);
      release = null;
      recording = '';
      env.sync();
    };
    env.sync();
  };
  env.onClose(stop);

  list.addEventListener('click', (e) => {
    const row = (e.target as HTMLElement).closest<HTMLElement>('[data-key]');
    const id = row?.dataset.key;
    if (!id) return;
    if ((e.target as HTMLElement).closest('[data-a="undo"]')) { setCommandKeys(id, defaultKeys(id)); saveKeys(); env.sync(); return; }
    if ((e.target as HTMLElement).closest('[data-a="combo"]')) { if (recording === id) stop(); else record(id); }
  });
  q(root, '[data-a="reset"]').addEventListener('click', () => { stop(); resetCommandKeys(); saveKeys(); env.sync(); });
  find.addEventListener('input', () => env.sync());

  return {
    el: root,
    sync: () => {
      const needle = find.value.trim().toLowerCase();
      let shown = 0;
      patchList(list, items(), {
        key: (c) => c.id,
        create: () => el(`<div class="fsh-settings-key" role="listitem"><span class="fsh-settings-key-name"></span><span class="fsh-settings-key-group"></span><button class="fsh-settings-key-combo fsh-tabular" type="button" data-a="combo"></button><button class="fsh-icon-btn fsh-settings-key-undo" type="button" data-a="undo">${icon('undo', 14)}</button></div>`),
        update: (node, c) => {
          const name = t(commandLabel(c));
          const group = c.group ? t(c.group) : '';
          const keys = c.keys ?? [];
          setText(q(node, '.fsh-settings-key-name'), name);
          setText(q(node, '.fsh-settings-key-group'), group);
          const combo = q(node, '.fsh-settings-key-combo');
          setText(combo, recording === c.id ? t('Press keys') : keys.map(formatKeys).join(', ') || t('None'));
          setClass(combo, 'is-recording', recording === c.id);
          setAttr(combo, 'aria-label', t('Shortcut for {command}', { command: name }));
          const undo = q(node, '.fsh-settings-key-undo');
          setAttr(undo, 'title', t('Restore the default'));
          setAttr(undo, 'aria-label', t('Restore the default'));
          setClass(undo, 'is-idle', same(keys, defaultKeys(c.id)));
          const hit = !needle || name.toLowerCase().includes(needle) || group.toLowerCase().includes(needle) || keys.some((k) => formatKeys(k).toLowerCase().includes(needle));
          setHidden(node, !hit);
          if (hit) shown += 1;
        },
      });
      setHidden(empty, shown > 0);
    },
  };
}

interface ProgramState { installed?: boolean; version?: string | null; install?: string; label?: string; note?: string }

function programsBlock(env: BlockEnv): Row {
  const root = el('<div class="fsh-settings-stack"></div>');
  const rows = new Map<string, HTMLElement>();
  for (const [kind, name] of PROGRAMS) {
    const r = el('<div class="fsh-settings-field"><span class="fsh-settings-text"><span class="fsh-settings-name" translate="no"></span></span><span class="fsh-settings-value fsh-selectable" data-no-i18n></span></div>');
    setText(q(r, '.fsh-settings-name'), name);
    rows.set(kind, r);
    root.appendChild(r);
  }
  let asked = false;
  let found: Record<string, ProgramState> | null = null;
  let failed = false;
  env.onClose(() => { asked = false; });
  const paint = (): void => {
    for (const [kind, r] of rows) {
      const value = q(r, '.fsh-settings-value');
      const s = found?.[kind];
      const text = failed ? t('The FormShot service is not reachable') : !found ? t('Looking...') : s?.installed ? (s.version ? t('Found, version {version}', { version: s.version }) : t('Found')) : t('Not found');
      setText(value, text);
      setTitle(value, s?.note ?? s?.install ?? '');
      setClass(value, 'is-ok', !!s?.installed);
    }
  };
  return {
    el: root,
    sync: () => {
      paint();
      if (asked || !env.isOpen()) return;
      asked = true;
      void api.cmd<Record<string, ProgramState>>('agents.status').then((s) => { found = s && typeof s === 'object' ? s : {}; failed = false; paint(); }, () => { failed = true; paint(); });
    },
  };
}

function mcpBlock(): Row {
  const r = pathRow('MCP address');
  r.set(MCP_ADDRESS, '');
  const root = el('<div class="fsh-settings-stack"></div>');
  const note = el('<p class="fsh-settings-note"></p>');
  setText(note, t('Claude Code, Codex, Cursor and Antigravity connect to this address. Whether they may act is chosen under Outside agents.'));
  root.append(r.el, note);
  return { el: root, sync: () => undefined };
}

function aboutBlock(env: BlockEnv): Row {
  const root = el(`<div class="fsh-settings-about"><span class="fsh-settings-about-mark">${icon('logo', 40)}</span><div class="fsh-settings-about-text"><div class="fsh-settings-about-name" translate="no">FormShot</div><div class="fsh-settings-about-version fsh-tabular" data-no-i18n></div><p class="fsh-settings-note" data-a="what"></p><p class="fsh-settings-note" data-a="legal"></p></div></div>`);
  setText(q(root, '.fsh-settings-about-version'), t('Version {version}', { version: env.ctx.version }));
  setText(q(root, '[data-a="what"]'), t('Product shots and renders from 3D models, on a Rust engine.'));
  setText(q(root, '[data-a="legal"]'), t('Copyright 2026 NodeAgentc, Inc. Apache License 2.0.'));
  return { el: root, sync: () => undefined };
}

function noticesBlock(): Row {
  const root = el<HTMLDetailsElement>('<details class="fsh-settings-notices"><summary></summary><pre class="fsh-settings-notices-text fsh-selectable" tabindex="0" data-no-i18n></pre></details>');
  setText(q(root, 'summary'), t('Third-party notices'));
  const text = q(root, 'pre');
  let state: 'idle' | 'loading' | 'done' = 'idle';
  root.addEventListener('toggle', () => {
    if (!root.open || state !== 'idle') return;
    state = 'loading';
    setText(text, t('Loading the notices...'));
    api.get<unknown>('/api/notices', { timeoutMs: 8000 })
      .then((body) => { state = 'done'; setText(text, typeof body === 'string' ? body : JSON.stringify(body, null, 2)); })
      .catch((err: unknown) => {
        state = 'idle';
        setText(text, err instanceof ApiError && err.status === 404 ? t('This build has no third-party notices file.') : t('The notices could not be loaded. THIRD-PARTY-NOTICES.txt beside the app holds the same text.'));
      });
  });
  return { el: root, sync: () => undefined };
}

interface DeviceEntry { id: string; name: string; kind: string; backend: string; available: boolean; reason?: string }
interface DeviceList { devices?: DeviceEntry[]; current?: string; active?: string }
interface DeviceChoice { device?: string; name?: string; note?: string }

const BEST_GPU = 'gpu';

function deviceLabel(d: DeviceEntry): string {
  if (d.id === BEST_GPU) return t('Best graphics card (GPU)');
  if (d.kind === 'cpu') return t('Processor (CPU)');
  const base = d.backend ? `${d.name} (${d.backend})` : d.name;
  return d.available ? base : `${base}: ${t('Unavailable: {reason}', { reason: d.reason ?? '' })}`;
}

function deviceBlock(def: SettingDef, env: BlockEnv): Row {
  const root = el(`<label class="fsh-settings-field">${fieldHead(def)}<select class="fsh-input fsh-settings-select" translate="no"></select></label>`);
  const sel = q<HTMLSelectElement>(root, 'select');
  sel.setAttribute('aria-label', label(def));
  let found: DeviceEntry[] | null = null;
  let state: 'idle' | 'asking' | 'done' | 'failed' = 'idle';
  let note = '';
  const saved = (): string => String(readSetting(def.id) ?? 'cpu');
  const entries = (): DeviceEntry[] => {
    const cpu: DeviceEntry = { id: 'cpu', name: '', kind: 'cpu', backend: 'cpu', available: true };
    const list = found ? found.slice() : [cpu];
    if (found?.some((d) => d.kind === 'gpu' && d.available)) list.splice(1, 0, { id: BEST_GPU, name: '', kind: 'gpu', backend: '', available: true });
    const s = saved();
    if (!list.some((d) => d.id === s)) {
      list.push({ id: s, name: s, kind: 'gpu', backend: '', available: !found, reason: found ? t('Not found on this computer') : undefined });
    }
    return list;
  };
  const fill = (o: HTMLOptionElement, d: DeviceEntry): void => {
    if (o.value !== d.id) o.value = d.id;
    const text = deviceLabel(d);
    if (o.textContent !== text) o.textContent = text;
    if (o.disabled !== !d.available) o.disabled = !d.available;
    if (o.title !== (d.reason ?? '')) o.title = d.reason ?? '';
  };
  const paint = (): void => {
    paintHead(root, def);
    patchList(sel, entries(), {
      key: (d) => d.id,
      create: (d) => { const o = document.createElement('option'); fill(o, d); return o; },
      update: (n, d) => fill(n as HTMLOptionElement, d),
    });
    setValue(sel, saved());
    const status = state === 'asking' ? t('Looking for devices...') : state === 'failed' ? t('The engine is not reachable; the saved choice applies when it starts.') : note;
    const desc = q(root, '.fsh-settings-desc');
    setText(desc, [def.description ? t(def.description) : '', status].filter(Boolean).join(' '));
    setHidden(desc, false);
  };
  const ask = (): void => {
    state = 'asking';
    paint();
    api.dispatch<DeviceList>('render.devices').then((r) => {
      found = Array.isArray(r?.devices) ? r.devices : [];
      state = 'done';
      paint();
    }, () => { state = 'failed'; paint(); });
  };
  sel.addEventListener('change', () => {
    const id = sel.value;
    writeSetting(def.id, id);
    note = '';
    paint();
    api.dispatch<DeviceChoice>('render.set_device', { id }).then((r) => {
      note = r?.note ?? (r?.name ? t('Rendering on {device}.', { device: r.name }) : '');
      paint();
    }, (err: unknown) => { note = errText(err); paint(); });
  });
  env.onClose(() => { if (state !== 'asking') state = 'idle'; });
  return {
    el: root,
    sync: () => {
      if (state === 'idle' && env.isOpen()) ask();
      else paint();
    },
  };
}

function blockRow(def: SettingDef, env: BlockEnv): Row {
  switch (def.block) {
    case 'themes': return themesBlock();
    case 'accent': return accentBlock();
    case 'folders': return foldersBlock(env);
    case 'reset': return resetBlock();
    case 'shortcuts': return shortcutsBlock(env);
    case 'programs': return programsBlock(env);
    case 'mcp': return mcpBlock();
    case 'about': return aboutBlock(env);
    case 'notices': return noticesBlock();
    case 'device': return deviceBlock(def, env);
    default: return noteRow(def);
  }
}

export function settingRow(def: SettingDef, env: BlockEnv): Row {
  switch (def.control) {
    case 'toggle': return toggleRow(def, () => readSetting(def.id) === true, (on) => { writeSetting(def.id, on); });
    case 'select': return selectRow(def);
    case 'segment': return segmentRow(def);
    case 'number': return numberRow(def);
    case 'slider': return sliderRow(def);
    case 'text': return textRow(def);
    case 'command': return commandRow(def);
    case 'action': return actionRow(def);
    case 'note': return noteRow(def);
    default: return blockRow(def, env);
  }
}

export function buildPage(page: PageId, env: BlockEnv): Row {
  const root = el('<div class="fsh-settings-groups"></div>');
  const rows: Row[] = [];
  const groups = new Map<string, HTMLElement>();
  for (const def of SETTINGS) {
    if (def.page !== page) continue;
    let g = groups.get(def.group);
    if (!g) {
      g = el('<section class="fsh-settings-group"><h3 class="fsh-settings-label"></h3></section>');
      setText(q(g, '.fsh-settings-label'), t(def.group));
      groups.set(def.group, g);
      root.appendChild(g);
    }
    const row = settingRow(def, env);
    row.el.dataset.setting = def.id;
    g.appendChild(row.el);
    rows.push(row);
  }
  return { el: root, sync: () => { for (const r of rows) r.sync(); } };
}
