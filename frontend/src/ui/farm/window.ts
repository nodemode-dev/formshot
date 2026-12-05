import '../graph/graph.css';
import './farm.css';
import { el, inTauri, patchList, pendingClass, q, setAttr, setDisabled, setHidden, setStyleVar, setText, setTitle, type Disposer } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { onLanguage, t } from '../../i18n';
import { EditorWindow } from '../graph/window';
import { PlanForm, type FormHooks } from './form';
import { farmIcon } from './icons';
import {
  batchCounts, batchLabel, batchName, batchProgress, batchTone, jobLabel, jobTone, seconds, workerDetail, workerLabel, workerTone,
} from './labels';
import type { BatchStatus, JobStatus, WorkerInfo } from './service';
import type { FarmStore } from './store';

export interface FarmHooks extends FormHooks {
  addWorker(address: string): Promise<string>;
  removeWorker(w: WorkerInfo): Promise<void>;
  createToken(): Promise<string>;
  importToken(path: string): Promise<string>;
  exportToken(path: string): Promise<string>;
  pickTokenFile(save: boolean): Promise<string>;
  cancel(id: number): Promise<void>;
  openFolder(folder: string): void;
}

export class FarmWindow {
  private readonly win: EditorWindow;
  private readonly root: HTMLElement;
  private readonly form: PlanForm;
  private readonly tokenLine: HTMLElement;
  private readonly tokenNote: HTMLElement;
  private readonly tokenPath: HTMLInputElement;
  private readonly createBtn: HTMLButtonElement;
  private readonly importBtn: HTMLButtonElement;
  private readonly exportBtn: HTMLButtonElement;
  private readonly chooseBtn: HTMLButtonElement;
  private readonly address: HTMLInputElement;
  private readonly addBtn: HTMLButtonElement;
  private readonly addNote: HTMLElement;
  private readonly workers: HTMLElement;
  private readonly workersEmpty: HTMLElement;
  private readonly batches: HTMLElement;
  private readonly batchesEmpty: HTMLElement;
  private readonly count: HTMLElement;
  private readonly busy = new Set<string>();
  private readonly seen = new Set<number>();
  private tokenBusy = false;
  private tokenSaid = '';
  private addSaid = '';
  private loadingOff: Disposer | null = null;
  private release: (() => void) | null = null;

