import type { ModuleContext } from './app-shell';
import { api, ApiError } from './api';
import { confirmDialog } from './dialog';
import { desktopEntry, onDesktopEntry, setDesktopEntry } from './desktop-entry';
import { el, patchList, q, setAttr, setChecked, setClass, setDisabled, setHidden, setText, setTitle, setValue } from './dom';
import { brandMark } from './brand';
import { hasIcon, icon } from './icons';
import { language, languages, setLanguage, t } from '../i18n';
import { isLang } from '../i18n/langs';
import { commandChecked, commandEnabled, getCommand, runCommand, type CommandSpec } from './registry';
import { DEFAULT_ACCENT, DEFAULT_THEME, FIRST_OWN_THEME, THEMES, themeLabel, currentAccent, currentTheme, motionPref, setAccent, setAccentIntensity, setMotion, setTheme, type Motion } from './themes';
import { toast } from './toast';
import { UI_SCALE_MAX, UI_SCALE_MIN, UI_SCALE_PRESETS, readScale, setScale } from './ui-scale';
import { NAV_PRESETS } from '../ui/navigation';
import { providersBlock } from '../ui/providers';
import { onTitlebarSetting, setDesktopTitlebar, titlebarSetting } from './caption';
import { PRESETS as CAD_PRESETS, PRESET_LABELS as CAD_LABELS, defaultQuality, isPreset, parseQuality, qualityName, setDefaultQuality } from '../ui/cad/quality';

export type PageId = 'general' | 'interface' | 'workspace' | 'keyboard' | 'rendering' | 'viewport' | 'navigation' | 'import' | 'agents' | 'scripting' | 'about';
export type Value = string | number | boolean;
export type Store = 'local' | 'service' | 'render' | 'prefs' | 'live';
export type Control = 'toggle' | 'select' | 'segment' | 'number' | 'slider' | 'text' | 'command' | 'action' | 'note' | 'block';
export type Block = 'themes' | 'accent' | 'folders' | 'reset' | 'shortcuts' | 'programs' | 'mcp' | 'about' | 'notices' | 'device' | 'desktopEntry' | 'providers' | 'titlebar';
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
  check?: (v: string) => boolean;
  portable?: false;
  read?: () => Value;
  apply?: (v: Value) => void;
}

export interface Row { el: HTMLElement; sync(): void; reset?(): void }

export interface BlockEnv {
  ctx: ModuleContext;
  sync(): void;
  onClose(fn: () => void): void;
  isOpen(): boolean;
}

export const PREFS_KEY = 'formshot.prefs';
export const RAIL_KEY = 'formshot.prefsRailCollapsed';
const UI_STORE = 'nodemode_ui_settings';
const MCP_ADDRESS = 'http://127.0.0.1:8300/mcp';
const ACCENTS = ['#6687ff', '#f97316', '#ef4444', '#ec4899', '#a855f7', '#6366f1', '#3b82f6', '#14b8a6', '#22c55e', '#eab308'];
const PROGRAMS: ReadonlyArray<readonly [string, string]> = [['claude', 'Claude Code'], ['codex', 'Codex'], ['opencode', 'OpenCode'], ['grok', 'Grok Build'],
  ['cursor', 'Cursor'], ['antigravity', 'Antigravity'], ['ollama', 'Ollama']];
const ENGINE_KEY = 'formshot.viewportEngine';
const LEGACY_ENGINE_KEY = 'formshot.gpuview';
const MAX_SIDE_KEY = 'formshot.gpuview.maxSide';
const GUARD_KEY = 'formshot.viewportEngine.guardMs';
const VIEW_KEY = 'formshot.viewport';
const IMPORT_KEY = 'formshot.import.options';
const HEX = /^#[0-9a-f]{6}$/;

function rawGet(key: string): string | null {
  try { return localStorage.getItem(key); } catch { return null; }
}

function rawSet(key: string, v: string): void {
  try { localStorage.setItem(key, v); } catch { return; }
}

function jsonOf(key: string): Record<string, unknown> {
  try {
    const raw = JSON.parse(rawGet(key) ?? 'null') as unknown;
    return raw && typeof raw === 'object' && !Array.isArray(raw) ? raw as Record<string, unknown> : {};
  } catch {
    return {};
  }
}

const fieldOf = (key: string, field: string): unknown => jsonOf(key)[field];
const setField = (key: string, field: string, v: Value): void => rawSet(key, JSON.stringify({ ...jsonOf(key), [field]: v }));

function engineChoice(): Value {
  const pick = (raw: string | null): string | null => (raw === 'auto' || raw === 'window' || raw === 'streamed' ? raw : raw === 'force' ? 'window' : raw === 'off' ? 'streamed' : null);
  return pick(rawGet(ENGINE_KEY)) ?? pick(rawGet(LEGACY_ENGINE_KEY)) ?? 'auto';
}

function storedInt(key: string, min: number, max: number, fallback: number, scale = 1): number {
  const v = Number(rawGet(key));
  return Number.isFinite(v) && v >= min * scale ? Math.min(max, Math.round(v / scale)) : fallback;
}

