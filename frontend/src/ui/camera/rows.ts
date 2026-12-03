import { el, escapeHtml, q, setChecked, setClass, setDisabled, setHtml, setTitle, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import { NumberField } from '../number-field';

export interface Control<T> {
  readonly root: HTMLElement;
  set(value: T): void;
  setDisabled(disabled: boolean, why?: string): void;
}

export interface NumberOptions {
  label: string;
  min?: number;
  max?: number;
  step: number;
  unit?: string;
  integer?: boolean;
  onLive: (v: number) => void;
  onCommit: (v: number) => void;
}

function shell(kind: string, extra?: HTMLElement): HTMLElement {
  const root = el(`<div class="fsh-cam-row is-${kind}"><div class="fsh-cam-ctl"></div><span class="fsh-cam-extra"></span></div>`);
  if (extra) q(root, '.fsh-cam-extra').appendChild(extra);
  setClass(root, 'has-extra', !!extra);
  return root;
}

export function numberControl(o: NumberOptions): { field: NumberField; control: Control<number> } {
  const field = new NumberField({ label: o.label, min: o.min, max: o.max, step: o.step, unit: o.unit, integer: o.integer, onInput: o.onLive, onCommit: o.onCommit });
  return { field, control: { root: field.root, set: (v) => field.set(v), setDisabled: (d, why = '') => field.setDisabled(d, why) } };
}

export function numberRow(o: NumberOptions, extra?: HTMLElement): Control<number> {
  const root = shell('number', extra);
  const { field } = numberControl(o);
  q(root, '.fsh-cam-ctl').appendChild(field.root);
  return {
    root,
    set: (v) => field.set(v),
    setDisabled: (d, why = '') => { field.setDisabled(d, why); setClass(root, 'is-disabled', d); },
  };
}

export function toggleRow(label: string, onChange: (on: boolean) => void, extra?: HTMLElement): Control<boolean> {
  const root = shell('toggle', extra);
  const ctl = q(root, '.fsh-cam-ctl');
  ctl.appendChild(el(`<label class="fsh-cam-toggle"><span class="fsh-cam-label">${escapeHtml(t(label))}</span><input type="checkbox" role="switch"></label>`));
  const input = q<HTMLInputElement>(root, 'input');
  input.addEventListener('change', () => onChange(input.checked));
  return {
    root,
    set: (v) => setChecked(input, v),
    setDisabled: (d, why = '') => { setDisabled(input, d); setTitle(q(root, '.fsh-cam-toggle'), why); setClass(root, 'is-disabled', d); },
  };
}

export interface SelectControl extends Control<string> {
  setOptions(options: ReadonlyArray<readonly [string, string]>): void;
}

export function selectRow(label: string, onChange: (v: string) => void, extra?: HTMLElement): SelectControl {
  const root = shell('select', extra);
  q(root, '.fsh-cam-ctl').appendChild(el(`<label class="fsh-cam-select-row"><span class="fsh-cam-label">${escapeHtml(t(label))}</span><select class="fsh-input fsh-cam-select"></select></label>`));
  const select = q<HTMLSelectElement>(root, 'select');
  select.setAttribute('aria-label', t(label));
  let value = '';
  select.addEventListener('change', () => { value = select.value; onChange(select.value); });
  return {
    root,
    set: (v) => { value = v; setValue(select, v); },
    setOptions: (options) => {
      const html = options.map(([v, l]) => `<option value="${escapeHtml(v)}">${escapeHtml(t(l))}</option>`).join('');
      setHtml(select, html, JSON.stringify(options));
      setValue(select, value);
    },
    setDisabled: (d, why = '') => { setDisabled(select, d); setTitle(select, why); setClass(root, 'is-disabled', d); },
  };
}

export function iconButton(className: string, label: string, html: string): HTMLButtonElement {
  const b = el(`<button type="button" class="fsh-icon-btn fsh-cam-mini ${className}">${html}</button>`) as HTMLButtonElement;
  b.setAttribute('aria-label', t(label));
  b.title = t(label);
  return b;
}
