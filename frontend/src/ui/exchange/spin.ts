import { api } from '../../shell/api';
import { el, q, setDisabled, setText, setValue } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { Check, NumberField, Segmented, section } from '../render/fields';
import { catalogue, errorText } from '../import/engine';
import { choosePlace, desktop, discard, documentTitle, download, safeName, showFolder, type Place } from './files';
import { ExchangeDialog } from './sheet';

export const SPIN_COMMANDS = { run: 'export.spin', status: 'export.spin_status', cancel: 'export.spin_cancel' } as const;

type Pic = 'jpg' | 'png';
type Back = 'document' | 'transparent' | 'colour';

interface Kept {
  columns: number; rows: number; low: number; high: number; ownTilt: boolean; start: number;
  ownSize: boolean; width: number; height: number; ownSamples: boolean; samples: number;
  format: Pic; quality: number; background: Back; colour: string; inertia: boolean;
  video: boolean; gif: boolean; fps: number;
}

const KEEP_KEY = 'formshot.exchange.spin';
const DEFAULTS: Kept = {
  columns: 36, rows: 1, low: -10, high: 30, ownTilt: false, start: 0,
  ownSize: false, width: 800, height: 800, ownSamples: false, samples: 128,
  format: 'jpg', quality: 85, background: 'document', colour: '#202024', inertia: true,
  video: true, gif: true, fps: 12,
};
const POLL_MS = 700;
const MAX_FRAMES = 1296;

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const num = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : 0);

function kept(): Kept {
  try {
    const raw = JSON.parse(localStorage.getItem(KEEP_KEY) ?? 'null') as Partial<Kept> | null;
    return { ...DEFAULTS, ...(raw && typeof raw === 'object' ? raw : {}) };
  } catch {
    return { ...DEFAULTS };
  }
}

export class SpinExport extends ExchangeDialog {
  private v: Kept = kept();
  private readonly columns: NumberField;
  private readonly rows: NumberField;
  private readonly ownTilt: Check;
  private readonly low: NumberField;
  private readonly high: NumberField;
  private readonly start: NumberField;
  private readonly framesLine: HTMLElement;
  private readonly ownSize: Check;
  private readonly width: NumberField;
  private readonly height: NumberField;
  private readonly ownSamples: Check;
  private readonly samples: NumberField;
  private readonly format: Segmented<Pic>;
  private readonly quality: NumberField;
  private readonly back: Segmented<Back>;
  private readonly colour: HTMLInputElement;
  private readonly inertia: Check;
  private readonly video: Check;
  private readonly gif: Check;
  private readonly fps: NumberField;
  private readonly movieLine: HTMLElement;
  private readonly name: HTMLInputElement;
  private title = '';
  private place: Place | null = null;
  private id = 0;
  private timer = 0;
  private stopping = false;