function navPreset(): Value {
  const on = NAV_PRESETS.find((p) => { const c = getCommand(`view.navigation.${p.id}`); return !!c && commandChecked(c) === true; });
  if (on) return on.id;
  const v = fieldOf(VIEW_KEY, 'nav');
  return typeof v === 'string' ? v : 'formshot';
}

function setNavPreset(v: Value): void {
  const id = `view.navigation.${String(v)}`;
  if (getCommand(id)) runCommand(id);
  else setField(VIEW_KEY, 'nav', v);
}

const navOptions = (): readonly Option[] => NAV_PRESETS.map((p) => [p.id, p.compat ? `${t(p.label)} (${p.compat})` : t(p.label)] as const);

function importOption(field: string, fallback: Value): Value {
  const v = fieldOf(IMPORT_KEY, field);
  return typeof v === typeof fallback ? v as Value : fallback;
}

function cadValue(): Value {
  const q = defaultQuality();
  return isPreset(q) ? q : `${q.chord},${q.angle}`;
}

function cadOptions(): readonly Option[] {
  const list: Option[] = CAD_PRESETS.map((p) => [p, CAD_LABELS[p]] as const);
  const q = defaultQuality();
  if (!isPreset(q)) list.push([`${q.chord},${q.angle}`, qualityName(q)]);
  return list;
}

