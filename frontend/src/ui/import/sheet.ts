import { Dialog } from '../../shell/dialog';
import { el, q, setAttr, setDisabled, setStyleVar, setText, setValue, setChecked } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { toast } from '../../shell/toast';
import { runCommand } from '../../shell/registry';
import { t } from '../../i18n';
import {
  catalogue, COMMANDS, CAD_QUALITIES, errorText, ImportJob, probe, resultCounts, UNITS,
  type CadQuality, type ImportOptions, type Outcome, type Probe, type Progress, type Units, type UpAxis,
} from './engine';
import { bytesText, formatName, isCad } from './formats';
import { removeUpload, Sending, type BrowserJob } from './upload';

export type Source =
  | { kind: 'path'; path: string; name: string }
  | { kind: 'browser'; job: BrowserJob; name: string };

export interface SheetHooks {
  finished(name: string, path: string, outcome: Outcome, frame: boolean): void;
}

const OPTIONS_KEY = 'formshot.import.options';

const UNIT_LABELS: Record<Units, string> = {
  auto: 'Automatic', mm: 'Millimetres (mm)', cm: 'Centimetres (cm)', m: 'Metres (m)', in: 'Inches (in)', ft: 'Feet (ft)',
};
const UNIT_WORDS: Record<string, string> = { mm: 'millimetres', cm: 'centimetres', m: 'metres', in: 'inches', ft: 'feet' };
const QUALITY_LABELS: Record<CadQuality, string> = { draft: 'Draft', medium: 'Medium', high: 'High', ultra: 'Ultra' };
const STAGES: Record<string, string> = {
  uploading: 'Uploading',
  reading: 'Reading the file',
  parsing: 'Reading the file',
  tessellating: 'Tessellating CAD surfaces',
  cleaning: 'Cleaning up meshes',
  cleanup: 'Cleaning up meshes',
  materials: 'Making materials',
  placing: 'Placing in the scene',
  importing: 'Importing',
  done: 'Done',
};

interface Kept { up_axis: UpAxis; stand_on_floor: boolean; center: boolean; frame: boolean; merge: boolean; cad_quality: CadQuality }
const DEFAULTS: Kept = { up_axis: 'auto', stand_on_floor: true, center: true, frame: true, merge: false, cad_quality: 'medium' };

function kept(): Kept {
  try {
    const raw = JSON.parse(localStorage.getItem(OPTIONS_KEY) ?? 'null') as Partial<Kept> | null;
    return { ...DEFAULTS, ...(raw && typeof raw === 'object' ? raw : {}) };
  } catch {
    return { ...DEFAULTS };
  }
}

function keep(o: Kept): void {
  try { localStorage.setItem(OPTIONS_KEY, JSON.stringify(o)); } catch { return; }
}

const numberText = (n: number | null): string => (n === null ? '' : new Intl.NumberFormat().format(n));

function sizeText(p: Probe): string {
  if (!p.size) return '';
  const unit = p.unitsDeclared || p.unitsGuess;
  const f = (v: number): string => new Intl.NumberFormat(undefined, { maximumSignificantDigits: 4 }).format(v);
  return `${p.size.map(f).join(' x ')}${unit ? ` ${unit}` : ''}`;
}

const isUnit = (v: string): v is Units => (UNITS as readonly string[]).includes(v);

type Phase = 'preparing' | 'ready' | 'running' | 'finished';

export class ImportSheet {
  private readonly dialog = new Dialog('Import Model', 'wide');
  private readonly root: HTMLElement;
  private readonly units: HTMLSelectElement;
  private readonly up: HTMLSelectElement;
  private readonly cad: HTMLSelectElement;
  private readonly boxes: Record<'stand_on_floor' | 'center' | 'frame' | 'merge', HTMLInputElement>;
  private readonly importBtn: HTMLButtonElement;
  private readonly allBtn: HTMLButtonElement;
  private readonly cancelBtn: HTMLButtonElement;
  private index = 0;
  private phase: Phase = 'preparing';
  private all = false;
  private closed = false;
  private unitsTouched = false;
  private path = '';
  private uploadId = '';
  private sending: Sending | null = null;
  private job: ImportJob | null = null;
  private probed: Probe | null = null;
  private token = 0;