  constructor(host: HTMLElement, private readonly store: FarmStore, private readonly hooks: FarmHooks) {
    this.win = new EditorWindow(host, 'formshot.farm.window', 'fsh-farm-title');
    this.win.root.classList.add('fsh-farm-win');
    this.root = el(`<div class="fsh-farm">
<div class="fsh-farm-col">
<section class="fsh-farm-box fsh-farm-token">
<h4 class="fsh-farm-sec">${farmIcon('key', 14)}<span class="fsh-farm-sec-text" data-k="token"></span></h4>
<p class="fsh-farm-token-line" data-no-i18n></p>
<p class="fsh-farm-note fsh-farm-token-note" role="status" aria-live="polite" data-no-i18n></p>
<div class="fsh-farm-token-file">
<input class="fsh-input fsh-farm-token-path" autocomplete="off" spellcheck="false" data-no-i18n>
<button type="button" class="fsh-btn is-sm" data-a="choose">${icon('folder', 14)}</button>
</div>
<div class="fsh-farm-actions">
<button type="button" class="fsh-btn is-sm" data-a="create"></button>
<button type="button" class="fsh-btn is-sm" data-a="import">${icon('import', 14)}<span class="fsh-farm-btn-text"></span></button>
<button type="button" class="fsh-btn is-sm" data-a="export">${icon('export', 14)}<span class="fsh-farm-btn-text"></span></button>
</div>
</section>
<section class="fsh-farm-box fsh-farm-workers-box">
<h4 class="fsh-farm-sec">${farmIcon('worker', 14)}<span class="fsh-farm-sec-text" data-k="workers"></span></h4>
<form class="fsh-farm-add">
<input class="fsh-input fsh-farm-address" autocomplete="off" spellcheck="false" data-no-i18n>
<button type="submit" class="fsh-btn is-sm" data-a="add">${icon('plus', 14)}<span class="fsh-farm-btn-text"></span></button>
</form>
<p class="fsh-farm-note fsh-farm-add-note" role="status" aria-live="polite" data-no-i18n></p>
<div class="fsh-farm-listbox">
<div class="fsh-farm-workers" role="list"></div>
<p class="fsh-farm-empty fsh-farm-workers-empty"><span class="fsh-farm-loading"></span><span class="fsh-farm-empty-text" data-no-i18n></span></p>
</div>
</section>
</div>
<section class="fsh-farm-box fsh-farm-batches-box">
<h4 class="fsh-farm-sec">${farmIcon('batch', 14)}<span class="fsh-farm-sec-text" data-k="batches"></span></h4>
<div class="fsh-farm-form-host"></div>
<div class="fsh-farm-listbox">
<div class="fsh-farm-batches" role="list"></div>
<p class="fsh-farm-empty fsh-farm-batches-empty"><span class="fsh-farm-empty-text" data-no-i18n></span></p>
</div>
</section>
</div>`);
    this.win.body.appendChild(this.root);
    this.tokenLine = q(this.root, '.fsh-farm-token-line');
    this.tokenNote = q(this.root, '.fsh-farm-token-note');
    this.tokenPath = q<HTMLInputElement>(this.root, '.fsh-farm-token-path');
    this.createBtn = q<HTMLButtonElement>(this.root, '[data-a="create"]');
    this.importBtn = q<HTMLButtonElement>(this.root, '[data-a="import"]');
    this.exportBtn = q<HTMLButtonElement>(this.root, '[data-a="export"]');
    this.chooseBtn = q<HTMLButtonElement>(this.root, '[data-a="choose"]');
    setHidden(this.chooseBtn, !inTauri());
    this.address = q<HTMLInputElement>(this.root, '.fsh-farm-address');
    this.addBtn = q<HTMLButtonElement>(this.root, '[data-a="add"]');
    this.addNote = q(this.root, '.fsh-farm-add-note');
    this.workers = q(this.root, '.fsh-farm-workers');
    this.workersEmpty = q(this.root, '.fsh-farm-workers-empty');
    this.batches = q(this.root, '.fsh-farm-batches');
    this.batchesEmpty = q(this.root, '.fsh-farm-batches-empty');
    this.form = new PlanForm(hooks, 'is-window');
    q(this.root, '.fsh-farm-form-host').appendChild(this.form.el);
    this.count = el('<span class="fsh-farm-count fsh-tabular" data-no-i18n></span>');
    this.win.status.append(this.count);
    this.win.onClose = () => { this.release?.(); this.release = null; };
    this.wire();
    this.label();
    onLanguage(() => { this.label(); this.paint(); });
    store.on((topic) => { if (this.win.open) this.paintTopic(topic); });
    this.win.root.addEventListener('keydown', (e) => {
      if (e.key !== 'Escape' || e.defaultPrevented) return;
      e.stopPropagation();
      this.win.close();
    });
  }

  get open(): boolean { return this.win.open; }

  show(): void {
    if (!this.win.open) {
      this.paint();
      this.win.show();
      if (!this.store.workersLoaded) this.loadingOff ??= pendingClass(q(this.root, '.fsh-farm-loading'));
      this.release ??= this.store.use();
    }
    this.address.focus();
  }

  close(): void { this.win.close(); }

  repaintForm(): void { if (this.win.open) this.form.paint(); }

  private label(): void {
    this.win.setTitle(t('Render Farm'));
    setText(q(this.root, '[data-k="token"]'), t('Farm token'));
    setText(q(this.root, '[data-k="workers"]'), t('Workers'));
    setText(q(this.root, '[data-k="batches"]'), t('Batches'));
    setText(this.createBtn, t('Create Token'));
    setText(q(this.importBtn, '.fsh-farm-btn-text'), t('Import'));
    setText(q(this.exportBtn, '.fsh-farm-btn-text'), t('Export'));
    setTitle(this.importBtn, t('Use the token in this file on this machine'));
    setTitle(this.exportBtn, t('Write this machine\'s token to a new file for another machine to import'));
    setTitle(this.chooseBtn, t('Choose a file'));
    setAttr(this.chooseBtn, 'aria-label', t('Choose a file'));
    setAttr(this.tokenPath, 'placeholder', t('Token file, such as {example}', { example: '/Volumes/Key/farm.token' }));
    setAttr(this.tokenPath, 'aria-label', t('Token file'));
    setAttr(this.address, 'placeholder', t('Worker address, such as {example}', { example: '192.168.1.20:7740' }));
    setAttr(this.address, 'aria-label', t('Worker address'));
    setText(q(this.addBtn, '.fsh-farm-btn-text'), t('Add'));
    setText(q(this.root, '.fsh-farm-loading'), t('Reading the workers...'));
    this.form.label();
  }

