import { Dialog } from '../../shell/dialog';
import { el, q, setDisabled, setHidden, setText } from '../../shell/dom';
import { t } from '../../i18n';
import { PLUGIN_ID, type PluginInfo } from './service';

export function askNewId(taken: (id: string) => boolean): Promise<string | null> {
  return new Promise((resolve) => {
    const d = new Dialog('New Plugin');
    let done = false;
    const body = el(`<div class="fsh-plg-form">
<label class="fsh-plg-form-row"><span class="fsh-plg-form-label"></span><input class="fsh-input" type="text" spellcheck="false" autocomplete="off" maxlength="64" data-no-i18n></label>
<p class="fsh-plg-form-help"></p>
</div>`);
    setText(q(body, '.fsh-plg-form-label'), t('Plugin id'));
    const input = q<HTMLInputElement>(body, 'input');
    input.placeholder = 'my-plugin';
    const help = q(body, '.fsh-plg-form-help');
    const hint = t('Lowercase letters, digits and dashes. The new plugin starts as a copy of the template in your plugins folder.');
    setText(help, hint);
    d.body.appendChild(body);
    d.onClose = () => { if (!done) resolve(null); };
    d.action('Cancel', () => d.close());
    const ok = d.action('Create', () => {
      const id = input.value.trim();
      if (!valid(id)) return;
      done = true;
      resolve(id);
      d.close();
    }, 'primary');
    const valid = (id: string): boolean => PLUGIN_ID.test(id) && !taken(id);
    const check = (): void => {
      const id = input.value.trim();
      setDisabled(ok, !valid(id));
      setText(help, id && !PLUGIN_ID.test(id) ? t('Use lowercase letters, digits and single dashes only.') : id && taken(id) ? t('A plugin with this id is already there.') : hint);
    };
    input.addEventListener('input', check);
    input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); ok.click(); } });
    check();
    d.open();
    input.focus();
  });
}

export function askExample(examples: readonly PluginInfo[]): Promise<string | null> {
  return new Promise((resolve) => {
    const d = new Dialog('Add Example');
    let done = false;
    const body = el(`<div class="fsh-plg-form">
<label class="fsh-plg-form-row"><span class="fsh-plg-form-label"></span><select class="fsh-input" data-no-i18n></select><input class="fsh-input" type="text" spellcheck="false" autocomplete="off" maxlength="64" data-no-i18n></label>
<p class="fsh-plg-form-help"></p>
</div>`);
    setText(q(body, '.fsh-plg-form-label'), t('Example'));
    const select = q<HTMLSelectElement>(body, 'select');
    const input = q<HTMLInputElement>(body, 'input');
    const help = q(body, '.fsh-plg-form-help');
    for (const p of examples) {
      const o = document.createElement('option');
      o.value = p.id;
      o.textContent = p.name === p.id ? p.id : `${p.name} (${p.id})`;
      select.appendChild(o);
    }
    setHidden(select, examples.length === 0);
    setHidden(input, examples.length > 0);
    input.placeholder = 'anodised-metal';
    const describe = (): void => {
      const p = examples.find((x) => x.id === select.value);
      setText(help, examples.length === 0
        ? t('Type the id of an example from the plugins folder of FormShot.')
        : (p?.description ? `${p.description} ` : '') + t('A copy goes into your plugins folder, where you can change it.'));
    };
    select.addEventListener('change', describe);
    describe();
    d.body.appendChild(body);
    d.onClose = () => { if (!done) resolve(null); };
    d.action('Cancel', () => d.close());
    const ok = d.action('Add', () => {
      const id = examples.length ? select.value : input.value.trim();
      if (!PLUGIN_ID.test(id)) return;
      done = true;
      resolve(id);
      d.close();
    }, 'primary');
    const check = (): void => setDisabled(ok, examples.length === 0 && !PLUGIN_ID.test(input.value.trim()));
    input.addEventListener('input', check);
    check();
    d.open();
    (examples.length ? select : input).focus();
  });
}