const svgOf = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const LOCAL_ICONS: Record<string, string> = {
  interface: svgOf('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 9h18"/><path d="M6.5 6.5h.01M9 6.5h.01"/><path d="M7 13h10M7 16h6"/>'),
  workspace: svgOf('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M9 4v16M9 12h12"/>'),
  keyboard: svgOf('<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6.5 10h.01M10 10h.01M13.5 10h.01M17 10h.01M7.5 14h9"/>'),
  fold: svgOf('<path d="M11 6l-6 6 6 6M19 6l-6 6 6 6"/>'),
  viewport: svgOf('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M12 8l4 2v4l-4 2-4-2v-4z"/><path d="M8 10l4 2 4-2M12 12v4"/>'),
  navigation: svgOf('<circle cx="12" cy="12" r="2.5"/><path d="M4.5 9.5a8 4 0 0 1 15 0"/><path d="M19.5 14.5a8 4 0 0 1-15 0"/><path d="M17.5 7.5l2 2-2.5 1"/><path d="M6.5 16.5l-2-2 2.5-1"/>'),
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
  { id: 'viewport', title: 'Viewport', icon: 'viewport', order: 52 },
  { id: 'navigation', title: 'Navigation', icon: 'navigation', order: 54 },
  { id: 'import', title: 'Import', icon: 'import', order: 58 },
  { id: 'agents', title: 'Agent Programs', icon: 'terminal', order: 75 },
  { id: 'scripting', title: 'Agents and Scripting', icon: 'link', order: 76 },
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

function engineViewport(args: Record<string, unknown>): void {
  void api.dispatch('render.viewport', args).catch(() => undefined);
}

export const SETTINGS: readonly SettingDef[] = [
  { id: 'homeAtLaunch', page: 'general', group: 'Startup', label: 'Show Home screen at launch', control: 'toggle', def: true, store: 'local',
    description: 'Opens Home, with your recent projects and templates, when FormShot starts.' },
  { id: 'homeOnLastClose', page: 'general', group: 'Startup', label: 'Show Home screen when the last project closes', control: 'toggle', def: true, store: 'local',
    description: 'Goes back to Home after you close the last open project.' },
  { id: 'updateAtStart', page: 'general', group: 'Startup', label: 'Look for updates at start', control: 'toggle', def: false, store: 'local', off: 'Not available yet',
    description: 'Asks whether a newer FormShot is published each time it starts.' },
  { id: 'desktopEntry', page: 'general', group: 'Startup', label: 'Add to the applications menu (AppImage)', control: 'block', block: 'desktopEntry',
    description: 'Keeps FormShot in your desktop\'s applications menu, with its icon, pointing at this AppImage. Turned off, the entry is removed.' },
  { id: 'autosave', page: 'general', group: 'Saving', label: 'Save projects as you work', control: 'toggle', def: true, store: 'service',
    description: 'Keeps saving the open project while you work, so a crash loses little.' },
  { id: 'author', page: 'general', group: 'Saving', label: 'Author', control: 'text', def: '', store: 'service', placeholder: 'Your name, written into exported files',
    description: 'Written into the files you export, as their author.' },
  { id: 'folders', page: 'general', group: 'Folders', label: 'Folders', control: 'block', block: 'folders',
    description: 'Where FormShot keeps its settings, logs and projects on this computer.' },
  { id: 'projectsFolder', page: 'general', group: 'Folders', label: 'Use another projects folder', control: 'text', def: '', store: 'prefs', placeholder: 'Documents/FormShot in your home folder',
    description: 'A folder of your own for projects, by its full path. Leave it empty for Documents/FormShot. FormShot uses it from its next start.' },
  { id: 'exportPrefs', page: 'general', group: 'Preferences File', label: 'Export Preferences', control: 'action', button: 'Export...', command: 'settings.export',
    description: 'Saves every preference in this window to one file, to keep or to take to another computer.' },
  { id: 'importPrefs', page: 'general', group: 'Preferences File', label: 'Import Preferences', control: 'action', button: 'Import...', command: 'settings.import',
    description: 'Reads a preferences file and applies every setting in it that this FormShot knows.' },
  { id: 'reset', page: 'general', group: 'Reset', label: 'Reset', control: 'block', block: 'reset',
    description: 'Puts every preference, the theme, the panel layout and the shortcuts back as FormShot comes.' },

  { id: 'theme', page: 'interface', group: 'Theme', label: 'Theme', control: 'block', block: 'themes', def: DEFAULT_THEME, store: 'live',
    options: () => THEMES.map(([id, name]) => [id, name] as const), read: () => currentTheme(), apply: (v) => setTheme(String(v)),
    description: 'The colours of every FormShot window.' },
  { id: 'accent', page: 'interface', group: 'Theme', label: 'Accent', control: 'block', block: 'accent', def: DEFAULT_ACCENT, store: 'live',
    check: (v) => HEX.test(v), read: () => currentAccent().toLowerCase(), apply: (v) => setAccent(String(v)),
    description: 'The colour of active buttons, tabs and selections.' },
  { id: 'accentIntensity', page: 'interface', group: 'Theme', label: 'Accent intensity (%)', control: 'slider', def: 100, min: 0, max: 150, step: 5, store: 'live',
    read: () => Math.round(readIntensity() * 100), apply: (v) => setAccentIntensity(Number(v) / 100),
    description: 'How strongly the accent colour shows.' },
  { id: 'uiScale', page: 'interface', group: 'Interface Size', label: 'Interface size', control: 'segment', def: '1', store: 'live',
    options: UI_SCALE_PRESETS.map((s) => [String(s), `${Math.round(s * 100)}%`] as const),
    check: (v) => v.trim() !== '' && Number(v) >= UI_SCALE_MIN && Number(v) <= UI_SCALE_MAX,
    read: () => String(readScale()), apply: (v) => { void setScale(Number(v)); },
    description: 'The size of all text and controls in the FormShot window. Ctrl or Cmd with +, - and 0, and View > Zoom In, Zoom Out and Actual Size, change it too.' },
  { id: 'uiScaleCustom', page: 'interface', group: 'Interface Size', label: 'Custom size', control: 'number', def: 100, min: 50, max: 200, step: 5, unit: '%', store: 'live', portable: false,
    read: () => Math.round(readScale() * 100), apply: (v) => { void setScale(Number(v) / 100); },
    description: 'Any size from 50 to 200 percent.' },
  { id: 'themeNote', page: 'interface', group: 'Theme', label: 'Theme and accent are shared with the other Form apps on this device.', control: 'note' },
  { id: 'language', page: 'interface', group: 'Language and Motion', label: 'Language', control: 'select', def: 'en', store: 'live', literal: true,
    options: () => languages().map(([code, name]) => [code, name] as const), read: () => language(), apply: (v) => { if (isLang(v) && v !== language()) setLanguage(v); },
    description: 'FormShot reloads in the new language.' },
  { id: 'motion', page: 'interface', group: 'Language and Motion', label: 'Animations', control: 'segment', def: 'system', store: 'live',
    options: [['system', 'Follow the system'], ['reduce', 'Reduced'], ['full', 'Full']], read: () => motionPref(), apply: (v) => setMotion(v as Motion),
    description: 'How much panels, menus and the camera animate.' },

  { id: 'showLibrary', page: 'workspace', group: 'Panels', label: 'Show the Library', control: 'command', command: 'view.toggleLibrary',
    description: 'The material library on the left of the workspace.' },
  { id: 'showInspector', page: 'workspace', group: 'Panels', label: 'Show the Inspector', control: 'command', command: 'view.toggleInspector',
    description: 'The pages on the right of the workspace: scene, material, lighting and more.' },
  { id: 'showDock', page: 'workspace', group: 'Panels', label: 'Show the agent dock', control: 'command', command: 'view.dock',
    description: 'Claude Code, Chat and terminals at the edge of the window.' },
  { id: 'desktopTitlebar', page: 'workspace', group: 'Window', label: "Use the desktop's titlebar", control: 'block', block: 'titlebar',
    description: "Linux only: the desktop draws the window's titlebar and FormShot's menus sit in their own row under it. Takes effect when FormShot starts again." },

  { id: 'shortcuts', page: 'keyboard', group: 'Shortcuts', label: 'Shortcuts', control: 'block', block: 'shortcuts' },

  { id: 'renderDevice', page: 'rendering', group: 'Device', label: 'Render device', control: 'block', block: 'device', def: 'cpu', store: 'render', key: 'device', portable: false,
    description: 'Where previews and final renders are drawn. The choice belongs to this computer and is never saved in the project.' },
  { id: 'renderSamples', page: 'rendering', group: 'Quality', label: 'Default samples', control: 'number', def: 128, min: 1, max: 65536, step: 1, store: 'render', key: 'samples',
    description: 'How many samples a new render takes before it stops.' },

  { id: 'viewportEngine', page: 'viewport', group: 'Engine', label: 'Viewport engine', control: 'select', def: 'auto', store: 'live', key: ENGINE_KEY,
    options: [['auto', 'Automatic'], ['window', 'WebGPU in the window'], ['streamed', 'Frames from the service']], read: engineChoice, apply: (v) => rawSet(ENGINE_KEY, String(v)),
    description: 'Draws the viewport in this window with WebGPU where it can, or shows frames the FormShot service renders. Used when the workspace next opens.' },
  { id: 'viewportMaxSide', page: 'viewport', group: 'Engine', label: 'Largest frame in the window (px)', control: 'number', def: 1280, min: 64, max: 8192, step: 1, store: 'live', key: MAX_SIDE_KEY,
    read: () => storedInt(MAX_SIDE_KEY, 64, 8192, 1280), apply: (v) => rawSet(MAX_SIDE_KEY, String(v)),
    description: 'The longest side of a frame WebGPU draws in the window. Smaller frames come faster.' },
  { id: 'viewportGuard', page: 'viewport', group: 'Engine', label: 'WebGPU start-up limit (seconds)', control: 'number', def: 45, min: 1, max: 600, step: 1, store: 'live', key: GUARD_KEY,
    read: () => storedInt(GUARD_KEY, 1, 600, 45, 1000), apply: (v) => rawSet(GUARD_KEY, String(Number(v) * 1000)),
    description: 'How long the window waits for WebGPU to start before it shows frames from the service instead.' },
  { id: 'viewportQuality', page: 'viewport', group: 'Frames', label: 'Viewport quality', control: 'segment', def: 'balanced', store: 'render', key: 'viewportQuality',
    options: [['smooth', 'Smooth'], ['balanced', 'Balanced'], ['sharp', 'Sharp']], apply: (v) => engineViewport({ quality: v }),
    description: 'How long a viewport frame may take while the camera moves: smooth stays fluid, sharp keeps more detail.' },
  { id: 'adaptiveSampling', page: 'viewport', group: 'Frames', label: 'Adaptive sampling', control: 'toggle', def: false, store: 'render', key: 'adaptiveSampling',
    apply: (v) => engineViewport({ adaptive: v === true }),
    description: 'Spends samples where the viewport is still noisy and stops where it is clean.' },
  { id: 'viewportDenoise', page: 'viewport', group: 'Frames', label: 'Denoise the viewport', control: 'toggle', def: true, store: 'render', key: 'viewportDenoise',
    description: 'Smooths the viewport preview while it refines.' },

  { id: 'navigationPreset', page: 'navigation', group: 'Mouse', label: 'Mouse navigation', control: 'select', def: 'formshot', store: 'live', literal: true, key: `${VIEW_KEY}.nav`,
    options: navOptions, read: navPreset, apply: setNavPreset,
    description: 'Which buttons orbit, pan and zoom the camera. Where the left button is free, a plain drag selects with a box.' },

  { id: 'importUpAxis', page: 'import', group: 'Models', label: 'Up axis', control: 'segment', def: 'auto', store: 'live', key: `${IMPORT_KEY}.up_axis`,
    options: [['auto', 'Automatic'], ['y', 'Y is up'], ['z', 'Z is up']], read: () => importOption('up_axis', 'auto'), apply: (v) => setField(IMPORT_KEY, 'up_axis', v),
    description: 'Which axis of a model points up when its file does not say.' },
  { id: 'importStandOnFloor', page: 'import', group: 'Models', label: 'Stand on the floor', control: 'toggle', def: true, store: 'live', key: `${IMPORT_KEY}.stand_on_floor`,
    read: () => importOption('stand_on_floor', true), apply: (v) => setField(IMPORT_KEY, 'stand_on_floor', v),
    description: 'Sets an imported model down with its lowest point on the floor.' },
  { id: 'importCenter', page: 'import', group: 'Models', label: 'Centre on the origin', control: 'toggle', def: true, store: 'live', key: `${IMPORT_KEY}.center`,
    read: () => importOption('center', true), apply: (v) => setField(IMPORT_KEY, 'center', v),
    description: 'Moves an imported model to the middle of the scene.' },
  { id: 'importFrame', page: 'import', group: 'Models', label: 'Frame the view after import', control: 'toggle', def: true, store: 'live', key: `${IMPORT_KEY}.frame`,
    read: () => importOption('frame', true), apply: (v) => setField(IMPORT_KEY, 'frame', v),
    description: 'Turns the camera to show the whole model once it is in.' },
  { id: 'importMerge', page: 'import', group: 'Models', label: 'Merge into one group', control: 'toggle', def: false, store: 'live', key: `${IMPORT_KEY}.merge`,
    read: () => importOption('merge', false), apply: (v) => setField(IMPORT_KEY, 'merge', v),
    description: 'Puts every part of an imported file under one group. The import sheet starts with these choices and remembers what you pick there.' },
  { id: 'cadQuality', page: 'import', group: 'CAD', label: 'Default CAD quality', control: 'select', def: 'medium', store: 'live', key: 'formshot.cad.quality',
    options: cadOptions, check: (v) => parseQuality(v) !== null, read: cadValue, apply: (v) => setDefaultQuality(parseQuality(v) ?? 'medium'),
    description: 'How finely STEP and IGES surfaces become triangles. Finer looks smoother and takes longer.' },

  { id: 'mcp', page: 'agents', group: 'Connection', label: 'MCP address', control: 'block', block: 'mcp',
    description: 'The address outside agents use to reach FormShot.' },
  { id: 'claudeBin', page: 'agents', group: 'Claude Code', label: 'Program', control: 'text', def: '', store: 'prefs', placeholder: 'Found automatically; or the full path to claude',
    description: 'The Claude Code program the dock starts. Leave it empty to find it automatically.' },
  { id: 'claudeFolder', page: 'agents', group: 'Claude Code', label: 'Starts in folder', control: 'text', def: '', store: 'prefs', placeholder: 'The FormShot Agent folder',
    description: 'The folder Claude Code works in.' },
  { id: 'claudeFirstMessage', page: 'agents', group: 'Claude Code', label: 'First message', control: 'text', def: '', store: 'prefs', placeholder: 'Sent when Claude Code opens, if set',
    description: 'A message sent to Claude Code as soon as it opens.' },
  { id: 'chatEngine', page: 'agents', group: 'Chat', label: 'Chat answers with', control: 'select', def: 'claude', store: 'prefs',
    options: [['claude', 'Claude Code'], ['local', 'The chosen provider']],
    description: 'Claude Code needs its program and an account. The chosen provider answers with its own model and key, set under Providers; its model must be able to call tools.' },
  { id: 'providers', page: 'agents', group: 'Providers', label: 'Language model providers', control: 'block', block: 'providers',
    description: 'OpenCode, OpenCode Go, Anthropic, OpenAI, xAI, Google, OpenRouter, Ollama, LM Studio, or your own OpenAI-compatible provider.' },
  { id: 'programs', page: 'agents', group: 'Other Programs', label: 'Found on this computer', control: 'block', block: 'programs',
    description: 'Which agent programs FormShot found on this computer.' },
  { id: 'codexBin', page: 'agents', group: 'Other Programs', label: 'Codex', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program',
    description: 'The program the dock starts for this agent. Leave it empty to find it automatically.' },
  { id: 'cursorBin', page: 'agents', group: 'Other Programs', label: 'Cursor', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program',
    description: 'The program the dock starts for this agent. Leave it empty to find it automatically.' },
  { id: 'antigravityBin', page: 'agents', group: 'Other Programs', label: 'Antigravity', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program',
    description: 'The program the dock starts for this agent. Leave it empty to find it automatically.' },
  { id: 'grokBin', page: 'agents', group: 'Other Programs', label: 'Grok Build', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program',
    description: 'The program the dock starts for this agent. Leave it empty to find it automatically.' },
  { id: 'opencodeBin', page: 'agents', group: 'Other Programs', label: 'OpenCode', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program',
    description: 'The program the dock starts for this agent. Leave it empty to find it automatically.' },
  { id: 'ollamaBin', page: 'agents', group: 'Other Programs', label: 'Ollama', control: 'text', def: '', store: 'service', literal: true, placeholder: 'Found automatically; or the full path to the program',
    description: 'The program the dock starts for this agent. Leave it empty to find it automatically.' },
  { id: 'externalEditor', page: 'agents', group: 'Other Apps', label: 'External image editor', control: 'text', def: '', store: 'prefs', placeholder: 'The default app for PNG files',
    description: 'The program that opens renders and pictures for editing.' },
  { id: 'dockTour', page: 'agents', group: 'Agent Dock', label: 'Agent dock tour', control: 'action', button: 'Show agent dock tour again', command: 'agent.guideAgain',
    description: 'The short walk through the agent dock shows once, the first time the dock opens.' },

  { id: 'agentsHeadless', page: 'scripting', group: 'Outside Agents', label: 'When no window is open', control: 'segment', def: 'allow', store: 'service', key: 'agents.headless',
    options: [['allow', 'Allow'], ['refuse', 'Refuse']],
    description: 'Whether agents may change a project while FormShot runs without its window. Allowed agents still read and write files only in the projects folder, the agent output folder, the temporary folder and folders you list.' },
  { id: 'agentsMcpProfile', page: 'scripting', group: 'Outside Agents', label: 'Tools offered to agents', control: 'select', def: 'standard', store: 'service', key: 'agents.mcp_profile',
    options: [['standard', 'Standard'], ['full', 'Full'], ['restricted', 'Restricted']],
    description: 'Standard offers the tools made for agents and every command that only reads. Full offers every engine command. Restricted is Standard without paths the agent chooses: renders go to the agent output folder.' },
  { id: 'scriptingEnabled', page: 'scripting', group: 'Scripting', label: 'Scripting channel', control: 'toggle', def: true, store: 'service', key: 'scripting.enabled',
    description: 'Lets Python scripts, plugins and live links on this computer drive FormShot. Takes effect the next time FormShot starts.' },
  { id: 'consoleNote', page: 'scripting', group: 'Scripting', label: 'What scripts, plugins, live links and agents do is shown in the Console (View > Console).', control: 'note' },

  { id: 'about', page: 'about', group: 'FormShot', label: 'FormShot', control: 'block', block: 'about',
    description: 'The version and licence of this FormShot.' },
  { id: 'checkUpdates', page: 'about', group: 'Updates', label: 'Check for updates', control: 'action', button: 'Check Now', command: 'help.checkUpdates',
    off: () => (getCommand('help.checkUpdates') ? null : 'Only in the desktop app'),
    description: 'Asks whether a newer FormShot is published.' },
  { id: 'notices', page: 'about', group: 'Notices', label: 'Third-party notices', control: 'block', block: 'notices',
    description: 'The licences of the code FormShot is built with.' },
];

const BY_ID = new Map(SETTINGS.map((d) => [d.id, d]));
const BY_KEY = new Map(SETTINGS.filter((d) => d.key && !BY_ID.has(d.key)).map((d) => [d.key as string, d]));
const find = (id: string): SettingDef | undefined => BY_ID.get(id) ?? BY_KEY.get(id);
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
      if (def.check) return def.check(s) ? s : d;
      return optionsOf(def).some(([value, , off]) => value === s && !off) ? s : d;
    }
    default: {
      if (typeof v !== 'string') return d;
      if (def.check) return def.check(v) ? v : d;
      if (def.options) return optionsOf(def).some(([value]) => value === v) ? v : d;
      return v;
    }
  }
}

