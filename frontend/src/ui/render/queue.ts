import { el, patchList, q, setAttr, setClass, setDisabled, setHidden, setStyleVar, setText, setTitle, swapMedia } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { isActive, isFinished, jobs, type Job, type JobState } from './jobs';
import { createSequence, decorateJob, sequenceRows, updateSequence, type QueueRow } from '../movie/rows';

const STATE_TEXT: Record<JobState, string> = {
  queued: 'Waiting',
  running: 'In progress',
  writing: 'Writing files',
  done: 'Finished',
  failed: 'Failed',
  cancelled: 'Cancelled',
};

export function clock(seconds: number): string {
  const s = Math.max(0, Math.round(seconds));
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60;
  return h ? `${h}:${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}` : `${m}:${String(r).padStart(2, '0')}`;
}

const base = (p: string): string => p.slice(Math.max(p.lastIndexOf('/'), p.lastIndexOf('\\')) + 1);
const fmt = new Intl.NumberFormat();

function detail(j: Job): string {
  const size = `${j.width} × ${j.height}`;
  const kind = j.format.toUpperCase();
  switch (j.state) {
    case 'running': return t('{done} of {total} samples, {size}', { done: fmt.format(j.samplesDone), total: fmt.format(j.samples), size });
    case 'writing': return t('Writing {format} files', { format: kind });
    case 'done': return j.files.length === 1 ? base(j.files[0].path) : t('{n} files in {format}', { n: j.files.length, format: kind });
    case 'failed': return j.error || t('no reason was given');
    case 'cancelled': return t('{size}, {samples} samples, {format}', { size, samples: fmt.format(j.samples), format: kind });
    default: return t('{size}, {samples} samples, {format}', { size, samples: fmt.format(j.samples), format: kind });
  }
}

function timeText(j: Job): string {
  if (j.state === 'running' || j.state === 'writing') return j.eta !== null ? t('{spent}, about {left} left', { spent: clock(j.seconds), left: clock(j.eta) }) : clock(j.seconds);
  if (j.state === 'done' || ((j.state === 'failed' || j.state === 'cancelled') && j.seconds > 0)) return clock(j.seconds);
  return '';
}

function beauty(j: Job): string {
  if (j.state !== 'done') return '';
  return (j.files.find((f) => f.pass === 'beauty') ?? j.files[0])?.path ?? '';
}

export interface QueueHooks { openFolder: (folder: string) => void }