  constructor(private readonly sources: Source[], private readonly hooks: SheetHooks) {
    const d = this.dialog;
    d.scrim.querySelector('.fsh-dialog')?.classList.add('fsh-imp-dialog');
    this.root = el(`<div class="fsh-imp">
<div class="fsh-imp-file"><span class="fsh-imp-file-icon">${icon('file', 18)}</span><span class="fsh-imp-file-text"><span class="fsh-imp-name" data-no-i18n></span><span class="fsh-imp-meta fsh-tabular" data-no-i18n></span></span><span class="fsh-imp-count fsh-tabular"></span></div>
<div class="fsh-imp-cols">
<section class="fsh-imp-summary" aria-label="${t('In this file')}">
<h3 class="fsh-imp-head">${t('In this file')}</h3>
<dl class="fsh-imp-facts">
<div><dt>${t('Format')}</dt><dd data-f="format" data-no-i18n></dd></div>
<div><dt>${t('Triangles')}</dt><dd data-f="triangles" class="fsh-tabular" data-no-i18n></dd></div>
<div><dt>${t('Parts')}</dt><dd data-f="parts" class="fsh-tabular" data-no-i18n></dd></div>
<div><dt>${t('Materials')}</dt><dd data-f="materials" class="fsh-tabular" data-no-i18n></dd></div>
<div><dt>${t('Size')}</dt><dd data-f="size" class="fsh-tabular" data-no-i18n></dd></div>
<div><dt>${t('Up axis in file')}</dt><dd data-f="up" data-no-i18n></dd></div>
</dl>
<div class="fsh-imp-notes" role="status"><p class="fsh-imp-notes-text"></p><ul class="fsh-imp-warnings" data-no-i18n></ul></div>
</section>
<section class="fsh-imp-options" aria-label="${t('Options')}">
<h3 class="fsh-imp-head">${t('Options')}</h3>
<label class="fsh-imp-row"><span>${t('Units')}</span><select class="fsh-input" data-o="units"></select></label>
<p class="fsh-imp-unit-note"><span class="fsh-imp-unit-icon">${icon('warning', 14)}</span><span class="fsh-imp-unit-text"></span></p>
<label class="fsh-imp-row"><span>${t('Up axis')}</span><select class="fsh-input" data-o="up"><option value="auto">${t('Automatic')}</option><option value="y">${t('Y is up')}</option><option value="z">${t('Z is up')}</option></select></label>
<label class="fsh-imp-check"><input type="checkbox" data-o="stand_on_floor"><span>${t('Stand on the floor')}</span></label>
<label class="fsh-imp-check"><input type="checkbox" data-o="center"><span>${t('Centre on the origin')}</span></label>
<label class="fsh-imp-check"><input type="checkbox" data-o="frame"><span>${t('Frame the view after import')}</span></label>
<label class="fsh-imp-check"><input type="checkbox" data-o="merge"><span>${t('Merge into one group')}</span></label>
<label class="fsh-imp-row fsh-imp-cad"><span>${t('CAD quality')}</span><select class="fsh-input" data-o="cad"></select></label>
</section>
</div>
<div class="fsh-imp-progress" aria-live="polite"><span class="fsh-imp-stage"></span><span class="fsh-imp-bar"><span class="fsh-imp-fill"></span></span><span class="fsh-imp-pct fsh-tabular" data-no-i18n></span></div>
<p class="fsh-imp-reason"></p>
</div>`);
    d.body.appendChild(this.root);
    this.units = q<HTMLSelectElement>(this.root, '[data-o="units"]');
    this.up = q<HTMLSelectElement>(this.root, '[data-o="up"]');
    this.cad = q<HTMLSelectElement>(this.root, '[data-o="cad"]');
    for (const u of UNITS) this.units.appendChild(el(`<option value="${u}">${t(UNIT_LABELS[u])}</option>`));
    for (const c of CAD_QUALITIES) this.cad.appendChild(el(`<option value="${c}">${t(QUALITY_LABELS[c])}</option>`));
    this.boxes = {
      stand_on_floor: q<HTMLInputElement>(this.root, '[data-o="stand_on_floor"]'),
      center: q<HTMLInputElement>(this.root, '[data-o="center"]'),
      frame: q<HTMLInputElement>(this.root, '[data-o="frame"]'),
      merge: q<HTMLInputElement>(this.root, '[data-o="merge"]'),
    };
    const k = kept();
    setValue(this.up, k.up_axis);
    setValue(this.cad, k.cad_quality);
    for (const key of Object.keys(this.boxes) as Array<keyof typeof this.boxes>) setChecked(this.boxes[key], k[key]);
    this.units.addEventListener('change', () => { this.unitsTouched = true; this.unitNote(); });
    this.root.addEventListener('keydown', (e) => {
      if (e.key !== 'Enter' || e.target instanceof HTMLSelectElement || (e.target as HTMLElement).matches('.fsh-dd-btn') || this.phase !== 'ready') return;
      e.preventDefault();
      e.stopPropagation();
      this.start();
    });
    this.cancelBtn = d.action('Cancel', () => this.cancel());
    this.allBtn = d.action('Import All', () => { this.all = true; this.start(); });
    this.importBtn = d.action('Import', () => this.start(), 'primary');
    this.allBtn.classList.add('fsh-imp-all');
    setAttr(this.allBtn, 'data-hidden', sources.length > 1 ? null : 'true');
    d.onClose = () => this.closing();
    catalogue.onChange(() => this.syncButtons());
  }

