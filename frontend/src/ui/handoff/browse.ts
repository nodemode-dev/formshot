import { Dialog } from '../../shell/dialog';
import { el, patchList, q, setDisabled, setHidden, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { ago, appName, offerLine } from './describe';
import { service, type Offer, type OpenMode, type OpenResult } from './service';

export interface BrowseHost {
  opened: (offer: { title: string; app_name: string }, mode: OpenMode, result: OpenResult) => void;
}

function row(): HTMLElement {
  return el(`<li class="fsh-handoff-item"><button type="button" class="fsh-handoff-pick">
  <span class="fsh-handoff-item-app" data-no-i18n></span>
  <span class="fsh-handoff-item-title" data-no-i18n></span>
  <span class="fsh-handoff-item-line"></span>
  <span class="fsh-handoff-item-when fsh-tabular"></span>
</button></li>`);
}

export function browse(host: BrowseHost): void {
  const d = new Dialog('Open a Hand-off', 'wide');
  const body = el(`<div class="fsh-handoff-browse">
  <p class="fsh-note">What FormSculpt and FormFabric put in the GoF folder and what FormSurface exported. Opening one here needs no prompt, because you chose it.</p>
  <ul class="fsh-handoff-list" aria-label="Hand-offs"></ul>
  <p class="fsh-handoff-empty fsh-note" hidden>Nothing from the Form apps is waiting in their hand-off folders.</p>
  <div class="fsh-handoff-sources fsh-note fsh-selectable" data-no-i18n></div>
  <label class="fsh-handoff-field"><span>Or a path to a file or folder</span><input class="fsh-input fsh-handoff-path-input" type="text" spellcheck="false" placeholder="/path/to/export"></label>
  <fieldset class="fsh-handoff-mode">
    <legend class="fsh-handoff-legend">Open it</legend>
    <label class="fsh-handoff-choice"><input type="radio" name="fsh-handoff-browse-mode" value="add" checked><span>Add to this document</span></label>
    <label class="fsh-handoff-choice"><input type="radio" name="fsh-handoff-browse-mode" value="new"><span>As a new document</span></label>
  </fieldset>
  <p class="fsh-handoff-error" role="status" hidden></p>
</div>`);
  d.body.appendChild(body);
  const list = q(body, '.fsh-handoff-list');
  const empty = q(body, '.fsh-handoff-empty');
  const error = q(body, '.fsh-handoff-error');
  const input = q<HTMLInputElement>(body, '.fsh-handoff-path-input');
  let chosen: Offer | null = null;
  let busy = false;
  const mode = (): OpenMode => (body.querySelector<HTMLInputElement>('input[name="fsh-handoff-browse-mode"]:checked')?.value as OpenMode) || 'add';
  const fail = (text: string): void => { setText(error, text); setHidden(error, !text); };
  const mark = (): void => {
    for (const li of list.querySelectorAll<HTMLElement>('.fsh-handoff-item')) li.classList.toggle('is-chosen', li.dataset.key === chosen?.key);
  };
  const go = async (): Promise<void> => {
    if (busy) return;
    const path = input.value.trim() || chosen?.path || '';
    if (!path) { fail(t('Choose a hand-off or give a path')); return; }
    const item = input.value.trim() ? null : chosen?.item ?? null;
    busy = true;
    setDisabled(open, true);
    fail('');
    try {
      const m = mode();
      const result = await service.open(path, item, m);
      host.opened({ title: chosen && !input.value.trim() ? chosen.title : path.split('/').pop() ?? path, app_name: chosen && !input.value.trim() ? appName(chosen) : '' }, m, result);
      d.close();
    } catch (err) {
      fail(err instanceof Error ? err.message : String(err));
    } finally {
      busy = false;
      setDisabled(open, false);
    }
  };
  d.action('Cancel', () => d.close());
  const open = d.action('Open', go, 'primary');
  input.addEventListener('input', () => { if (input.value.trim()) { chosen = null; mark(); } });
  input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); void go(); } });
  d.open();
  void service.available().then((reply) => {
    patchList(list, reply.items, {
      key: (o) => o.key,
      create: (o) => {
        const li = row();
        q(li, 'button').addEventListener('click', () => { chosen = reply.items.find((x) => x.key === li.dataset.key) ?? o; input.value = ''; mark(); });
        q(li, 'button').addEventListener('dblclick', () => void go());
        return li;
      },
      update: () => undefined,
    });
    for (const li of list.querySelectorAll<HTMLElement>('.fsh-handoff-item')) {
      const o = reply.items.find((x) => x.key === li.dataset.key);
      if (!o) continue;
      setText(q(li, '.fsh-handoff-item-app'), appName(o));
      setText(q(li, '.fsh-handoff-item-title'), o.title);
      setText(q(li, '.fsh-handoff-item-line'), offerLine(o));
      setText(q(li, '.fsh-handoff-item-when'), ago(o.changed * 1000));
      setTitle(q(li, 'button'), o.item ? `${o.path}/${o.item}` : o.path);
    }
    setHidden(empty, reply.items.length > 0);
    setText(q(body, '.fsh-handoff-sources'), reply.sources.map((s) => `${t(s.label)}: ${s.folder}${s.found ? '' : ` (${t('not found')})`}`).join('\n'));
  }, (err: unknown) => fail(err instanceof Error ? err.message : String(err)));
}
