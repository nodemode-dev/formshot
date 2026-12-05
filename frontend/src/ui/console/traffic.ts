import type { EngineEvent } from '../../shell/events';
import { t } from '../../i18n';

export type Source = 'window' | 'script' | 'plugin' | 'link' | 'mcp';
export type Kind = 'input' | 'result' | 'error' | 'info' | 'traffic';

export interface Entry {
  kind: Kind;
  source: Source;
  time: number;
  chip: string;
  who: string;
  text: string;
  ms?: number;
  ok?: boolean;
  body?: string;
}

export const SOURCES: readonly Source[] = ['window', 'script', 'plugin', 'link', 'mcp'];

export const SOURCE_LABEL: Readonly<Record<Source, string>> = {
  window: 'Typed',
  script: 'Scripts',
  plugin: 'Plugins',
  link: 'Links',
  mcp: 'MCP',
};

const CHIP: Readonly<Record<Source, string>> = {
  window: 'Window',
  script: 'Script',
  plugin: 'Plugin',
  link: 'Link',
  mcp: 'MCP',
};

const STATE: Readonly<Record<string, string>> = {
  stopped: 'Stopped',
  starting: 'Starting',
  running: 'Running',
  crashed: 'Crashed',
  needs_permission: 'Needs permission',
  refused: 'Refused',
};

const BODY_LIMIT = 20000;
const LINE_LIMIT = 240;

const str = (v: unknown): string => (typeof v === 'string' ? v : typeof v === 'number' || typeof v === 'boolean' ? String(v) : '');

export function chipOf(source: Source): string { return t(CHIP[source]); }

export function sourceOf(v: unknown): Source {
  return v === 'script' || v === 'plugin' || v === 'link' || v === 'mcp' ? v : 'script';
}

export function clip(text: string, limit = LINE_LIMIT): string {
  return text.length > limit ? `${text.slice(0, limit - 1)}…` : text;
}

export function pretty(v: unknown): string {
  let text: string;
  try { text = JSON.stringify(v, null, 2) ?? String(v); } catch { text = String(v); }
  if (text.length <= BODY_LIMIT) return text;
  return `${text.slice(0, BODY_LIMIT)}\n${t('({n} more characters)', { n: String(text.length - BODY_LIMIT) })}`;
}

function compact(v: unknown): string {
  try { return clip(JSON.stringify(v) ?? ''); } catch { return ''; }
}

function payload(e: EngineEvent): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(e)) if (k !== 'seq' && k !== 'type') out[k] = v;
  return out;
}

export function fromTraffic(e: EngineEvent, now: number): Entry {
  const source = sourceOf(e.source);
  const ok = e.ok !== false;
  const label = str(e.label);
  const name = str(e.name) || t('(no command)');
  return {
    kind: 'traffic',
    source,
    time: now,
    chip: chipOf(source),
    who: str(e.client),
    text: label ? `${name} · ${label}` : name,
    ms: typeof e.ms === 'number' && Number.isFinite(e.ms) ? Math.max(0, Math.round(e.ms)) : undefined,
    ok,
  };
}

export function fromPlugin(e: EngineEvent, now: number): Entry | null {
  const what = e.type.slice('plugin.'.length);
  const id = str(e.id);
  const base = { kind: 'traffic' as const, source: 'plugin' as const, time: now, chip: chipOf('plugin'), who: id };
  if (what === 'state') {
    const state = str(e.state);
    const reason = str(e.reason);
    const text = STATE[state] ? t(STATE[state]) : state;
    return { ...base, text: reason ? `${text} · ${reason}` : text, ok: state !== 'crashed' && state !== 'refused' };
  }
  if (what === 'log') {
    const level = str(e.level) || 'info';
    const text = clip(str(e.text), 2000);
    return { ...base, text: level === 'info' ? text : `${level} · ${text}`, ok: level !== 'error' };
  }
  if (what === 'toast') return { ...base, text: clip(str(e.text), 2000), ok: true };
  if (what === 'panel') return { ...base, text: `${str(e.panel)} ${compact(e.values)}`.trim(), ok: true };
  return { ...base, text: `${what} ${compact(payload(e))}`.trim(), ok: true };
}

export function fromLink(e: EngineEvent, now: number): Entry {
  const what = e.type.slice('link.'.length);
  const data = payload(e);
  const who = str(data.source) || str(data.client);
  const bits: string[] = [what];
  if (str(data.label)) bits.push(str(data.label));
  if (typeof data.txn === 'number') bits.push(t('transaction {n}', { n: String(data.txn) }));
  if (Array.isArray(data.upserts)) bits.push(t('{n} sent', { n: String(data.upserts.length) }));
  else if (typeof data.upserts === 'number') bits.push(t('{n} sent', { n: String(data.upserts) }));
  if (Array.isArray(data.deletes)) bits.push(t('{n} hidden', { n: String(data.deletes.length) }));
  else if (typeof data.deletes === 'number') bits.push(t('{n} hidden', { n: String(data.deletes) }));
  if (bits.length === 1) {
    const rest: Record<string, unknown> = { ...data };
    delete rest.source;
    delete rest.client;
    if (Object.keys(rest).length) bits.push(compact(rest));
  }
  return {
    kind: 'traffic',
    source: 'link',
    time: now,
    chip: chipOf('link'),
    who,
    text: bits.join(' · '),
    ms: typeof data.ms === 'number' ? Math.max(0, Math.round(data.ms)) : undefined,
    ok: data.ok !== false && !data.error,
  };
}
