import { escapeHtml, setClass } from '../shell/dom';

export function stackedHtml(labels: Record<string, string>): string {
  return Object.entries(labels).map(([k, v]) => `<span data-stack="${escapeHtml(k)}">${escapeHtml(v)}</span>`).join('');
}

export function showStacked(host: HTMLElement, key: string): void {
  for (const child of Array.from(host.children) as HTMLElement[]) setClass(child, 'is-on', child.dataset.stack === key);
}
