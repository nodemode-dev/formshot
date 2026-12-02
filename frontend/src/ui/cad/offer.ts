import { el, q, setAttr, setClass, setDisabled, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { defaultQuality, isPreset, qualityName, toEngine, valuesText } from './quality';
import { bytesText, stageText, worker } from './service';

export const CUSTOM_OPTION = 'custom';

function applyDefault(select: HTMLSelectElement): void {
  const qv = defaultQuality();
  if (isPreset(qv)) {
    if (Array.from(select.options).some((o) => o.value === qv)) select.value = qv;
    return;
  }
  const opt = document.createElement('option');
  opt.value = CUSTOM_OPTION;
  opt.textContent = qualityName(qv);
  opt.dataset.quality = JSON.stringify(toEngine(qv));
  opt.title = valuesText(qv);
  opt.setAttribute('data-no-i18n', '');
  select.appendChild(opt);
  select.value = CUSTOM_OPTION;
}

export function attachSheet(select: HTMLSelectElement, row: HTMLElement): void {
  applyDefault(select);
  const offer = el(`<div class="fsh-cad-offer" aria-live="polite">
<span class="fsh-cad-offer-icon">${icon('warning', 14)}</span>
<span class="fsh-cad-offer-text" data-no-i18n></span>
<button type="button" class="fsh-btn is-sm fsh-cad-offer-btn"></button>
<span class="fsh-cad-offer-bar"><span class="fsh-cad-fill"></span></span>
</div>`);
  const btn = q<HTMLButtonElement>(offer, 'button');
  btn.addEventListener('click', () => void worker.start());
  row.after(offer);
  let started = false;
  let asked = false;

  const paint = (): void => {
    if (!row.isConnected) { off(); observer.disconnect(); return; }
    const cad = !row.classList.contains('is-off');
    const job = worker.fetch;
    const running = job.state === 'running';
    if (running) started = true;
    if (cad && !worker.status && !asked) { asked = true; void worker.refresh(); }
    const have = worker.installed || (started && job.state === 'done');
    const missing = worker.status !== null && !have;
    const show = cad && (missing || running || (started && job.state !== 'idle'));
    setClass(offer, 'is-on', show);
    setClass(offer, 'is-running', running);
    setClass(offer, 'is-ok', !running && have);
    setClass(offer, 'is-error', !running && job.state === 'failed');
    let text = '', label = '', title = '';
    if (running) {
      text = t('Downloading the CAD worker: {stage}, {pct}%', { stage: stageText(job.stage), pct: Math.round(job.fraction * 100) });
      label = t('Downloading');
    } else if (have) {
      text = t('The CAD worker is installed. You can import this file now.');
    } else if (job.state === 'failed' && started) {
      text = t('The download failed: {reason}', { reason: job.message || t('no reason was given') });
      label = t('Try Again');
    } else {
      const p = worker.status?.published;
      text = p && !p.available
        ? t('STEP and IGES files need the CAD worker, and none is published for this computer.')
        : t('STEP and IGES files need the CAD worker, which is not installed yet.');
      label = t('Download');
      title = p?.available ? t('{tag}, {size} unpacked, checked file by file', { tag: p.tag, size: bytesText(p.bytes ?? 0) }) : p?.reason ?? '';
    }
    setText(q(offer, '.fsh-cad-offer-text'), text);
    setText(btn, label);
    setAttr(btn, 'data-hidden', label ? null : 'true');
    setTitle(btn, title);
    setDisabled(btn, running || worker.status?.published.available === false);
    setStyleVar(offer, '--fsh-cad-fraction', String(running ? job.fraction : 0));
  };

  const off = worker.onChange(paint);
  const observer = new MutationObserver(paint);
  observer.observe(row, { attributes: true, attributeFilter: ['class'] });
  paint();
}
