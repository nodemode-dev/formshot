import './render.css';
import type { ModuleContext } from '../../shell/app-shell';
import { el, inTauri, q, setAttr, setClass, setDisabled, setStyleVar, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { mountDenoise } from './denoise';
import { isActive, jobs, QUEUE_COMMANDS } from './jobs';
import { FORMATS, mountFormat, mountNaming, nameProblem, output } from './output';
import { mountPasses } from './passes';
import { mountQueue } from './queue';
import { mountSize } from './size';
import { errorText, rendersFolder, store } from './store';
import { RenderWindow } from './window';

const OPEN = 'render.window';
const QUEUE = 'render.queue';
const SIZE = 'render.outputSize';

export function mount(ctx: ModuleContext): void {
  const { registry } = ctx;
  const win = new RenderWindow();
  const size = mountSize(win.settings);
  mountFormat(win.settings);
  const cameraName = (): string => {
    const c = output.value.camera;
    const hit = /^\d+$/.test(c) ? store.cameras.find((x) => String(x.index) === c) : store.cameras.find((x) => x.active);
    return hit?.name ?? 'Camera';
  };
  const naming = mountNaming(win.settings, {
    vars: () => ({ project: store.title || 'Untitled', camera: cameraName(), width: store.values.width, height: store.values.height, samples: store.values.samples }),
    defaultFolder: () => rendersFolder(store.path),
    openFolder: (folder) => openFolder(folder),
    canOpen: () => jobs.available && folder() !== '',
    inDesktop: inTauri(),
  });
  mountPasses(win.settings);
  mountDenoise(win.settings);
  store.onChange(naming.paint);
  const queue = mountQueue(win.queue, { openFolder: (f) => openFolder(f) });

  const folder = (): string => output.value.folder.trim() || rendersFolder(store.path);
  const absolute = (p: string): boolean => p.startsWith('/') || /^[a-zA-Z]:[\\/]/.test(p) || p.startsWith('\\\\');
  const openFolder = (f: string): void => {
    void jobs.openFolder(f).catch((err: unknown) => ctx.toast(t('Could not open the folder: {reason}', { reason: errorText(err) }), 'error'));
  };

  const status = el('<p class="fsh-render-status" role="status" data-no-i18n></p>');
  const addBtn = el<HTMLButtonElement>('<button type="button" class="fsh-btn fsh-render-add">Add to Queue</button>');
  const nowBtn = el<HTMLButtonElement>(`<button type="button" class="fsh-btn is-primary fsh-render-now">${icon('render', 16)}<span>Render Now</span></button>`);
  win.foot.append(status, addBtn, nowBtn);
  let sending = false;
  let said = '';
  let saidError = false;

  const problem = (): string => {
    if (!store.loaded) return store.error;
    if (!jobs.available) return t('This engine has no render queue.');
    const f = folder();
    if (!f) return t('Choose an output folder first: this project has not been saved, so it has no folder of its own.');
    if (!absolute(f)) return t('The output folder must be a full path, such as {example}.', { example: '/Users/me/Renders' });
    return nameProblem(output.value.name);
  };

  const summary = (): string => {
    const v = store.values;
    const fmt = FORMATS.find(([f]) => f === output.value.format)?.[1] ?? output.value.format;
    const vars = { width: v.width, height: v.height, samples: v.samples, format: fmt, n: v.passes.length, folder: folder() || '?' };
    return v.passes.length
      ? t('{width} × {height}, {samples} samples, {format}, the picture and {n} passes, into {folder}', vars)
      : t('{width} × {height}, {samples} samples, {format}, the picture alone, into {folder}', vars);
  };

  const paintFoot = (): void => {
    const why = problem();
    const text = said || why || summary();
    setText(status, text);
    setTitle(status, text);
    setClass(status, 'is-error', saidError || (!said && why !== ''));
    setDisabled(addBtn, sending || why !== '');
    setDisabled(nowBtn, sending || why !== '');
    setAttr(nowBtn, 'aria-busy', sending ? 'true' : null);
    const active = jobs.list.jobs.filter(isActive).length;
    win.setCount(active ? String(active) : '');
  };

  const submit = async (now: boolean): Promise<void> => {
    if (sending || problem()) return;
    sending = true;
    said = '';
    paintFoot();
    try {
      const ids = await jobs.add({ ...output.job(folder()), label: '' });
      if (now && ids.length) {
        const first = jobs.list.jobs.findIndex((j) => j.state === 'queued');
        for (const [i, id] of ids.entries()) await jobs.move(id, Math.max(0, first) + i);
        if (jobs.list.paused) await jobs.pause(false);
        win.show('queue');
      }
      said = ids.length === 1 ? t('Added to the queue.') : t('{n} renders added to the queue.', { n: ids.length });
      saidError = false;
    } catch (err) {
      said = t('Could not add the render: {reason}', { reason: errorText(err) });
      saidError = true;
    } finally {
      sending = false;
      paintFoot();
      window.setTimeout(() => { said = ''; saidError = false; paintFoot(); }, 6000);
    }
  };
  addBtn.addEventListener('click', () => void submit(false));
  nowBtn.addEventListener('click', () => void submit(true));

  store.onChange(() => { jobs.setAvailable(QUEUE_COMMANDS.every((c) => store.has(c))); paintFoot(); queue.paint(); naming.paint(); });
  output.onChange(paintFoot);
  jobs.onChange(paintFoot);
  jobs.onEnded((j) => {
    const name = j.label || `${j.title || t('Untitled')}, ${j.camera}`;
    if (j.state === 'done') ctx.toast(t('Render finished: {name}', { name }), 'info', { label: t('Open Folder'), run: () => openFolder(j.folder) });
    else if (j.state === 'failed') ctx.toast(t('Render failed: {name}: {reason}', { name, reason: j.error || t('no reason was given') }), 'error');
  });
  paintFoot();

  win.onOpen((open) => { store.setActive(open); jobs.setVisible(open && win.tab === 'queue'); registry.refreshState(); });
  win.onTab((tab) => { jobs.setVisible(win.isOpen && tab === 'queue'); registry.refreshState(); });
  ctx.onReady(() => store.schedule(0));

  registry.registerPanel({
    id: 'render-queue', slot: 'status', order: 60,
    mount: (host) => {
      const seg = el(`<button type="button" class="fsh-render-seg-status" data-cmd="${QUEUE}" title="Render Queue" aria-label="Render Queue">${icon('render', 14)}<span class="fsh-render-seg-text fsh-tabular" data-no-i18n></span><span class="fsh-render-seg-bar"><span class="fsh-render-seg-fill"></span></span></button>`);
      host.appendChild(seg);
      const paint = (): void => {
        const list = jobs.list.jobs;
        const active = list.filter(isActive);
        const run = list.find((j) => j.state === 'running' || j.state === 'writing');
        setClass(seg, 'is-on', active.length > 0);
        setText(q(seg, '.fsh-render-seg-text'), active.length ? `${run ? Math.round(run.progress * 100) : 0}% · ${active.length}` : '');
        setStyleVar(seg, '--fsh-render-p', String(run ? run.progress : 0));
      };
      paint();
      return jobs.onChange(paint);
    },
  });

  registry.registerCommands([
    {
      id: OPEN, label: 'Final Render...', group: 'Render', icon: 'export',
      description: 'Output size, samples, passes, file format and denoiser for final renders, and the render queue.',
      checked: () => win.isOpen && win.tab === 'settings',
      run: () => win.toggle('settings'),
    },
    {
      id: QUEUE, label: 'Render Queue...', group: 'Render', icon: 'list',
      description: 'Final renders waiting, running and done.',
      checked: () => win.isOpen && win.tab === 'queue',
      run: () => win.toggle('queue'),
    },
    {
      id: SIZE, label: 'Output Size...', group: 'Render', icon: 'image',
      description: 'Width, height and samples of final renders, in the Final Render window.',
      run: () => { win.open('settings'); size.focus(); },
    },
  ]);
  registry.registerMenu({ id: 'render', items: [{ command: OPEN, section: 2 }, { command: SIZE, section: 2 }] });
  registry.registerTopbarButton({ id: 'render-window', command: OPEN, zone: 'end', icon: 'export', title: 'Final Render...', order: 95 });
}
