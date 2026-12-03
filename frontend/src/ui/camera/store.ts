import type { Workspace } from '../context';
import {
  CMD, DEFAULTS, FALLBACK_KINDS, fromSummary, parseDoc, parseKinds, parseRows, signature,
  type CameraDoc, type CameraRow, type LensKinds, type Values,
} from './model';

const READ_DELAY_MS = 90;
const STALE_INDEX = /no camera at index|unknown_camera/i;

export class CameraStore {
  kinds: LensKinds = FALLBACK_KINDS;
  kindsKnown = false;
  rows: CameraRow[] = [];
  doc: CameraDoc | null = null;
  error = '';
  private readonly fns = new Set<() => void>();
  private holds = 0;
  private epoch = 0;
  private stale = true;
  private visible = false;
  private reading = false;
  private again = false;
  private timer: number | undefined;
  private kindsFor: unknown = null;
  private rowsKey = '';
  private readonly offs: (() => void)[];

  constructor(private readonly ws: Workspace) {
    const { client } = ws;
    this.offs = [
      client.onSummary(() => this.summaryChanged()),
      client.onCatalogue(() => { void this.loadKinds(); this.markStale(); }),
      client.onState(() => { if (client.state === 'ready') { void this.loadKinds(); this.markStale(); } else this.emit(); }),
    ];
    void this.loadKinds();
    this.summaryChanged();
  }

  dispose(): void {
    window.clearTimeout(this.timer);
    for (const off of this.offs) off();
    this.fns.clear();
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  active(): number {
    const row = this.rows.find((r) => r.active);
    if (row) return row.index;
    const i = this.ws.client.summary?.camera?.index;
    return typeof i === 'number' ? i : 0;
  }

  row(index: number): CameraRow | null { return this.rows.find((r) => r.index === index) ?? null; }

  values(): Values {
    if (this.doc) return this.doc.values;
    const entry = (this.ws.client.summary?.cameras ?? [])[this.active()];
    return entry ? { ...DEFAULTS, ...fromSummary(entry) } : DEFAULTS;
  }

  setVisible(on: boolean): void {
    this.visible = on;
    if (on && this.stale) this.schedule();
  }

  markStale(): void {
    this.stale = true;
    this.schedule();
  }

  hold(): () => void {
    this.holds++;
    this.epoch++;
    let released = false;
    return () => {
      if (released) return;
      released = true;
      this.holds--;
      this.markStale();
    };
  }

  patch(values: Values): void {
    const d = this.doc;
    if (!d) return;
    this.epoch++;
    this.doc = { ...d, values: { ...d.values, ...values } };
    if (values.focus_distance !== undefined && typeof values.focus_distance === 'number' && values.focus_distance > 0) this.doc.focusInForce = values.focus_distance;
    this.emit();
  }

  private emit(): void { for (const fn of this.fns) fn(); }

  private summaryChanged(): void {
    const s = this.ws.client.summary;
    const rows = parseRows(s?.cameras ?? []);
    const key = JSON.stringify(rows);
    const rowsChanged = key !== this.rowsKey;
    if (rowsChanged) { this.rowsKey = key; this.rows = rows; }
    const active = this.active();
    if (this.holds === 0 && this.doc && this.doc.index !== active) {
      const entry = (s?.cameras ?? [])[active];
      this.doc = { ...this.doc, index: active, values: { ...this.doc.values, ...(entry ? fromSummary(entry) : {}) } };
      this.emit();
    } else if (rowsChanged) this.emit();
    this.markStale();
  }

  private async loadKinds(): Promise<void> {
    const { client } = this.ws;
    if (client.state !== 'ready' || !client.has(CMD.kinds)) return;
    const token = client.entry(CMD.kinds);
    if (token === this.kindsFor && this.kindsKnown) return;
    this.kindsFor = token;
    try {
      this.kinds = parseKinds(await client.dispatch(CMD.kinds, {}));
      this.kindsKnown = true;
      this.emit();
    } catch (err) {
      this.kindsFor = null;
      this.error = err instanceof Error ? err.message : String(err);
      this.emit();
    }
  }

  private schedule(): void {
    if (!this.visible || this.holds > 0) return;
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => { void this.read(); }, READ_DELAY_MS);
  }

  private async read(): Promise<void> {
    if (!this.stale || !this.visible || this.holds > 0) return;
    if (this.reading) { this.again = true; return; }
    const { client } = this.ws;
    if (client.state !== 'ready' || !client.has(CMD.get)) return;
    this.reading = true;
    this.stale = false;
    const epoch = this.epoch;
    try {
      const doc = parseDoc(await client.dispatch(CMD.get, { index: this.active() }));
      if (epoch === this.epoch && this.holds === 0) {
        const changed = signature(doc) !== signature(this.doc);
        this.doc = doc;
        if (this.error) { this.error = ''; this.emit(); } else if (changed) this.emit();
      } else this.stale = true;
    } catch (err) {
      const text = err instanceof Error ? err.message : String(err);
      if (STALE_INDEX.test(text)) client.scheduleRefresh(0);
      else { this.error = text; this.emit(); }
    } finally {
      this.reading = false;
      if (this.again || this.stale) { this.again = false; this.schedule(); }
    }
  }
}
