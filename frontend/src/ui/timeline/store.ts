import { api } from '../../shell/api';
import type { Workspace } from '../context';
import { CMD, EMPTY_STATUS, parseStatus, type AnimStatus, type RigInfo } from './model';
import { readRigs } from './rigs-source';

const STATUS_DELAY_MS = 40;
const RIGS_DELAY_MS = 150;
const CHANGE_EVENTS = ['scene.changed', 'document.changed', 'history.changed'];
const QUIET = /^(selection\.|view\.|render\.|camera\.set$|camera\.pick_focus$)/;
const RIG_WORDS =/rig|turntable|orbit|camera_path|anim\.clear|^history\.|^file\.|^document\.|^shot\.|^config\.|^template\./;

export type StoreChange = 'status' | 'rigs';

export class TimelineStore {
  status: AnimStatus = EMPTY_STATUS;
  rigs: RigInfo[] = [];
  loaded = false;
  private statusTimer: number | undefined;
  private rigsTimer: number | undefined;
  private statusBusy = false;
  private statusAgain = false;
  private rigsBusy = false;
  private rigsAgain = false;
  private rigsWanted = true;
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

  changed(command: string): void {
    if (RIG_WORDS.test(command)) this.rigsWanted = true;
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
      const next = parseStatus(await api.dispatch(CMD.status, {}, { timeoutMs: 15000 }));
      const before = this.status;
      const first = !this.loaded;
      this.status = next;
      this.loaded = true;
      if (next.rigs !== this.rigs.length || next.rigs !== before.rigs) this.rigsWanted = true;
      if (first || JSON.stringify(before) !== JSON.stringify(next)) this.emit('status');
      if (this.rigsWanted) this.scheduleRigs();
    } catch {
      return;
    } finally {
      this.statusBusy = false;
      if (this.statusAgain) { this.statusAgain = false; this.schedule(0); }
    }
  }

  private scheduleRigs(): void {
    window.clearTimeout(this.rigsTimer);
    this.rigsTimer = window.setTimeout(() => { void this.loadRigs(); }, RIGS_DELAY_MS);
  }

  private async loadRigs(): Promise<void> {
    if (this.rigsBusy) { this.rigsAgain = true; return; }
    this.rigsWanted = false;
    if (this.status.rigs === 0) {
      if (this.rigs.length) { this.rigs = []; this.emit('rigs'); }
      return;
    }
    this.rigsBusy = true;
    try {
      const next = await readRigs();
      if (JSON.stringify(next) !== JSON.stringify(this.rigs)) { this.rigs = next; this.emit('rigs'); }
    } catch {
      this.rigsWanted = true;
    } finally {
      this.rigsBusy = false;
      if (this.rigsAgain) { this.rigsAgain = false; this.scheduleRigs(); }
    }
  }
}
