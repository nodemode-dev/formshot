import { el, q, setAttr, setClass, setDisabled, setStyleVar, setText, setTitle, swapMedia } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { isActive, jobs, type Job } from '../render/jobs';

export interface Sequence { key: string; label: string; frames: Job[]; movie: Job | null; open: boolean }

export type QueueRow =
  | { kind: 'job'; key: string; job: Job; inSeq: boolean; movie: boolean }
  | { kind: 'seq'; key: string; seq: Sequence };

const FRAME = /^(.*) frame (\d+)$/;
const MOVIE = /^(.*) movie$/;

const known = new Map<number, number>();
const opened = new Set<string>();

export function rememberSequence(frames: number[], movieId: number | null): void {
  if (!frames.length) return;
  const head = frames[0];
  for (const id of frames) known.set(id, head);
  if (movieId !== null) known.set(movieId, head);
}

export const isMovieJob = (j: Job): boolean => j.drew === 'ffmpeg' || (j.passes.length === 1 && j.passes[0] === 'movie');

function prefixOf(j: Job): string | null {
  const m = FRAME.exec(j.label);
  return m ? m[1] : null;
}

export function sequenceRows(list: readonly Job[]): QueueRow[] {
  const groups: Array<{ head: number; label: string; frames: Job[]; movie: Job | null }> = [];
  const byHead = new Map<number, (typeof groups)[number]>();
  let last: (typeof groups)[number] | null = null;
  let lastFrame = -1;
  const owner = new Map<number, (typeof groups)[number]>();
  for (const j of list) {
    const explicit = known.get(j.id);
    if (explicit !== undefined) {
      let g = byHead.get(explicit);
      if (!g) { g = { head: explicit, label: prefixOf(j) ?? MOVIE.exec(j.label)?.[1] ?? j.label, frames: [], movie: null }; byHead.set(explicit, g); groups.push(g); }
      if (isMovieJob(j)) g.movie = j; else g.frames.push(j);
      owner.set(j.id, g);
      last = null;
      continue;
    }
    const prefix = prefixOf(j);
    const n = prefix !== null ? Number(FRAME.exec(j.label)?.[2]) : -1;
    if (prefix !== null && !isMovieJob(j)) {
      if (last && last.label === prefix && last.frames[0].folder === j.folder && n > lastFrame && !last.movie) last.frames.push(j);
      else { last = { head: j.id, label: prefix, frames: [j], movie: null }; groups.push(last); }
      lastFrame = n;
      owner.set(j.id, last);
      continue;
    }
    if (isMovieJob(j) && last && MOVIE.exec(j.label)?.[1] === last.label && !last.movie) {
      last.movie = j;
      owner.set(j.id, last);
      last = null;
      continue;
    }
    last = null;
  }
  const rows: QueueRow[] = [];
  const emitted = new Set<(typeof groups)[number]>();
  for (const j of list) {
    const g = owner.get(j.id);
    if (!g || g.frames.length < 2) {
      rows.push({ kind: 'job', key: String(j.id), job: j, inSeq: false, movie: isMovieJob(j) });
      continue;
    }
    if (emitted.has(g)) continue;
    emitted.add(g);
    const key = `seq:${g.head}`;
    const open = opened.has(key);
    rows.push({ kind: 'seq', key, seq: { key, label: g.label, frames: g.frames, movie: g.movie, open } });
    if (open) for (const f of g.frames) rows.push({ kind: 'job', key: String(f.id), job: f, inSeq: true, movie: false });
    if (g.movie) rows.push({ kind: 'job', key: String(g.movie.id), job: g.movie, inSeq: false, movie: true });
  }
  return rows;
}

const base = (p: string): string => p.slice(Math.max(p.lastIndexOf('/'), p.lastIndexOf('\\')) + 1);

function clock(seconds: number): string {
  const s = Math.max(0, Math.round(seconds));
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60;
  return h ? `${h}:${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}` : `${m}:${String(r).padStart(2, '0')}`;
}

const frameNo = (j: Job): string => FRAME.exec(j.label)?.[2] ?? '';

export interface SequenceHooks { repaint: () => void; openFolder: (folder: string) => void }

