import { el, escapeHtml, patchList, q, setDisabled, setHidden, setText, setValue } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { FIELDS, fieldLabel, type PresetInfo, type Template, type TemplateRule } from './model';

const KEEP = '@keep';
const PATTERN_HINT = '*abs*black*';

export interface EditorHooks {
  save(draft: Template): Promise<string>;
  cancel(): void;
}

interface Row { uid: number; rule: TemplateRule }

export class RuleEditor {
  private draft: Template | null = null;
  private rows: Row[] = [];
  private uid = 0;
  private presetHtml = '';
  private presets: PresetInfo[] = [];
  private saving = false;
  private readonly list: HTMLElement;
  private readonly nameInput: HTMLInputElement;
  private readonly descInput: HTMLTextAreaElement;
  private readonly error: HTMLElement;
  private readonly saveBtn: HTMLButtonElement;

  constructor(host: HTMLElement, private readonly hooks: EditorHooks) {
    const root = el(`<div class="fsh-tpl-ed">
<label class="fsh-tpl-ed-row"><span>${escapeHtml(t('Template name'))}</span><input class="fsh-input" type="text" maxlength="80" spellcheck="false" data-no-i18n></label>
<label class="fsh-tpl-ed-row"><span>${escapeHtml(t('What it is for'))}</span><textarea class="fsh-input" rows="2" maxlength="500" data-no-i18n></textarea></label>
<h4 class="fsh-tpl-sub">${escapeHtml(t('Rules, first match wins'))}</h4>
<div class="fsh-tpl-ed-legend" aria-hidden="true"><span>${escapeHtml(t('Look at'))}</span><span>${escapeHtml(t('Pattern'))}</span><span>${escapeHtml(t('Material it gets'))}</span></div>
<ol class="fsh-tpl-ed-rules"></ol>
<button type="button" class="fsh-btn is-sm fsh-tpl-ed-add">${icon('plus', 14)}<span>${escapeHtml(t('Add rule'))}</span></button>
<p class="fsh-tpl-ed-error" role="alert" data-no-i18n></p>
<div class="fsh-tpl-actions"><span class="fsh-tpl-gap"></span><button type="button" class="fsh-btn fsh-tpl-ed-cancel">${escapeHtml(t('Cancel'))}</button><button type="button" class="fsh-btn is-primary fsh-tpl-ed-save">${escapeHtml(t('Save template'))}</button></div>
</div>`);
    host.appendChild(root);
    this.list = q(root, '.fsh-tpl-ed-rules');
    this.nameInput = q<HTMLInputElement>(root, 'input');
    this.descInput = q<HTMLTextAreaElement>(root, 'textarea');
    this.error = q(root, '.fsh-tpl-ed-error');
    this.saveBtn = q<HTMLButtonElement>(root, '.fsh-tpl-ed-save');
    q(root, '.fsh-tpl-ed-add').addEventListener('click', () => this.add());
    q(root, '.fsh-tpl-ed-cancel').addEventListener('click', () => this.hooks.cancel());
    this.saveBtn.addEventListener('click', () => void this.save());
    this.list.addEventListener('input', (e) => this.onInput(e));
    this.list.addEventListener('change', (e) => this.onInput(e));
    this.list.addEventListener('click', (e) => this.onClick(e));
    root.addEventListener('keydown', (e) => { if (e.key !== 'Escape') e.stopPropagation(); });
  }

  setPresets(presets: readonly PresetInfo[]): void {
    this.presets = [...presets];
    const groups = new Map<string, PresetInfo[]>();
    for (const p of presets) { const g = groups.get(p.category) ?? []; g.push(p); groups.set(p.category, g); }
    this.presetHtml = [...groups].map(([cat, list]) => `<optgroup label="${escapeHtml(cat)}">${list.map((p) => `<option value="${escapeHtml(p.id)}">${escapeHtml(p.name)}</option>`).join('')}</optgroup>`).join('');
    if (this.draft) for (const li of Array.from(this.list.children) as HTMLElement[]) this.fillTarget(li, this.rowOf(li)?.rule);
  }

  load(draft: Template, presets: readonly PresetInfo[]): void {
    if (presets.length && presets.length !== this.presets.length) this.setPresets(presets);
    this.draft = draft;
    this.rows = draft.rules.map((rule) => ({ uid: ++this.uid, rule: { ...rule } }));
    this.nameInput.value = draft.name;
    this.descInput.value = draft.description;
    setText(this.error, '');
    this.list.replaceChildren();
    this.paint();
    this.nameInput.focus();
  }

  private rowOf(li: HTMLElement | null): Row | undefined {
    return li ? this.rows.find((r) => String(r.uid) === li.dataset.key) : undefined;
  }

  private fillTarget(li: HTMLElement, rule: TemplateRule | undefined): void {
    if (!rule) return;
    const sel = q<HTMLSelectElement>(li, '[data-f="target"]');
    const keep = rule.material ? `<option value="${KEEP}">${escapeHtml(t('Keep this material: {name}', { name: rule.materialName || t('stored material') }))}</option>` : '';
    const known = !rule.preset || this.presets.some((p) => p.id === rule.preset);
    const extra = known ? '' : `<option value="${escapeHtml(rule.preset)}">${escapeHtml(rule.presetName || rule.preset)}</option>`;
    const none = !rule.preset && !rule.material ? `<option value="">${escapeHtml(t('Pick a library material'))}</option>` : '';
    const html = none + keep + extra + this.presetHtml;
    if (sel.dataset.html !== html) { sel.innerHTML = html; sel.dataset.html = html; }
    sel.value = rule.preset || (rule.material ? KEEP : '');
  }

