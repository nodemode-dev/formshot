import { el, escapeHtml, q, setClass, setDisabled, setText, setTitle, setValue } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { runCommand } from '../../shell/registry';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { FORMATS, output } from '../render/output';
import { rendersFolder } from '../render/store';
import { obj } from './model';
import { CONFIG_CMD, type ConfigStore } from './store';

export const DEFAULT_RENDER_NAME = '{project}_{config}_{pass}';
const NAME_KEY = 'formshot.configurator.renderName';
const TOKENS = new Set(['project', 'camera', 'pass', 'date', 'time', 'frame', 'job', 'width', 'height', 'samples', 'config', 'variant']);

function storedName(): string {
  try { return localStorage.getItem(NAME_KEY) || DEFAULT_RENDER_NAME; } catch { return DEFAULT_RENDER_NAME; }
}

function keepName(v: string): void {
  try { localStorage.setItem(NAME_KEY, v); } catch { return; }
}

export function renderNameProblem(s: string): string {
  if (!s.trim()) return '';
  if (/[\\/]/.test(s) || s.includes('..')) return t('A file name cannot hold a slash or two dots in a row.');
  for (const m of s.matchAll(/\{([^}]*)\}/g)) if (!TOKENS.has(m[1])) return t('{token} is not a name part FormShot knows.', { token: m[0] });
  if (!s.includes('{config}')) return t('Put {config} in the name, or every configuration writes the same file.');
  return '';
}

const absolute = (p: string): boolean => p.startsWith('/') || /^[a-zA-Z]:[\\/]/.test(p) || p.startsWith('\\\\');

export interface FooterView { update(): void; dispose(): void }

export function mountFooter(host: HTMLElement, ws: Workspace, store: ConfigStore): FooterView {
  const root = el(`<div class="fsh-cfg-foot">
<p class="fsh-cfg-count fsh-tabular" role="status"></p>
<label class="fsh-cfg-foot-row"><span>${escapeHtml(t('File names'))}</span><input class="fsh-input fsh-cfg-name" type="text" spellcheck="false" autocomplete="off" data-no-i18n></label>
<p class="fsh-cfg-foot-note" data-no-i18n></p>
<div class="fsh-cfg-foot-actions"><button type="button" class="fsh-btn is-sm fsh-cfg-open-render">${escapeHtml(t('Final Render...'))}</button><span class="fsh-cfg-gap"></span>
<button type="button" class="fsh-btn is-primary fsh-cfg-render">${icon('render', 16)}<span>${escapeHtml(t('Render all configurations'))}</span></button></div>
<p class="fsh-cfg-foot-said" role="status" data-no-i18n></p>
</div>`);
  host.appendChild(root);
  const count = q(root, '.fsh-cfg-count');
  const name = q<HTMLInputElement>(root, '.fsh-cfg-name');
  const note = q(root, '.fsh-cfg-foot-note');
  const renderBtn = q<HTMLButtonElement>(root, '.fsh-cfg-render');
  const saidNode = q(root, '.fsh-cfg-foot-said');
  setValue(name, storedName());
  let sending = false;
  let said = '';
  let saidError = false;
  let timer: number | undefined;

  const folder = (): string => output.value.folder.trim() || rendersFolder(ws.client.summary?.document?.path ?? '');

  const problem = (): string => {
    if (!ws.canRun(CONFIG_CMD.renderAll)) return ws.why(CONFIG_CMD.renderAll);
    if (store.loaded && store.count.total === 0) return t('There is no valid configuration to render.');
    const f = folder();
    if (!f) return t('Choose an output folder in the Final Render window first: this project has not been saved, so it has no folder of its own.');
    if (!absolute(f)) return t('The output folder must be a full path, such as {example}.', { example: '/Users/me/Renders' });
    return renderNameProblem(name.value);
  };

  const update = (): void => {
    const c = store.count;
    const text = !store.loaded ? '' : c.total === 0 ? t('No valid configuration')
      : !c.complete ? t('At least {n} valid configurations', { n: c.total })
      : c.total === 1 ? t('One valid configuration') : t('{n} valid configurations', { n: c.total });
    setText(count, text);
    const v = output.value;
    const fmt = FORMATS.find(([f]) => f === v.format)?.[1] ?? v.format;
    const cam = v.camera === 'all' ? t('every camera') : /^\d+$/.test(v.camera) ? t('camera {n}', { n: Number(v.camera) + 1 }) : t('the active camera');
    setText(note, t('{format} from {camera} into {folder}, with the size, samples and passes of the Final Render window.', { format: fmt, camera: cam, folder: folder() || '?' }));
    const why = problem();
    setDisabled(renderBtn, sending || why !== '');
    setTitle(renderBtn, why || t('Queue one final render per valid configuration'));
    setText(saidNode, said || why);
    setClass(saidNode, 'is-error', saidError || (!said && why !== ''));
  };

  const say = (text: string, error: boolean): void => {
    said = text;
    saidError = error;
    window.clearTimeout(timer);
    timer = window.setTimeout(() => { said = ''; saidError = false; update(); }, 8000);
    update();
  };

  const renderAll = async (): Promise<void> => {
    if (sending || problem()) return;
    sending = true;
    update();
    try {
      const template = name.value.trim() || DEFAULT_RENDER_NAME;
      const done = (reply: unknown): string => {
        const out = obj(reply);
        const n = Array.isArray(out.configurations) ? out.configurations.length : 0;
        const more = typeof out.more === 'number' ? out.more : 0;
        const text = more > 0 ? t('Queued {n} configurations; {more} more were left out.', { n, more }) : t('Queued {n} configurations.', { n });
        say(text, false);
        toast(text, 'info', { label: t('Render Queue'), run: () => runCommand('render.queue') });
        return text;
      };
      const c = store.count;
      const label = c.complete ? t('{n} valid configurations', { n: c.total }) : t('At least {n} valid configurations', { n: c.total });
      if (!runCommand('render.source', { source: { kind: 'configurations', label, command: CONFIG_CMD.renderAll, args: { name: template }, done } })) throw new Error(t('Final Render is not available.'));
      say(t('Final Render shows the options; add the configurations to the queue there.'), false);
    } catch (err) {
      say(t('Could not queue the renders: {reason}', { reason: err instanceof Error ? err.message : String(err) }), true);
    } finally {
      sending = false;
      update();
    }
  };

  name.addEventListener('input', () => update());
  name.addEventListener('change', () => { const v = name.value.trim() || DEFAULT_RENDER_NAME; setValue(name, v); keepName(v); update(); });
  name.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); name.blur(); } e.stopPropagation(); });
  q(root, '.fsh-cfg-open-render').addEventListener('click', () => runCommand('render.window'));
  renderBtn.addEventListener('click', () => void renderAll());
  const offs = [output.onChange(update), ws.client.onSummary(update)];
  update();
  return { update, dispose: () => { window.clearTimeout(timer); for (const off of offs) off(); } };
}