  constructor() {
    super('Export Spin Viewer', 'Export...', 'fsh-xch-spin', desktop() ? 'Show in Folder' : 'Download');
    const views = section('Views', 'fsh-xch-views');
    const grid = el('<div class="fsh-xch-pair"></div>');
    this.columns = new NumberField({ label: 'Columns', min: 1, max: 360, step: 1, integer: true, commit: (n) => this.set({ columns: n }) });
    this.rows = new NumberField({ label: 'Rows', min: 1, max: 36, step: 1, integer: true, commit: (n) => this.set({ rows: n }) });
    grid.append(this.columns.el, this.rows.el);
    this.ownTilt = new Check('Choose the lowest and highest camera heights', (on) => this.set({ ownTilt: on }), 'fsh-xch-indent');
    const tilt = el('<div class="fsh-xch-pair"></div>');
    this.low = new NumberField({ label: 'Lowest', min: -89, max: 89, step: 5, digits: 1, unit: '°', commit: (n) => this.set({ low: n, high: Math.max(n, this.v.high) }) });
    this.high = new NumberField({ label: 'Highest', min: -89, max: 89, step: 5, digits: 1, unit: '°', commit: (n) => this.set({ high: n, low: Math.min(n, this.v.low) }) });
    tilt.append(this.low.el, this.high.el);
    this.start = new NumberField({ label: 'Start angle', min: -360, max: 360, step: 5, digits: 1, unit: '°', commit: (n) => this.set({ start: n }) });
    this.framesLine = el('<p class="fsh-render-line fsh-tabular" data-no-i18n></p>');
    views.append(grid, this.ownTilt.el, tilt, this.start.el, this.framesLine);

    const frames = section('Frames', 'fsh-xch-frames');
    this.ownSize = new Check("A size other than the document's", (on) => this.set({ ownSize: on }), 'fsh-xch-indent');
    const size = el('<div class="fsh-xch-pair"></div>');
    this.width = new NumberField({ label: 'Width', min: 16, max: 16384, step: 10, integer: true, unit: 'px', commit: (n) => this.set({ width: n }) });
    this.height = new NumberField({ label: 'Height', min: 16, max: 16384, step: 10, integer: true, unit: 'px', commit: (n) => this.set({ height: n }) });
    size.append(this.width.el, this.height.el);
    this.ownSamples = new Check("Samples other than the document's", (on) => this.set({ ownSamples: on }), 'fsh-xch-indent');
    this.samples = new NumberField({ label: 'Samples', min: 1, max: 1048576, step: 16, integer: true, commit: (n) => this.set({ samples: n }) });
    this.format = new Segmented<Pic>('Format', [['jpg', 'JPEG'], ['png', 'PNG']], (f) => this.set({ format: f, background: f === 'jpg' && this.v.background === 'transparent' ? 'document' : this.v.background }));
    this.quality = new NumberField({ label: 'JPEG quality', min: 1, max: 100, step: 1, integer: true, commit: (n) => this.set({ quality: n }) });
    this.back = new Segmented<Back>('Background', [['document', 'As rendered'], ['transparent', 'Transparent'], ['colour', 'Colour']], (b) => this.set({ background: b }));
    const colourRow = el('<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-xch-spin-colour">Colour</label><div class="fsh-xch-colour"><span class="fsh-render-line fsh-tabular" data-no-i18n></span><input id="fsh-xch-spin-colour" type="color"></div></div>');
    this.colour = q<HTMLInputElement>(colourRow, 'input');
    this.colour.addEventListener('input', () => this.set({ colour: this.colour.value }));
    this.inertia = new Check('Keep turning briefly after a quick drag', (on) => this.set({ inertia: on }), 'fsh-xch-indent');
    frames.append(this.ownSize.el, size, this.ownSamples.el, this.samples.el, this.format.el, this.quality.el, this.back.el, colourRow, this.inertia.el);

    const movies = section('Movies', 'fsh-xch-movies');
    this.video = new Check('Also save one turn as an MP4 movie', (on) => this.set({ video: on }), 'fsh-xch-indent');
    this.gif = new Check('Also save one turn as a looping GIF', (on) => this.set({ gif: on }), 'fsh-xch-indent');
    this.fps = new NumberField({ label: 'Frame rate', min: 1, max: 60, step: 1, integer: true, unit: 'fps', commit: (n) => this.set({ fps: n }) });
    this.movieLine = el('<p class="fsh-render-line fsh-tabular" data-no-i18n></p>');
    movies.append(this.video.el, this.gif.el, this.fps.el, this.movieLine);

    const file = section('Folder', 'fsh-xch-file');
    const nameRow = el('<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-xch-spin-name">Folder name</label><input id="fsh-xch-spin-name" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n></div>');
    this.name = q<HTMLInputElement>(nameRow, 'input');
    this.name.addEventListener('input', () => this.sync());
    file.appendChild(nameRow);
    this.body.append(views, frames, movies, file);
    this.reset();
  }

  private set(patch: Partial<Kept>): void {
    this.v = { ...this.v, ...patch };
    try { localStorage.setItem(KEEP_KEY, JSON.stringify(this.v)); } catch { return; }
    finally { this.sync(); }
  }

  protected opened(): void {
    if (catalogue.state === 'unknown') void catalogue.load().then(() => this.sync());
    void documentTitle().then((d) => {
      this.title = d.title;
      if (!this.name.value.trim() && document.activeElement !== this.name) this.name.value = `${safeName(d.title, 'Product')} spin`;
      this.sync();
    });
  }

  private frames(): number { return this.v.columns * this.v.rows; }

