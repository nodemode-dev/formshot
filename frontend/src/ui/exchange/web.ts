import { api } from '../../shell/api';
import { el, q, setText } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { Check, NumberField, Segmented, section } from '../render/fields';
import { catalogue, errorText } from '../import/engine';
import { bytesText } from '../import/formats';
import { choosePlace, desktop, discard, documentTitle, download, safeName, showFolder, type Place } from './files';
import { ExchangeDialog } from './sheet';

export const WEB_COMMANDS = { run: 'export.web', status: 'export.web_status', cancel: 'export.web_cancel' } as const;

type Mode = '3d' | 'images' | 'both';
type Pic = 'jpeg' | 'png';

interface Kept { mode: Mode; size: number; ownSamples: boolean; samples: number; format: Pic; limit: number }

const KEEP_KEY = 'formshot.exchange.web';
const DEFAULTS: Kept = { mode: '3d', size: 1600, ownSamples: false, samples: 256, format: 'jpeg', limit: 32 };
const POLL_MS = 600;

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const num = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : 0);
const strings = (v: unknown): string[] => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : []);

function kept(): Kept {
  try {
    const raw = JSON.parse(localStorage.getItem(KEEP_KEY) ?? 'null') as Partial<Kept> | null;
    return { ...DEFAULTS, ...(raw && typeof raw === 'object' ? raw : {}) };
  } catch {
    return { ...DEFAULTS };
  }
}

export class WebExport extends ExchangeDialog {
  private v: Kept = kept();
  private readonly mode: Segmented<Mode>;
  private readonly size: NumberField;
  private readonly own: Check;
  private readonly samples: NumberField;
  private readonly format: Segmented<Pic>;
  private readonly limit: NumberField;
  private readonly modeLine: HTMLElement;
  private readonly name: HTMLInputElement;
  private readonly pageTitle: HTMLInputElement;
  private title = '';
  private place: Place | null = null;
  private timer = 0;
  private stopping = false;
  private summary = '';
  private warnings: string[] = [];

