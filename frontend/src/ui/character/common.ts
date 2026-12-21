import type { NodeSummary, SceneSummary } from '../../engine/types';
import { api } from '../../shell/api';
import { el, escapeHtml, q, setAttr, setText } from '../../shell/dom';
import { t } from '../../i18n';
import { addViewportGrab } from '../viewport-input';

export type Vec3 = [number, number, number];

export const isObj = (v: unknown): v is Record<string, unknown> => !!v && typeof v === 'object' && !Array.isArray(v);

export function errorText(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

const toLinear = (c: number): number => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);
const toSrgb = (c: number): number => (c <= 0.0031308 ? c * 12.92 : 1.055 * c ** (1 / 2.4) - 0.055);

export function hexToLinear(hex: string): Vec3 {
  const n = /^#?([0-9a-f]{6})$/i.exec(hex.trim())?.[1] ?? 'ffffff';
  return [0, 2, 4].map((i) => +toLinear(parseInt(n.slice(i, i + 2), 16) / 255).toFixed(4)) as Vec3;
}

export function linearToHex(c: readonly number[]): string {
  return `#${c.slice(0, 3).map((v) => Math.round(Math.min(1, Math.max(0, toSrgb(Math.max(0, v)))) * 255).toString(16).padStart(2, '0')).join('')}`;
}

export function partsOf(s: SceneSummary | null): NodeSummary[] {
  return (s?.nodes ?? []).filter((n) => n.kind === 'part' && !(isObj(n.raw.tags) && 'toon.outline_of' in n.raw.tags));
}

export function nodeLabel(n: NodeSummary): string {
  return `${n.name || t('Unnamed')} (${String(n.id)})`;
}

export function optionsHtml(items: ReadonlyArray<readonly [string, string]>, chosen: string): string {
  return items.map(([v, l]) => `<option value="${escapeHtml(v)}"${v === chosen ? ' selected' : ''}>${escapeHtml(l)}</option>`).join('');
}

export function fillSelect(select: HTMLSelectElement, items: ReadonlyArray<readonly [string, string]>, keep = true): void {
  const want = keep ? select.value : '';
  const sig = JSON.stringify(items);
  if (select.dataset.sig === sig) return;
  select.dataset.sig = sig;
  select.innerHTML = optionsHtml(items, want);
  if (keep && items.some(([v]) => v === want)) select.value = want;
}

export function worldToLocal(world: unknown, p: readonly number[]): Vec3 | null {
  if (!Array.isArray(world) || world.length < 12) return null;
  const m = world.map(Number);
  const a = [[m[0], m[1], m[2]], [m[4], m[5], m[6]], [m[8], m[9], m[10]]];
  const d = [p[0] - m[3], p[1] - m[7], p[2] - m[11]];
  const det = a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0]) + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0]);
  if (!Number.isFinite(det) || Math.abs(det) < 1e-12) return null;
  const col = (k: number): number[][] => a.map((row, r) => row.map((v, c) => (c === k ? d[r] : v)));
  const det3 = (b: number[][]): number => b[0][0] * (b[1][1] * b[2][2] - b[1][2] * b[2][1]) - b[0][1] * (b[1][0] * b[2][2] - b[1][2] * b[2][0]) + b[0][2] * (b[1][0] * b[2][1] - b[1][1] * b[2][0]);
  return [0, 1, 2].map((k) => +(det3(col(k)) / det).toFixed(5)) as Vec3;
}

export interface Picked { node: string; world: Vec3 }

let pickArmed: ((p: Picked | null) => void) | null = null;
let grabInstalled = false;

function installGrab(): void {
  if (grabInstalled) return;
  grabInstalled = true;
  let at: { x: number; y: number } | null = null;
  addViewportGrab({
    hit: (p) => { if (!pickArmed) return false; at = p; return true; },
    move: () => undefined,
    end: (cancelled) => {
      const done = pickArmed;
      pickArmed = null;
      const frame = document.querySelector<HTMLElement>('.fsh-ws-vp-frame')?.getBoundingClientRect();
      if (!done) return;
      if (cancelled || !at || !frame || frame.width <= 0) { done(null); return; }
      const { x, y } = at;
      void api.dispatch<Record<string, unknown>>('view.pick', { x, y, width: frame.width, height: frame.height }).then((r) => {
        const node = typeof r.node === 'string' || typeof r.node === 'number' ? String(r.node) : null;
        const pt = Array.isArray(r.point) ? r.point.map(Number) : null;
        done(node && pt && pt.length >= 3 ? { node, world: [pt[0], pt[1], pt[2]] } : null);
      }, () => done(null));
    },
  });
  window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && pickArmed) { const done = pickArmed; pickArmed = null; done(null); }
  }, true);
}

export function pickInViewport(): Promise<Picked | null> {
  installGrab();
  if (pickArmed) { const old = pickArmed; pickArmed = null; old(null); }
  return new Promise((resolve) => { pickArmed = resolve; });
}

export function cancelPick(): void {
  if (pickArmed) { const done = pickArmed; pickArmed = null; done(null); }
}

export function note(host: HTMLElement): (text: string, bad?: boolean) => void {
  const p = el('<p class="fsh-chr-note" role="status" data-no-i18n></p>');
  host.appendChild(p);
  return (text, bad = false) => { setText(p, text); setAttr(p, 'data-tone', bad ? 'bad' : null); };
}

export function buttons(host: HTMLElement, items: ReadonlyArray<readonly [string, string, boolean?]>): Record<string, HTMLButtonElement> {
  const bar = el(`<div class="fsh-chr-actions">${items.map(([k, label, primary]) => `<button type="button" class="fsh-btn is-sm${primary ? ' is-primary' : ''}" data-act="${k}">${escapeHtml(t(label))}</button>`).join('')}</div>`);
  host.appendChild(bar);
  const out: Record<string, HTMLButtonElement> = {};
  for (const [k] of items) out[k] = q<HTMLButtonElement>(bar, `[data-act="${k}"]`);
  return out;
}

export function heading(host: HTMLElement, text: string): void {
  host.appendChild(el(`<h4 class="fsh-chr-sub">${escapeHtml(t(text))}</h4>`));
}
