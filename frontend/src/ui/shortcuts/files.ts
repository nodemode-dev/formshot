import { Dialog } from '../../shell/dialog';
import { el, q, setText } from '../../shell/dom';
import { t } from '../../i18n';
import type { ImportReport, Skip } from './keymap';

export const KEYMAP_FILE = 'formshot-keymap.json';

export function download(name: string, text: string): void {
  const url = URL.createObjectURL(new Blob([text], { type: 'application/json' }));
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  a.hidden = true;
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export function pickText(): Promise<{ name: string; text: string } | null> {
  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = '.json,application/json';
    input.hidden = true;
    let done = false;
    const finish = (v: { name: string; text: string } | null): void => { if (done) return; done = true; input.remove(); resolve(v); };
    input.addEventListener('change', () => {
      const f = input.files?.[0];
      if (!f) { finish(null); return; }
      f.text().then((text) => finish({ name: f.name, text }), () => finish(null));
    });
    input.addEventListener('cancel', () => finish(null));
    document.body.appendChild(input);
    input.click();
  });
}

const REASONS: Record<Skip['reason'], string> = {
  command: 'No such command in this version',
  chord: 'Not a key combination FormShot can use',
  twice: 'Already given to another command in this file',
  many: 'More than four shortcuts for one command',
  value: 'Not a list of keys',
};

export function showReport(name: string, report: ImportReport, format: (combo: string) => string): void {
  const d = new Dialog('Key map imported', 'wide');
  d.scrim.classList.add('fsh-keys-report');
  const lead = document.createElement('p');
  lead.textContent = t('{name}: {n} commands set, {m} entries skipped.', { name, n: report.applied, m: report.skipped.length });
  d.body.appendChild(lead);
  const list = el('<div class="fsh-keys-skips" role="list"></div>');
  for (const s of report.skipped) {
    const row = el('<div class="fsh-keys-skip" role="listitem"><span class="fsh-keys-skip-id" translate="no"></span><span class="fsh-keys-skip-keys fsh-tabular" data-no-i18n></span><span class="fsh-keys-skip-why"></span></div>');
    setText(q(row, '.fsh-keys-skip-id'), s.id);
    const shown = s.reason === 'twice' || s.reason === 'many' ? format(s.keys) : s.keys;
    setText(q(row, '.fsh-keys-skip-keys'), shown);
    setText(q(row, '.fsh-keys-skip-why'), t(REASONS[s.reason]));
    list.appendChild(row);
  }
  d.body.appendChild(list);
  d.action('OK', () => d.close(), 'primary');
  d.open();
}