  open(): void {
    this.dialog.open();
    this.show(0);
    this.units.focus();
    runCommand('cad.sheet', { select: this.cad, row: q(this.root, '.fsh-imp-cad') });
    runCommand('templates.sheet', { options: q(this.root, '.fsh-imp-options') });
  }

  private options(): ImportOptions {
    const units = isUnit(this.units.value) ? this.units.value : 'auto';
    const up = this.up.value === 'y' || this.up.value === 'z' ? this.up.value : 'auto';
    const custom = this.cad.selectedOptions[0]?.dataset.quality;
    const cad = (CAD_QUALITIES as readonly string[]).includes(this.cad.value) ? this.cad.value as CadQuality : 'medium';
    const o: ImportOptions = {
      units, up_axis: up,
      stand_on_floor: this.boxes.stand_on_floor.checked, center: this.boxes.center.checked,
      frame: this.boxes.frame.checked, merge: this.boxes.merge.checked,
    };
    if (isCad(this.sources[this.index].name)) o.cad_quality = custom ? JSON.parse(custom) : cad;
    keep({ up_axis: up, stand_on_floor: o.stand_on_floor, center: o.center, frame: o.frame, merge: o.merge, cad_quality: cad });
    return o;
  }

  private field(name: string, value: string): void {
    setText(this.root.querySelector(`[data-f="${name}"]`), value);
  }

  private show(i: number): void {
    this.index = i;
    const src = this.sources[i];
    const token = ++this.token;
    this.path = src.kind === 'path' ? src.path : '';
    this.uploadId = '';
    this.probed = null;
    this.job = null;
    setText(q(this.root, '.fsh-imp-name'), src.name);
    const size = src.kind === 'browser' ? bytesText(src.job.main.size + src.job.siblings.reduce((s, x) => s + x.file.size, 0)) : '';
    const beside = src.kind === 'browser' ? src.job.siblings.length : 0;
    const extra = beside === 1 ? t('One file beside it') : beside > 1 ? t('{n} files beside it', { n: beside }) : '';
    setText(q(this.root, '.fsh-imp-meta'), [formatName(src.name), size, extra].filter(Boolean).join(' · '));
    setText(q(this.root, '.fsh-imp-count'), this.sources.length > 1 ? t('{i} of {n}', { i: i + 1, n: this.sources.length }) : '');
    q(this.root, '.fsh-imp-cad').classList.toggle('is-off', !isCad(src.name));
    for (const f of ['format', 'triangles', 'parts', 'materials', 'size', 'up']) this.field(f, '');
    this.field('format', formatName(src.name));
    this.notes(src.kind === 'browser' ? '' : t('Reading the file...'), []);
    if (!this.unitsTouched && this.units.value !== 'auto') this.units.value = 'auto';
    this.unitNote();
    this.progress(null);
    this.setPhase('preparing');
    void this.prepare(src, token);
  }

