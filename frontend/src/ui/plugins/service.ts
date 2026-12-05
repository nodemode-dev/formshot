import { api, ApiError } from '../../shell/api';
import { windowKeyReady } from '../../shell/window-key';
import { t } from '../../i18n';

export type PluginState = 'stopped' | 'starting' | 'running' | 'crashed' | 'needs_permission' | 'refused';
export type MenuName = 'Plugins' | 'Render' | 'Material' | 'Scene';
export type FieldKind = 'number' | 'text' | 'toggle' | 'choice' | 'colour' | 'file' | 'folder' | 'label' | 'button';

export interface PluginCommand { id: string; title: string; menu: MenuName; keys: string }
export interface PanelField {
  id: string; kind: FieldKind; label: string; default: unknown;
  min?: number; max?: number; step?: number; options: string[];
}
export interface PanelDecl { id: string; title: string; fields: PanelField[] }

export interface PluginInfo {
  id: string; name: string; version: string; description: string; author: string;
  enabled: boolean; state: PluginState; reason: string;
  commands: PluginCommand[]; panels: PanelDecl[]; events: string[];
  hasCode: boolean; source: 'user' | 'example';
}

export interface PluginList { folder: string; plugins: PluginInfo[] }
export interface LogLine { level: string; text: string }
export type Values = Record<string, unknown>;

export interface EnableReply { state: PluginState | ''; request: string; reason: string }

type Obj = Record<string, unknown>;

const STATES: readonly PluginState[] = ['stopped', 'starting', 'running', 'crashed', 'needs_permission', 'refused'];
const MENUS: readonly MenuName[] = ['Plugins', 'Render', 'Material', 'Scene'];
const KINDS: readonly FieldKind[] = ['number', 'text', 'toggle', 'choice', 'colour', 'file', 'folder', 'label', 'button'];

const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const str = (v: unknown): string => (typeof v === 'string' ? v : '');
const num = (v: unknown): number | undefined => (typeof v === 'number' && Number.isFinite(v) ? v : undefined);
const list = (v: unknown): unknown[] => (Array.isArray(v) ? v : []);
const strings = (v: unknown): string[] => list(v).filter((s): s is string => typeof s === 'string');

export const asState = (v: unknown): PluginState => (STATES.includes(v as PluginState) ? v as PluginState : 'stopped');

function asCommand(raw: unknown): PluginCommand | null {
  const c = obj(raw);
  const id = str(c.id);
  if (!id) return null;
  return { id, title: str(c.title) || id, menu: MENUS.includes(c.menu as MenuName) ? c.menu as MenuName : 'Plugins', keys: str(c.keys) };
}

function asField(raw: unknown): PanelField | null {
  const f = obj(raw);
  const id = str(f.id);
  if (!id || !KINDS.includes(f.kind as FieldKind)) return null;
  const out: PanelField = { id, kind: f.kind as FieldKind, label: str(f.label) || id, default: f.default, options: strings(f.options) };
  const min = num(f.min), max = num(f.max), step = num(f.step);
  if (min !== undefined) out.min = min;
  if (max !== undefined) out.max = max;
  if (step !== undefined && step > 0) out.step = step;
  return out;
}

function asPanel(raw: unknown): PanelDecl | null {
  const p = obj(raw);
  const id = str(p.id);
  if (!id) return null;
  return { id, title: str(p.title) || id, fields: list(p.fields).map(asField).filter((f): f is PanelField => f !== null) };
}

export function asPlugin(raw: unknown): PluginInfo | null {
  const p = obj(raw);
  const id = str(p.id);
  if (!id) return null;
  return {
    id,
    name: str(p.name) || id,
    version: str(p.version),
    description: str(p.description),
    author: str(p.author),
    enabled: p.enabled === true,
    state: asState(p.state),
    reason: str(p.reason),
    commands: list(p.commands).map(asCommand).filter((c): c is PluginCommand => c !== null),
    panels: list(p.panels).map(asPanel).filter((c): c is PanelDecl => c !== null),
    events: strings(p.events),
    hasCode: p.has_code === true,
    source: p.source === 'example' ? 'example' : 'user',
  };
}

