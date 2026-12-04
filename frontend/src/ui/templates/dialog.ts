import { api } from '../../shell/api';
import { canRun, run, why } from '../../shell/commands';
import { confirmDialog, Dialog } from '../../shell/dialog';
import { el, escapeHtml, patchList, q, setAttr, setClass, setDisabled, setHidden, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { RuleEditor } from './editor';
import {
  errorText, obj, parseList, parsePresets, parsePreview, parseTemplate, ruleArgs, ruleText, str, targetLabel, TEMPLATE_CMD,
  type PresetInfo, type Preview, type Template, type TemplateInfo,
} from './model';

type Scope = 'selection' | 'scene';
const SCOPE_KEY = 'formshot.templates.scope';
const COUNT_KEY = 'formshot.templates.count';

function storedCount(): number {
  try { return Math.min(12, Math.max(1, Number(localStorage.getItem(COUNT_KEY)) || 2)); } catch { return 2; }
}

function keepCount(n: number): void {
  try { localStorage.setItem(COUNT_KEY, String(n)); } catch { return; }
}

export class TemplateDialog {
  private readonly dialog = new Dialog('Material Templates', 'wide');
  private readonly root: HTMLElement;
  private readonly editor: RuleEditor;
  private list: TemplateInfo[] = [];
  private current: Template | null = null;
  private currentId = '';
  private preview: Preview | null = null;
  private selection: string[] = [];
  private scope: Scope = 'scene';
  private presets: PresetInfo[] = [];
  private token = 0;
  private busy = false;

  constructor(private readonly onClosed: () => void) {
    this.dialog.scrim.querySelector('.fsh-dialog')?.classList.add('fsh-tpl-dialog');
    const skeleton = Array.from({ length: storedCount() }, (_, i) => `<div class="fsh-tpl-item is-skeleton" data-key="skeleton-${i}" aria-hidden="true"><span class="fsh-tpl-item-name"></span><span class="fsh-tpl-item-sub"></span></div>`).join('');
    this.root = el(`<div class="fsh-tpl">
<aside class="fsh-tpl-side">
<h3 class="fsh-tpl-head">${escapeHtml(t('FormShot templates'))}</h3>
<div class="fsh-tpl-list" data-src="builtin" role="listbox">${skeleton}</div>
<h3 class="fsh-tpl-head">${escapeHtml(t('Your templates'))}</h3>
<div class="fsh-tpl-list" data-src="user" role="listbox"></div>
<p class="fsh-tpl-empty" data-src="user"></p>
<form class="fsh-tpl-capture" autocomplete="off">
<label class="fsh-tpl-capture-label">${escapeHtml(t('Capture from this scene'))}</label>
<div class="fsh-tpl-capture-row"><input class="fsh-input" type="text" maxlength="80" spellcheck="false" placeholder="${escapeHtml(t('Template name'))}" data-no-i18n>
<button type="submit" class="fsh-btn is-sm">${escapeHtml(t('Capture'))}</button></div>
</form>
</aside>
<section class="fsh-tpl-main">
<div class="fsh-tpl-view">
<header class="fsh-tpl-title"><h3 class="fsh-tpl-name" data-no-i18n></h3><span class="fsh-tpl-badge"></span></header>
<p class="fsh-tpl-desc" data-no-i18n></p>
<div class="fsh-tpl-scope" role="radiogroup" aria-label="${escapeHtml(t('Parts to dress'))}">
<button type="button" class="fsh-tpl-seg" role="radio" data-scope="selection"></button>
<button type="button" class="fsh-tpl-seg" role="radio" data-scope="scene">${escapeHtml(t('Whole scene'))}</button>
</div>
<p class="fsh-tpl-counts fsh-tabular" role="status" data-no-i18n></p>
<div class="fsh-tpl-panes">
<div class="fsh-tpl-pane"><h4 class="fsh-tpl-sub">${escapeHtml(t('What applying changes'))}</h4><ul class="fsh-tpl-preview"></ul></div>
<div class="fsh-tpl-pane"><h4 class="fsh-tpl-sub">${escapeHtml(t('Rules, first match wins'))}</h4><ol class="fsh-tpl-rules"></ol></div>
</div>
<div class="fsh-tpl-actions">
<button type="button" class="fsh-btn is-danger fsh-tpl-remove">${escapeHtml(t('Remove template'))}</button>
<span class="fsh-tpl-gap"></span>
<button type="button" class="fsh-btn fsh-tpl-edit"></button>
<button type="button" class="fsh-btn is-primary fsh-tpl-apply">${escapeHtml(t('Apply'))}</button>
</div>
</div>
<div class="fsh-tpl-editor" hidden></div>
<p class="fsh-tpl-said" role="status" data-no-i18n></p>
</section>
</div>`);
    this.dialog.body.appendChild(this.root);
    this.editor = new RuleEditor(q(this.root, '.fsh-tpl-editor'), {
      save: (draft) => this.save(draft),
      cancel: () => this.showEditor(false),
    });
    this.dialog.action('Close', () => this.dialog.close());
    this.dialog.onClose = () => this.onClosed();
    try { this.scope = localStorage.getItem(SCOPE_KEY) === 'selection' ? 'selection' : 'scene'; } catch { this.scope = 'scene'; }
    this.wire();
  }

  async open(): Promise<void> {
    this.dialog.open();
    this.paint();
    await Promise.all([this.loadSelection(), this.loadList()]);
    if (!this.currentId && this.list.length) this.pick(this.list[0].id);
    void this.loadPresets();
  }

  private say(text: string, error = false): void {
    const p = q(this.root, '.fsh-tpl-said');
    setText(p, text);
    setClass(p, 'is-error', error);
  }

  private wire(): void {
    for (const list of Array.from(this.root.querySelectorAll<HTMLElement>('.fsh-tpl-list'))) {
      list.addEventListener('click', (e) => {
        const row = (e.target as HTMLElement).closest<HTMLElement>('.fsh-tpl-item');
        if (row?.dataset.key) this.pick(row.dataset.key);
      });
    }
    for (const b of Array.from(this.root.querySelectorAll<HTMLButtonElement>('.fsh-tpl-seg'))) {
      b.addEventListener('click', () => {
        if (b.disabled) return;
        this.scope = b.dataset.scope === 'selection' ? 'selection' : 'scene';
        try { localStorage.setItem(SCOPE_KEY, this.scope); } catch { this.scope = b.dataset.scope === 'selection' ? 'selection' : 'scene'; }
        this.paint();
        void this.loadPreview();
      });
    }
    q(this.root, '.fsh-tpl-apply').addEventListener('click', () => void this.apply());
    q(this.root, '.fsh-tpl-edit').addEventListener('click', () => this.edit());
    q(this.root, '.fsh-tpl-remove').addEventListener('click', () => void this.remove());
    q<HTMLFormElement>(this.root, '.fsh-tpl-capture').addEventListener('submit', (e) => { e.preventDefault(); void this.capture(); });
  }

  private async loadSelection(): Promise<void> {
    try {
      const s = obj(await api.dispatch(TEMPLATE_CMD.summary, {}));
      const sel = Array.isArray(s.selection) ? s.selection.map(str).filter(Boolean) : [];
      this.selection = sel;
    } catch {
      this.selection = [];
    }
    if (!this.selection.length) this.scope = 'scene';
    this.paint();
  }

  private async loadList(): Promise<void> {
    try {
      this.list = parseList(await api.dispatch(TEMPLATE_CMD.list, {}));
      keepCount(this.list.filter((x) => x.source === 'builtin').length);
    } catch (err) {
      this.say(t('The templates could not be listed: {reason}', { reason: errorText(err) }), true);
    }
    this.paintList();
  }

  private async loadPresets(): Promise<void> {
    if (this.presets.length) return;
    try { this.presets = parsePresets(await api.dispatch(TEMPLATE_CMD.presets, {})); } catch { this.presets = []; }
    this.editor.setPresets(this.presets);
  }

  private pick(id: string): void {
    if (id === this.currentId && this.current) return;
    this.currentId = id;
    this.current = null;
    this.preview = null;
    this.showEditor(false);
    this.say('');
    this.paintList();
    this.paint();
    void this.loadCurrent();
  }

  private async loadCurrent(): Promise<void> {
    const token = ++this.token;
    const id = this.currentId;
    try {
      const got = parseTemplate(await api.dispatch(TEMPLATE_CMD.get, { id }));
      if (token !== this.token) return;
      this.current = got;
    } catch (err) {
      if (token !== this.token) return;
      this.say(errorText(err), true);
    }
    this.paint();
    await this.loadPreview();
  }

  private async loadPreview(): Promise<void> {
    const id = this.currentId;
    if (!id) return;
    const token = ++this.token;
    const args: Record<string, unknown> = { id };
    if (this.scope === 'selection' && this.selection.length) args.parts = this.selection;
    try {
      const p = parsePreview(await api.dispatch(TEMPLATE_CMD.preview, args));
      if (token !== this.token) return;
      this.preview = p;
    } catch (err) {
      if (token !== this.token) return;
      this.preview = null;
      this.say(errorText(err), true);
    }
    this.paint();
  }

  private paintList(): void {
    for (const src of ['builtin', 'user'] as const) {
      const host = q(this.root, `.fsh-tpl-list[data-src="${src}"]`);
      const items = this.list.filter((x) => x.source === src);
      patchList(host, items, {
        key: (x) => x.id,
        create: () => el('<div class="fsh-tpl-item" role="option" tabindex="-1"><span class="fsh-tpl-item-name" data-no-i18n></span><span class="fsh-tpl-item-sub" data-no-i18n></span></div>'),
        update: () => undefined,
      });
      for (const row of Array.from(host.children) as HTMLElement[]) {
        const x = items.find((i) => i.id === row.dataset.key);
        if (!x) continue;
        setText(q(row, '.fsh-tpl-item-name'), x.name);
        const sub = !x.valid ? (x.error || t('This template does not validate.'))
          : x.missing.length ? t('{n} presets are missing from the library', { n: x.missing.length })
          : x.rules === 1 ? t('One rule') : t('{n} rules', { n: x.rules });
        setText(q(row, '.fsh-tpl-item-sub'), sub);
        setClass(row, 'is-invalid', !x.valid || x.missing.length > 0);
        setAttr(row, 'aria-selected', x.id === this.currentId ? 'true' : 'false');
      }
      if (src === 'user') {
        const empty = q(this.root, '.fsh-tpl-empty[data-src="user"]');
        setText(empty, items.length ? '' : t('None yet. Capture the materials of this scene, or edit a copy of a FormShot template.'));
        setHidden(empty, items.length > 0);
      }
    }
  }

  private paint(): void {
    const cur = this.current;
    const info = this.list.find((x) => x.id === this.currentId);
    setText(q(this.root, '.fsh-tpl-name'), cur?.name ?? info?.name ?? '');
    setText(q(this.root, '.fsh-tpl-badge'), (cur?.source ?? info?.source) === 'user' ? t('Yours') : (cur || info) ? t('FormShot') : '');
    setText(q(this.root, '.fsh-tpl-desc'), cur?.description ?? info?.description ?? '');
    const selBtn = q<HTMLButtonElement>(this.root, '.fsh-tpl-seg[data-scope="selection"]');
    setText(selBtn, this.selection.length ? t('Selected parts ({n})', { n: this.selection.length }) : t('Selected parts'));
    setDisabled(selBtn, this.selection.length === 0);
    setTitle(selBtn, this.selection.length ? '' : t('Select parts in the scene first; the template then dresses only them.'));
    for (const b of Array.from(this.root.querySelectorAll<HTMLElement>('.fsh-tpl-seg'))) setAttr(b, 'aria-checked', b.dataset.scope === this.scope ? 'true' : 'false');

    const p = this.preview;
    setText(q(this.root, '.fsh-tpl-counts'), !p ? (this.currentId ? t('Looking at the parts...') : '')
      : t('{matched} of {total} parts match a rule; {changes} would change.', { matched: p.matched, total: p.total, changes: p.changes }));
    patchList(q(this.root, '.fsh-tpl-preview'), p?.parts ?? [], {
      key: (x) => x.id,
      create: () => el(`<li class="fsh-tpl-part"><span class="fsh-tpl-part-name" data-no-i18n></span><span class="fsh-tpl-part-from" data-no-i18n></span><span class="fsh-tpl-part-arrow">${icon('chevronRight', 12)}</span><span class="fsh-tpl-part-to" data-no-i18n></span></li>`),
      update: () => undefined,
    });
    for (const li of Array.from(q(this.root, '.fsh-tpl-preview').children) as HTMLElement[]) {
      const x = p?.parts.find((i) => i.id === li.dataset.key);
      if (!x) continue;
      const from = x.source || x.current || t('Default material');
      const to = x.rule === null ? t('No rule matches') : x.changes ? x.target : t('{name} already', { name: x.target });
      setText(q(li, '.fsh-tpl-part-name'), x.name);
      setText(q(li, '.fsh-tpl-part-from'), from);
      setText(q(li, '.fsh-tpl-part-to'), to);
      setTitle(li, `${x.name}: ${from} > ${to}`);
      setClass(li, 'is-same', !x.changes);
    }
    const rules = cur?.rules ?? [];
    patchList(q(this.root, '.fsh-tpl-rules'), rules.map((r, i) => ({ r, i })), {
      key: ({ i }) => String(i),
      create: () => el('<li class="fsh-tpl-rule"><span class="fsh-tpl-rule-when" data-no-i18n></span><span class="fsh-tpl-rule-then" data-no-i18n></span></li>'),
      update: () => undefined,
    });
    Array.from(q(this.root, '.fsh-tpl-rules').children).forEach((li, i) => {
      const r = rules[i];
      if (!r) return;
      setText(q(li as HTMLElement, '.fsh-tpl-rule-when'), ruleText(r));
      setText(q(li as HTMLElement, '.fsh-tpl-rule-then'), r.error ? r.error : targetLabel(r));
      setClass(li as HTMLElement, 'is-invalid', r.error !== '');
    });

    const user = (cur?.source ?? info?.source) === 'user';
    const applyBtn = q<HTMLButtonElement>(this.root, '.fsh-tpl-apply');
    const canApply = !!cur && canRun(TEMPLATE_CMD.apply) && !!p && p.changes > 0 && !this.busy;
    setDisabled(applyBtn, !canApply);
    setTitle(applyBtn, canApply ? t('Apply as one undo step') : !canRun(TEMPLATE_CMD.apply) ? why(TEMPLATE_CMD.apply) : p && p.changes === 0 ? t('Nothing would change.') : '');
    const editBtn = q<HTMLButtonElement>(this.root, '.fsh-tpl-edit');
    setText(editBtn, user ? t('Edit rules') : t('Edit a copy'));
    setDisabled(editBtn, !cur);
    const removeBtn = q<HTMLButtonElement>(this.root, '.fsh-tpl-remove');
    setHidden(removeBtn, !user);
    setDisabled(removeBtn, this.busy);
  }

  private async apply(): Promise<void> {
    const cur = this.current;
    if (!cur || this.busy) return;
    this.busy = true;
    this.paint();
    const args: Record<string, unknown> = { id: cur.id };
    if (this.scope === 'selection' && this.selection.length) args.parts = this.selection;
    const out = obj(await run(TEMPLATE_CMD.apply, args));
    this.busy = false;
    if (Object.keys(out).length) {
      const changed = typeof out.changed === 'number' ? out.changed : 0;
      const made = Array.isArray(out.materials_created) ? out.materials_created.length : 0;
      this.say(t('Applied {name}: {changed} parts changed, {made} materials made. Undo puts the old materials back.', { name: cur.name, changed, made }));
    }
    await this.loadPreview();
  }

  private edit(): void {
    const cur = this.current;
    if (!cur) return;
    const draft: Template = cur.source === 'user' ? structuredClone(cur) : { ...structuredClone(cur), id: '', source: 'user', name: t('{name} copy', { name: cur.name }) };
    this.editor.load(draft, this.presets);
    this.showEditor(true);
  }

  private showEditor(on: boolean): void {
    setHidden(q(this.root, '.fsh-tpl-view'), on);
    setHidden(q(this.root, '.fsh-tpl-editor'), !on);
  }

  private async save(draft: Template): Promise<string> {
    const args: Record<string, unknown> = { name: draft.name.trim(), description: draft.description.trim(), rules: draft.rules.map(ruleArgs) };
    if (draft.id && draft.source === 'user') args.id = draft.id;
    if (!canRun(TEMPLATE_CMD.save)) return why(TEMPLATE_CMD.save);
    try {
      const out = obj(await api.dispatch(TEMPLATE_CMD.save, args));
      const id = str(out.id) || draft.id;
      await this.loadList();
      this.showEditor(false);
      this.currentId = '';
      this.pick(id || this.list.filter((x) => x.source === 'user').slice(-1)[0]?.id || '');
      this.say(t('Saved {name}.', { name: str(args.name) }));
      return '';
    } catch (err) {
      return errorText(err);
    }
  }

  private async remove(): Promise<void> {
    const cur = this.current;
    if (!cur || cur.source !== 'user') return;
    const sure = await confirmDialog(t('Remove template?'), t('{name} is deleted from your templates. This cannot be undone.', { name: cur.name }), { ok: 'Remove', danger: true });
    if (!sure) return;
    try {
      await api.dispatch(TEMPLATE_CMD.remove, { id: cur.id });
      toast(t('Removed the template {name}.', { name: cur.name }));
      this.currentId = '';
      this.current = null;
      await this.loadList();
      if (this.list.length) this.pick(this.list[0].id);
    } catch (err) {
      this.say(errorText(err), true);
    }
  }

  private async capture(): Promise<void> {
    const input = q<HTMLInputElement>(this.root, '.fsh-tpl-capture input');
    const name = input.value.trim();
    if (!name) { input.focus(); this.say(t('Name the template first.'), true); return; }
    try {
      const out = obj(await api.dispatch(TEMPLATE_CMD.capture, { name }));
      const draft = parseTemplate({ ...out, id: '', source: 'user' });
      if (!draft.rules.length) { this.say(t('No part in this scene has a material name to capture.'), true); return; }
      input.value = '';
      this.editor.load(draft, this.presets);
      this.showEditor(true);
      const notes = Array.isArray(out.notes) ? out.notes.map(str).filter(Boolean) : [];
      this.say(notes.length ? notes.join(' ') : t('Captured {n} rules. Change them if you like, then save.', { n: draft.rules.length }));
    } catch (err) {
      this.say(errorText(err), true);
    }
  }
}
