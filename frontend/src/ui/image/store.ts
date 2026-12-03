import type { Workspace } from '../context';
import {
  defaultStyle, parseTransforms, sameOcio, type OcioChoice, type StyleField, type Style, type Transforms,
} from './model';

export const CMD = {
  set: 'image.set',
  transforms: 'image.display_transforms',
  info: 'image.ocio_info',
  barrier: 'history.barrier',
} as const;

const QUIET = /^(scene\.(summary|meshes|mesh_data)|render\.|view\.|camera\.|selection\.|app\.|history\.(barrier|begin_group)|image\.(set|display_transforms|ocio_info)$|material\.)/;
const CHANGE_EVENTS = ['document.changed', 'history.changed', 'hello', 'resync', 'ui.workspace.loaded'];
const READ_DELAY_MS = 60;

export class ImageStore {
  style: Style = defaultStyle();
  transforms: Transforms = { list: [], ocioAvailable: false, ocioNote: '' };
  loaded = false;
  error = '';
  private fns = new Set<() => void>();
  private holds = 0;
  private epoch = 0;
  private stale = true;
  private visible = false;
  private reading = false;
  private again = false;
  private timer: number | undefined;
  private seen = '';

  constructor(private readonly ws: Workspace) {
    const { client, ctx } = ws;
    client.onSummary(() => this.summaryChanged());
    client.onCatalogue(() => this.markStale());
    client.onState(() => { if (client.state === 'ready') this.markStale(); else this.emit(); });
    client.onDispatch((n) => {
      if (QUIET.test(n.name) || client.entry(n.name)?.mutates === false) return;
      this.markStale();
    });
    for (const type of CHANGE_EVENTS) ctx.events.on(type, () => this.markStale());
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  ready(): boolean { return this.ws.client.state === 'ready' && this.ws.client.has(CMD.set); }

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

  patch(values: Partial<Record<StyleField, number>>): void {
    this.epoch++;
    this.style = { ...this.style, values: { ...this.style.values, ...values } };
    this.emit();
  }

  patchTone(tone: string, ocio: OcioChoice | null): void {
    this.epoch++;
    this.style = { ...this.style, tone, ocio: tone === 'ocio' ? ocio : this.style.ocio };
    this.emit();
  }

  emit(): void { for (const fn of this.fns) fn(); }

  private summaryChanged(): void {
    const s = this.ws.client.summary;
    const key = s ? JSON.stringify([s.revision, s.image?.exposure_ev, s.image?.tone_map]) : '';
    if (key === this.seen) return;
    this.seen = key;
    this.markStale();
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
    if (client.state !== 'ready' || !client.has(CMD.transforms)) { this.emit(); return; }
    this.reading = true;
    this.stale = false;
    const epoch = this.epoch;
    try {
      const got = parseTransforms(await client.dispatch(CMD.transforms, {}));
      if (epoch === this.epoch && this.holds === 0) this.apply(got.transforms, got.style);
      else this.stale = true;
      if (this.error) { this.error = ''; this.emit(); }
    } catch (err) {
      this.error = err instanceof Error ? err.message : String(err);
      this.emit();
    } finally {
      this.reading = false;
      if (this.again || this.stale) { this.again = false; this.schedule(); }
    }
  }

  private apply(transforms: Transforms, style: Style): void {
    const tKey = JSON.stringify(transforms);
    const changedT = tKey !== JSON.stringify(this.transforms);
    const changedS = JSON.stringify(style.values) !== JSON.stringify(this.style.values)
      || style.tone !== this.style.tone || !sameOcio(style.ocio, this.style.ocio);
    if (changedT) this.transforms = transforms;
    if (changedS) this.style = style.tone !== 'ocio' && this.style.ocio ? { ...style, ocio: this.style.ocio } : style;
    const first = !this.loaded;
    this.loaded = true;
    if (changedT || changedS || first) this.emit();
  }
}
