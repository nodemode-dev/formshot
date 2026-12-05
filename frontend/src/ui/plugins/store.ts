import type { Events } from '../../shell/events';
import {
  asLogLine, asState, listPlugins, readLog, readPanel, type LogLine, type PluginInfo, type PluginList, type Values,
} from './service';

export const LOG_KEEP = 500;

export interface KeyedLine extends LogLine { seq: number }

type Topic = 'list' | 'log' | 'panel';
type Fn = (id: string) => void;

export class PluginStore {
  folder = '';
  plugins: PluginInfo[] = [];
  loaded = false;
  failed = '';
  private readonly logs = new Map<string, KeyedLine[]>();
  private readonly logLoaded = new Set<string>();
  private readonly values = new Map<string, Values>();
  private readonly subs: Record<Topic, Set<Fn>> = { list: new Set(), log: new Set(), panel: new Set() };
  private seq = 0;
  private loading: Promise<void> | null = null;
  private again = false;
  toastOf: ((id: string, text: string) => void) | null = null;

  constructor(private readonly events: Events) {
    events.on('plugin.state', (e) => this.onState(String(e.id ?? ''), e.state, e.reason));
    events.on('plugin.log', (e) => this.onLog(String(e.id ?? ''), asLogLine({ level: e.level, text: e.text })));
    events.on('plugin.toast', (e) => { const id = String(e.id ?? ''), text = typeof e.text === 'string' ? e.text : ''; if (id && text) this.toastOf?.(id, text); });
    events.on('plugin.panel', (e) => this.onPanel(String(e.id ?? ''), String(e.panel ?? ''), e.values));
    events.on('hello', () => void this.refresh());
    events.on('resync', () => { this.logLoaded.clear(); void this.refresh(); });
  }

  on(topic: Topic, fn: Fn): () => void {
    this.subs[topic].add(fn);
    return () => { this.subs[topic].delete(fn); };
  }

  private emit(topic: Topic, id: string): void {
    for (const fn of this.subs[topic]) {
      try { fn(id); } catch (err) { console.error(err); }
    }
  }

  get(id: string): PluginInfo | undefined { return this.plugins.find((p) => p.id === id); }

  refresh(): Promise<void> {
    if (this.loading) { this.again = true; return this.loading; }
    this.loading = (async () => {
      do {
        this.again = false;
        try {
          const r: PluginList = await listPlugins();
          this.folder = r.folder;
          this.plugins = r.plugins;
          this.failed = '';
        } catch (err) {
          this.failed = err instanceof Error ? err.message : String(err);
        }
        this.loaded = true;
        for (const id of [...this.values.keys()]) if (!this.get(id.split('\n')[0])) this.values.delete(id);
        this.emit('list', '');
      } while (this.again);
    })().finally(() => { this.loading = null; });
    return this.loading;
  }

  patch(id: string, change: Partial<PluginInfo>): void {
    const i = this.plugins.findIndex((p) => p.id === id);
    if (i < 0) return;
    this.plugins = this.plugins.map((p, j) => (j === i ? { ...p, ...change } : p));
    this.emit('list', id);
  }

  private onState(id: string, state: unknown, reason: unknown): void {
    if (!id) return;
    const p = this.get(id);
    if (!p) { void this.refresh(); return; }
    const next = asState(state);
    const why = typeof reason === 'string' ? reason : '';
    const change: Partial<PluginInfo> = { state: next, reason: why };
    if (next === 'running' || next === 'starting') change.enabled = true;
    if (p.state !== next || p.reason !== why || (change.enabled !== undefined && change.enabled !== p.enabled)) this.patch(id, change);
    if (next !== 'starting') void this.refresh();
  }

  lines(id: string): KeyedLine[] { return this.logs.get(id) ?? []; }

  async loadLog(id: string, force = false): Promise<void> {
    if (!force && this.logLoaded.has(id)) return;
    const got = await readLog(id);
    this.logLoaded.add(id);
    this.logs.set(id, got.slice(-LOG_KEEP).map((l) => ({ ...l, seq: ++this.seq })));
    this.emit('log', id);
  }

  private onLog(id: string, line: LogLine | null): void {
    if (!id || !line) return;
    if (!this.logLoaded.has(id)) return;
    const all = this.logs.get(id) ?? [];
    all.push({ ...line, seq: ++this.seq });
    if (all.length > LOG_KEEP) all.splice(0, all.length - LOG_KEEP);
    this.logs.set(id, all);
    this.emit('log', id);
  }

  forgetLog(id: string): void {
    this.logLoaded.delete(id);
    this.logs.delete(id);
  }

  valuesOf(id: string, panel: string): Values | undefined { return this.values.get(`${id}\n${panel}`); }

  async loadPanel(id: string, panel: string): Promise<Values> {
    const got = await readPanel(id, panel);
    const key = `${id}\n${panel}`;
    this.values.set(key, { ...(this.values.get(key) ?? {}), ...got });
    this.emit('panel', key);
    return got;
  }

  setLocal(id: string, panel: string, field: string, value: unknown): void {
    const key = `${id}\n${panel}`;
    this.values.set(key, { ...(this.values.get(key) ?? {}), [field]: value });
  }

  private onPanel(id: string, panel: string, values: unknown): void {
    if (!id || !panel || !values || typeof values !== 'object' || Array.isArray(values)) return;
    const key = `${id}\n${panel}`;
    this.values.set(key, { ...(this.values.get(key) ?? {}), ...(values as Values) });
    this.emit('panel', key);
  }
}
