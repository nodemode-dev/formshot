import { api } from '../../shell/api';
import { el, q, setAttr, setText, setValue } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { Check, NumberField, section } from '../render/fields';
import { catalogue, errorText } from '../import/engine';
import { bytesText } from '../import/formats';
import { baseOf, choosePlace, desktop, discard, documentTitle, download, safeName, showFolder, type Place } from './files';
import { ExchangeDialog } from './sheet';

export const MODEL_COMMANDS = { formats: 'export.formats', model: 'export.model' } as const;

interface Format { id: string; exts: string[]; carries: string; side: string; options: string[] }

type Option = 'selection_only' | 'hidden' | 'variants' | 'bake' | 'native' | 'ascii';

interface Kept { format: string; selection_only: boolean; hidden: boolean; variants: boolean; bake: boolean; bake_size: number; native: boolean; ascii: boolean }

const KEEP_KEY = 'formshot.exchange.model';
const DEFAULTS: Kept = { format: 'glb', selection_only: false, hidden: false, variants: true, bake: false, bake_size: 1024, native: false, ascii: false };

const LABELS: Record<string, string> = {
  glb: 'GLB (binary glTF)', obj: 'OBJ with MTL', stl: 'STL', ply: 'PLY', usda: 'USDA (USD text)', usdc: 'USDC (USD binary)', usdz: 'USDZ (AR package)',
};
const NOTES: Record<string, string> = {
  usdz: 'USDZ follows AR conventions: the product stands on the ground at the origin, materials become preview surfaces, and lights are left out.',
  stl: 'STL holds triangles only: no materials, colours or hierarchy.',
};
const OPTION_LABELS: ReadonlyArray<readonly [Option, string]> = [
  ['selection_only', 'Selected parts only'],
  ['hidden', 'Keep hidden parts, marked hidden'],
  ['variants', 'Material variants'],
  ['native', 'FormShot materials (reopen exactly in FormShot)'],
  ['ascii', 'Text instead of binary'],
];

function kept(): Kept {
  try {
    const raw = JSON.parse(localStorage.getItem(KEEP_KEY) ?? 'null') as Partial<Kept> | null;
    return { ...DEFAULTS, ...(raw && typeof raw === 'object' ? raw : {}) };
  } catch {
    return { ...DEFAULTS };
  }
}

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const strings = (v: unknown): string[] => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : []);
const num = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : 0);

function parseFormats(raw: unknown): Format[] {
  const list = Array.isArray(obj(raw).formats) ? obj(raw).formats as unknown[] : [];
  return list.map((f) => {
    const o = obj(f);
    return { id: typeof o.format === 'string' ? o.format : '', exts: strings(o.extensions), carries: typeof o.carries === 'string' ? o.carries : '', side: typeof o.side_files === 'string' ? o.side_files : '', options: strings(o.options) };
  }).filter((f) => f.id && f.exts.length);
}

export class ModelExport extends ExchangeDialog {
  private formats: Format[] = [];
  private loadError = '';
  private v: Kept = kept();
  private readonly select: HTMLSelectElement;
  private readonly about: HTMLElement;
  private readonly special: HTMLElement;
  private readonly checks = new Map<Option, Check>();
  private readonly bake: Check;
  private readonly bakeSize: NumberField;
  private readonly name: HTMLInputElement;
  private title = '';
  private place: Place | null = null;
  private lastPath = '';
  private resultSide = false;

