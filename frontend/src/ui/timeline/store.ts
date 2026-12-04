import { api } from '../../shell/api';
import type { Workspace } from '../context';
import { body, CMD, EMPTY_STATUS, parseRigs, parseStatus, type AnimStatus, type RigInfo } from './model';

const STATUS_DELAY_MS = 40;
const CHANGE_EVENTS = ['scene.changed', 'document.changed', 'history.changed'];
const QUIET = /^(selection\.|view\.|render\.|camera\.set$|camera\.pick_focus$)/;

export type StoreChange = 'status' | 'rigs';

export class TimelineStore {
  status: AnimStatus = EMPTY_STATUS;
  rigs: RigInfo[] = [];
  loaded = false;
  private statusTimer: number | undefined;
  private statusBusy = false;
  private statusAgain = false;
  private readonly fns = new Set<(what: StoreChange) => void>();

  constructor(private readonly ws: Workspace) {
    ws.client.onDispatch((n) => {
      if (n.change === 'none' || n.name === CMD.status || QUIET.test(n.name)) return;
      this.changed(n.name);
    });
    for (const type of CHANGE_EVENTS) ws.ctx.events.on(type, (e) => this.changed(typeof e.command === 'string' ? e.command : type));
    ws.ctx.events.on('resync', () => this.changed('history.resync'));
    ws.client.onState(() => { if (ws.client.state === 'ready') this.changed('history.ready'); });
    ws.client.onCatalogue(() => this.changed('history.catalogue'));
  }

  onChange(fn: (what: StoreChange) => void): () => void {
    this.fns.add(fn);
    return () => { this.fns.delete(fn); };
  }

  get available(): boolean { return this.ws.canRun(CMD.status); }

  changed(_command: string): void {
    this.schedule(STATUS_DELAY_MS);
  }

  schedule(ms = 0): void {
    window.clearTimeout(this.statusTimer);
    this.statusTimer = window.setTimeout(() => { void this.load(); }, ms);
  }

  setTimeShown(time: number | null, frame: number | null): void {
    if (this.status.time === time) return;
    this.status = { ...this.status, time, frame };
    this.emit('status');
  }

  private emit(what: StoreChange): void {
    for (const fn of this.fns) fn(what);
  }

  private async load(): Promise<void> {
    if (!this.available) return;
    if (this.statusBusy) { this.statusAgain = true; return; }
    this.statusBusy = true;
    try {
      const raw = await api.dispatch(CMD.status, {}, { timeoutMs: 15000 });
      const next = parseStatus(raw);
      const rigs = parseRigs(body(raw));
      const before = this.status;
      const first = !this.loaded;
      this.status = next;
      this.loaded = true;
      if (first || JSON.stringify(before) !== JSON.stringify(next)) this.emit('status');
      if (JSON.stringify(rigs) !== JSON.stringify(this.rigs)) { this.rigs = rigs; this.emit('rigs'); }
    } catch {
      return;
    } finally {
      this.statusBusy = false;
      if (this.statusAgain) { this.statusAgain = false; this.schedule(0); }
    }
  }
}
