import { el, q,setAttr, setClass, setDisabled, setHidden, setText, setTitle, setValue } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { mountDenoise } from '../render/denoise';
import { Check, NumberField, Segmented, nextId, section } from '../render/fields';
import { nameProblem, output, previewName } from '../render/output';
import { mountPasses } from '../render/passes';
import { rendersFolder, store } from '../render/store';
import { timeline } from './anim';
import { ffmpeg } from './ffmpeg';
import { mountFfmpeg } from './ffmpeg-view';
import {
  DEFAULT_FRAME_NAME, FRAME_TOKEN, MOVIE_FORMATS, SEQ_FORMATS, extensionOf, movie, movieFrames, planOf,
  type FrameMode, type MovieFormat, type SeqFormat,
} from './settings';

export interface DialogHooks {
  openFolder: (folder: string) => void;
  submit: () => Promise<string>;
  active: (open: boolean) => void;
}

const absolute = (p: string): boolean => p.startsWith('/') || /^[a-zA-Z]:[\\/]/.test(p) || p.startsWith('\\\\');
const join = (dir: string, name: string): string => dir + (dir.includes('\\') && !dir.includes('/') ? '\\' : '/') + name;

export function frameFolder(): string { return movie.value.folder.trim() || output.value.folder.trim() || rendersFolder(store.path); }

export function cameraName(): string {
  const c = movie.value.camera;
  const hit = /^\d+$/.test(c) ? store.cameras.find((x) => String(x.index) === c) : store.cameras.find((x) => x.active);
  return hit?.name ?? 'Camera';
}

export function movieFileName(): string {
  const v = movie.value;
  const base = v.movieName.trim() || `${store.title || 'Untitled'}_${cameraName()}`;
  return `${base.replace(/[^\p{L}\p{N} \-_.()]/gu, '_')}.${v.movieFormat}`;
}

const PLAN: Record<MovieFormat | 'none', readonly [string, string]> = {
  none: ['One frame at {width} × {height}, {samples} samples, as a {format} file', '{n} frames at {width} × {height}, {samples} samples, as {format} files'],
  mp4: ['One frame at {width} × {height}, then an MP4', '{n} frames at {width} × {height}, then an MP4'],
  webm: ['One frame at {width} × {height}, then a WebM', '{n} frames at {width} × {height}, then a WebM'],
  mov: ['One frame at {width} × {height}, then a ProRes MOV', '{n} frames at {width} × {height}, then a ProRes MOV'],
  gif: ['One frame at {width} × {height}, then a GIF', '{n} frames at {width} × {height}, then a GIF'],
};

export class AnimationDialog {
  readonly scrim: HTMLElement;
  private readonly body: HTMLElement;
  private readonly status: HTMLElement;
  private readonly detail: HTMLElement;
  private readonly go: HTMLButtonElement;
  private before: Element | null = null;
  private sending = false;
  private said = '';
  private saidError = false;
  private readonly paints: Array<() => void> = [];