  constructor() {
    super('Export Scene', 'Export...', 'fsh-xch-model', desktop() ? 'Show in Folder' : 'Download');
    const fmt = section('Format', 'fsh-xch-format');
    const row = el('<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-xch-format">Model format</label><select id="fsh-xch-format" class="fsh-input"></select></div>');
    this.select = q<HTMLSelectElement>(row, 'select');
    this.about = el('<p class="fsh-render-line is-two" data-no-i18n></p>');
    this.special = el('<p class="fsh-render-line is-two" data-no-i18n></p>');
    fmt.append(row, this.about, this.special);
    this.select.addEventListener('change', () => this.set({ format: this.select.value }));

    const content = section('Content', 'fsh-xch-content');
    const grid = el('<div class="fsh-xch-checks"></div>');
    for (const [opt, label] of OPTION_LABELS) {
      const c = new Check(label, (on) => this.set({ [opt]: on } as Partial<Kept>));
      this.checks.set(opt, c);
      grid.appendChild(c.el);
    }
    content.appendChild(grid);

    const mats = section('Materials', 'fsh-xch-bake');
    this.bake = new Check('Bake what the format cannot carry into pictures', (on) => this.set({ bake: on }));
    this.bakeSize = new NumberField({ label: 'Bake size', min: 16, max: 8192, step: 256, integer: true, unit: 'px', commit: (v) => this.set({ bake_size: v }) });
    mats.append(this.bake.el, this.bakeSize.el);

    const file = section('File', 'fsh-xch-file');
    const nameRow = el('<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-xch-model-name">File name</label><input id="fsh-xch-model-name" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n></div>');
    this.name = q<HTMLInputElement>(nameRow, 'input');
    this.name.addEventListener('input', () => this.sync());
    file.appendChild(nameRow);
    this.body.append(fmt, content, mats, file);
    this.reset();
  }

  protected opened(): void {
    void documentTitle().then((d) => {
      this.title = d.title;
      if (!this.name.value.trim() && document.activeElement !== this.name) this.name.value = safeName(d.title, 'Scene');
      this.sync();
    });
    if (!this.formats.length) void this.loadFormats();
  }

  private async loadFormats(): Promise<void> {
    if (catalogue.state === 'unknown') await catalogue.load();
    if (!catalogue.has(MODEL_COMMANDS.formats)) { this.loadError = catalogue.why(MODEL_COMMANDS.formats); this.sync(); return; }
    try {
      this.formats = parseFormats(await api.dispatch(MODEL_COMMANDS.formats, {}));
      this.loadError = this.formats.length ? '' : t('The engine lists no model formats');
    } catch (err) {
      this.loadError = errorText(err);
    }
    const known = new Set(Array.from(this.select.options).map((o) => o.value));
    for (const f of this.formats) {
      if (known.has(f.id)) continue;
      const o = document.createElement('option');
      o.value = f.id;
      o.textContent = t(LABELS[f.id] ?? f.id.toUpperCase());
      this.select.appendChild(o);
    }
    if (!this.formats.some((f) => f.id === this.v.format) && this.formats.length) this.v.format = this.formats[0].id;
    this.sync();
  }

  private set(patch: Partial<Kept>): void {
    this.v = { ...this.v, ...patch };
    try { localStorage.setItem(KEEP_KEY, JSON.stringify(this.v)); } catch { return; }
    finally { this.sync(); }
  }

  private format(): Format | undefined { return this.formats.find((f) => f.id === this.v.format); }

  private reads(opt: Option | 'bake_size'): boolean { return this.format()?.options.includes(opt) ?? false; }

  protected paint(): void {
    const f = this.format();
    setValue(this.select, this.v.format);
    setText(this.about, f ? `${t('Carries {what}.', { what: f.carries })} ${f.side === 'none' ? t('No side files.') : t('Side files: {side}.', { side: f.side })}` : this.loadError || t('Reading the formats the engine writes...'));
    setText(this.special, t(NOTES[this.v.format] ?? ''));
    for (const [opt, c] of this.checks) {
      const on = this.reads(opt);
      c.set(on && this.v[opt]);
      c.disable(!on);
      setAttr(c.el, 'title', on ? null : t('{format} does not read this option', { format: this.v.format.toUpperCase() }));
    }
    this.bake.set(this.reads('bake') && this.v.bake);
    this.bake.disable(!this.reads('bake'));
    this.bakeSize.set(this.v.bake_size);
    this.bakeSize.disable(!this.reads('bake') || !this.v.bake);
  }

  protected blocked(): string {
    if (this.loadError) return this.loadError;
    if (!catalogue.has(MODEL_COMMANDS.model)) return catalogue.why(MODEL_COMMANDS.model);
    if (!this.format()) return t('Reading the formats the engine writes...');
    return '';
  }

  protected planText(): string {
    const f = this.format();
    if (!f) return '';
    const file = `${safeName(this.name.value, safeName(this.title, 'Scene'))}.${f.exts[0]}`;
    return desktop() ? t('Saves {file} where you choose', { file }) : f.side === 'none' ? t('Downloads {file}', { file }) : t('Downloads {file} with its side files as a ZIP', { file });
  }

