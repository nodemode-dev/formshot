import { api, ApiError, type CatalogueEntry } from '../shell/api';
import { events } from '../shell/events';
import { parseSummary, type ChangeLevel, type SceneSummary } from './types';

export type EngineState = 'connecting' | 'ready' | 'unavailable' | 'offline';
export type MessageKind = 'info' | 'error';

export const SUMMARY_COMMAND = 'scene.summary';
export const UNDO_COMMANDS = ['history.undo', 'undo', 'edit.undo'] as const;
export const REDO_COMMANDS = ['history.redo', 'redo', 'edit.redo'] as const;

const LEVELS: readonly ChangeLevel[] = ['none', 'display', 'region', 'full'];
const RETRY_MIN_MS = 2000;
const RETRY_MAX_MS = 30000;
const REFRESH_DELAY_MS = 80;

export class EngineError extends Error {
  constructor(message: string, readonly status: number, readonly code: string) { super(message); }
}

export interface DispatchNotice {
  name: string;
  args: Record<string, unknown>;
  change: ChangeLevel;
  result: unknown;
}

function levelOf(v: unknown): ChangeLevel | null {
  return typeof v === 'string' && (LEVELS as readonly string[]).includes(v) ? v as ChangeLevel : null;
}

export function entryChange(entry: CatalogueEntry | undefined): ChangeLevel {
  if (!entry) return 'full';
  const found = levelOf(entry.change) ?? levelOf(entry.change_level) ?? levelOf(entry.level);
  if (found) return found;
  if (entry.mutates === false) return 'none';
  return 'full';
}

export function entryDescription(entry: CatalogueEntry): string {
  for (const k of ['description', 'summary', 'title']) {
    const v = entry[k];
    if (typeof v === 'string' && v) return v;
  }
  return '';
}

export function entryRequiresArgs(entry: CatalogueEntry): boolean {
  for (const k of ['args', 'schema', 'input_schema', 'inputSchema', 'params']) {
    const s = entry[k];
    if (s && typeof s === 'object' && !Array.isArray(s)) {
      const req = (s as { required?: unknown }).required;
      if (Array.isArray(req) && req.length > 0) return true;
    }
  }
  return false;
}

export class EngineClient {
  state: EngineState = 'connecting';
  reason = '';
  summary: SceneSummary | null = null;
  private entries = new Map<string, CatalogueEntry>();
  private retryMs = RETRY_MIN_MS;
  private retryTimer: number | undefined;
  private refreshTimer: number | undefined;
  private refreshing = false;
  private loading = false;
  private refreshAgain = false;
  private readonly stateFns = new Set<() => void>();
  private readonly summaryFns = new Set<() => void>();
  private readonly catalogueFns = new Set<() => void>();
  private readonly dispatchFns = new Set<(n: DispatchNotice) => void>();
  private readonly messageFns = new Set<(text: string, kind: MessageKind) => void>();

  start(): void { void this.loadCatalogue(); }

  retryNow(): void {
    if (this.state === 'ready') { this.scheduleRefresh(0); return; }
    window.clearTimeout(this.retryTimer);
    this.retryMs = RETRY_MIN_MS;
    void this.loadCatalogue();
  }

  has(name: string): boolean { return this.entries.has(name); }
  entry(name: string): CatalogueEntry | undefined { return this.entries.get(name); }
  catalogue(): CatalogueEntry[] { return [...this.entries.values()]; }
  first(names: readonly string[]): string | null { return names.find((n) => this.entries.has(n)) ?? null; }

  onState(fn: () => void): () => void { this.stateFns.add(fn); return () => { this.stateFns.delete(fn); }; }
  onSummary(fn: () => void): () => void { this.summaryFns.add(fn); return () => { this.summaryFns.delete(fn); }; }
  onCatalogue(fn: () => void): () => void { this.catalogueFns.add(fn); return () => { this.catalogueFns.delete(fn); }; }
  onDispatch(fn: (n: DispatchNotice) => void): () => void { this.dispatchFns.add(fn); return () => { this.dispatchFns.delete(fn); }; }
  onMessage(fn: (text: string, kind: MessageKind) => void): () => void { this.messageFns.add(fn); return () => { this.messageFns.delete(fn); }; }