  private wire(): void {
    q(this.root, '.fsh-farm-add').addEventListener('submit', (e) => { e.preventDefault(); void this.add(); });
    this.address.addEventListener('input', () => { this.addSaid = ''; this.paintWorkers(); });
    this.tokenPath.addEventListener('input', () => this.paintToken());
    this.createBtn.addEventListener('click', () => void this.tokenRun(() => this.hooks.createToken()));
    this.importBtn.addEventListener('click', () => void this.tokenRun(() => this.hooks.importToken(this.tokenPath.value.trim())));
    this.exportBtn.addEventListener('click', () => void this.tokenRun(() => this.hooks.exportToken(this.tokenPath.value.trim())));
    this.chooseBtn.addEventListener('click', () => {
      void this.hooks.pickTokenFile(this.store.token?.exists === true).then((p) => {
        if (!p) return;
        this.tokenPath.value = p;
        this.paintToken();
      });
    });
    this.workers.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-farm-remove');
      const row = b?.closest<HTMLElement>('.fsh-farm-worker');
      const w = row?.dataset.key ? this.store.worker(row.dataset.key) : undefined;
      if (w) void this.remove(w);
    });
    this.batches.addEventListener('click', (e) => {
      const target = e.target as HTMLElement;
      const item = target.closest<HTMLElement>('.fsh-farm-batch');
      const b = item?.dataset.key ? this.store.batch(Number(item.dataset.key)) : undefined;
      if (!b) return;
      if (target.closest('[data-a="cancel"]')) void this.cancel(b.id);
      else if (target.closest('[data-a="folder"]')) this.hooks.openFolder(b.folder);
    });
  }

  private async add(): Promise<void> {
    const address = this.address.value.trim();
    if (!address || this.busy.has('add')) return;
    this.busy.add('add');
    this.paintWorkers();
    try {
      this.addSaid = await this.hooks.addWorker(address);
      if (!this.addSaid && this.address.value.trim() === address) this.address.value = '';
    } finally {
      this.busy.delete('add');
      this.paintWorkers();
    }
  }

  private async remove(w: WorkerInfo): Promise<void> {
    if (this.busy.has(w.address)) return;
    this.busy.add(w.address);
    this.paintWorkers();
    try { await this.hooks.removeWorker(w); } finally {
      this.busy.delete(w.address);
      this.paintWorkers();
    }
  }

  private async cancel(id: number): Promise<void> {
    const key = `batch:${id}`;
    if (this.busy.has(key)) return;
    this.busy.add(key);
    this.paintBatches();
    try { await this.hooks.cancel(id); } finally {
      this.busy.delete(key);
      this.paintBatches();
    }
  }

  private async tokenRun(run: () => Promise<string>): Promise<void> {
    if (this.tokenBusy) return;
    this.tokenBusy = true;
    this.tokenSaid = '';
    this.paintToken();
    try { this.tokenSaid = await run(); } finally {
      this.tokenBusy = false;
      this.paintToken();
    }
  }

  private paint(): void {
    this.paintToken();
    this.paintWorkers();
    this.paintBatches();
    this.form.paint();
  }

  private paintTopic(topic: string): void {
    if (topic === 'token') { this.paintToken(); this.form.paint(); }
    else if (topic === 'workers') { this.paintWorkers(); this.form.paint(); }
    else if (topic === 'batches') this.paintBatches();
    else this.paint();
  }

  private unavailable(): string {
    return this.store.available === false ? t('This engine has no render farm. FormShot 0.14.0 or later renders on other machines.') : '';
  }

  private paintToken(): void {
    const tok = this.store.token;
    const off = this.unavailable();
    let line: string;
    if (off) line = off;
    else if (this.store.tokenError) line = t('Could not read the farm token: {reason}', { reason: this.store.tokenError });
    else if (!tok) line = t('Reading the farm token...');
    else if (!tok.exists) line = t('This machine has no farm token yet. Create one here and export it to the other machines, or import the file another machine exported.');
    else line = t('Fingerprint {fingerprint}. Every machine of one farm shows the same fingerprint.', { fingerprint: tok.fingerprint || '?' });
    setText(this.tokenLine, line);
    setTitle(this.tokenLine, line);
    const note = this.tokenSaid || tok?.problem || '';
    setText(this.tokenNote, note);
    setTitle(this.tokenNote, note);
    setAttr(this.tokenNote, 'data-tone', tok?.problem && !this.tokenSaid ? 'bad' : null);
    const path = this.tokenPath.value.trim();
    const dead = this.tokenBusy || off !== '' || !tok;
    setDisabled(this.createBtn, dead || tok?.exists === true);
    setTitle(this.createBtn, tok?.exists ? t('This machine has a token already. Import another one to replace it.') : t('Make a new random token for this farm'));
    setDisabled(this.importBtn, dead || path === '');
    setDisabled(this.exportBtn, dead || path === '' || tok?.exists !== true);
    setDisabled(this.chooseBtn, dead);
    setAttr(q(this.root, '.fsh-farm-token'), 'aria-busy', this.tokenBusy ? 'true' : null);
  }

  private paintWorkers(): void {
    const all = this.store.workers;
    if (this.store.workersLoaded && this.loadingOff) { this.loadingOff(); this.loadingOff = null; }
    patchList(this.workers, all, {
      key: (w) => w.address,
      create: (w) => {
        const row = el(`<div class="fsh-farm-worker" role="listitem">
<span class="fsh-farm-mark">${farmIcon('worker', 16)}</span>
<span class="fsh-farm-worker-text"><span class="fsh-farm-worker-name" data-no-i18n></span><span class="fsh-farm-worker-detail" data-no-i18n></span></span>
<span class="fsh-farm-chip"></span>
<button type="button" class="fsh-icon-btn fsh-farm-remove">${icon('trash', 14)}</button>
</div>`);
        this.paintWorker(row, w);
        return row;
      },
      update: (row, w) => this.paintWorker(row, w),
    });
    const off = this.unavailable();
    const empty = !this.store.workersLoaded || all.length === 0 || off !== '';
    setHidden(this.workersEmpty, !empty);
    setText(q(this.workersEmpty, '.fsh-farm-empty-text'), !this.store.workersLoaded ? '' : off
      || (this.store.workersError ? t('Could not read the workers: {reason}', { reason: this.store.workersError })
        : all.length ? '' : t('No workers yet. Start a worker on another machine that has the same farm token (formshot-engine worker --bind ADDRESS), then add its address here.')));
    const ready = this.store.ready();
    const cores = ready.reduce((n, w) => n + w.cores, 0);
    setText(this.count, this.store.workersLoaded && !off ? t('{n} workers · {m} ready · {cores} cores', { n: all.length, m: ready.length, cores }) : '');
    const adding = this.busy.has('add');
    setDisabled(this.addBtn, adding || off !== '' || this.address.value.trim() === '');
    setAttr(this.addBtn, 'aria-busy', adding ? 'true' : null);
    setText(this.addNote, this.addSaid);
    setTitle(this.addNote, this.addSaid);
    setAttr(this.addNote, 'data-tone', this.addSaid ? 'bad' : null);
  }

  private paintWorker(row: HTMLElement, w: WorkerInfo): void {
    const name = w.name ? `${w.name} · ${w.address}` : w.address;
    setText(q(row, '.fsh-farm-worker-name'), w.version ? `${name} · ${w.version}` : name);
    const detail = workerDetail(w);
    setText(q(row, '.fsh-farm-worker-detail'), detail);
    setTitle(q(row, '.fsh-farm-worker-detail'), detail);
    const chip = q(row, '.fsh-farm-chip');
    setText(chip, workerLabel(w.state));
    setAttr(chip, 'data-tone', workerTone(w.state));
    setAttr(row, 'data-state', w.state);
    const b = q<HTMLButtonElement>(row, '.fsh-farm-remove');
    const busy = this.busy.has(w.address);
    setDisabled(b, busy);
    setAttr(b, 'aria-busy', busy ? 'true' : null);
    const tip = w.jobs.length ? t('Remove {name}. Its running jobs go back to the queue.', { name: w.name || w.address }) : t('Remove {name}', { name: w.name || w.address });
    setTitle(b, tip);
    setAttr(b, 'aria-label', tip);
  }

  private paintBatches(): void {
    const list = this.store.batches;
    const fresh = this.seen.size || this.store.batchesLoaded ? list.filter((b) => !this.seen.has(b.id)) : [];
    for (const b of list) this.seen.add(b.id);
    patchList(this.batches, list, {
      key: (b) => String(b.id),
      create: (b) => {
        const item = el(`<div class="fsh-farm-batch" role="listitem">
<div class="fsh-farm-batch-head">
<span class="fsh-farm-batch-name" data-no-i18n></span>
<span class="fsh-farm-chip"></span>
<button type="button" class="fsh-icon-btn" data-a="folder">${icon('folder', 14)}</button>
<button type="button" class="fsh-icon-btn" data-a="cancel">${icon('stop', 14)}</button>
</div>
<div class="fsh-farm-batch-sub"><span class="fsh-farm-bar"><span class="fsh-farm-fill"></span></span><span class="fsh-farm-batch-counts fsh-tabular" data-no-i18n></span></div>
<div class="fsh-farm-jobs" role="list"></div>
</div>`);
        this.paintBatch(item, b);
        return item;
      },
      update: (item, b) => this.paintBatch(item, b),
    });
    const last = fresh[fresh.length - 1];
    if (last) this.batches.querySelector<HTMLElement>(`.fsh-farm-batch[data-key="${last.id}"]`)?.scrollIntoView({ block: 'nearest' });
    const off = this.unavailable();
    const empty = list.length === 0 || off !== '';
    setHidden(this.batchesEmpty, !empty);
    setText(q(this.batchesEmpty, '.fsh-farm-empty-text'), !this.store.batchesLoaded ? '' : off
      || (this.store.batchesError ? t('Could not read the batches: {reason}', { reason: this.store.batchesError })
        : list.length ? '' : t('No batches yet. Send the open document to the farm above: it is packed once and its jobs are shared between the workers.')));
  }

  private paintBatch(item: HTMLElement, b: BatchStatus): void {
    const name = batchName(b);
    setText(q(item, '.fsh-farm-batch-name'), name);
    setTitle(q(item, '.fsh-farm-batch-name'), b.folder ? `${name} · ${b.folder}` : name);
    const chip = q(item, '.fsh-farm-batch-head .fsh-farm-chip');
    setText(chip, batchLabel(b.state));
    setAttr(chip, 'data-tone', batchTone(b.state));
    setAttr(item, 'data-state', b.state);
    setStyleVar(q(item, '.fsh-farm-batch-sub .fsh-farm-bar'), '--fsh-farm-p', batchProgress(b).toFixed(4));
    setText(q(item, '.fsh-farm-batch-counts'), batchCounts(b));
    const cancel = q<HTMLButtonElement>(item, '[data-a="cancel"]');
    const busy = this.busy.has(`batch:${b.id}`);
    setDisabled(cancel, busy || b.state !== 'running');
    setAttr(cancel, 'aria-busy', busy ? 'true' : null);
    setTitle(cancel, t('Cancel the batch'));
    setAttr(cancel, 'aria-label', t('Cancel the batch'));
    const folder = q<HTMLButtonElement>(item, '[data-a="folder"]');
    setDisabled(folder, !b.folder);
    setTitle(folder, t('Open the folder'));
    setAttr(folder, 'aria-label', t('Open the folder'));
    patchList(q(item, '.fsh-farm-jobs'), b.jobs, {
      key: (j) => String(j.id),
      create: (j) => {
        const row = el(`<div class="fsh-farm-job" role="listitem">
<span class="fsh-farm-job-name" data-no-i18n></span>
<span class="fsh-farm-job-worker" data-no-i18n></span>
<span class="fsh-farm-bar"><span class="fsh-farm-fill"></span></span>
<span class="fsh-farm-job-note fsh-tabular" data-no-i18n></span>
<span class="fsh-farm-chip"></span>
</div>`);
        this.paintJob(row, j);
        return row;
      },
      update: (row, j) => this.paintJob(row, j),
    });
  }

  private paintJob(row: HTMLElement, j: JobStatus): void {
    setText(q(row, '.fsh-farm-job-name'), j.name);
    setTitle(q(row, '.fsh-farm-job-name'), j.file || j.name);
    const w = j.worker ? this.store.worker(j.worker) : undefined;
    setText(q(row, '.fsh-farm-job-worker'), w?.name || j.worker);
    setTitle(q(row, '.fsh-farm-job-worker'), j.worker);
    const p = j.state === 'done' ? 1 : j.state === 'rendering' || j.state === 'sending' ? j.progress : 0;
    setStyleVar(q(row, '.fsh-farm-bar'), '--fsh-farm-p', p.toFixed(4));
    let note = '';
    if (j.state === 'rendering') note = `${Math.round(j.progress * 100)}%`;
    else if (j.state === 'done') note = seconds(j.seconds);
    else if (j.state === 'failed') note = j.error;
    else if (j.attempts > 1) note = t('try {n}', { n: j.attempts });
    setText(q(row, '.fsh-farm-job-note'), note);
    setTitle(q(row, '.fsh-farm-job-note'), note);
    const chip = q(row, '.fsh-farm-chip');
    setText(chip, jobLabel(j.state));
    setAttr(chip, 'data-tone', jobTone(j.state));
    setTitle(chip, j.error);
    setTitle(row, j.error);
    setAttr(row, 'data-state', j.state);
  }
}
