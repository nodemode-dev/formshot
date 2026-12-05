import { textFieldFocused } from '../../shell/dom';
import { getCommand } from '../../shell/registry';

const INTERACTIVE = [
  'button', 'a[href]', 'input', 'select', 'textarea', 'summary', '[contenteditable]', '[tabindex]',
  '[role="button"]', '[role="tab"]', '[role="checkbox"]', '[role="switch"]', '[role="menuitem"]', '[role="option"]',
  '[role="slider"]', '[role="radio"]', '[role="spinbutton"]', '[role="treeitem"]', '[role="row"]', '[role="gridcell"]',
].join(', ');
const STRICT_CODES = new Set(['Space', 'Tab', 'Enter', 'NumpadEnter']);

let current: KeyboardEvent | null = null;
let clearTimer = 0;

export function watchKeys(): void {
  window.addEventListener('keydown', (e) => {
    current = e;
    window.clearTimeout(clearTimer);
    clearTimer = window.setTimeout(() => { current = null; }, 0);
  }, true);
}

export function keyAllowed(): boolean {
  const e = current;
  if (!e) return true;
  if (e.repeat || textFieldFocused()) return false;
  if (document.querySelector('#overlay-root .fsh-scrim:not([hidden])')) return false;
  const a = document.activeElement;
  const el = a instanceof HTMLElement && a !== document.body && a !== document.documentElement ? a : null;
  if (!el) return true;
  if (el.closest('#overlay-root, #fsh-dock, #fsh-home')) return false;
  if (!STRICT_CODES.has(e.code)) return true;
  if (!el.closest('#fsh-viewport') || el.closest('.fsh-tl-host')) return false;
  return !el.matches(INTERACTIVE);
}

export function gateCommand(id: string): void {
  const cmd = getCommand(id);
  if (!cmd) return;
  const prev = cmd.enabled;
  cmd.enabled = prev ? () => keyAllowed() && prev() : keyAllowed;
}