  protected paint(): void {
    const v = this.v;
    const several = v.rows > 1;
    this.columns.set(v.columns);
    this.rows.set(v.rows);
    this.ownTilt.set(several && v.ownTilt);
    this.ownTilt.disable(!several);
    this.low.set(v.low);
    this.high.set(v.high);
    this.low.disable(!several || !v.ownTilt);
    this.high.disable(!several || !v.ownTilt);
    this.start.set(v.start);
    const step = 360 / Math.max(1, v.columns);
    setText(this.framesLine, t('{n} frames, one every {step} degrees', { n: this.frames(), step: Number(step.toFixed(2)) }));
    this.ownSize.set(v.ownSize);
    this.width.set(v.width);
    this.height.set(v.height);
    this.width.disable(!v.ownSize);
    this.height.disable(!v.ownSize);
    this.ownSamples.set(v.ownSamples);
    this.samples.set(v.samples);
    this.samples.disable(!v.ownSamples);
    this.format.set(v.format);
    this.quality.set(v.quality);
    this.quality.disable(v.format !== 'jpg');
    this.back.set(v.background);
    this.back.disable(v.format !== 'png', 'transparent');
    setValue(this.colour, v.colour);
    setDisabled(this.colour, v.background !== 'colour');
    setText(this.colour.parentElement?.querySelector('span') ?? null, v.colour.toUpperCase());
    this.inertia.set(v.inertia);
    const clear = v.format === 'png' && v.background === 'transparent';
    this.video.set(v.video && !clear);
    this.gif.set(v.gif && !clear);
    this.video.disable(clear);
    this.gif.disable(clear);
    this.fps.set(v.fps);
    this.fps.disable(clear || (!v.video && !v.gif));
    setText(this.movieLine, clear
      ? t('A transparent spin has no movies: choose a background to save them.')
      : t('One turn of {n} views lasts {seconds} seconds and loops.', { n: v.columns, seconds: Number((v.columns / Math.max(1, v.fps)).toFixed(2)) }));
  }

  protected blocked(): string {
    if (!catalogue.has(SPIN_COMMANDS.run)) return catalogue.why(SPIN_COMMANDS.run);
    if (this.frames() > MAX_FRAMES) return t('At most {n} frames: lower the columns or rows.', { n: MAX_FRAMES });
    return '';
  }

  protected planText(): string {
    const folder = safeName(this.name.value, `${safeName(this.title, 'Product')} spin`);
    return desktop() ? t('Saves the folder {name} where you choose', { name: folder }) : t('Downloads {name}.zip', { name: folder });
  }

  protected readyNote(): string { return t('Each view is a final render in the render queue; the folder appears when every frame is written.'); }

  protected stoppable(): boolean { return this.id > 0 && !this.stopping; }

  protected stop(): void {
    if (!this.id || this.stopping) return;
    this.stopping = true;
    this.progress(t('Stopping...'), null);
    this.sync();
    void api.dispatch(SPIN_COMMANDS.cancel, { id: this.id }, { timeoutMs: 30000 }).then((s) => this.track(obj(s))).catch((err: unknown) => this.failed(errorText(err)));
  }

  protected go(): void {
    const name = safeName(this.name.value, `${safeName(this.title, 'Product')} spin`);
    void (async () => {
      let place: Place | null;
      try {
        place = await choosePlace({ title: 'Export Spin Viewer', name, exts: [], filter: '' });
      } catch (err) {
        this.notes(t('Could not prepare the export: {reason}', { reason: errorText(err) }), []);
        return;
      }
      if (!place) return;
      this.place = place;
      this.stopping = false;
      this.id = 0;
      const v = this.v;
      const args: Record<string, unknown> = { folder: place.path, columns: v.columns, rows: v.rows, start: v.start, format: v.format, inertia: v.inertia, overwrite: true, video: v.video, gif: v.gif, fps: v.fps };
      if (v.rows > 1 && v.ownTilt) args.elevation = [v.low, v.high];
      if (v.ownSize) { args.width = v.width; args.height = v.height; }
      if (v.ownSamples) args.samples = v.samples;
      if (v.format === 'jpg') args.quality = v.quality;
      args.background = v.background === 'colour' ? v.colour : v.background === 'transparent' && v.format === 'png' ? 'transparent' : 'document';
      if (this.title) args.title = this.title;
      this.setPhase('running');
      this.notes(t('Queueing {n} frames...', { n: this.frames() }), []);
      this.progress(t('Queueing frames'), null);
      try {
        const out = obj(await api.dispatch(SPIN_COMMANDS.run, args, { timeoutMs: 120000 }));
        this.id = num(out.id);
        this.sync();
        this.track(out);
      } catch (err) {
        this.failed(errorText(err));
      }
    })();
  }