  message(text: string, kind: MessageKind = 'info'): void {
    for (const fn of this.messageFns) fn(text, kind);
  }

  async dispatch<T = unknown>(name: string, args: Record<string, unknown> = {}): Promise<T> {
    let result: unknown;
    try {
      result = await api.dispatch<unknown>(name, args);
    } catch (err) {
      throw this.failed(err);
    }
    const reply = result && typeof result === 'object' ? result as Record<string, unknown> : {};
    const change = levelOf(reply.change) ?? levelOf(reply.change_level) ?? entryChange(this.entries.get(name));
    if (this.state !== 'ready') this.setState('ready', '');
    for (const fn of this.dispatchFns) fn({ name, args, change, result });
    events.emit({ type: 'ui.dispatched', name });
    if (change !== 'none' && name !== SUMMARY_COMMAND) this.scheduleRefresh(REFRESH_DELAY_MS);
    return result as T;
  }

  scheduleRefresh(delay = REFRESH_DELAY_MS): void {
    window.clearTimeout(this.refreshTimer);
    this.refreshTimer = window.setTimeout(() => { void this.refresh(); }, delay);
  }

  async refresh(): Promise<void> {
    if (!this.entries.has(SUMMARY_COMMAND)) return;
    if (this.refreshing) { this.refreshAgain = true; return; }
    this.refreshing = true;
    try {
      const raw = await api.dispatch<unknown>(SUMMARY_COMMAND, {});
      const next = parseSummary(raw);
      if (next) { this.summary = next; for (const fn of this.summaryFns) fn(); }
    } catch (err) {
      const e = this.failed(err);
      if (e.status !== 503 && e.status !== 0) this.message(e.message, 'error');
    } finally {
      this.refreshing = false;
      if (this.refreshAgain) { this.refreshAgain = false; this.scheduleRefresh(0); }
    }
  }

  private async loadCatalogue(): Promise<void> {
    window.clearTimeout(this.retryTimer);
    this.retryTimer = undefined;
    if (this.loading) return;
    this.loading = true;
    try {
      const cat = await api.catalogue({ timeoutMs: 8000 });
      const next = new Map<string, CatalogueEntry>();
      for (const e of cat.commands) if (e && typeof e.name === 'string') next.set(e.name, e);
      this.entries = next;
      this.retryMs = RETRY_MIN_MS;
      for (const fn of this.catalogueFns) fn();
      this.setState('ready', '');
      await this.refresh();
    } catch (err) {
      this.failed(err);
      if (this.state === 'connecting' || this.state === 'ready') this.setState('unavailable', err instanceof Error ? err.message : String(err));
      this.retryTimer = window.setTimeout(() => { void this.loadCatalogue(); }, this.retryMs);
      this.retryMs = Math.min(RETRY_MAX_MS, this.retryMs * 2);
      this.loading = false;
      return;
    }
    this.loading = false;
  }

  private failed(err: unknown): EngineError {
    if (err instanceof ApiError) {
      if (err.status === 0 && err.code === 'unreachable') this.setState('offline', err.message);
      else if (err.status === 503) this.setState('unavailable', err.message);
      return new EngineError(err.message, err.status, err.code);
    }
    return new EngineError(err instanceof Error ? err.message : String(err), -1, '');
  }

  private setState(state: EngineState, reason: string): void {
    const wasReady = this.state === 'ready';
    if (this.state === state && this.reason === reason) return;
    this.state = state;
    this.reason = reason;
    if (wasReady && state !== 'ready' && this.retryTimer === undefined && !this.loading) {
      this.retryTimer = window.setTimeout(() => { void this.loadCatalogue(); }, this.retryMs);
    }
    for (const fn of this.stateFns) fn();
  }
}
