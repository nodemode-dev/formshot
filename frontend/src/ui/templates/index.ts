import './templates.css';
import { api } from '../../shell/api';
import { canRun } from '../../shell/commands';
import { el, escapeHtml, q, setDisabled } from '../../shell/dom';
import { registerCommands, registerMenu } from '../../shell/registry';
import { t } from '../../i18n';
import { TemplateDialog } from './dialog';
import { parseList, TEMPLATE_CMD } from './model';

export const OPEN_TEMPLATES = 'templates.open';
export const IMPORT_HOOK = 'templates.sheet';
const IMPORT_KEY = 'formshot.templates.import';

let open: TemplateDialog | null = null;
let registered = false;

function storedChoice(): string {
  try { return localStorage.getItem(IMPORT_KEY) ?? ''; } catch { return ''; }
}

function keepChoice(id: string): void {
  try { localStorage.setItem(IMPORT_KEY, id); } catch { return; }
}

function importRow(host: HTMLElement): void {
  if (host.querySelector('[data-o="template"]')) return;
  const row = el(`<label class="fsh-imp-row fsh-tpl-import"><span>${escapeHtml(t('Material template'))}</span><select class="fsh-input" data-o="template"><option value="">${escapeHtml(t('No template'))}</option></select></label>`);
  host.insertBefore(row, host.querySelector('.fsh-imp-cad'));
  const select = q<HTMLSelectElement>(row, 'select');
  select.title = t('Dress the imported parts with a material template, in the same undo step as the import.');
  select.addEventListener('change', () => keepChoice(select.value));
  setDisabled(select, true);
  void api.dispatch(TEMPLATE_CMD.list, {}).then((raw) => {
    const list = parseList(raw).filter((x) => x.valid && !x.missing.length);
    for (const x of list) {
      const o = document.createElement('option');
      o.value = x.id;
      o.textContent = x.source === 'user' ? t('{name} (yours)', { name: x.name }) : x.name;
      select.appendChild(o);
    }
    const kept = storedChoice();
    if (list.some((x) => x.id === kept)) select.value = kept;
  }).catch(() => undefined).finally(() => setDisabled(select, false));
}

export function registerTemplates(): void {
  if (registered) return;
  registered = true;
  registerCommands([
    {
      id: OPEN_TEMPLATES, label: 'Material Templates...', group: 'Scene', icon: 'material',
      description: 'Dress parts by their material or part names with saved rules: preview, apply, capture and edit templates.',
      enabled: () => canRun(TEMPLATE_CMD.list),
      run: () => {
        if (open) return;
        open = new TemplateDialog(() => { open = null; });
        return open.open();
      },
    },
    {
      id: IMPORT_HOOK, label: 'Template Choice in the Import Sheet', group: 'File', palette: false,
      run: (args) => { const host = args?.options; if (host instanceof HTMLElement) importRow(host); },
    },
  ]);
  registerMenu({ id: 'scene', items: [{ command: OPEN_TEMPLATES, section: 3 }] });
}
