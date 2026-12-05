import { Dialog } from '../../shell/dialog';
import { el, q, setText } from '../../shell/dom';
import { t } from '../../i18n';

export function askName(title: string, initial: string, ok: string): Promise<string | null> {
  return new Promise((resolve) => {
    const d = new Dialog(title);
    const form = el(`<label class="fsh-wsp-field"><span></span><input class="fsh-input" type="text" maxlength="80" spellcheck="false"></label>`);
    setText(q(form, 'span'), t('Name'));
    const input = q<HTMLInputElement>(form, 'input');
    input.value = initial;
    d.body.appendChild(form);
    let answered = false;
    const go = (): void => {
      const name = input.value.trim();
      if (!name) { input.focus(); return; }
      answered = true;
      resolve(name);
      d.close();
    };
    d.onClose = () => { if (!answered) resolve(null); };
    input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); go(); } });
    d.action('Cancel', () => d.close());
    d.action(ok, go, 'primary');
    d.open();
    input.select();
  });
}
