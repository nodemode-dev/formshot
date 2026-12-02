import { el, q, setAttr, setClass, setDisabled, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { QualityPicker } from './picker';
import { defaultQuality, setDefaultQuality } from './quality';
import { bytesText, stageText, worker } from './service';

const ORIGINS: Record<string, string> = {
  env: 'Named by FORMSHOT_CAD_WORKER',
  app: 'Beside the FormShot engine',
  cache: 'Downloaded into the cache folder',
};

const number = (n: number): string => new Intl.NumberFormat().format(n);

export function settingsPage(host: HTMLElement): () => void {
  const root = el(`<div class="fsh-cad-settings">
<p class="fsh-note fsh-cad-lede">STEP and IGES files are opened by FormCAD's kernel worker, a separate program that FormShot downloads once, checks file by file and keeps in your cache folder. Other model formats do not need it.</p>
<section class="fsh-cad-block" aria-labelledby="fsh-cad-worker-head">
<h3 class="fsh-cad-head" id="fsh-cad-worker-head">CAD worker</h3>
<dl class="fsh-cad-facts">
<div><dt>Status</dt><dd data-f="state"><span class="fsh-cad-dot"></span><span class="fsh-cad-state-text"></span></dd></div>
<div><dt>Version</dt><dd data-f="version" class="fsh-tabular" data-no-i18n></dd></div>
<div><dt>Program</dt><dd class="fsh-cad-path fsh-selectable" data-no-i18n><bdi data-f="path" dir="ltr"></bdi></dd></div>
<div><dt>Found in</dt><dd data-f="origin"></dd></div>
<div><dt>This computer</dt><dd data-f="platform" class="fsh-tabular" data-no-i18n></dd></div>
<div><dt>Published</dt><dd data-f="published" class="fsh-tabular" data-no-i18n></dd></div>
</dl>
<p class="fsh-cad-reason" role="status" data-no-i18n></p>
<div class="fsh-cad-actions">
<button type="button" class="fsh-btn is-primary" data-a="fetch">${icon('import', 14)}<span class="fsh-cad-fetch-label">Download the CAD worker</span></button>
<button type="button" class="fsh-btn" data-a="cancel">Cancel</button>
<button type="button" class="fsh-btn" data-a="check">Check the worker</button>
<button type="button" class="fsh-icon-btn" data-a="refresh" aria-label="Read the status again" title="Read the status again">${icon('refresh', 16)}</button>
</div>
<div class="fsh-cad-progress" aria-live="polite"><span class="fsh-cad-stage"></span><span class="fsh-cad-bar"><span class="fsh-cad-fill"></span></span><span class="fsh-cad-pct fsh-tabular" data-no-i18n></span></div>
<p class="fsh-cad-detail fsh-tabular" data-no-i18n></p>
<p class="fsh-cad-result" role="status" data-no-i18n></p>
</section>
<section class="fsh-cad-block" aria-labelledby="fsh-cad-quality-head">
<h3 class="fsh-cad-head" id="fsh-cad-quality-head">Default CAD quality</h3>
<p class="fsh-note fsh-cad-sub">How finely STEP and IGES surfaces become triangles when they are imported. Chord is the largest gap between a triangle and the true surface, as a share of the whole model's size; angle is the largest bend between neighbouring triangles. Finer settings take longer and make larger files. The import sheet starts with this choice; you can change it for one import there.</p>
<div class="fsh-cad-picker"></div>
</section>
</div>`);
  const fetchBtn = q<HTMLButtonElement>(root, '[data-a="fetch"]');
  const cancelBtn = q<HTMLButtonElement>(root, '[data-a="cancel"]');
  const checkBtn = q<HTMLButtonElement>(root, '[data-a="check"]');
  const refreshBtn = q<HTMLButtonElement>(root, '[data-a="refresh"]');
  const progress = q(root, '.fsh-cad-progress');
  const field = (name: string): HTMLElement => q(root, `[data-f="${name}"]`);

  const picker = new QualityPicker(defaultQuality(), (v) => { if (v) setDefaultQuality(v); }, 'Default CAD quality');
  q(root, '.fsh-cad-picker').appendChild(picker.el);

  fetchBtn.addEventListener('click', () => void worker.start());
  cancelBtn.addEventListener('click', () => void worker.cancel());
  checkBtn.addEventListener('click', () => void worker.check());
  refreshBtn.addEventListener('click', () => void worker.refresh());

  const paint = (): void => {
    const s = worker.status;
    const w = s?.worker;
    const p = s?.published;
    const job = worker.fetch;
    const running = job.state === 'running';
    const known = s !== null;
    const have = w?.available === true;
    setClass(root, 'is-installed', have);
    setText(q(root, '.fsh-cad-state-text'), !known ? (worker.error ? t('Unknown') : t('Reading...')) : have ? t('Installed') : t('Not installed'));
    setAttr(q(root, '.fsh-cad-dot'), 'data-state', !known ? 'unknown' : have ? 'ok' : 'off');
    const probe = worker.probe;
    let version = w?.tag ?? '';
    if (have && probe?.available && probe.occt) version = t('{tag}, OpenCascade {occt}, protocol {protocol}', { tag: version || probe.tag || '', occt: probe.occt, protocol: String(probe.worker_protocol ?? probe.protocol ?? '') });
    setText(field('version'), have ? version || t('Not named') : '');
    setText(field('path'), have ? w?.path ?? '' : '');
    setTitle(field('path'), have ? w?.path ?? '' : '');
    setText(field('origin'), have && w?.origin ? t(ORIGINS[w.origin] ?? w.origin) : '');
    setText(field('platform'), p?.triple ?? '');
    let pub = '';
    if (p?.available) pub = t('{tag}: {files} files, {size} unpacked', { tag: p.tag, files: number(p.files ?? 0), size: bytesText(p.bytes ?? 0) });
    else if (p) pub = t('{tag}: none for this computer', { tag: p.tag });
    setText(field('published'), pub);

    let reason = '';
    if (worker.error) reason = t('The status could not be read: {reason}', { reason: worker.error });
    else if (known && !have && w?.code === 'cad_worker_missing') reason = t('Not installed yet. FormShot looks for it in {folder}; download it here to open STEP and IGES files.', { folder: w.cache ?? s.cache });
    else if (known && !have) reason = w?.reason ? t('Not available: {reason}', { reason: w.reason }) : t('Not available.');
    if (!reason && known && p && !p.available && !have) reason = p.reason ?? '';
    if (probe && !probe.available && probe.reason) reason = t('The worker did not answer: {reason}', { reason: probe.reason });
    setText(q(root, '.fsh-cad-reason'), reason);

    setDisabled(fetchBtn, running || !known || p?.available === false);
    setTitle(fetchBtn, p?.available === false ? p.reason ?? '' : '');
    setDisabled(cancelBtn, !running || !job.cancellable);
    setTitle(cancelBtn, running && !job.cancellable ? t('The service cannot stop a download once it has started.') : '');
    setDisabled(checkBtn, !have || running || worker.probing);
    setAttr(checkBtn, 'aria-busy', worker.probing ? 'true' : null);
    setDisabled(refreshBtn, running);

    setClass(progress, 'is-on', running);
    setText(q(progress, '.fsh-cad-stage'), running ? stageText(job.stage) : '');
    setStyleVar(progress, '--fsh-cad-fraction', String(running ? job.fraction : 0));
    setText(q(progress, '.fsh-cad-pct'), running ? `${Math.round(job.fraction * 100)}%` : '');
    let detail = '';
    if (running && job.done !== undefined) detail = job.total ? t('{done} of {total}', { done: bytesText(job.done), total: bytesText(job.total) }) : bytesText(job.done);
    else if (running) detail = job.message;
    setText(q(root, '.fsh-cad-detail'), detail);

    const result = q(root, '.fsh-cad-result');
    let text = '';
    if (job.state === 'done') text = job.message || t('The CAD worker is installed.');
    else if (job.state === 'failed') text = t('The download failed: {reason}', { reason: job.message || t('no reason was given') });
    else if (job.state === 'cancelled') text = t('The download was cancelled. Nothing was installed.');
    setClass(result, 'is-error', job.state === 'failed');
    setClass(result, 'is-ok', job.state === 'done');
    setText(result, text);
  };

  const off = worker.onChange(paint);
  host.appendChild(root);
  paint();
  void worker.refresh();
  return off;
}