export function accept(def: SettingDef, raw: unknown): Value | null {
  if (def.control === 'toggle') return typeof raw === 'boolean' ? raw : null;
  if (def.control === 'number' || def.control === 'slider') {
    if (typeof raw !== 'number' || !Number.isFinite(raw) || raw < (def.min ?? -Infinity) || raw > (def.max ?? Infinity)) return null;
    return coerce(def, raw);
  }
  if (typeof raw !== 'string') return null;
  return coerce(def, raw) === raw ? raw : null;
}

export function readSetting(id: string): Value | undefined {
  const def = find(id);
  if (!def || !def.store) return undefined;
  if (def.read) return coerce(def, def.read());
  return coerce(def, local()[def.id]);
}

export const resettable = (def: SettingDef): boolean => !!def.store && def.def !== undefined && !offReason(def);

export function atDefault(def: SettingDef): boolean {
  return !resettable(def) || readSetting(def.id) === def.def;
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

function stage(def: SettingDef, raw: unknown): Value {
  const v = coerce(def, raw);
  if (def.store && def.store !== 'live') remember(def.id, v, PERSISTED.has(def.store));
  dirty.add(def.id);
  def.apply?.(v);
  announce(def.id, v);
  return v;
}

const saveFailed = (err: unknown): void => toast(t('Could not save the preference: {error}', { error: errText(err) }), 'error');

export function writeSetting(id: string, raw: unknown): Value | undefined {
  const def = find(id);
  if (!def || !def.store || offReason(def)) return undefined;
  const v = stage(def, raw);
  void persist(def, v).catch(saveFailed);
  return v;
}

export function resetSetting(id: string): Value | undefined {
  const def = find(id);
  return def && resettable(def) ? writeSetting(def.id, def.def) : undefined;
}

async function persistMany(defs: readonly SettingDef[]): Promise<void> {
  const service: Record<string, unknown> = {};
  const prefs: Record<string, Value> = {};
  for (const d of defs) {
    const key = d.key ?? d.id;
    if (d.store === 'service') service[key] = readSetting(d.id);
    else if (d.store === 'render') service.render = renderPatch();
    else if (d.store === 'prefs') prefs[key] = readSetting(d.id) as Value;
  }
  const jobs: Promise<unknown>[] = [];
  if (Object.keys(service).length) jobs.push(api.post('/api/settings', service));
  if (Object.keys(prefs).length) jobs.push(api.cmd('prefs.set', { values: prefs }));
  await Promise.all(jobs);
}

export const EXPORT_FORMAT = 'formshot.preferences';
export const EXPORT_VERSION = 1;
const exportable = (def: SettingDef): boolean => resettable(def) && def.portable !== false;

export function exportValues(): Record<string, Value> {
  const out: Record<string, Value> = {};
  for (const def of SETTINGS) {
    if (!exportable(def)) continue;
    const v = readSetting(def.id);
    if (v !== undefined) out[def.id] = v;
  }
  return out;
}

export type SkipReason = 'unknown' | 'machine' | 'off' | 'invalid';
export interface ApplyReport { applied: string[]; skipped: Array<{ key: string; reason: SkipReason }>; language: (() => void) | null }

export async function applyValues(values: Record<string, unknown>): Promise<ApplyReport> {
  const done: SettingDef[] = [];
  const skipped: ApplyReport['skipped'] = [];
  let language: (() => void) | null = null;
  for (const [key, raw] of Object.entries(values)) {
    const def = BY_ID.get(key);
    const why: SkipReason | null = !def || !def.store || def.def === undefined ? 'unknown' : def.portable === false ? 'machine' : offReason(def) ? 'off' : null;
    const v = def && !why ? accept(def, raw) : null;
    if (!def || why || v === null) { skipped.push({ key, reason: why ?? 'invalid' }); continue; }
    if (def.id === 'language') {
      if (v !== readSetting(def.id)) language = () => { stage(def, v); };
      done.push(def);
      continue;
    }
    stage(def, v);
    done.push(def);
  }
  await persistMany(done);
  return { applied: done.map((d) => d.id), skipped, language };
}

export function tableRows(): Array<Record<string, unknown>> {
  return SETTINGS.filter((d) => d.store).map((d) => {
    const row: Record<string, unknown> = {
      id: d.id, page: d.page, pageTitle: PAGES.find((p) => p.id === d.page)?.title ?? d.page, group: d.group, label: d.label, help: d.description ?? '',
      type: d.control === 'toggle' ? 'boolean' : d.control === 'number' || d.control === 'slider' ? 'number' : d.options ? 'choice' : 'text',
      control: d.control, default: d.def ?? null, value: readSetting(d.id) ?? null, store: d.store, portable: exportable(d), off: offReason(d),
    };
    if (d.key) row.key = d.key;
    if (d.options) row.options = optionsOf(d).map(([value, label, off]) => (off ? { value, label, off } : { value, label }));
    if (d.min !== undefined) row.min = d.min;
    if (d.max !== undefined) row.max = d.max;
    if (d.step !== undefined) row.step = d.step;
    if (d.unit) row.unit = d.unit;
    return row;
  });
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
  const fill = (o: HTMLOptionElement, [value, text, off]: Option): void => {
    if (o.value !== value) o.value = value;
    setText(o, def.literal ? text : off ? `${t(text)} (${t(off)})` : t(text));
    if (o.disabled !== !!off) o.disabled = !!off;
  };
  const options = (): void => patchList(sel, optionsOf(def), {
    key: ([value]) => value,
    create: (o) => { const n = document.createElement('option'); fill(n, o); return n; },
    update: (n, o) => fill(n as HTMLOptionElement, o),
  });
  options();
  sel.addEventListener('change', () => { writeSetting(def.id, sel.value); });
  return {
    el: root,
    sync: () => {
      paintHead(root, def);
      if (typeof def.options === 'function') options();
      setDisabled(sel, !!offReason(def));
      setValue(sel, String(readSetting(def.id)));
    },
  };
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

function themesBlock(def: SettingDef): Row {
  const root = el('<div class="fsh-settings-field is-top"><span class="fsh-settings-text"><span class="fsh-settings-name"></span><span class="fsh-settings-desc"></span></span><div class="fsh-settings-themes"><div class="fsh-settings-theme-grid" role="group"></div><div class="fsh-settings-theme-name"></div></div></div>');
  setText(q(root, '.fsh-settings-name'), t('Theme'));
  setText(q(root, '.fsh-settings-desc'), t(def.description ?? ''));
  const grid = q(root, '.fsh-settings-theme-grid');
  grid.setAttribute('aria-label', t('Theme'));
  const name = q(root, '.fsh-settings-theme-name');
  for (const [id, text, , colors] of THEMES) {
    if (id === FIRST_OWN_THEME) {
      const more = el('<p class="fsh-settings-theme-more"></p>');
      setText(more, t('More looks'));
      grid.appendChild(more);
    }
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
      for (const b of Array.from(grid.querySelectorAll<HTMLElement>('[data-theme-id]'))) {
        const id = b.dataset.themeId ?? '';
        const on = id === active;
        setClass(b, 'is-active', on);
        setAttr(b, 'aria-pressed', String(on));
        const border = on ? accent : THEMES.find(([k]) => k === id)?.[3][3] ?? '';
        if (b.dataset.border !== border) { b.dataset.border = border; b.style.borderColor = border; }
      }
      setText(name, t(themeLabel(active)));
    },
  };
}

function accentBlock(def: SettingDef): Row {
  const root = el('<div class="fsh-settings-field"><span class="fsh-settings-text"><span class="fsh-settings-name"></span><span class="fsh-settings-desc"></span></span><div class="fsh-settings-accents"></div></div>');
  setText(q(root, '.fsh-settings-name'), t('Accent'));
  setText(q(root, '.fsh-settings-desc'), t(def.description ?? ''));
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
      const ask = (tries: number): void => {
        void api.health({ timeoutMs: 10000 }).then((h) => {
          found = { data: typeof h.data === 'string' ? h.data : '', projects: typeof h.projects === 'string' ? h.projects : '' };
          state = 'done';
          paint();
        }, () => {
          if (tries > 1 && asked) { window.setTimeout(() => ask(tries - 1), 1500); return; }
          state = 'failed';
          paint();
        });
      };
      ask(4);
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
  const root = el('<div class="fsh-settings-keys"></div>');
  let editor: KeyMapEditorLike | null = null;
  let wasOpen = false;
  const sync = (): void => {
    if (!editor) return;
    const open = env.isOpen();
    if (open && !wasOpen) editor.shown();
    if (!open && wasOpen) editor.hidden();
    wasOpen = open;
  };
  void import('../ui/shortcuts/editor').then(({ KeyMapEditor }) => {
    editor = new KeyMapEditor('page');
    editor.sync();
    root.appendChild(editor.root);
    sync();
  });
  env.onClose(() => { editor?.hidden(); wasOpen = false; });
  return { el: root, sync };
}

interface KeyMapEditorLike { readonly root: HTMLElement; sync(): void; shown(): void; hidden(): void }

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
  setText(note, t('Claude Code, Codex, Cursor, Antigravity and Grok connect to this address. Whether they may act is chosen under Outside agents.'));
  root.append(r.el, note);
  return { el: root, sync: () => undefined };
}