export function mountQueue(host: HTMLElement, hooks: QueueHooks): { paint: () => void } {
  const root = el(`<div class="fsh-render-queue">
<div class="fsh-render-qbar">
<p class="fsh-render-qsum" role="status"></p>
<button type="button" class="fsh-btn is-sm fsh-render-qpause"><span class="fsh-render-stack"><span data-v="pause">Pause the Queue</span><span data-v="resume">Resume the Queue</span></span></button>
<button type="button" class="fsh-btn is-sm fsh-render-qclear">Clear Finished</button>
</div>
<p class="fsh-render-qerr" role="alert" data-no-i18n></p>
<div class="fsh-render-qscroll">
<ol class="fsh-render-jobs" aria-label="Render Queue"></ol>
<div class="fsh-render-qempty"><span class="fsh-render-qempty-icon">${icon('render', 28)}</span><p>Nothing in the queue yet. Renders you add from Output Settings wait here and run one at a time.</p></div>
</div>
</div>`);
  const list = q<HTMLOListElement>(root, '.fsh-render-jobs');
  const empty = q(root, '.fsh-render-qempty');
  const pauseBtn = q<HTMLButtonElement>(root, '.fsh-render-qpause');
  const clearBtn = q<HTMLButtonElement>(root, '.fsh-render-qclear');
  pauseBtn.addEventListener('click', () => void jobs.pause(!jobs.list.paused).catch(() => undefined));
  clearBtn.addEventListener('click', () => void jobs.clear().catch(() => undefined));
  host.appendChild(root);

  list.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-a]');
    const row = b?.closest<HTMLElement>('.fsh-render-job');
    if (!b || !row || b.disabled) return;
    const id = Number(row.dataset.key);
    const job = jobs.list.jobs.find((j) => j.id === id);
    if (!job) return;
    const at = jobs.list.jobs.indexOf(job);
    const act = b.dataset.a;
    const done = (p: Promise<unknown>): void => { void p.catch(() => undefined); };
    if (act === 'up') done(jobs.move(id, at - 1));
    else if (act === 'down') done(jobs.move(id, at + 1));
    else if (act === 'cancel') done(jobs.cancel(id));
    else if (act === 'remove') done(jobs.remove(id));
    else if (act === 'folder') hooks.openFolder(job.folder);
  });

  const thumbFor = new WeakMap<HTMLElement, string>();
  const create = (): HTMLElement => el(`<li class="fsh-render-job">
<div class="fsh-render-thumb"><span class="fsh-render-thumb-ph">${icon('image', 18)}</span><img alt="" decoding="async"></div>
<div class="fsh-render-job-main">
<div class="fsh-render-job-top"><span class="fsh-render-job-name" data-no-i18n></span><span class="fsh-render-job-state"></span></div>
<div class="fsh-render-job-bar"><span class="fsh-render-job-fill"></span></div>
<div class="fsh-render-job-meta"><span class="fsh-render-job-detail" data-no-i18n></span><span class="fsh-render-job-time fsh-tabular" data-no-i18n></span></div>
</div>
<div class="fsh-render-job-actions">
<button type="button" class="fsh-icon-btn" data-a="up" aria-label="Move up" title="Move up">${icon('chevronUp', 16)}</button>
<button type="button" class="fsh-icon-btn" data-a="down" aria-label="Move down" title="Move down">${icon('chevronDown', 16)}</button>
<button type="button" class="fsh-icon-btn" data-a="cancel" aria-label="Cancel this render" title="Cancel this render">${icon('stop', 16)}</button>
<button type="button" class="fsh-icon-btn" data-a="remove" aria-label="Remove from the queue" title="Remove from the queue">${icon('trash', 16)}</button>
<button type="button" class="fsh-icon-btn" data-a="folder" aria-label="Open the output folder" title="Open the output folder">${icon('folder', 16)}</button>
</div>
</li>`);

  const update = (row: HTMLElement, j: Job): void => {
    const queued = jobs.list.jobs.filter((x) => x.state === 'queued');
    const qi = queued.findIndex((x) => x.id === j.id);
    setAttr(row, 'data-state', j.state);
    setClass(row, 'is-cancelling', j.cancelling);
    const name = j.label || `${j.title || t('Untitled')}, ${j.camera}`;
    const nameNode = q(row, '.fsh-render-job-name');
    setText(nameNode, name);
    setTitle(nameNode, j.folder ? `${name}\n${j.folder}` : name);
    setText(q(row, '.fsh-render-job-state'), j.cancelling && isActive(j) ? t('Cancelling...') : t(STATE_TEXT[j.state]));
    setStyleVar(row, '--fsh-render-p', String(j.state === 'done' ? 1 : j.progress));
    const det = detail(j);
    const detNode = q(row, '.fsh-render-job-detail');
    setText(detNode, det);
    setTitle(detNode, [det, j.note, ...j.warnings].filter(Boolean).join('\n'));
    setText(q(row, '.fsh-render-job-time'), timeText(j));
    setDisabled(q<HTMLButtonElement>(row, '[data-a="up"]'), qi <= 0);
    setDisabled(q<HTMLButtonElement>(row, '[data-a="down"]'), qi < 0 || qi >= queued.length - 1);
    setDisabled(q<HTMLButtonElement>(row, '[data-a="cancel"]'), !isActive(j) || j.cancelling);
    setDisabled(q<HTMLButtonElement>(row, '[data-a="remove"]'), j.cancelling);
    setDisabled(q<HTMLButtonElement>(row, '[data-a="folder"]'), !j.folder || !jobs.available);
    const path = beauty(j);
    if (thumbFor.get(row) !== path) {
      thumbFor.set(row, path);
      const img = q<HTMLImageElement>(row, 'img');
      if (!path) setClass(row, 'has-thumb', false);
      else void jobs.thumbnail(path).then((url) => {
        if (!url || thumbFor.get(row) !== path) return;
        return swapMedia(img, url).then(() => setClass(row, 'has-thumb', true));
      }).catch(() => undefined);
    }
  };

  const paint = (): void => {
    const l = jobs.list;
    const paintRow = (node: HTMLElement, r: QueueRow): void => {
      if (r.kind === 'seq') updateSequence(node, r.seq);
      else { update(node, r.movie ? { ...r.job, files: [] } : r.job); decorateJob(node, r); }
    };
    patchList(list, sequenceRows(l.jobs), {
      key: (r) => r.key,
      create: (r) => { const node = r.kind === 'seq' ? createSequence({ repaint: () => paint(), openFolder: hooks.openFolder }) : create(); paintRow(node, r); return node; },
      update: paintRow,
    });
    setHidden(empty, l.jobs.length > 0);
    const waiting = l.jobs.filter((j) => j.state === 'queued').length;
    const running = l.jobs.filter((j) => j.state === 'running' || j.state === 'writing').length;
    const finished = l.jobs.filter(isFinished).length;
    let sum: string;
    if (!jobs.available) sum = t('This engine has no render queue.');
    else if (!l.jobs.length) sum = t('The queue is empty.');
    else sum = t('{running} rendering, {waiting} waiting, {finished} finished', { running, waiting, finished });
    if (l.paused) sum = `${sum} ${t('The queue is paused.')}`;
    setText(q(root, '.fsh-render-qsum'), sum);
    setAttr(pauseBtn, 'data-paused', l.paused ? 'true' : 'false');
    setAttr(pauseBtn, 'aria-pressed', l.paused ? 'true' : 'false');
    setDisabled(pauseBtn, !jobs.available);
    setDisabled(clearBtn, !jobs.available || finished === 0);
    setText(q(root, '.fsh-render-qerr'), jobs.error);
  };
  paint();
  jobs.onChange(paint);
  return { paint };
}
