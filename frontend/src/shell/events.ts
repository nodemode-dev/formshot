import { api } from './api';
import { streamTicket } from './window-key';

export interface EngineEvent {
  seq?: number;
  type: string;
  revision?: number;
  [key: string]: unknown;
}

type Handler = (e: EngineEvent) => void;

export class Events {
  private source: EventSource | null = null;
  private opening = false;
  private readonly handlers = new Map<string, Set<Handler>>();
  private readonly statusHandlers = new Set<(connected: boolean) => void>();
  private lastSeq = 0;
  connected = false;

  start(): void {
    if (this.source || this.opening) return;
    this.opening = true;
    void streamTicket().then((ticket) => {
      this.opening = false;
      this.open(ticket);
    });
  }

  private open(ticket: string): void {
    const src = new EventSource(api.url(`/api/events?ticket=${encodeURIComponent(ticket)}`));
    this.source = src;
    src.onopen = () => this.status(true);
    src.onerror = () => {
      this.status(false);
      src.close();
      if (this.source === src) this.source = null;
      window.setTimeout(() => this.start(), 1500);
    };
    src.onmessage = (m) => {
      let e: EngineEvent;
      try { e = JSON.parse(m.data) as EngineEvent; } catch { return; }
      if (e.type === 'hello') {
        const resync = this.lastSeq > 0;
        this.emit({ type: resync ? 'resync' : 'hello', revision: e.revision });
        return;
      }
      if (typeof e.seq === 'number') this.lastSeq = e.seq;
      this.emit(e);
    };
  }

  on(type: string, fn: Handler): () => void {
    let set = this.handlers.get(type);
    if (!set) { set = new Set(); this.handlers.set(type, set); }
    set.add(fn);
    return () => { set?.delete(fn); };
  }

  onStatus(fn: (connected: boolean) => void): () => void {
    this.statusHandlers.add(fn);
    return () => { this.statusHandlers.delete(fn); };
  }

  emit(e: EngineEvent): void {
    for (const fn of this.handlers.get(e.type) ?? []) fn(e);
    for (const fn of this.handlers.get('*') ?? []) fn(e);
  }

  private status(on: boolean): void {
    if (this.connected === on) return;
    this.connected = on;
    for (const fn of this.statusHandlers) fn(on);
  }
}

export const events = new Events();