export function createSequence(hooks: SequenceHooks): HTMLElement {
  const row = el(`<li class="fsh-render-job fsh-movie-seq-row">
<div class="fsh-render-thumb"><span class="fsh-render-thumb-ph">${FILM}</span><img alt="" decoding="async"></div>
<div class="fsh-render-job-main">
<div class="fsh-render-job-top"><span class="fsh-render-job-name" data-no-i18n></span><span class="fsh-render-job-state" data-no-i18n></span></div>
<div class="fsh-render-job-bar"><span class="fsh-render-job-fill"></span></div>
<div class="fsh-render-job-meta"><span class="fsh-render-job-detail" data-no-i18n></span><span class="fsh-render-job-time fsh-tabular" data-no-i18n></span></div>
</div>
<div class="fsh-render-job-actions">
<button type="button" class="fsh-icon-btn fsh-movie-seq-toggle" data-s="toggle"><span class="fsh-movie-seq-chev">${icon('chevronDown', 16)}</span></button>
<button type="button" class="fsh-icon-btn" data-s="cancel" aria-label="Cancel the frames still to render" title="Cancel the frames still to render">${icon('stop', 16)}</button>
<button type="button" class="fsh-icon-btn" data-s="remove" aria-label="Remove the sequence from the queue" title="Remove the sequence from the queue">${icon('trash', 16)}</button>
<button type="button" class="fsh-icon-btn" data-s="folder" aria-label="Open the output folder" title="Open the output folder">${icon('folder', 16)}</button>
</div>
</li>`);
  row.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-s]');
    if (!b || b.disabled) return;
    e.stopPropagation();
    const seq = current.get(row);
    if (!seq) return;
    const all = [...seq.frames, ...(seq.movie ? [seq.movie] : [])];
    const quiet = (p: Promise<unknown>): Promise<unknown> => p.catch(() => undefined);
    if (b.dataset.s === 'toggle') {
      if (opened.has(seq.key)) opened.delete(seq.key); else opened.add(seq.key);
      hooks.repaint();
    } else if (b.dataset.s === 'cancel') {
      void (async () => { for (const j of [...all].reverse()) if (isActive(j) && !j.cancelling) await quiet(jobs.cancel(j.id)); })();
    } else if (b.dataset.s === 'remove') {
      void (async () => { for (const j of [...all].reverse()) await quiet(jobs.remove(j.id)); })();
    } else if (b.dataset.s === 'folder') {
      hooks.openFolder(seq.frames[0].folder);
    }
  });
  return row;
}

const current = new WeakMap<HTMLElement, Sequence>();
const thumbs = new WeakMap<HTMLElement, string>();

export function updateSequence(row: HTMLElement, seq: Sequence): void {
  current.set(row, seq);
  const f = seq.frames;
  const n = f.length;
  const done = f.filter((j) => j.state === 'done').length;
  const failed = f.filter((j) => j.state === 'failed').length;
  const cancelled = f.filter((j) => j.state === 'cancelled').length;
  const run = f.find((j) => j.state === 'running' || j.state === 'writing');
  const waiting = f.filter((j) => j.state === 'queued').length;
  let state: string;
  if (run) state = 'running';
  else if (waiting && done + failed + cancelled === 0) state = 'queued';
  else if (waiting) state = 'running';
  else if (failed) state = 'failed';
  else if (cancelled === n) state = 'cancelled';
  else state = done === n ? 'done' : 'cancelled';
  setAttr(row, 'data-state', state);
  setClass(row, 'is-open', seq.open);
  const firstNo = Number(frameNo(f[0])), lastNo = Number(frameNo(f[n - 1]));
  const name = `${seq.label}: ${t('frames {first} to {last}', { first: firstNo, last: lastNo })}`;
  const nameNode = q(row, '.fsh-render-job-name');
  setText(nameNode, name);
  setTitle(nameNode, `${name}\n${f[0].folder}`);
  const STATE: Record<string, string> = { queued: 'Waiting', running: 'In progress', done: 'Finished', failed: 'Failed', cancelled: 'Cancelled' };
  setText(q(row, '.fsh-render-job-state'), t(STATE[state]));
  const progress = (done + (run ? run.progress : 0)) / Math.max(1, n);
  setStyleVar(row, '--fsh-render-p', String(Math.min(1, progress)));
  let det = t('{done} of {n} frames rendered', { done, n });
  if (run) det = `${det}, ${t('frame {frame} at {pct}%', { frame: Number(frameNo(run)), pct: Math.round(run.progress * 100) })}`;
  if (failed) det = `${det}, ${t('{n} failed', { n: failed })}`;
  if (cancelled) det = `${det}, ${t('{n} cancelled', { n: cancelled })}`;
  const detNode = q(row, '.fsh-render-job-detail');
  setText(detNode, det);
  setTitle(detNode, det);
  const spent = f.reduce((s, j) => s + j.seconds, 0);
  const each = done ? f.filter((j) => j.state === 'done').reduce((s, j) => s + j.seconds, 0) / done : 0;
  const left = (run?.eta ?? 0) + each * waiting;
  setText(q(row, '.fsh-render-job-time'), state === 'running' && each > 0 ? t('{spent}, about {left} left', { spent: clock(spent), left: clock(left) }) : spent > 0 ? clock(spent) : '');
  const toggle = q<HTMLButtonElement>(row, '[data-s="toggle"]');
  const tip = seq.open ? t('Hide the frames') : t('Show the {n} frames', { n });
  setTitle(toggle, tip);
  setAttr(toggle, 'aria-label', tip);
  setAttr(toggle, 'aria-expanded', seq.open ? 'true' : 'false');
  const active = [...f, ...(seq.movie ? [seq.movie] : [])].some((j) => isActive(j) && !j.cancelling);
  setDisabled(q<HTMLButtonElement>(row, '[data-s="cancel"]'), !active);
  setDisabled(q<HTMLButtonElement>(row, '[data-s="folder"]'), !f[0].folder || !jobs.available);
  const latest = [...f].reverse().find((j) => j.state === 'done' && j.files.length);
  const path = latest ? (latest.files.find((x) => x.pass === 'beauty') ?? latest.files[0]).path : '';
  const encoded = seq.movie?.state === 'done' || seq.movie?.state === 'running';
  if (thumbs.get(row) !== path && !(encoded && thumbs.has(row))) {
    thumbs.set(row, path);
    const img = q<HTMLImageElement>(row, 'img');
    if (!path) setClass(row, 'has-thumb', false);
    else void jobs.thumbnail(path).then((url) => {
      if (!url || thumbs.get(row) !== path) return;
      return swapMedia(img, url).then(() => setClass(row, 'has-thumb', true));
    }).catch(() => undefined);
  }
}

