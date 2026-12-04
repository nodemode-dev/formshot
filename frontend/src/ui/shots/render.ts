import { getCommand, runCommand } from '../../shell/registry';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { jobs } from '../render/jobs';
import { DEFAULT_NAME, nameProblem, output } from '../render/output';
import { rendersFolder } from '../render/store';
import { SHOT_CMD } from './model';

const OPEN_SETTINGS = 'render.window';
const OPEN_QUEUE = 'render.queue';

export interface RenderOutcome { ok: boolean; text: string }

const absolute = (p: string): boolean => p.startsWith('/') || /^[a-zA-Z]:[\\/]/.test(p) || p.startsWith('\\\\');

export function shotName(template: string, camera: unknown): string {
  const s = template.trim() || DEFAULT_NAME;
  if (s.includes('{shot}')) return s;
  if (s.includes('{camera}')) return s.replace('{camera}', camera === 'all' ? '{shot}_{camera}' : '{shot}');
  return s.includes('_{pass}') ? s.replace('_{pass}', '_{shot}_{pass}') : `${s}_{shot}`;
}

export function outputFolder(ws: Workspace): string {
  return output.value.folder.trim() || rendersFolder(ws.client.summary?.document?.path ?? '');
}

export function renderProblem(ws: Workspace): string {
  if (!ws.canRun(SHOT_CMD.render)) return ws.why(SHOT_CMD.render);
  const folder = outputFolder(ws);
  if (!folder) return t('Choose an output folder in Final Render first: this project has not been saved, so it has no folder of its own.');
  if (!absolute(folder)) return t('The output folder must be a full path, such as {example}.', { example: '/Users/me/Renders' });
  return nameProblem(output.value.name);
}

export function openRenderSettings(): void {
  const cmd = getCommand(OPEN_SETTINGS);
  if (cmd?.checked?.()) return;
  runCommand(OPEN_SETTINGS);
}

function openQueue(): void {
  const cmd = getCommand(OPEN_QUEUE);
  if (cmd?.checked?.()) return;
  runCommand(OPEN_QUEUE);
}

export async function renderShots(ws: Workspace, ids: string[] | null): Promise<RenderOutcome> {
  const problem = renderProblem(ws);
  if (problem) {
    openRenderSettings();
    return { ok: false, text: problem };
  }
  const args: Record<string, unknown> = {};
  if (ids && ids.length) args.ids = ids;
  const count = ids?.length ?? 0;
  const done = (reply: unknown): string => {
    const o = reply && typeof reply === 'object' ? reply as Record<string, unknown> : {};
    const made = Array.isArray(o.ids) ? o.ids.length : Array.isArray(o.jobs) ? o.jobs.length : 0;
    jobs.poll(0);
    openQueue();
    return made === 1 ? t('One shot render added to the queue.') : t('{n} shot renders added to the queue.', { n: made });
  };
  const label = count === 1 ? t('one shot') : count > 1 ? t('{n} shots', { n: count }) : t('every shot');
  const ran = runCommand('render.source', { source: { kind: 'shots', label, command: SHOT_CMD.render, args, name: shotName, done } });
  if (!ran) return { ok: false, text: t('The shots could not be queued.') };
  return { ok: true, text: t('Final Render shows the options; add the shots to the queue there.') };
}