function aboutBlock(env: BlockEnv): Row {
  const root = el(`<div class="fsh-settings-about"><span class="fsh-settings-about-mark">${brandMark(40, '')}</span><div class="fsh-settings-about-text"><div class="fsh-settings-about-name" translate="no">FormShot</div><div class="fsh-settings-about-version fsh-tabular" data-no-i18n></div><p class="fsh-settings-note" data-a="what"></p><p class="fsh-settings-note" data-a="legal"></p></div></div>`);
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
    reset: () => {
      setValue(sel, String(def.def));
      sel.dispatchEvent(new Event('change'));
    },
  };
}

function desktopEntryBlock(def: SettingDef, env: BlockEnv): Row {
  onDesktopEntry(() => env.sync());
  return toggleRow(def, () => desktopEntry().enabled, (on) => {
    void setDesktopEntry(on).catch((err: unknown) => { env.ctx.toast(String(err), 'error'); env.sync(); });
  }, () => !desktopEntry().appimage);
}

function titlebarBlock(def: SettingDef, env: BlockEnv): Row {
  onTitlebarSetting(() => env.sync());
  return toggleRow(def, () => titlebarSetting.desktop, (on) => {
    void setDesktopTitlebar(on).then(() => toast(t('FormShot uses this titlebar from its next start.'), 'info'), (err: unknown) => { env.ctx.toast(String(err), 'error'); env.sync(); });
  }, () => !titlebarSetting.linux);
}