  protected readyNote(): string { return t('What the format cannot carry is listed here after the export.'); }

  protected go(): void {
    const f = this.format();
    if (!f) return;
    const name = safeName(this.name.value, safeName(this.title, 'Scene'));
    void (async () => {
      let place: Place | null;
      try {
        place = await choosePlace({ title: 'Export Scene', name, exts: f.exts, filter: LABELS[f.id] ?? f.id.toUpperCase() });
      } catch (err) {
        this.notes(t('Could not prepare the export: {reason}', { reason: errorText(err) }), []);
        return;
      }
      if (!place) return;
      const args: Record<string, unknown> = { path: place.path, format: f.id };
      for (const opt of ['selection_only', 'hidden', 'variants', 'native', 'ascii'] as const) if (this.reads(opt)) args[opt] = this.v[opt];
      if (this.reads('bake')) { args.bake = this.v.bake; if (this.v.bake) args.bake_size = this.v.bake_size; }
      this.setPhase('running');
      this.notes(t('Writing {file}...', { file: baseOf(place.path) }), []);
      this.progress(t('Writing the file'), null);
      try {
        const out = obj(await api.dispatch(MODEL_COMMANDS.model, args, { timeoutMs: 3600000 }));
        this.finished(place, out);
      } catch (err) {
        discard(place);
        this.setPhase('failed');
        this.notes(t('Could not export: {reason}', { reason: errorText(err) }), []);
        if (!this.isOpen) toast(t('Could not export the scene: {reason}', { reason: errorText(err) }), 'error');
      }
    })();
  }

  private finished(place: Place, out: Obj): void {
    const path = typeof out.path === 'string' ? out.path : place.path;
    const side = strings(out.side_files);
    const warnings = strings(out.warnings);
    const file = baseOf(path);
    this.place = { ...place, path, rel: place.exportId ? baseOf(path) : place.rel };
    this.lastPath = path;
    this.resultSide = side.length > 0;
    const count = (n: number, one: string, many: string): string => (n === 1 ? t(one) : n > 1 ? t(many, { n }) : '');
    const counts = [
      count(num(out.nodes), 'one node', '{n} nodes'), count(num(out.materials), 'one material', '{n} materials'),
      count(num(out.images), 'one picture', '{n} pictures'), count(num(out.variants), 'one variant', '{n} variants'),
    ].filter(Boolean).join(', ');
    const size = bytesText(num(out.bytes));
    const summary = [t('Wrote {file}', { file }), size, counts, count(side.length, 'one side file', '{n} side files')].filter(Boolean).join(' · ');
    this.notes(warnings.length ? `${summary}. ${t('Left out or approximated:')}` : `${summary}. ${t('Nothing was left out.')}`, warnings);
    this.setPhase('done', true);
    if (!desktop()) void this.fetchResult();
    const text = warnings.length > 1 ? t('Exported {file} with {n} warnings.', { file, n: warnings.length }) : warnings.length ? t('Exported {file} with one warning.', { file }) : t('Exported {file}.', { file });
    toast(text, 'info', desktop() ? { label: 'Show in Folder', run: () => void this.reveal() } : { label: 'Download', run: () => void this.fetchResult() });
    if (!warnings.length && this.isOpen) this.close();
  }

  protected result(): void {
    if (desktop()) void this.reveal();
    else void this.fetchResult();
  }

  private async reveal(): Promise<void> {
    const p = this.place;
    if (!p) return;
    try { await showFolder(p.folder); } catch (err) { toast(t('Could not open the folder: {reason}', { reason: errorText(err) }), 'error'); }
  }

  private async fetchResult(): Promise<void> {
    const p = this.place;
    if (!p || !p.exportId) return;
    const stem = baseOf(this.lastPath).replace(/\.[^.]+$/, '');
    try {
      await download(p, this.resultSide ? { zip: true, whole: true, name: stem } : { zip: false });
    } catch (err) {
      toast(t('Could not download the export: {reason}', { reason: errorText(err) }), 'error');
    }
  }
}
