import { api } from '../../shell/api';
import { Dialog } from '../../shell/dialog';
import { el, q, setChecked, setClass, setDisabled, setText, setTitle } from '../../shell/dom';
import { events } from '../../shell/events';
import { runCommand } from '../../shell/registry';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { cadIndex, type CadPart } from './parts';
import { QualityPicker } from './picker';
import { defaultQuality, qualityName, toEngine, type Quality } from './quality';
import { errorText } from './service';

export const RETESSELLATE = 'scene.retessellate';
export const ESTIMATE = 'cad.estimate';

type Scope = 'selected' | 'all';
type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const count = (v: unknown): number | null => (typeof v === 'number' && Number.isFinite(v) ? v : Array.isArray(v) ? v.length : null);
const number = (n: number): string => new Intl.NumberFormat().format(n);

let open: Dialog | null = null;

function qualityLine(parts: readonly CadPart[]): string {
  const texts = new Set(parts.map((p) => p.qualityText));
  if (texts.size > 1) return t('Mixed');
  const p = parts[0];
  if (!p) return '';
  return p.quality ? qualityName(p.quality) : p.qualityText || t('Not recorded');
}

function sourcesLine(parts: readonly CadPart[]): string {
  const files = [...new Set(parts.map((p) => p.file))];
  if (files.length === 1) return files[0];
  return t('{n} files', { n: files.length });
}

