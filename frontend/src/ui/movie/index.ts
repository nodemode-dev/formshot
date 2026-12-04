import { api } from '../../shell/api';
import { callCommand, registry } from '../../shell/registry';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { jobs } from '../render/jobs';
import { mountMotion } from '../render/motion';
import { output } from '../render/output';
import { errorText, store } from '../render/store';
import type { RenderWindow } from '../render/window';
import { resultOf, timeline } from './anim';
import { AnimationDialog, cameraName, frameFolder, movieFileName } from './dialog';
import { rememberSequence } from './rows';
import { DEFAULT_FRAME_NAME, frameOptions, movie, planOf } from './settings';
import './movie.css';

const DIALOG = 'render.animation';
const MOTION = 'render.motionBlur';

const clockNow = (): string => {
  const d = new Date();
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
};

function jobArgs(): Record<string, unknown> {
  const v = movie.value;
  const plan = planOf(v, timeline.value?.frames ?? 1);
  const camera = /^\d+$/.test(v.camera) ? Number(v.camera) : 'active';
  const args: Record<string, unknown> = {
    folder: frameFolder(),
    name: v.name.trim() || DEFAULT_FRAME_NAME,
    format: v.format,
    ...frameOptions(v.format),
    transparent: v.format === 'jpeg' ? false : v.transparent,
    overwrite: output.value.overwrite,
    camera,
    step: plan.step,
    label: `${store.title || t('Untitled')}, ${cameraName()} ${clockNow()}`,
  };
  if (v.frames === 'range') args.frames = [plan.first, plan.last];
  if (movie.usesMovie()) {
    const video: Record<string, unknown> = { format: v.movieFormat, quality: v.quality, keep_frames: v.keepFrames, name: movieFileName().replace(/\.[a-z0-9]+$/, '') };
    if (!v.ownRate) video.fps = v.fps;
    args.video = video;
  }
  return args;
}

export function mountMovie(win: RenderWindow): void {
  const motion = mountMotion(win.settings);
  let dialogOpen = false;
  const sync = (): void => { store.setActive(win.isOpen || dialogOpen); motion.setActive(win.isOpen); };
  win.onOpen(() => sync());

  const openFolder = (f: string): void => {
    void jobs.openFolder(f).catch((err: unknown) => toast(t('Could not open the folder: {reason}', { reason: errorText(err) }), 'error'));
  };

  let dialog: AnimationDialog | null = null;
  const submit = async (): Promise<string> => {
    try {
      const source = { kind: 'animation', label: t('Animation'), command: 'anim.render', args: jobArgs() };
      const queued = await callCommand('render.source', { source, open: false });
      if (!queued.ran) throw new Error(t('Final Render is not available.'));
      const reply = resultOf(queued.result);
      const ids = Array.isArray(reply.ids) ? reply.ids.filter((x): x is number => typeof x === 'number') : [];
      const m = reply.movie && typeof reply.movie === 'object' ? reply.movie as Record<string, unknown> : null;
      rememberSequence(ids, typeof m?.id === 'number' ? m.id : null);
      if (jobs.list.paused) await api.dispatch('render.queue_pause', { paused: false }, { timeoutMs: 20000 });
      jobs.setVisible(true);
      void jobs.read();
      win.open('queue');
      toast(m ? t('{n} frames and a movie added to the queue.', { n: ids.length }) : t('{n} frames added to the queue.', { n: ids.length }), 'info');
      return '';
    } catch (err) {
      return t('Could not add the animation: {reason}', { reason: errorText(err) });
    }
  };
  const theDialog = (): AnimationDialog => {
    if (!dialog) dialog = new AnimationDialog({ openFolder, submit, active: (open) => { dialogOpen = open; sync(); } });
    return dialog;
  };

  registry.registerCommands([
    {
      id: DIALOG, label: 'Render Animation...', group: 'Render', icon: 'render',
      description: 'Render every frame of the animation, or a range, through the render queue, and encode a movie with ffmpeg.',
      checked: () => dialog?.isOpen === true,
      enabled: () => !store.loaded || store.has('anim.render'),
      run: () => theDialog().toggle(),
    },
    {
      id: MOTION, label: 'Motion Blur', group: 'Render', icon: 'sliders',
      description: 'Blur what moves while the shutter is open: on or off, shutter length and position, in Final Render.',
      run: () => { win.open('settings'); motion.focus(); },
    },
  ]);
  registry.registerMenu({ id: 'render', items: [{ command: DIALOG, section: 2 }, { command: MOTION, section: 2 }] });
}
