import { Dialog } from '../../shell/dialog';
import { el, escapeHtml, q, setDisabled, setHidden, setText } from '../../shell/dom';
import { registerCommand } from '../../shell/registry';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { CATEGORIES, SAVE, categoryOfType, partMaterial, selectedParts } from './data';

export const SAVE_COMMAND = 'preset.saveSelected';

interface Source { key: string; name: string; type: string }

function selectedMaterial(ws: Workspace): Source | null {
  const summary = ws.client.summary;
  for (const id of selectedParts(summary)) {
    const key = partMaterial(summary, id);
    if (key === null) continue;
    const m = summary?.materials.find((x) => String(x.key) === key);
    return { key, name: typeof m?.name === 'string' ? m.name : key, type: typeof m?.type_id === 'string' ? m.type_id : '' };
  }
  return null;
}

export function registerSaveCommand(ws: Workspace, saved: () => void): void {
  registerCommand({
    id: SAVE_COMMAND,
    label: 'Save Selected Material to Library',
    group: 'Library',
    icon: 'plus',
    description: 'Keeps the material of the selected part as one of your own presets.',
    enabled: () => ws.canRun(SAVE) && selectedMaterial(ws) !== null,
    run: () => {
      const source = selectedMaterial(ws);
      if (!source) { toast('Select a part with a material first', 'error'); return; }
      openSaveSheet(ws, source, saved);
    },
  });
}

function openSaveSheet(ws: Workspace, source: Source, saved: () => void): void {
  const d = new Dialog('Save Material to Library');
  const options = CATEGORIES.map((c) => `<option value="${c}">${escapeHtml(t(c))}</option>`).join('');
  const form = el(`<form class="fsh-lib-save">
<label class="fsh-lib-save-row"><span>${escapeHtml(t('Name'))}</span><input class="fsh-input" name="name" type="text" maxlength="48" spellcheck="false" autocomplete="off" data-no-i18n></label>
<label class="fsh-lib-save-row"><span>${escapeHtml(t('Category'))}</span><select class="fsh-input" name="category">${options}</select></label>
<p class="fsh-note fsh-lib-save-error" role="alert" data-no-i18n hidden></p>
</form>`);
  d.body.appendChild(form);
  const name = q<HTMLInputElement>(form, 'input[name="name"]');
  const category = q<HTMLSelectElement>(form, 'select[name="category"]');
  const error = q(form, '.fsh-lib-save-error');
  name.value = source.name.slice(0, 48);
  category.value = categoryOfType(source.type) || 'Plastic';
  let busy = false;
  const submit = async (): Promise<void> => {
    if (busy) return;
    const label = name.value.trim();
    if (!label) { setText(error, t('Give the material a name')); setHidden(error, false); name.focus(); return; }
    busy = true;
    setDisabled(ok, true);
    try {
      await ws.client.dispatch(SAVE, { material: source.key, name: label, category: category.value });
    } catch (err) {
      busy = false;
      setDisabled(ok, false);
      setText(error, err instanceof Error ? err.message : String(err));
      setHidden(error, false);
      return;
    }
    d.close();
    toast(t('Saved {name} to your library', { name: label }));
    saved();
  };
  form.addEventListener('submit', (e) => { e.preventDefault(); void submit(); });
  d.action('Cancel', () => d.close());
  const ok = d.action('Save', submit, 'primary');
  d.open();
  name.select();
}
