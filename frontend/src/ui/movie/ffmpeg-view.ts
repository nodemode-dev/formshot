import { el, q, setAttr, setClass, setDisabled, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { bytesText, stageText } from '../render/oidn';
import { ffmpeg } from './ffmpeg';

const SOURCES: Record<string, string> = {
  env: 'set by FORMSHOT_FFMPEG',
  FORMSHOT_FFMPEG: 'set by FORMSHOT_FFMPEG',
  family: 'the Form family\'s shared install',
  PATH: 'found on the PATH',
};

export function mountFfmpeg(host: HTMLElement): () => void {
  const box = el(`<div class="fsh-movie-ff">
<div class="fsh-movie-ff-state"><span class="fsh-render-dot"></span><span class="fsh-movie-ff-text" data-no-i18n></span></div>
<div class="fsh-movie-ff-actions">
<button type="button" class="fsh-btn fsh-movie-ff-get">${icon('import', 14)}<span>Download ffmpeg</span></button>
<button type="button" class="fsh-icon-btn fsh-movie-ff-refresh" aria-label="Look for ffmpeg again" title="Look for ffmpeg again">${icon('refresh', 16)}</button>
</div>
<p class="fsh-movie-ff-where fsh-selectable" data-no-i18n></p>
<p class="fsh-movie-ff-enc fsh-tabular" data-no-i18n></p>
<p class="fsh-movie-ff-licence" data-no-i18n></p>
<div class="fsh-render-progress" aria-live="polite"><span class="fsh-render-stage" data-no-i18n></span><span class="fsh-render-bar"><span class="fsh-render-fill"></span></span><span class="fsh-render-pct fsh-tabular" data-no-i18n></span></div>
</div>`);
  const getBtn = q<HTMLButtonElement>(box, '.fsh-movie-ff-get');
  const refreshBtn = q<HTMLButtonElement>(box, '.fsh-movie-ff-refresh');
  const progress = q(box, '.fsh-render-progress');
  getBtn.addEventListener('click', () => void ffmpeg.start());
  refreshBtn.addEventListener('click', () => void ffmpeg.refresh());
  host.appendChild(box);

  const paint = (): void => {
    const e = ffmpeg.engine, p = ffmpeg.published, job = ffmpeg.fetch;
    const running = job.state === 'running';
    let text: string, state: string;
    if (!ffmpeg.read) { text = t('Reading...'); state = 'unknown'; }
    else if (ffmpeg.error) { text = t('Unknown'); state = 'unknown'; }
    else if (e?.found) { text = t('ffmpeg {version} is ready for movies.', { version: e.version || e.release || '' }); state = 'ok'; }
    else { text = t('ffmpeg was not found on this computer.'); state = 'off'; }
    setText(q(box, '.fsh-movie-ff-text'), text);
    setAttr(q(box, '.fsh-render-dot'), 'data-state', state);
    setClass(box, 'is-found', e?.found === true);

    let where = '';
    if (ffmpeg.error) where = t('The status could not be read: {reason}', { reason: ffmpeg.error });
    else if (e?.found) where = `${e.path} (${t(SOURCES[e.source] ?? e.source)})`;
    else if (job.state === 'failed') where = t('The download failed: {reason}', { reason: job.message || t('no reason was given') });
    else if (e && !e.found) where = p?.available === false ? p.reason : t('About {size} to download once, into the folder every Form app shares. Nothing is downloaded until you ask.', { size: bytesText(p?.bytes) || '?' });
    setText(q(box, '.fsh-movie-ff-where'), where);
    setTitle(q(box, '.fsh-movie-ff-where'), where);

    const enc = e?.found ? t('Encoders: {list}', { list: e.encoders.join(', ') || t('none') }) : '';
    setText(q(box, '.fsh-movie-ff-enc'), enc);

    let licence = '';
    if (e?.found && e.gpl) licence = t('This ffmpeg is a GPL build that you installed; FormShot only runs it as a separate program.');
    else if (e?.found && e.source === 'family') licence = t('The Form family\'s ffmpeg is LGPL-2.1-or-later, a separate program FormShot runs and never links; its source is published with the release.');
    else if (e && !e.found) licence = t('The Form family\'s ffmpeg {version} is LGPL-2.1-or-later and has no libx264: MP4 uses a hardware H.264 encoder or MPEG-4 Part 2. It stays a separate program that FormShot runs, never part of FormShot, and its source ({url}) is published with the release.', { version: p?.ffmpeg || '', url: p?.sourceUrl || '' });
    setText(q(box, '.fsh-movie-ff-licence'), licence);
    setTitle(q(box, '.fsh-movie-ff-licence'), licence);

    setDisabled(getBtn, running || !ffmpeg.read || e?.found !== false || p?.available === false);
    setAttr(getBtn, 'aria-busy', running ? 'true' : null);
    setDisabled(refreshBtn, running);
    setClass(progress, 'is-on', running);
    setText(q(progress, '.fsh-render-stage'), running ? stageText(job.stage) : '');
    setStyleVar(progress, '--fsh-render-fraction', String(running ? job.fraction : 0));
    setText(q(progress, '.fsh-render-pct'), running ? `${Math.round(job.fraction * 100)}%` : '');
  };
  paint();
  return ffmpeg.onChange(paint);
}