export function decorateJob(row: HTMLElement, r: Extract<QueueRow, { kind: 'job' }>): void {
  setClass(row, 'is-in-seq', r.inSeq);
  setClass(row, 'fsh-movie-row', r.movie);
  if (!r.movie) return;
  const j = r.job;
  const ph = q(row, '.fsh-render-thumb-ph');
  if (ph.dataset.film !== '1') { ph.dataset.film = '1'; ph.innerHTML = FILM; }
  const file = j.files.find((x) => x.pass === 'movie') ?? j.files[0];
  const kind = (file ? file.path.slice(file.path.lastIndexOf('.') + 1) : '').toUpperCase();
  let det: string;
  const encoder = /\(([\w-]+)\) in \w+,/.exec(j.note)?.[1] ?? '';
  if (j.state === 'done' && file) det = encoder ? t('{file}, encoded with {encoder}', { file: base(file.path), encoder }) : base(file.path);
  else if (j.state === 'running' || j.state === 'writing') det = encoder ? t('Encoding with {encoder}: {pct}%', { encoder, pct: Math.round(j.progress * 100) }) : t('Encoding: {pct}%', { pct: Math.round(j.progress * 100) });
  else if (j.state === 'failed') det = j.error || t('no reason was given');
  else if (j.state === 'cancelled') det = t('Not encoded: a frame was cancelled or the movie was.');
  else det = t('Encodes the frames with ffmpeg when they are done');
  if (kind && j.state === 'done') det = `${kind}: ${det}`;
  let detNode = row.querySelector<HTMLElement>('.fsh-movie-detail');
  if (!detNode) {
    detNode = el('<span class="fsh-movie-detail" data-no-i18n></span>');
    q(row, '.fsh-render-job-detail').after(detNode);
  }
  setText(detNode, det);
  setTitle(detNode, [det, file?.path ?? '', j.note].filter(Boolean).join('\n'));
  const folderBtn = q<HTMLButtonElement>(row, '[data-a="folder"]');
  const tip = t('Show the movie in its folder');
  setTitle(folderBtn, tip);
  setAttr(folderBtn, 'aria-label', tip);
}

const FILM = '<span class="fsh-icon" style="width:18px;height:18px" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3.5" y="5" width="17" height="14" rx="2"/><path d="M7.5 5v14M16.5 5v14M3.5 9.5h4M3.5 14.5h4M16.5 9.5h4M16.5 14.5h4"/></svg></span>';
