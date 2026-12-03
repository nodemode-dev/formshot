import { el, escapeHtml, q, setChecked, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import { NumberField } from '../number-field';
import { fromHex, hexOf } from './colour';
import type { Rgb } from './model';

export type Edit = (value: unknown, live: boolean) => void;

export interface Control {
  el: HTMLElement;
  set(value: unknown): void;
}

export interface NumberOptions { step: number; min?: number; max?: number; integer?: boolean }

export function stepFor(value: number): number {
  const a = Math.abs(value);
  if (a >= 100) return 1;
  if (a >= 10) return 0.1;
  if (a > 0 && a < 0.01) return 0.0001;
  return 0.01;
}

export function numberControl(label: string, opts: NumberOptions, edit: Edit): Control {
  const field = new NumberField({
    label, step: opts.step, min: opts.min, max: opts.max, integer: opts.integer,
    onInput: (v) => edit(v, true),
    onCommit: (v) => edit(v, false),
  });
  field.root.classList.add('fsh-graph-num');
  return { el: field.root, set: (v) => { if (typeof v === 'number') field.set(v); } };
}

export function colourControl(label: string, edit: Edit): Control {
  const node = el(`<label class="fsh-graph-field is-colour"><span class="fsh-graph-field-label">${escapeHtml(t(label))}</span><input class="fsh-graph-swatch" type="color" aria-label="${escapeHtml(t(label))}"></label>`);
  const input = q<HTMLInputElement>(node, 'input');
  input.addEventListener('input', () => edit(fromHex(input.value), true));
  input.addEventListener('change', () => edit(fromHex(input.value), false));
  return {
    el: node,
    set: (v) => {
      if (!Array.isArray(v)) return;
      const hex = hexOf([Number(v[0]), Number(v[1]), Number(v[2])] as Rgb);
      if (document.activeElement !== input) setValue(input, hex);
    },
  };
}

export function selectControl(label: string, options: ReadonlyArray<readonly [string, string]>, edit: Edit): Control & { select: HTMLSelectElement } {
  const opts = options.map(([v, l]) => `<option value="${escapeHtml(v)}">${escapeHtml(t(l))}</option>`).join('');
  const node = el(`<label class="fsh-graph-field is-select"><span class="fsh-graph-field-label">${escapeHtml(t(label))}</span><select class="fsh-input fsh-graph-select" aria-label="${escapeHtml(t(label))}">${opts}</select></label>`);
  const select = q<HTMLSelectElement>(node, 'select');
  select.addEventListener('change', () => edit(select.value, false));
  return { el: node, select, set: (v) => setValue(select, v === null || v === undefined ? '' : String(v)) };
}

export function boolControl(label: string, edit: Edit): Control {
  const node = el(`<label class="fsh-graph-field is-bool"><input type="checkbox"><span class="fsh-graph-field-label">${escapeHtml(t(label))}</span></label>`);
  const input = q<HTMLInputElement>(node, 'input');
  input.addEventListener('change', () => edit(input.checked, false));
  return { el: node, set: (v) => setChecked(input, v === true) };
}
