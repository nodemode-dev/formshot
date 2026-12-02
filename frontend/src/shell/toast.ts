import { el } from './dom';
import { t } from '../i18n';

const timers = new WeakMap<Element, number>();

export interface ToastAction { label: string; run: () => void }
export type ToastKind = 'info' | 'error';

export function toastRoot(): HTMLElement {
  let root = document.getElementById('toast-root');
  if (!root) {
    root = el('<div id="toast-root" aria-live="polite"></div>');
    document.body.appendChild(root);
  }
  return root;
}

export function toast(text: string, kind: ToastKind = 'info', action?: ToastAction): void {
  const root = toastRoot();
  const shown = t(text);
  const ms = action ? 12000 : kind === 'error' ? 6000 : 3600;
  const cls = `fsh-toast${kind === 'error' ? ' is-error' : ''}${action ? ' has-action' : ''}`;
  const same = Array.from(root.children).find((n) => (n as HTMLElement).dataset.text === shown && n.className === cls);
  if (same) {
    window.clearTimeout(timers.get(same));
    timers.set(same, window.setTimeout(() => dismissToast(same), ms));
    return;
  }
  if (!action) {
    const node = el(`<div class="${cls}" role="status"></div>`);
    node.textContent = shown;
    node.dataset.text = shown;
    pushToast(root, node, ms);
    return;
  }
  const node = el(`<div class="${cls}" role="status"><span class="fsh-toast-text"></span><button class="fsh-btn is-ghost is-sm" type="button"></button></div>`);
  node.dataset.text = shown;
  const label = node.querySelector('.fsh-toast-text');
  const btn = node.querySelector('button');
  if (label) label.textContent = shown;
  if (btn) {
    btn.textContent = t(action.label);
    btn.addEventListener('click', () => { dismissToast(node); action.run(); });
  }
  pushToast(root, node, ms);
}

export function toastError(err: unknown): void {
  toast(err instanceof Error ? err.message : String(err), 'error');
}

function pushToast(root: HTMLElement, node: HTMLElement, ms: number): void {
  root.appendChild(node);
  while (root.children.length > 4) root.firstElementChild?.remove();
  stack(root);
  timers.set(node, window.setTimeout(() => dismissToast(node), ms));
}

export function dismissToast(node: Element): void {
  const root = node.parentElement;
  window.clearTimeout(timers.get(node));
  node.remove();
  if (root) stack(root);
}

function stack(root: HTMLElement): void {
  let y = 0;
  for (const n of Array.from(root.children) as HTMLElement[]) {
    n.style.setProperty('--toast-y', `${-y}px`);
    y += n.offsetHeight + 8;
  }
}