  private async prepare(src: Source, token: number): Promise<void> {
    if (src.kind === 'browser') {
      this.progress({ stage: 'uploading', fraction: 0 });
      const sending = new Sending(src.job, (f) => { if (token === this.token) this.progress({ stage: 'uploading', fraction: f }); });
      this.sending = sending;
      try {
        const up = await sending.done;
        if (token !== this.token || this.closed) { removeUpload(up.id); return; }
        this.path = up.path;
        this.uploadId = up.id;
      } catch (err) {
        if (token !== this.token) return;
        this.sending = null;
        this.progress(null);
        const reason = t('Could not send the file: {reason}', { reason: errorText(err) });
        this.notes(reason, []);
        this.setPhase('finished');
        if (this.index + 1 < this.sources.length) { toast(`${src.name}: ${reason}`, 'error'); this.next(); }
        return;
      }
      this.sending = null;
      this.progress(null);
      this.notes(t('Reading the file...'), []);
    }
    if (catalogue.state === 'unknown') await catalogue.load();
    if (token !== this.token) return;
    if (!catalogue.has(COMMANDS.probe)) {
      this.notes(catalogue.state === 'ready' ? t('This engine cannot look inside a file before importing it, so the summary stays empty.') : catalogue.why(COMMANDS.probe), []);
    } else {
      try {
        const p = await probe(this.path);
        if (token !== this.token) return;
        this.fill(p);
      } catch (err) {
        if (token !== this.token) return;
        this.notes(t('Could not read the file: {reason}', { reason: errorText(err) }), []);
      }
    }
    this.setPhase('ready');
    if (this.all) this.start();
  }

  private fill(p: Probe): void {
    this.probed = p;
    if (p.format) this.field('format', formatName(`file.${p.format}`) || p.format.toUpperCase());
    this.field('triangles', numberText(p.triangles));
    this.field('parts', numberText(p.meshes ?? p.nodes));
    this.field('materials', numberText(p.materials));
    this.field('size', sizeText(p));
    this.field('up', p.upAxis ? p.upAxis.toUpperCase() : '');
    this.notes(p.warnings.length ? '' : t('No warnings.'), p.warnings);
    const unit = p.unitsDeclared || p.unitsGuess;
    if (!this.unitsTouched && isUnit(unit) && this.units.value !== unit) this.units.value = unit;
    this.unitNote();
  }

  private notes(text: string, warnings: readonly string[]): void {
    setText(q(this.root, '.fsh-imp-notes-text'), text);
    const list = q(this.root, '.fsh-imp-warnings');
    const key = warnings.join('\n');
    if (list.dataset.key === key) return;
    list.dataset.key = key;
    list.replaceChildren(...warnings.map((w) => { const li = document.createElement('li'); li.textContent = w; return li; }));
  }

  private unitNote(): void {
    const p = this.probed;
    const note = q(this.root, '.fsh-imp-unit-note');
    let text = '', warn = false;
    if (p && p.unitGuessed && p.unitsGuess && this.units.value === p.unitsGuess) {
      text = t('This file does not say its units. FormShot guessed {unit} from its size; check it before importing.', { unit: t(UNIT_WORDS[p.unitsGuess] ?? p.unitsGuess) });
      warn = true;
    } else if (p && p.unitsDeclared) {
      text = t('The file says it is in {unit}.', { unit: t(UNIT_WORDS[p.unitsDeclared] ?? p.unitsDeclared) });
    } else if (this.units.value === 'auto') {
      text = t('The engine decides from the file.');
    }
    note.classList.toggle('is-warn', warn);
    setText(q(note, '.fsh-imp-unit-text'), text);
  }