export function openRetessellate(hasEstimate: () => boolean): void {
  if (open) return;
  const d = new Dialog('Re-tessellate CAD Parts');
  open = d;
  d.scrim.querySelector('.fsh-dialog')?.classList.add('fsh-cad-dialog');
  const root = el(`<div class="fsh-cad-retess">
<fieldset class="fsh-cad-scope">
<legend class="fsh-cad-head">Parts</legend>
<label class="fsh-cad-scope-row"><input type="radio" name="fsh-cad-scope" value="selected"><span class="fsh-cad-scope-name">Selected CAD parts</span><span class="fsh-cad-scope-count fsh-tabular" data-s="selected" data-no-i18n></span></label>
<label class="fsh-cad-scope-row"><input type="radio" name="fsh-cad-scope" value="all"><span class="fsh-cad-scope-name">All CAD parts</span><span class="fsh-cad-scope-count fsh-tabular" data-s="all" data-no-i18n></span></label>
<p class="fsh-cad-scope-why" data-no-i18n></p>
</fieldset>
<dl class="fsh-cad-facts fsh-cad-now">
<div><dt>Source</dt><dd data-f="source" data-no-i18n></dd></div>
<div><dt>Quality now</dt><dd data-f="quality" data-no-i18n></dd></div>
<div><dt>Triangles now</dt><dd data-f="triangles" class="fsh-tabular" data-no-i18n></dd></div>
</dl>
<h3 class="fsh-cad-head">New quality</h3>
<div class="fsh-cad-picker"></div>
<p class="fsh-cad-estimate" data-no-i18n></p>
<div class="fsh-cad-progress is-indeterminate" aria-live="polite"><span class="fsh-cad-stage"></span><span class="fsh-cad-bar"><span class="fsh-cad-fill"></span></span><span class="fsh-cad-pct fsh-tabular" data-no-i18n></span></div>
<p class="fsh-cad-result" role="status" data-no-i18n></p>
</div>`);
  d.body.appendChild(root);
  const radios = Array.from(root.querySelectorAll<HTMLInputElement>('input[name="fsh-cad-scope"]'));
  const progress = q(root, '.fsh-cad-progress');
  const result = q(root, '.fsh-cad-result');
  let scope: Scope | null = null;
  let chosen = false;
  let running = false;
  let started = 0;
  let tick = 0;
  let estimateSeq = 0;

  const picker = new QualityPicker(defaultQuality(), () => { sync(); estimate(); }, 'New quality');
  q(root, '.fsh-cad-picker').appendChild(picker.el);
  const closeBtn = d.action('Cancel', () => d.close());
  const applyBtn = d.action('Apply', () => void apply(), 'primary');

  const inScope = (): CadPart[] => (scope === 'selected' ? cadIndex.selected() : cadIndex.all());

  const estimate = (): void => {
    const line = q(root, '.fsh-cad-estimate');
    const qv = picker.value();
    const parts = inScope();
    if (!hasEstimate() || !qv || !parts.length) {
      setText(line, cadIndex.state === 'ready' && parts.length ? t('The engine gives no estimate; finer qualities take longer and make more triangles.') : '');
      return;
    }
    const seq = ++estimateSeq;
    const args: Obj = { quality: toEngine(qv) };
    if (scope === 'selected') args.nodes = cadIndex.selection;
    void api.dispatch<unknown>(ESTIMATE, args, { timeoutMs: 30000 }).then((raw) => {
      if (seq !== estimateSeq) return;
      const n = count(obj(raw).triangles);
      setText(line, n === null ? '' : t('About {n} triangles afterwards.', { n: number(n) }));
    }, () => { if (seq === estimateSeq) setText(line, ''); });
  };

  const sync = (): void => {
    const selected = cadIndex.selected();
    const all = cadIndex.all();
    const known = cadIndex.state === 'ready';
    if (!chosen && known) scope = selected.length ? 'selected' : 'all';
    if (scope === 'selected' && !selected.length && known) scope = 'all';
    for (const r of radios) {
      setChecked(r, r.value === scope);
      setDisabled(r, running || (r.value === 'selected' ? !selected.length : !all.length));
    }
    const parts = (n: number): string => (n === 1 ? t('1 part') : t('{n} parts', { n: number(n) }));
    setText(q(root, '[data-s="selected"]'), known ? parts(selected.length) : '');
    setText(q(root, '[data-s="all"]'), known ? parts(all.length) : '');
    let why = '';
    if (cadIndex.state === 'failed') why = t('The parts could not be read: {reason}', { reason: cadIndex.error });
    else if (known && !all.length) why = t('Nothing in this document came from a STEP or IGES file.');
    else if (known && !selected.length && cadIndex.selection.length) why = t('None of the selected parts came from a STEP or IGES file.');
    else if (known && !selected.length) why = t('Nothing is selected, so every CAD part is rebuilt.');
    setText(q(root, '.fsh-cad-scope-why'), why);
    const list = inScope();
    setText(q(root, '[data-f="source"]'), sourcesLine(list));
    setText(q(root, '[data-f="quality"]'), qualityLine(list));
    setText(q(root, '[data-f="triangles"]'), list.length ? number(list.reduce((s, p) => s + p.triangles, 0)) : '');
    picker.setDisabled(running);
    const qv = picker.value();
    setDisabled(applyBtn, running || !qv || !list.length);
    setTitle(applyBtn, !list.length && why ? why : '');
    setText(closeBtn, running ? t('Close') : t('Cancel'));
  };

  const paintProgress = (): void => {
    setClass(progress, 'is-on', running);
    const secs = Math.round((performance.now() - started) / 1000);
    setText(q(progress, '.fsh-cad-stage'), running ? t('Re-tessellating') : '');
    setText(q(progress, '.fsh-cad-pct'), running ? `${secs} s` : '');
  };

  const apply = async (): Promise<void> => {
    const qv: Quality | null = picker.value();
    const list = inScope();
    if (running || !qv || !list.length) return;
    running = true;
    started = performance.now();
    setText(result, '');
    setClass(result, 'is-error', false);
    tick = window.setInterval(paintProgress, 500);
    paintProgress();
    sync();
    const args: Obj = { quality: toEngine(qv) };
    if (scope === 'selected') args.nodes = cadIndex.selection;
    try {
      const reply = obj(await api.dispatch<unknown>(RETESSELLATE, args, { timeoutMs: 900000 }));
      const partsDone = count(reply.parts) ?? list.length;
      const before = count(reply.triangles_before), after = count(reply.triangles_after);
      const warnings = Array.isArray(reply.warnings) ? reply.warnings.filter((w) => typeof w === 'string') as string[] : [];
      const vars = { parts: partsDone, quality: qualityName(qv), before: number(before ?? 0), after: number(after ?? 0) };
      const counted = before !== null && after !== null;
      let text = partsDone === 1
        ? (counted ? t('Re-tessellated 1 CAD part at {quality}: {before} to {after} triangles.', vars) : t('Re-tessellated 1 CAD part at {quality}.', vars))
        : (counted ? t('Re-tessellated {parts} CAD parts at {quality}: {before} to {after} triangles.', vars) : t('Re-tessellated {parts} CAD parts at {quality}.', vars));
      if (warnings.length) text = `${text} ${warnings.join(' ')}`;
      for (const type of ['scene.changed', 'document.changed']) events.emit({ type });
      events.emit({ type: 'ui.cad.retessellated', parts: partsDone, quality: toEngine(qv) });
      toast(text, 'info', { label: 'Undo', run: () => { runCommand('edit.undo'); } });
      running = false;
      window.clearInterval(tick);
      d.close();
      return;
    } catch (err) {
      setClass(result, 'is-error', true);
      setText(result, t('Could not re-tessellate: {reason}', { reason: errorText(err) }));
    }
    running = false;
    window.clearInterval(tick);
    paintProgress();
    sync();
  };

  root.addEventListener('change', (e) => {
    const target = e.target as HTMLElement;
    if (!(target instanceof HTMLInputElement) || target.name !== 'fsh-cad-scope') return;
    scope = target.value === 'selected' ? 'selected' : 'all';
    chosen = true;
    sync();
    estimate();
  });
  const off = cadIndex.onChange(() => { if (!running) { sync(); estimate(); } });
  d.onClose = () => {
    off();
    if (!running) window.clearInterval(tick);
    open = null;
  };
  sync();
  paintProgress();
  estimate();
  d.open();
  void cadIndex.refresh();
}
