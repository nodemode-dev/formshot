import { el, q, setAttr, setClass, setDisabled, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { Check, Segmented, nextId, section } from './fields';
import { bytesText, oidn, stageText } from './oidn';
import { store, type DenoiserName, type QualityName } from './store';

export function mountDenoise(host: HTMLElement): () => void {
  const sec = section('Denoising', 'fsh-render-denoise');
  const on = new Check('Denoise the final picture', (v) => void store.set({ denoise: v }));
  const which = new Segmented<DenoiserName>('Denoiser', [['own', 'FormShot denoiser'], ['oidn', 'Open Image Denoise', true]], (v) => void store.set({ denoiser: v }));
  const quality = new Segmented<QualityName>('Final quality', [['fast', 'Fast'], ['balanced', 'Balanced'], ['high', 'High']], (v) => void store.set({ quality: v }));
  const sid = nextId('strength');
  const strength = el(`<div class="fsh-render-row"><label class="fsh-render-label" for="${sid}">Denoise strength</label><div class="fsh-render-range"><input id="${sid}" type="range" min="0" max="100" step="1"><span class="fsh-render-range-val fsh-tabular" data-no-i18n></span></div></div>`);
  const range = q<HTMLInputElement>(strength, 'input');
  const rangeVal = q(strength, '.fsh-render-range-val');
  range.addEventListener('input', () => setText(rangeVal, `${range.value}%`));
  range.addEventListener('change', () => void store.set({ strength: Number(range.value) / 100 }));

  const lib = el(`<div class="fsh-render-oidn">
<div class="fsh-render-oidn-state"><span class="fsh-render-dot"></span><span class="fsh-render-oidn-text" data-no-i18n></span></div>
<p class="fsh-render-oidn-reason" data-no-i18n></p>
<div class="fsh-render-oidn-actions">
<button type="button" class="fsh-btn fsh-render-oidn-get">${icon('import', 14)}<span>Download Open Image Denoise</span></button>
<button type="button" class="fsh-icon-btn fsh-render-oidn-refresh" aria-label="Read the status again" title="Read the status again">${icon('refresh', 16)}</button>
</div>
<div class="fsh-render-progress" aria-live="polite"><span class="fsh-render-stage" data-no-i18n></span><span class="fsh-render-bar"><span class="fsh-render-fill"></span></span><span class="fsh-render-pct fsh-tabular" data-no-i18n></span></div>
</div>`);
  const getBtn = q<HTMLButtonElement>(lib, '.fsh-render-oidn-get');
  const refreshBtn = q<HTMLButtonElement>(lib, '.fsh-render-oidn-refresh');
  const progress = q(lib, '.fsh-render-progress');
  getBtn.addEventListener('click', () => void oidn.start());
  refreshBtn.addEventListener('click', () => void oidn.refresh());

  sec.append(on.el, which.el, lib, quality.el, strength);
  host.appendChild(sec);

  const paint = (): void => {
    const v = store.values;
    const can = store.has('render.set_settings');
    on.set(v.denoise);
    on.disable(!can);
    which.set(v.denoiser);
    quality.set(v.quality);
    if (document.activeElement !== range) {
      const pct = String(Math.round(v.strength * 100));
      if (range.value !== pct) range.value = pct;
      setText(rangeVal, `${pct}%`);
    }
    const off = !can || !v.denoise;
    which.disable(off);
    quality.disable(off);
    setDisabled(range, off);
    setAttr(sec, 'data-off', v.denoise ? null : 'true');

    const e = oidn.engine, p = oidn.published, job = oidn.fetch;
    const running = job.state === 'running';
    let text: string, state: string;
    if (!oidn.read) { text = t('Reading...'); state = 'unknown'; }
    else if (oidn.error) { text = t('Unknown'); state = 'unknown'; }
    else if (e?.found) { text = t('Open Image Denoise {version} is installed.', { version: (e.version ?? e.tag ?? '').replace(/^oidn-/, '') }); state = 'ok'; }
    else if (p && !p.available) { text = t('Open Image Denoise is not available on this computer.'); state = 'off'; }
    else { text = t('Open Image Denoise is not installed.'); state = 'off'; }
    setText(q(lib, '.fsh-render-oidn-text'), text);
    setAttr(q(lib, '.fsh-render-dot'), 'data-state', state);
    let reason = '';
    if (oidn.error) reason = t('The status could not be read: {reason}', { reason: oidn.error });
    else if (job.state === 'failed') reason = t('The download failed: {reason}', { reason: job.message || t('no reason was given') });
    else if (job.state === 'done' && e?.found) reason = job.message;
    else if (p && !p.available) reason = p.reason ?? '';
    else if (!e?.found && p?.available) reason = t('About {size} to download once. Until then the FormShot denoiser runs instead.', { size: bytesText(p.archive_bytes) || '?' });
    else if (e?.found && v.denoiser === 'oidn') reason = e.device ? t('Runs on the {device} device.', { device: e.device }) : '';
    setText(q(lib, '.fsh-render-oidn-reason'), reason);
    setClass(lib, 'is-installed', e?.found === true);
    setAttr(lib, 'data-denoiser', v.denoiser);
    setDisabled(getBtn, running || !oidn.read || e?.found === true || p?.available === false);
    setTitle(getBtn, p?.available === false ? p.reason ?? '' : '');
    setAttr(getBtn, 'aria-busy', running ? 'true' : null);
    setDisabled(refreshBtn, running);
    setClass(progress, 'is-on', running);
    setText(q(progress, '.fsh-render-stage'), running ? stageText(job.stage) : '');
    setStyleVar(progress, '--fsh-render-fraction', String(running ? job.fraction : 0));
    setText(q(progress, '.fsh-render-pct'), running ? `${Math.round(job.fraction * 100)}%` : '');
  };
  paint();
  const offStore = store.onChange(paint);
  const offOidn = oidn.onChange(paint);
  void oidn.refresh();
  return () => { offStore(); offOidn(); };
}