  private progress(p: Progress | null): void {
    const row = q(this.root, '.fsh-imp-progress');
    row.classList.toggle('is-on', p !== null);
    if (!p) return;
    const known = STAGES[p.stage];
    setText(q(row, '.fsh-imp-stage'), known ? t(known) : p.stage ? p.stage.charAt(0).toUpperCase() + p.stage.slice(1) : t('Importing'));
    row.classList.toggle('is-indeterminate', p.fraction === null);
    setStyleVar(row, '--fsh-imp-fraction', String(p.fraction ?? 0));
    setText(q(row, '.fsh-imp-pct'), p.fraction === null ? '' : `${Math.round(p.fraction * 100)}%`);
  }

  private setPhase(phase: Phase): void {
    this.phase = phase;
    for (const c of [this.units, this.up, this.cad, ...Object.values(this.boxes)]) setDisabled(c, phase === 'running');
    this.syncButtons();
    if (phase === 'finished' && !this.closed) this.cancelBtn.focus();
  }

  private syncButtons(): void {
    const reason = catalogue.canImport() ? '' : catalogue.importReason() || catalogue.why(COMMANDS.start);
    const ready = this.phase === 'ready' && !reason;
    setDisabled(this.importBtn, !ready);
    setDisabled(this.allBtn, !ready);
    const running = this.phase === 'running';
    setDisabled(this.cancelBtn, running && !(this.job?.cancellable ?? false));
    setAttr(this.cancelBtn, 'title', running && !(this.job?.cancellable ?? false) ? t('This engine cannot stop an import once it has started') : null);
    let text = this.phase === 'finished' ? '' : reason;
    if (!text && running && !this.job?.cancellable) text = t('This engine imports in one step, so there is no progress to show or stop.');
    setText(q(this.root, '.fsh-imp-reason'), text);
  }

  private start(): void {
    if (this.phase !== 'ready' || !catalogue.canImport()) return;
    const src = this.sources[this.index];
    const options = this.options();
    if (this.all && !this.unitsTouched) options.units = 'auto';
    const path = this.path;
    const uploadId = this.uploadId;
    const job = new ImportJob(path, options, (p) => { if (this.job === job) this.progress(p); });
    this.job = job;
    this.setPhase('running');
    this.progress({ stage: 'reading', fraction: job.cancellable ? 0 : null });
    void job.run().then((outcome) => {
      if (outcome.state !== 'done' && uploadId) removeUpload(uploadId);
      this.hooks.finished(src.name, path, outcome, options.frame);
      if (this.job !== job) return;
      this.job = null;
      this.uploadId = '';
      if (outcome.state === 'failed') {
        this.progress(null);
        this.notes(t('Could not import the file: {reason}', { reason: outcome.error }), []);
        this.setPhase('finished');
        if (this.index + 1 < this.sources.length) this.next();
        return;
      }
      this.next();
    });
  }

  private next(): void {
    if (this.closed) return;
    if (this.index + 1 < this.sources.length) { this.show(this.index + 1); return; }
    this.closed = true;
    this.dialog.close();
  }

  private cancel(): void {
    if (this.phase === 'running' && this.job) { this.job.cancel(); return; }
    this.dialog.close();
  }

  private closing(): void {
    const wasClosed = this.closed;
    this.closed = true;
    this.token++;
    this.sending?.abort();
    this.sending = null;
    if (this.uploadId && this.phase !== 'running') removeUpload(this.uploadId);
    const after = this.sources.length - this.index - 1;
    if (wasClosed || after <= 0) return;
    const left = after + (this.phase === 'finished' ? 0 : 1);
    if (this.phase === 'running') toast(t('The import goes on; the files after it were not imported.'));
    else if (left > 1) toast(t('{n} files were not imported.', { n: left }));
  }
}