  constructor(private readonly hooks: DialogHooks) {
    this.scrim = el(`<div class="fsh-scrim fsh-movie-scrim" hidden><div class="fsh-dialog fsh-movie-dlg" role="dialog" aria-modal="true" aria-labelledby="fsh-movie-title">
<header class="fsh-dialog-head"><h2 class="fsh-dialog-title" id="fsh-movie-title">Render Animation</h2><button type="button" class="fsh-icon-btn fsh-dialog-x" aria-label="Close" title="Close">${icon('close', 16)}</button></header>
<div class="fsh-dialog-body fsh-movie-body"></div>
<footer class="fsh-movie-foot"><div class="fsh-movie-plan" role="status"><p class="fsh-movie-plan-main fsh-tabular" data-no-i18n></p><p class="fsh-movie-plan-more" data-no-i18n></p></div>
<button type="button" class="fsh-btn fsh-movie-cancel">Cancel</button>
<button type="button" class="fsh-btn is-primary fsh-movie-go">${icon('render', 16)}<span>Render Animation</span></button></footer>
</div></div>`);
    this.body = q(this.scrim, '.fsh-movie-body');
    this.status = q(this.scrim, '.fsh-movie-plan-main');
    this.detail = q(this.scrim, '.fsh-movie-plan-more');
    this.go = q<HTMLButtonElement>(this.scrim, '.fsh-movie-go');
    q(this.scrim, '.fsh-dialog-x').addEventListener('click', () => this.close());
    q(this.scrim, '.fsh-movie-cancel').addEventListener('click', () => this.close());
    this.go.addEventListener('click', () => void this.send());
    this.scrim.addEventListener('pointerdown', (e) => { if (e.target === this.scrim) this.close(); });
    this.scrim.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && !e.defaultPrevented) { e.stopPropagation(); this.close(); }
    });
    this.mountFrames();
    this.mountSize();
    mountPasses(this.body);
    mountDenoise(this.body);
    this.mountSequence();
    this.mountMovie();
    this.mountNames();
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.scrim);
    const paint = (): void => this.paint();
    store.onChange(paint);
    output.onChange(paint);
    movie.onChange(paint);
    timeline.onChange(paint);
    ffmpeg.onChange(paint);
    this.paint();
  }

  get isOpen(): boolean { return !this.scrim.hidden; }

  open(): void {
    if (this.isOpen) return;
    this.before = document.activeElement;
    this.said = '';
    setHidden(this.scrim, false);
    this.hooks.active(true);
    timeline.use(true);
    void ffmpeg.refresh();
    this.paint();
    q<HTMLButtonElement>(this.scrim, '.fsh-dialog-x').focus();
  }

  close(): void {
    if (!this.isOpen) return;
    setHidden(this.scrim, true);
    this.hooks.active(false);
    timeline.use(false);
    if (this.before instanceof HTMLElement && this.before.isConnected) this.before.focus();
    this.before = null;
  }

  toggle(): void { if (this.isOpen) this.close(); else this.open(); }

  private mountFrames(): void {
    const sec = section('Frames', 'fsh-movie-frames');
    const mode = new Segmented<FrameMode>('Frames to render', [['all', 'Every frame'], ['range', 'A range']], (v) => movie.set({ frames: v }));
    const first = new NumberField({ label: 'First frame', min: 1, max: 1e6, step: 1, integer: true, commit: (v) => movie.set({ first: v, last: Math.max(v, movie.value.last) }) });
    const last = new NumberField({ label: 'Last frame', min: 1, max: 1e6, step: 1, integer: true, commit: (v) => movie.set({ last: v, first: Math.min(v, movie.value.first) }) });
    const step = new NumberField({ label: 'Frame step', min: 1, max: 1000, step: 1, integer: true, commit: (v) => movie.set({ step: v }) });
    const pair = el('<div class="fsh-movie-pair"></div>');
    pair.append(first.el, last.el);
    const line = el('<p class="fsh-render-line fsh-tabular" data-no-i18n></p>');
    const warn = el('<p class="fsh-movie-warn" data-no-i18n></p>');
    sec.append(mode.el, pair, step.el, line, warn);
    this.body.appendChild(sec);
    this.paints.push(() => {
      const v = movie.value;
      const tl = timeline.value;
      const total = tl?.frames ?? 1;
      const plan = planOf(v, total);
      const can = store.has('anim.render');
      mode.set(v.frames);
      mode.disable(!can);
      first.set(v.frames === 'range' ? plan.first : 1);
      last.set(v.frames === 'range' ? plan.last : total);
      first.disable(!can || v.frames !== 'range');
      last.disable(!can || v.frames !== 'range');
      step.set(v.step);
      step.disable(!can);
      let text = '';
      if (timeline.error) text = timeline.error;
      else if (tl) {
        text = t('{count} of {total} frames: {first} to {last}, every {step}. The animation runs {seconds} s at {fps} fps.', {
          count: plan.count, total, first: plan.first, last: plan.last, step: plan.step, seconds: Number(((tl.frames - 1) / Math.max(tl.fps, 1e-6)).toFixed(2)), fps: Number(tl.fps.toFixed(3)),
        });
      }
      setText(line, text);
      let w = '';
      if (!can && store.loaded) w = t('This engine cannot render animations.');
      else if (tl && !tl.moves) w = t('Nothing moves in this animation yet, so every frame looks the same. Add a turntable or keys first.');
      setText(warn, w);
    });
  }

  private mountSize(): void {
    const sec = section('Output size and samples', 'fsh-movie-size');
    const width = new NumberField({ label: 'Width', min: 1, max: 16384, step: 1, integer: true, unit: 'px', commit: (v) => void store.set({ width: v }) });
    const height = new NumberField({ label: 'Height', min: 1, max: 16384, step: 1, integer: true, unit: 'px', commit: (v) => void store.set({ height: v }) });
    const samples = new NumberField({ label: 'Samples', min: 1, max: 1048576, step: 16, integer: true, commit: (v) => void store.set({ samples: v }) });
    const grid = el('<div class="fsh-movie-trio"></div>');
    grid.append(width.el, height.el, samples.el);
    const id = nextId('cam');
    const camRow = el(`<div class="fsh-render-row"><label class="fsh-render-label" for="${id}">Camera</label><select id="${id}" class="fsh-input fsh-render-select"><option value="active">The active camera</option></select></div>`);
    const cam = q<HTMLSelectElement>(camRow, 'select');
    cam.addEventListener('change', () => movie.set({ camera: cam.value }));
    const note = el('<p class="fsh-render-line">These are the document\'s render settings, shared with Final Render.</p>');
    sec.append(grid, camRow, note);
    this.body.appendChild(sec);
    let camKey = '';
    this.paints.push(() => {
      const v = store.values;
      width.set(v.width);
      height.set(v.height);
      samples.set(v.samples);
      const off = !store.has('render.set_settings');
      width.disable(off); height.disable(off); samples.disable(off);
      const key = store.cameras.map((c) => `${c.index}:${c.name}`).join('|');
      if (key !== camKey) {
        camKey = key;
        for (const o of [...cam.options]) if (o.value !== 'active') o.remove();
        for (const c of store.cameras) {
          const o = document.createElement('option');
          o.value = String(c.index);
          o.textContent = c.name;
          o.setAttribute('data-no-i18n', '');
          cam.appendChild(o);
        }
      }
      const want = [...cam.options].some((o) => o.value === movie.value.camera) ? movie.value.camera : 'active';
      if (cam.value !== want) cam.value = want;
    });
  }

  private mountSequence(): void {
    const sec = section('Image sequence', 'fsh-movie-seq');
    const format = new Segmented<SeqFormat>('Frame format', SEQ_FORMATS.map(([f, label]) => [f, label, true] as const), (v) => movie.set({ format: v }));
    const transparent = new Check('Transparent background', (on) => movie.set({ transparent: on }));
    const note = el('<p class="fsh-render-line fsh-movie-wrap"></p>');
    sec.append(format.el, transparent.el, note);
    this.body.appendChild(sec);
    this.paints.push(() => {
      const v = movie.value;
      format.set(v.format);
      transparent.set(v.transparent && v.format !== 'jpeg');
      transparent.disable(v.format === 'jpeg');
      let text: string;
      if (v.movie && !movieFrames(v.format)) text = t('A movie is made from PNG or JPEG frames; with this format only the frames are written.');
      else text = t('Bit depth, quality and compression follow the image file settings in Final Render.');
      setText(note, text);
    });
  }

  private mountMovie(): void {
    const sec = section('Movie', 'fsh-movie-movie');
    const on = new Check('Encode a movie after the last frame', (v) => movie.set({ movie: v }));
    const format = new Segmented<MovieFormat>('Movie format', MOVIE_FORMATS.map(([f, label]) => [f, label, true] as const), (v) => movie.set({ movieFormat: v }));
    const own = new Check('Use the animation\'s frame rate', (v) => movie.set({ ownRate: v }));
    const fps = new NumberField({ label: 'Frame rate', min: 0.01, max: 240, step: 1, digits: 3, unit: 'fps', commit: (v) => movie.set({ fps: v }) });
    const quality = new NumberField({ label: 'Movie quality', min: 1, max: 100, step: 5, integer: true, commit: (v) => movie.set({ quality: v }) });
    const keep = new Check('Keep the frame files after the movie is written', (v) => movie.set({ keepFrames: v }));
    const rate = el('<div class="fsh-movie-pair"></div>');
    rate.append(fps.el, quality.el);
    const ownRow = el('<div class="fsh-render-row is-under"><span></span></div>');
    ownRow.appendChild(own.el);
    const encoder = el('<p class="fsh-render-line fsh-tabular" data-no-i18n></p>');
    const warn = el('<p class="fsh-movie-warn" data-no-i18n></p>');
    const block = el('<div class="fsh-movie-movie-fields"></div>');
    block.append(format.el, rate, ownRow, keep.el, encoder, warn);
    sec.append(on.el, block);
    this.body.appendChild(sec);
    mountFfmpeg(sec);
    this.paints.push(() => {
      const v = movie.value;
      const usable = movieFrames(v.format);
      const tl = timeline.value;
      const off = !v.movie || !usable;
      on.set(v.movie && usable);
      on.disable(!usable);
      format.set(v.movieFormat);
      format.disable(off);
      own.set(v.ownRate);
      own.disable(off);
      fps.set(v.ownRate && tl ? Number((tl.fps / Math.max(1, movie.value.step)).toFixed(3)) : v.fps);
      fps.disable(off || v.ownRate);
      quality.set(v.quality);
      quality.disable(off);
      keep.set(v.keepFrames);
      keep.disable(off);
      setAttr(sec, 'data-off', off ? 'true' : null);
      const plan = ffmpeg.engine?.formats[v.movieFormat];
      let enc = '';
      if (!off && ffmpeg.found && plan) {
        enc = plan.hardware
          ? t('{codec} through the {encoder} hardware encoder', { codec: plan.codec, encoder: plan.encoder })
          : t('{codec} through {encoder}', { codec: plan.codec, encoder: plan.encoder });
        if (v.movieFormat === 'mov' && v.transparent) enc = t('ProRes 4444 with alpha through {encoder}', { encoder: plan.encoder });
      }
      setText(encoder, enc);
      let w = '';
      if (!off && ffmpeg.found && v.movieFormat === 'mp4' && plan?.encoder === 'mpeg4') {
        w = t('This ffmpeg has no H.264 encoder, so the MP4 will be MPEG-4 Part 2: it plays almost everywhere but is larger at the same quality. WebM or MOV keep a better picture.');
      } else if (!off && v.movieFormat === 'gif') {
        w = t('A GIF holds at most 256 colours and frame times in hundredths of a second, so its rate is rounded.');
      } else if (!off && v.transparent && (v.movieFormat === 'mp4' || v.movieFormat === 'webm')) {
        w = t('{format} has no transparency: the movie shows the background colour. MOV (ProRes 4444) keeps it.', { format: v.movieFormat === 'mp4' ? 'MP4' : 'WebM' });
      }
      setText(warn, w);
    });
  }

  private mountNames(): void {
    const sec = section('File names and folder', 'fsh-movie-names');
    const nameId = nextId('name'), movieId = nextId('movie'), folderId = nextId('folder');
    const row = el(`<div class="fsh-render-row is-wide"><label class="fsh-render-label" for="${nameId}">Frame file name</label><input id="${nameId}" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n></div>`);
    const name = q<HTMLInputElement>(row, 'input');
    const preview = el('<p class="fsh-render-line fsh-selectable" data-no-i18n></p>');
    const under = el('<div class="fsh-render-row is-wide is-under"><span></span></div>');
    under.appendChild(preview);
    const movieRow = el(`<div class="fsh-render-row is-wide"><label class="fsh-render-label" for="${movieId}">Movie file name</label><input id="${movieId}" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n></div>`);
    const movieName = q<HTMLInputElement>(movieRow, 'input');
    const folderRow = el(`<div class="fsh-render-row is-wide"><label class="fsh-render-label" for="${folderId}">Output folder</label><div class="fsh-render-folder"><input id="${folderId}" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n><button type="button" class="fsh-btn is-sm fsh-movie-open">Open Folder</button></div></div>`);
    const folder = q<HTMLInputElement>(folderRow, 'input');
    const open = q<HTMLButtonElement>(folderRow, '.fsh-movie-open');
    name.addEventListener('input', () => movie.set({ name: name.value }));
    movieName.addEventListener('input', () => movie.set({ movieName: movieName.value }));
    folder.addEventListener('change', () => movie.set({ folder: folder.value.trim() }));
    open.addEventListener('click', () => this.hooks.openFolder(frameFolder()));
    sec.append(row, under, movieRow, folderRow);
    this.body.appendChild(sec);
    this.paints.push(() => {
      const v = movie.value;
      setValue(name, v.name);
      name.placeholder = DEFAULT_FRAME_NAME;
      setValue(movieName, v.movieName);
      movieName.placeholder = `${store.title || 'Untitled'}_${cameraName()}`;
      setDisabled(movieName, !movie.usesMovie());
      setValue(folder, v.folder);
      folder.placeholder = output.value.folder.trim() || rendersFolder(store.path) || t('The project folder');
      const problem = this.nameProblem();
      const vars = { project: store.title || 'Untitled', camera: cameraName(), width: store.values.width, height: store.values.height, samples: store.values.samples };
      setText(preview, problem || `${previewName(v.name || DEFAULT_FRAME_NAME, vars)}.${extensionOf(v.format)}`);
      setClass(preview, 'is-error', problem !== '');
      setAttr(name, 'aria-invalid', problem ? 'true' : null);
      setDisabled(open, frameFolder() === '');
    });
  }

  private nameProblem(): string {
    const v = movie.value;
    const n = v.name.trim() || DEFAULT_FRAME_NAME;
    const p = nameProblem(n);
    if (p) return p;
    if (!n.includes(FRAME_TOKEN)) return t('The file name needs {token} so that each frame gets a file of its own.', { token: FRAME_TOKEN });
    if (/[\\/]/.test(v.movieName) || v.movieName.includes('..')) return t('A file name cannot hold a slash or two dots in a row.');
    return '';
  }

  problem(): string {
    if (!store.loaded) return store.error || t('Reading...');
    if (!store.has('anim.render')) return t('This engine cannot render animations.');
    if (timeline.error) return timeline.error;
    const f = frameFolder();
    if (!f) return t('Choose an output folder first: this project has not been saved, so it has no folder of its own.');
    if (!absolute(f)) return t('The output folder must be a full path, such as {example}.', { example: '/Users/me/Renders' });
    const n = this.nameProblem();
    if (n) return n;
    if (movie.usesMovie() && ffmpeg.read && !ffmpeg.found) return t('ffmpeg was not found, so no movie can be made. Download it in the Movie section, or turn the movie off to render the frames alone.');
    return '';
  }

  planText(): string {
    const v = movie.value;
    const plan = planOf(v, timeline.value?.frames ?? 1);
    const s = store.values;
    const which = movie.usesMovie() ? v.movieFormat : 'none';
    const fmt = SEQ_FORMATS.find(([f]) => f === v.format)?.[1] ?? v.format;
    return t(PLAN[which][plan.count === 1 ? 0 : 1], { n: plan.count, width: s.width, height: s.height, samples: s.samples, format: fmt });
  }

  private paint(): void {
    for (const p of this.paints) p();
    const why = this.problem();
    const main = this.said || why || this.planText();
    setText(this.status, main);
    setTitle(this.status, main);
    setClass(this.status, 'is-error', this.saidError || (!this.said && why !== ''));
    let more = '';
    if (!why && !this.said) {
      const f = frameFolder();
      more = movie.usesMovie()
        ? t('Into {folder}; the movie is {movie}.', { folder: f, movie: join(f, movieFileName()) })
        : t('Into {folder}.', { folder: f });
    }
    setText(this.detail, more);
    setTitle(this.detail, more);
    setDisabled(this.go, this.sending || why !== '');
    setAttr(this.go, 'aria-busy', this.sending ? 'true' : null);
  }

  private async send(): Promise<void> {
    if (this.sending || this.problem()) return;
    this.sending = true;
    this.said = '';
    this.paint();
    const said = await this.hooks.submit();
    this.sending = false;
    if (said) { this.said = said; this.saidError = true; this.paint(); window.setTimeout(() => { this.said = ''; this.saidError = false; this.paint(); }, 8000); return; }
    this.close();
    this.paint();
  }
}