  constructor() {
    super('Export Web Configurator', 'Export...', 'fsh-xch-web', desktop() ? 'Show in Folder' : 'Download');
    const page = section('Page', 'fsh-xch-page');
    this.mode = new Segmented<Mode>('Shows', [['3d', '3D viewer'], ['images', 'Pictures'], ['both', 'Both']], (m) => this.set({ mode: m }));
    this.modeLine = el('<p class="fsh-render-line is-two" data-no-i18n></p>');
    this.limit = new NumberField({ label: 'Configurations', min: 1, max: 256, step: 1, integer: true, commit: (n) => this.set({ limit: n }) });
    const titleRow = el('<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-xch-web-title">Page title</label><input id="fsh-xch-web-title" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n></div>');
    this.pageTitle = q<HTMLInputElement>(titleRow, 'input');
    page.append(this.mode.el, this.modeLine, this.limit.el, titleRow);

    const pics = section('Pictures', 'fsh-xch-pics');
    this.size = new NumberField({ label: 'Longest side', min: 64, max: 8192, step: 100, integer: true, unit: 'px', commit: (n) => this.set({ size: n }) });
    this.own = new Check("Samples other than the document's", (on) => this.set({ ownSamples: on }), 'fsh-xch-indent');
    this.samples = new NumberField({ label: 'Samples', min: 1, max: 1048576, step: 16, integer: true, commit: (n) => this.set({ samples: n }) });
    this.format = new Segmented<Pic>('Picture format', [['jpeg', 'JPEG'], ['png', 'PNG']], (f) => this.set({ format: f }));
    pics.append(this.size.el, this.own.el, this.samples.el, this.format.el);

    const file = section('Folder', 'fsh-xch-file');
    const nameRow = el('<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-xch-web-name">Folder name</label><input id="fsh-xch-web-name" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n></div>');
    this.name = q<HTMLInputElement>(nameRow, 'input');
    this.name.addEventListener('input', () => this.sync());
    file.appendChild(nameRow);
    this.body.append(page, pics, file);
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
      if (!this.name.value.trim() && document.activeElement !== this.name) this.name.value = `${safeName(d.title, 'Product')} web`;
      if (!this.pageTitle.value.trim() && document.activeElement !== this.pageTitle) this.pageTitle.value = d.title;
      this.sync();
    });
  }

  protected paint(): void {
    const v = this.v;
    const pictures = v.mode !== '3d';
    this.mode.set(v.mode);
    setText(this.modeLine, t(v.mode === '3d'
      ? 'The product turns in the browser in FormShot\'s own viewer, lit like the document; each configuration is a material variant.'
      : v.mode === 'images'
        ? 'One path-traced picture per configuration, rendered in the render queue; the page switches between them.'
        : 'The 3D viewer with a switch to a path-traced picture of each configuration.'));
    this.limit.set(v.limit);
    this.size.set(v.size);
    this.size.disable(!pictures);
    this.own.set(v.ownSamples);
    this.own.disable(!pictures);
    this.samples.set(v.samples);
    this.samples.disable(!pictures || !v.ownSamples);
    this.format.set(v.format);
    this.format.disable(!pictures);
  }

  protected blocked(): string {
    if (!catalogue.has(WEB_COMMANDS.run)) return catalogue.why(WEB_COMMANDS.run);
    return '';
  }

  protected planText(): string {
    const folder = safeName(this.name.value, `${safeName(this.title, 'Product')} web`);
    return desktop() ? t('Saves the folder {name} where you choose', { name: folder }) : t('Downloads {name}.zip', { name: folder });
  }

  protected readyNote(): string { return t('The folder opens from disk in any browser; no server is needed.'); }

  protected stoppable(): boolean { return this.v.mode !== '3d' && !this.stopping && this.place !== null; }

  protected stop(): void {
    const p = this.place;
    if (!p || this.stopping) return;
    this.stopping = true;
    this.sync();
    void api.dispatch(WEB_COMMANDS.cancel, { folder: p.path }).then((s) => this.track(obj(s))).catch((err: unknown) => this.notes(errorText(err), this.warnings));
  }

  protected go(): void {
    const name = safeName(this.name.value, `${safeName(this.title, 'Product')} web`);
    void (async () => {
      let place: Place | null;
      try {
        place = await choosePlace({ title: 'Export Web Configurator', name, exts: [], filter: '' });
      } catch (err) {
        this.notes(t('Could not prepare the export: {reason}', { reason: errorText(err) }), []);
        return;
      }
      if (!place) return;
      this.place = place;
      this.stopping = false;
      const v = this.v;
      const args: Record<string, unknown> = { folder: place.path, mode: v.mode, limit: v.limit };
      const pageTitle = this.pageTitle.value.trim();
      if (pageTitle) args.title = pageTitle;
      if (v.mode !== '3d') {
        args.size = v.size;
        args.format = v.format;
        if (v.ownSamples) args.samples = v.samples;
      }
      this.setPhase('running');
      this.warnings = [];
      this.notes(t('Writing the page and the product...'), []);
      this.progress(t('Writing the page'), null);
      try {
        const out = obj(await api.dispatch(WEB_COMMANDS.run, args, { timeoutMs: 1800000 }));
        this.warnings = strings(out.warnings);
        const files = Array.isArray(out.files) ? out.files.map(obj) : [];
        const bytes = files.reduce((s, f) => s + num(f.bytes), 0);
        this.summary = [t('{n} of {total} configurations', { n: num(out.configurations), total: num(out.total) }), t('{n} files', { n: files.length }), bytesText(bytes)].filter(Boolean).join(' · ');
        const jobs = Array.isArray(out.jobs) ? out.jobs.length : 0;
        if (!jobs) { this.done(false); return; }
        this.progress(t('Rendering pictures'), 0);
        this.poll();
      } catch (err) {
        this.failed(errorText(err));
      }
    })();
  }

  private poll(): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => {
      const p = this.place;
      if (!p || this.phase !== 'running') return;
      void api.dispatch(WEB_COMMANDS.status, { folder: p.path }).then((s) => this.track(obj(s))).catch((err: unknown) => this.failed(errorText(err)));
    }, POLL_MS);
  }

  private track(s: Obj): void {
    if (this.phase !== 'running') return;
    const counts = obj(s.counts);
    const total = num(s.total);
    const done = num(counts.done);
    if (s.finished === true) {
      const lost = num(counts.failed) + num(counts.cancelled) + num(counts.removed);
      const failed = (Array.isArray(s.jobs) ? s.jobs.map(obj) : []).map((j) => (typeof j.error === 'string' && j.error ? `${String(j.configuration)}: ${j.error}` : '')).filter(Boolean);
      this.warnings = [...this.warnings, ...failed];
      if (lost) this.warnings.push(t('{n} of {total} pictures were not rendered; the page shows a note in their place.', { n: lost, total }));
      this.done(this.stopping);
      return;
    }
    this.progress(this.stopping ? t('Stopping...') : t('Rendering pictures: {done} of {total}', { done, total }), num(s.progress));
    this.notes(`${this.summary}.`, this.warnings);
    this.poll();
  }

  private done(stopped: boolean): void {
    const p = this.place;
    if (!p) return;
    this.notes(`${stopped ? t('Stopped; the pictures that finished are in the folder.') : t('The web configurator is written.')} ${this.summary}.`, this.warnings);
    this.setPhase('done', true);
    if (!desktop()) void this.fetchResult();
    const n = this.warnings.length;
    const text = n > 1 ? t('Exported the web configurator with {n} warnings.', { n }) : n ? t('Exported the web configurator with one warning.') : t('Exported the web configurator.');
    toast(text, 'info', desktop() ? { label: 'Show in Folder', run: () => void this.reveal() } : { label: 'Download', run: () => void this.fetchResult() });
  }

  private failed(reason: string): void {
    window.clearTimeout(this.timer);
    discard(this.place);
    this.place = null;
    this.setPhase('failed');
    this.notes(t('Could not export: {reason}', { reason }), this.warnings);
    if (!this.isOpen) toast(t('Could not export the web configurator: {reason}', { reason }), 'error');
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