  private poll(): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => {
      if (!this.id || this.phase !== 'running') return;
      void api.dispatch(SPIN_COMMANDS.status, { id: this.id }).then((s) => this.track(obj(s))).catch((err: unknown) => this.failed(errorText(err)));
    }, POLL_MS);
  }

  private track(s: Obj): void {
    if (this.phase !== 'running') return;
    const state = typeof s.state === 'string' ? s.state : '';
    const frames = num(s.frames) || this.frames();
    if (state === 'done') { this.done(s); return; }
    if (state === 'cancelled') { this.cancelled(); return; }
    if (state === 'failed') { this.failed(typeof s.error === 'string' && s.error ? s.error : t('the spin viewer export failed')); return; }
    const stage = this.stopping || state === 'stopping'
      ? t('Stopping...')
      : state === 'assembling'
        ? t('Assembling: {n} of {total}', { n: num(s.assembled), total: frames })
        : t('Rendering frames: {n} of {total}', { n: num(s.rendered), total: frames });
    this.progress(stage, this.stopping ? null : num(s.progress));
    this.notes(t('{n} frames at {width} × {height}, written as {format}.', { n: frames, width: num(s.width), height: num(s.height), format: String(s.format ?? this.v.format).toUpperCase() }), []);
    this.poll();
  }

  private done(s: Obj): void {
    const sprite = obj(s.sprite);
    const files = Array.isArray(s.files) ? s.files.length : 0;
    const sheet = num(sprite.width) && num(sprite.height) ? t('sprite sheet {width} × {height}', { width: num(sprite.width), height: num(sprite.height) }) : '';
    const movies = obj(s.movies);
    const made = (['mp4', 'gif'] as const).filter((k) => typeof obj(movies[k]).file === 'string').map((k) => k.toUpperCase());
    const missed = (['mp4', 'gif'] as const).map((k) => obj(movies[k]).skipped).filter((m): m is string => typeof m === 'string' && m.length > 0);
    const movieNote = made.length ? t('movies: {list}', { list: made.join(', ') }) : '';
    const warnings = missed.length ? [t('Movies not saved: {reason}', { reason: missed[0] })] : [];
    this.notes([t('Wrote the spin viewer'), t('{n} files', { n: files }), sheet, movieNote].filter(Boolean).join(' · '), warnings);
    this.setPhase('done', true);
    if (!desktop()) void this.fetchResult();
    toast(t('Exported the spin viewer.'), 'info', desktop() ? { label: 'Show in Folder', run: () => void this.reveal() } : { label: 'Download', run: () => void this.fetchResult() });
  }

  private cancelled(): void {
    window.clearTimeout(this.timer);
    discard(this.place);
    this.place = null;
    this.id = 0;
    this.setPhase('failed');
    this.notes(t('Stopped: the frames were cancelled and no folder was left behind.'), []);
  }

  private failed(reason: string): void {
    window.clearTimeout(this.timer);
    discard(this.place);
    this.place = null;
    this.id = 0;
    this.setPhase('failed');
    this.notes(t('Could not export: {reason}', { reason }), []);
    if (!this.isOpen) toast(t('Could not export the spin viewer: {reason}', { reason }), 'error');
  }

  protected result(): void {
    if (desktop()) void this.reveal();
    else void this.fetchResult();
  }

  private async reveal(): Promise<void> {
    if (!this.place) return;
    try { await showFolder(this.place.folder); } catch (err) { toast(t('Could not open the folder: {reason}', { reason: errorText(err) }), 'error'); }
  }

  private async fetchResult(): Promise<void> {
    const p = this.place;
    if (!p?.exportId) return;
    try { await download(p, { zip: true, name: p.rel }); } catch (err) { toast(t('Could not download the export: {reason}', { reason: errorText(err) }), 'error'); }
  }

  protected reset(): void {
    window.clearTimeout(this.timer);
    this.stopping = false;
    super.reset();
  }
}
