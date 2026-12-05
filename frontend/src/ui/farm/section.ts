import './farm.css';
import { el, q, setAttr, setClass, setStyleVar, setText, setTitle } from '../../shell/dom';
import { callCommand } from '../../shell/registry';
import { onLanguage, t } from '../../i18n';
import { section } from '../render/fields';
import { output } from '../render/output';
import { store } from '../render/store';
import type { RenderWindow } from '../render/window';
import { blocked, FARM_COMMAND, sendPlan } from './actions';
import { PlanForm } from './form';
import { batchCounts, batchName, batchProgress } from './labels';
import { farm } from './store';

export function mountFarmSection(win: RenderWindow): void {
  const sec = section('Render on farm', 'fsh-farm-render');
  const who = el('<p class="fsh-render-line fsh-farm-render-who" data-no-i18n></p>');
  const form = new PlanForm({ send: sendPlan, blocked }, 'is-section');
  const more = el<HTMLButtonElement>('<button type="button" class="fsh-btn fsh-farm-open"></button>');
  more.addEventListener('click', () => void callCommand(FARM_COMMAND, { open: true }));
  form.addButton(more);
  const last = el('<div class="fsh-farm-render-last"><span class="fsh-farm-bar"><span class="fsh-farm-fill"></span></span><span class="fsh-farm-render-last-text fsh-tabular" data-no-i18n></span></div>');
  sec.append(who, form.el, last);

  const label = (): void => { setText(more, t('Render Farm...')); form.label(); };

  const paintWho = (): void => {
    let text: string;
    if (farm.available === false) text = t('This engine has no render farm.');
    else if (!farm.workersLoaded) text = t('Looking for the render farm...');
    else if (farm.workersError) text = t('Could not read the workers: {reason}', { reason: farm.workersError });
    else if (!farm.workers.length) text = t('No workers yet. Add the machines that render in Render Farm.');
    else {
      const ready = farm.ready();
      const cores = ready.reduce((n, w) => n + w.cores, 0);
      text = t('{m} of {n} workers ready, {cores} cores. The jobs are shared between them.', { m: ready.length, n: farm.workers.length, cores });
    }
    setText(who, text);
    setTitle(who, text);
  };

  const paintLast = (): void => {
    const b = farm.batches[farm.batches.length - 1];
    setClass(last, 'is-on', !!b);
    const text = b ? `${batchName(b)}: ${batchCounts(b)}` : '';
    setText(q(last, '.fsh-farm-render-last-text'), text);
    setTitle(last, text);
    setStyleVar(q(last, '.fsh-farm-bar'), '--fsh-farm-p', b ? batchProgress(b).toFixed(4) : '0');
    setAttr(last, 'data-state', b ? b.state : null);
  };

  const paint = (): void => { paintWho(); paintLast(); form.paint(); };

  farm.on((topic) => {
    if (!win.isOpen) return;
    if (topic === 'batches') paintLast();
    else paint();
  });
  store.onChange(() => { if (win.isOpen) form.paint(); });
  output.onChange(() => { if (win.isOpen) form.paint(); });
  onLanguage(() => { label(); paint(); });

  let release: (() => void) | null = null;
  win.onOpen((open) => {
    if (open) { paint(); release ??= farm.use(); }
    else if (release) { release(); release = null; }
  });
  label();
  paint();
  queueMicrotask(() => win.settings.appendChild(sec));
}