function blockRow(def: SettingDef, env: BlockEnv): Row {
  switch (def.block) {
    case 'themes': return themesBlock(def);
    case 'accent': return accentBlock(def);
    case 'folders': return foldersBlock(env);
    case 'reset': return resetBlock();
    case 'shortcuts': return shortcutsBlock(env);
    case 'programs': return programsBlock(env);
    case 'mcp': return mcpBlock();
    case 'about': return aboutBlock(env);
    case 'notices': return noticesBlock();
    case 'device': return deviceBlock(def, env);
    case 'desktopEntry': return desktopEntryBlock(def, env);
    case 'providers': return providersBlock(env);
    case 'titlebar': return titlebarBlock(def, env);
    default: return noteRow(def);
  }
}

function controlRow(def: SettingDef, env: BlockEnv): Row {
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

export function settingRow(def: SettingDef, env: BlockEnv): Row {
  const row = controlRow(def, env);
  if (!resettable(def) || !row.el.classList.contains('fsh-settings-field')) return row;
  const b = el<HTMLButtonElement>(`<button type="button" class="fsh-icon-btn fsh-settings-undo is-idle" tabindex="-1">${icon('undo', 14)}</button>`);
  const text = t('Restore the default');
  b.title = text;
  b.setAttribute('aria-label', `${text}: ${label(def)}`);
  const reset = (): void => {
    if (row.reset) row.reset();
    else resetSetting(def.id);
    env.sync();
  };
  b.addEventListener('click', (e) => {
    e.preventDefault();
    e.stopPropagation();
    reset();
    row.el.querySelector<HTMLElement>('input, select, button:not(.fsh-settings-undo)')?.focus({ preventScroll: true });
  });
  row.el.appendChild(b);
  return {
    el: row.el,
    sync: () => {
      row.sync();
      const idle = atDefault(def);
      setClass(b, 'is-idle', idle);
      setAttr(b, 'tabindex', idle ? '-1' : '0');
    },
    reset,
  };
}

export interface PageView extends Row {
  filter(tokens: readonly string[]): number;
  reset(): void;
  changed(): boolean;
}

const words = (...parts: string[]): string => parts.filter(Boolean).join(' \n ').toLowerCase();

export function buildPage(page: PageId, env: BlockEnv): PageView {
  const root = el('<div class="fsh-settings-groups"></div>');
  const entries: Array<{ def: SettingDef; row: Row; group: HTMLElement; hay: string }> = [];
  const groups = new Map<string, HTMLElement>();
  const title = PAGES.find((p) => p.id === page)?.title ?? '';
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
    entries.push({ def, row, group: g, hay: '' });
  }
  const pending = (): typeof entries => entries.filter((e) => resettable(e.def) && !atDefault(e.def));
  return {
    el: root,
    sync: () => { for (const e of entries) e.row.sync(); },
    filter: (tokens) => {
      const shown = new Map<HTMLElement, boolean>();
      let count = 0;
      for (const e of entries) {
        if (!e.hay) {
          const d = e.def;
          e.hay = words(title, t(title), d.group, t(d.group), d.label, label(d), d.description ?? '', d.description ? t(d.description) : '', d.id);
        }
        const hit = tokens.every((tk) => e.hay.includes(tk));
        setAttr(e.row.el, 'data-filtered', hit ? null : '');
        shown.set(e.group, (shown.get(e.group) ?? false) || hit);
        if (hit) count += 1;
      }
      for (const [g, on] of shown) setHidden(g, !on);
      return count;
    },
    reset: () => {
      const list = pending();
      for (const e of list) if (e.def.id !== 'language') { if (e.row.reset) e.row.reset(); else resetSetting(e.def.id); }
      env.sync();
      if (list.some((e) => e.def.id === 'language')) resetSetting('language');
    },
    changed: () => pending().length > 0,
  };
}
