import { el, escapeHtml, q, setAttr, setChecked, setClass, setDisabled, setHidden, setText, setTitle, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import { NumberField } from '../number-field';

export interface Control<T> {
  readonly root: HTMLElement;
  set(value: T): void;
  setDisabled(disabled: boolean, why?: string): void;
  setTag(text: string, why?: string): void;
}

function tagged(root: HTMLElement): (text: string, why?: string) => void {
  const tag = q(root, '.fsh-mat-tag');
  return (text, why = '') => {
    setText(tag, text);
    setTitle(tag, why);
    setHidden(tag, text === '');
    setClass(root, 'is-tagged', text !== '');
  };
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

export function numberRow(o: NumberOptions, extra?: HTMLElement): Control<number> {
  const root = el('<div class="fsh-mat-prow is-number"><div class="fsh-mat-pctl"></div><span class="fsh-mat-tag" hidden></span><span class="fsh-mat-pextra"></span></div>');
  const field = new NumberField({
    label: o.label, min: o.min, max: o.max, step: o.step, unit: o.unit, integer: o.integer,
    onInput: o.onLive, onCommit: o.onCommit,
  });
  q(root, '.fsh-mat-pctl').appendChild(field.root);
  if (extra) q(root, '.fsh-mat-pextra').appendChild(extra);
  return {
    root,
    set: (v) => field.set(v),
    setDisabled: (d, why = '') => { field.setDisabled(d, why); setClass(root, 'is-disabled', d); },
    setTag: tagged(root),
  };
}

export interface ColourOptions {
  label: string;
  onLive: (hex: string) => void;
  onCommit: (hex: string) => void;
}

export function colourRow(o: ColourOptions, extra?: HTMLElement): Control<string> {
  const root = el(`<div class="fsh-mat-prow is-colour"><label class="fsh-mat-pctl fsh-mat-colour"><span class="fsh-mat-plabel">${escapeHtml(t(o.label))}</span><span class="fsh-mat-hex fsh-tabular" data-no-i18n></span><input class="fsh-mat-colour-input" type="color"></label><span class="fsh-mat-tag" hidden></span><span class="fsh-mat-pextra"></span></div>`);
  const input = q<HTMLInputElement>(root, 'input');
  const hex = q(root, '.fsh-mat-hex');
  let editing = false;
  input.addEventListener('input', () => { editing = true; setText(hex, input.value.toUpperCase()); o.onLive(input.value); });
  input.addEventListener('change', () => { editing = false; setText(hex, input.value.toUpperCase()); o.onCommit(input.value); });
  input.addEventListener('blur', () => { editing = false; });
  if (extra) q(root, '.fsh-mat-pextra').appendChild(extra);
  return {
    root,
    set: (v) => {
      if (editing) return;
      if (input.value !== v) input.value = v;
      setText(hex, v.toUpperCase());
    },
    setDisabled: (d, why = '') => { setDisabled(input, d); setTitle(input, why); setClass(root, 'is-disabled', d); },
    setTag: tagged(root),
  };
}

export function toggleRow(label: string, onChange: (on: boolean) => void, extra?: HTMLElement): Control<boolean> {
  const root = el(`<div class="fsh-mat-prow is-toggle"><label class="fsh-mat-pctl fsh-mat-toggle"><span class="fsh-mat-plabel">${escapeHtml(t(label))}</span><input type="checkbox" role="switch"></label><span class="fsh-mat-tag" hidden></span><span class="fsh-mat-pextra"></span></div>`);
  const input = q<HTMLInputElement>(root, 'input');
  input.addEventListener('change', () => onChange(input.checked));
  if (extra) q(root, '.fsh-mat-pextra').appendChild(extra);
  return {
    root,
    set: (v) => setChecked(input, v),
    setDisabled: (d, why = '') => { setDisabled(input, d); setTitle(input, why); setClass(root, 'is-disabled', d); },
    setTag: tagged(root),
  };
}

export function selectRow(label: string, options: ReadonlyArray<readonly [string, string]>, onChange: (v: string) => void): Control<string> {
  const opts = options.map(([v, l]) => `<option value="${escapeHtml(v)}">${escapeHtml(t(l))}</option>`).join('');
  const root = el(`<div class="fsh-mat-prow is-select"><label class="fsh-mat-pctl fsh-mat-selectrow"><span class="fsh-mat-plabel">${escapeHtml(t(label))}</span><select class="fsh-input fsh-mat-select">${opts}</select></label><span class="fsh-mat-tag" hidden></span><span class="fsh-mat-pextra"></span></div>`);
  const select = q<HTMLSelectElement>(root, 'select');
  select.addEventListener('change', () => onChange(select.value));
  return {
    root,
    set: (v) => setValue(select, v),
    setDisabled: (d, why = '') => { setDisabled(select, d); setTitle(select, why); setClass(root, 'is-disabled', d); },
    setTag: tagged(root),
  };
}

export function setAria(node: HTMLElement, label: string): void { setAttr(node, 'aria-label', label); }