  private paintRow(li: HTMLElement, row: Row, i: number): void {
    const r = row.rule;
    setValue(q<HTMLSelectElement>(li, '[data-f="field"]'), r.field);
    const key = q<HTMLInputElement>(li, '[data-f="key"]');
    setValue(key, r.key);
    setHidden(key, r.field !== 'metadata');
    setValue(q<HTMLInputElement>(li, '[data-f="pattern"]'), r.pattern);
    this.fillTarget(li, r);
    setDisabled(q<HTMLButtonElement>(li, '[data-op="up"]'), i === 0);
  }

  private paint(): void {
    const fields = FIELDS.map((f) => `<option value="${f}">${escapeHtml(fieldLabel(f, ''))}</option>`).join('');
    patchList(this.list, this.rows, {
      key: (r) => String(r.uid),
      create: () => {
        const li = el(`<li class="fsh-tpl-ed-rule">
<span class="fsh-tpl-ed-when"><select class="fsh-input" data-f="field" aria-label="${escapeHtml(t('Look at'))}">${fields}</select><input class="fsh-input" data-f="key" type="text" spellcheck="false" placeholder="source.node" aria-label="${escapeHtml(t('Part data key'))}" data-no-i18n></span>
<input class="fsh-input" data-f="pattern" type="text" spellcheck="false" placeholder="${PATTERN_HINT}" aria-label="${escapeHtml(t('Pattern'))}" data-no-i18n>
<select class="fsh-input" data-f="target" aria-label="${escapeHtml(t('Material it gets'))}" data-no-i18n></select>
<span class="fsh-tpl-ed-tools"><button type="button" class="fsh-icon-btn" data-op="up" aria-label="${escapeHtml(t('Move rule up'))}" title="${escapeHtml(t('Move rule up'))}">${icon('chevronUp', 14)}</button><button type="button" class="fsh-icon-btn" data-op="remove" aria-label="${escapeHtml(t('Remove rule'))}" title="${escapeHtml(t('Remove rule'))}">${icon('trash', 14)}</button></span>
</li>`);
        return li;
      },
      update: () => undefined,
    });
    Array.from(this.list.children).forEach((li, i) => { const row = this.rows[i]; if (row) this.paintRow(li as HTMLElement, row, i); });
    setDisabled(this.saveBtn, this.saving);
  }

  private add(): void {
    this.rows.push({ uid: ++this.uid, rule: { field: 'material', key: '', pattern: '', preset: '', presetName: '', material: null, materialName: '', error: '' } });
    this.paint();
    (this.list.lastElementChild?.querySelector<HTMLInputElement>('[data-f="pattern"]'))?.focus();
  }

  private onInput(e: Event): void {
    const target = e.target as HTMLInputElement | HTMLSelectElement;
    const li = target.closest<HTMLElement>('.fsh-tpl-ed-rule');
    const row = this.rowOf(li);
    if (!li || !row) return;
    const r = row.rule;
    const f = target.dataset.f;
    if (f === 'field') { r.field = target.value === 'part' ? 'part' : target.value === 'metadata' ? 'metadata' : 'material'; this.paintRow(li, row, this.rows.indexOf(row)); }
    else if (f === 'key') r.key = target.value;
    else if (f === 'pattern') r.pattern = target.value;
    else if (f === 'target' && e.type === 'change') {
      if (target.value === KEEP) r.preset = '';
      else { r.preset = target.value; r.presetName = this.presets.find((p) => p.id === target.value)?.name ?? ''; }
    }
  }

  private onClick(e: Event): void {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('[data-op]');
    const row = this.rowOf(b?.closest<HTMLElement>('.fsh-tpl-ed-rule') ?? null);
    if (!b || !row || b.disabled) return;
    const i = this.rows.indexOf(row);
    if (b.dataset.op === 'remove') this.rows.splice(i, 1);
    else if (b.dataset.op === 'up' && i > 0) this.rows.splice(i - 1, 0, ...this.rows.splice(i, 1));
    this.paint();
  }

  private problem(): string {
    if (!this.nameInput.value.trim()) return t('Name the template first.');
    if (!this.rows.length) return t('Add at least one rule.');
    for (const [i, { rule: r }] of this.rows.entries()) {
      if (!r.pattern.trim()) return t('Rule {n} has no pattern.', { n: i + 1 });
      if (r.field === 'metadata' && !r.key.trim()) return t('Rule {n} looks at part data but names no key.', { n: i + 1 });
      if (!r.preset && !r.material) return t('Rule {n} names no material.', { n: i + 1 });
    }
    return '';
  }

  private async save(): Promise<void> {
    if (!this.draft || this.saving) return;
    const why = this.problem();
    setText(this.error, why);
    if (why) return;
    this.saving = true;
    this.paint();
    const draft: Template = {
      ...this.draft,
      name: this.nameInput.value.trim(),
      description: this.descInput.value.trim(),
      rules: this.rows.map(({ rule }) => ({ ...rule, pattern: rule.pattern.trim(), key: rule.key.trim(), material: rule.preset ? null : rule.material })),
    };
    const err = await this.hooks.save(draft);
    this.saving = false;
    setText(this.error, err);
    this.paint();
  }
}
