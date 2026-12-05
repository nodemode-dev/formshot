import { Dialog } from '../../shell/dialog';
import { setTitle } from '../../shell/dom';

export type Answer = 'swap' | 'replace' | null;

export interface ConflictAsk {
  title: string;
  lines: string[];
  swap: string | null;
  swapOff?: string;
  replace: string;
}

export function askConflict(ask: ConflictAsk): Promise<Answer> {
  return new Promise((resolve) => {
    const d = new Dialog(ask.title);
    d.scrim.classList.add('fsh-keys-conflict');
    let answer: Answer = null;
    for (const line of ask.lines) {
      const p = document.createElement('p');
      p.textContent = line;
      d.body.appendChild(p);
    }
    d.onClose = () => resolve(answer);
    d.action('Cancel', () => d.close());
    const replace = d.action('Replace', () => { answer = 'replace'; d.close(); }, ask.swap ? 'plain' : 'primary');
    setTitle(replace, ask.replace);
    if (ask.swap !== null || ask.swapOff) {
      const swap = d.action('Swap', () => { answer = 'swap'; d.close(); }, ask.swap ? 'primary' : 'plain');
      setTitle(swap, ask.swap ?? ask.swapOff ?? '');
      swap.disabled = ask.swap === null;
    }
    d.open();
    if (!ask.swap) replace.focus();
  });
}
