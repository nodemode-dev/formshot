import { el, escapeHtml, q, setChecked, setClass, setDisabled, setHidden, setText, setTitle, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import { NumberField } from '../number-field';

export interface Control<T> {
  readonly root: HTMLElement;
  set(value: T): void;
  enable(on: boolean, why?: string): void;
  show(on: boolean): void;
}

export interface NumberOptions {
  label: string;
  min?: number;
  max?: number;
  step: number;
  unit?: string;
  integer?: boolean;
  onLive?: (v: number) => void;
  onCommit: (v: number) => void;
}

export function numberRow(host: HTMLElement, o: NumberOptions): Control<number> {
  const root = el('<div class="fsh-ws-row is-number fsh-lit-row"></div>');
  const field = new NumberField({ label: o.label, min: o.min, max: o.max, step: o.step, unit: o.unit, integer: o.integer, onInput: o.onLive, onCommit: o.onCommit });
  root.appendChild(field.root);
  host.appendChild(root);
  return {
    root,
    set: (v) => field.set(v),
    enable: (on, why = '') => field.setDisabled(!on, why),
    show: (on) => setHidden(root, !on),
  };
}

export function selectRow(host: HTMLElement, label: string, options: ReadonlyArray<readonly [string, string]>, onChange: (v: string) => void): Control<string> {
  const opts = options.map(([v, l]) => `<option value="${escapeHtml(v)}">${escapeHtml(t(l))}</option>`).join('');
  const root = el(`<label class="fsh-ws-row fsh-lit-row"><span class="fsh-ws-row-label">${escapeHtml(t(label))}</span><select class="fsh-input fsh-ws-select">${opts}</select></label>`);
  const select = q<HTMLSelectElement>(root, 'select');
  select.addEventListener('change', () => onChange(select.value));
  host.appendChild(root);
  return {
    root,
    set: (v) => setValue(select, v),
    enable: (on, why = '') => { setDisabled(select, !on); setTitle(select, why); },
    show: (on) => setHidden(root, !on),
  };
}

export function toggleRow(host: HTMLElement, label: string, onChange: (on: boolean) => void): Control<boolean> {
  const root = el(`<label class="fsh-ws-row fsh-lit-row fsh-lit-toggle"><span class="fsh-ws-row-label">${escapeHtml(t(label))}</span><input type="checkbox" role="switch"></label>`);
  const input = q<HTMLInputElement>(root, 'input');
  input.addEventListener('change', () => onChange(input.checked));
  host.appendChild(root);
  return {
    root,
    set: (v) => setChecked(input, v),
    enable: (on, why = '') => { setDisabled(input, !on); setTitle(root, why); setClass(root, 'is-disabled', !on); },
    show: (on) => setHidden(root, !on),
  };
}

export function colourRow(host: HTMLElement, label: string, onLive: (hex: string) => void, onCommit: (hex: string) => void): Control<string> {
  const root = el(`<label class="fsh-ws-row fsh-lit-row"><span class="fsh-ws-row-label">${escapeHtml(t(label))}</span><span class="fsh-lit-colour"><span class="fsh-lit-hex fsh-tabular" data-no-i18n></span><input class="fsh-ws-color" type="color"></span></label>`);
  const input = q<HTMLInputElement>(root, 'input');
  const hex = q(root, '.fsh-lit-hex');
  let editing = false;
  input.addEventListener('input', () => { editing = true; setText(hex, input.value.toUpperCase()); onLive(input.value); });
  input.addEventListener('change', () => { editing = false; setText(hex, input.value.toUpperCase()); onCommit(input.value); });
  input.addEventListener('blur', () => { editing = false; });
  host.appendChild(root);
  return {
    root,
    set: (v) => { if (editing) return; if (input.value !== v) input.value = v; setText(hex, v.toUpperCase()); },
    enable: (on, why = '') => { setDisabled(input, !on); setTitle(input, why); },
    show: (on) => setHidden(root, !on),
  };
}

export function textRow(host: HTMLElement, label: string, onCommit: (v: string) => void): Control<string> {
  const root = el(`<label class="fsh-ws-row fsh-lit-row"><span class="fsh-ws-row-label">${escapeHtml(t(label))}</span><input class="fsh-input fsh-lit-text" type="text" spellcheck="false" autocomplete="off" data-no-i18n></label>`);
  const input = q<HTMLInputElement>(root, 'input');
  let last = '';
  const commit = (): void => { const v = input.value.trim(); if (v && v !== last) { last = v; onCommit(v); } else input.value = last; };
  input.addEventListener('change', commit);
  input.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') { e.preventDefault(); input.blur(); }
    else if (e.key === 'Escape') { e.preventDefault(); input.value = last; input.blur(); }
    e.stopPropagation();
  });
  host.appendChild(root);
  return {
    root,
    set: (v) => { last = v; setValue(input, v); },
    enable: (on, why = '') => { setDisabled(input, !on); setTitle(input, why); },
    show: (on) => setHidden(root, !on),
  };
}

export interface FileRowParts { root: HTMLElement; name: HTMLElement; load: HTMLButtonElement; clear: HTMLButtonElement }

export function fileRow(host: HTMLElement, label: string, loadLabel: string, clearLabel: string, loadIcon: string, clearIcon: string): FileRowParts {
  const root = el(`<div class="fsh-ws-row fsh-lit-row fsh-lit-file">
<span class="fsh-ws-row-label">${escapeHtml(t(label))}</span>
<span class="fsh-lit-file-body"><span class="fsh-lit-file-name" data-no-i18n></span>
<button type="button" class="fsh-icon-btn fsh-lit-file-load">${loadIcon}</button>
<button type="button" class="fsh-icon-btn fsh-lit-file-clear">${clearIcon}</button></span>
</div>`);
  const load = q<HTMLButtonElement>(root, '.fsh-lit-file-load');
  const clear = q<HTMLButtonElement>(root, '.fsh-lit-file-clear');
  load.setAttribute('aria-label', t(loadLabel));
  clear.setAttribute('aria-label', t(clearLabel));
  host.appendChild(root);
  return { root, name: q(root, '.fsh-lit-file-name'), load, clear };
}

export function action(b: HTMLButtonElement, label: string, ok: boolean, why: string): void {
  setDisabled(b, !ok);
  setTitle(b, ok || !why ? t(label) : `${t(label)}: ${why}`);
}