export function asLogLine(raw: unknown): LogLine | null {
  if (typeof raw === 'string') return { level: 'info', text: raw };
  const l = obj(raw);
  const text = str(l.text) || str(l.line) || str(l.message);
  if (!text) return null;
  return { level: str(l.level) || 'info', text };
}

const base = (id: string): string => `/api/plugins/${encodeURIComponent(id)}`;

export async function listPlugins(): Promise<PluginList> {
  const raw = obj(await api.get<unknown>('/api/plugins', { timeoutMs: 8000 }));
  return { folder: str(raw.folder), plugins: list(raw.plugins).map(asPlugin).filter((p): p is PluginInfo => p !== null) };
}

function requestOf(r: Obj): string {
  for (const k of ['request', 'consent', 'request_id', 'consent_id', 'requestId', 'consentId']) {
    const v = r[k];
    if (typeof v === 'string' && v) return v;
    const inner = obj(v);
    if (typeof inner.id === 'string' && inner.id) return inner.id;
  }
  return '';
}

export async function enablePlugin(id: string): Promise<EnableReply> {
  let raw: Obj;
  try {
    raw = obj(await api.post<unknown>(`${base(id)}/enable`, {}, { timeoutMs: 15000 }));
  } catch (err) {
    if (err instanceof ApiError && err.code === 'needs_permission') return { state: 'needs_permission', request: '', reason: err.message };
    throw err;
  }
  const inner = obj(raw.plugin);
  const state = typeof raw.state === 'string' ? raw.state : str(inner.state);
  return { state: STATES.includes(state as PluginState) ? state as PluginState : '', request: requestOf(raw), reason: str(raw.reason) || str(inner.reason) };
}

export const disablePlugin = (id: string): Promise<unknown> => api.post(`${base(id)}/disable`, {}, { timeoutMs: 15000 });
export const restartPlugin = (id: string): Promise<unknown> => api.post(`${base(id)}/restart`, {}, { timeoutMs: 15000 });
export const removePlugin = (id: string): Promise<unknown> => api.del(base(id), { timeoutMs: 15000 });
export const runPluginCommand = (id: string, command: string): Promise<unknown> => api.post(`${base(id)}/command`, { command }, { timeoutMs: 15000 });
export const sendPanelValue = (id: string, panel: string, field: string, value: unknown): Promise<unknown> =>
  api.post(`${base(id)}/panel`, { panel, field, value }, { timeoutMs: 15000 });

export async function readLog(id: string): Promise<LogLine[]> {
  const raw = await api.get<unknown>(`${base(id)}/log`, { timeoutMs: 8000 });
  const r = obj(raw);
  const lines = Array.isArray(raw) ? raw : list(r.lines ?? r.log ?? r.entries);
  return lines.map(asLogLine).filter((l): l is LogLine => l !== null);
}

export async function readPanel(id: string, panel: string): Promise<Values> {
  const raw = obj(await api.get<unknown>(`${base(id)}/panel/${encodeURIComponent(panel)}`, { timeoutMs: 8000 }));
  return 'values' in raw ? obj(raw.values) : raw;
}

function installedId(raw: unknown): string {
  const r = obj(raw);
  return str(r.id) || str(obj(r.plugin).id);
}

export async function installTemplate(newId: string): Promise<string> {
  return installedId(await api.post<unknown>('/api/plugins/install', { template: newId }, { timeoutMs: 20000 })) || newId;
}

export async function installExample(example: string): Promise<string> {
  return installedId(await api.post<unknown>('/api/plugins/install', { example }, { timeoutMs: 20000 })) || example;
}

export async function installZip(file: File): Promise<string> {
  await windowKeyReady();
  const form = new FormData();
  form.append('file', file, file.name);
  let res: Response;
  try {
    res = await fetch(api.url('/api/plugins/install'), { method: 'POST', body: form });
  } catch {
    throw new Error(t('The FormShot service is not reachable'));
  }
  const text = await res.text();
  let body: unknown = {};
  try { body = text ? JSON.parse(text) : {}; } catch { body = {}; }
  if (!res.ok) {
    const d = obj(body).detail;
    const message = str(d) || str(obj(d).message) || t('The upload failed ({status})', { status: res.status });
    throw new Error(message);
  }
  return installedId(body);
}

export const PLUGIN_ID = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
