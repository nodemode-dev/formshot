import { el, escapeHtml, q, setAttr, setChecked, setDisabled, setText, setValue } from '../../shell/dom';
import { t } from '../../i18n';

let uid = 0;
export const nextId = (prefix: string): string => `fsh-render-${prefix}-${++uid}`;

export interface NumberOpts {
  label: string;
  min: number;
  max: number;
  step?: number;
  unit?: string;
  integer?: boolean;
  digits?: number;
  commit: (v: number) => void;
}

export class NumberField {
  readonly el: HTMLElement;
  readonly input: HTMLInputElement;
  private value = 0;

  constructor(private readonly o: NumberOpts) {
    const id = nextId('num');
    this.el = el(`<div class="fsh-render-row"><label class="fsh-render-label" for="${id}"></label><div class="fsh-render-num"><input id="${id}" class="fsh-input fsh-tabular" inputmode="decimal" autocomplete="off" spellcheck="false" data-no-i18n><span class="fsh-render-unit" data-no-i18n></span></div></div>`);
    setText(q(this.el, 'label'), t(o.label));
    setText(q(this.el, '.fsh-render-unit'), o.unit ?? '');
    this.input = q<HTMLInputElement>(this.el, 'input');
    this.input.addEventListener('change', () => this.take());
    this.input.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') { e.preventDefault(); this.take(); }
      else if (e.key === 'ArrowUp' || e.key === 'ArrowDown') {
        e.preventDefault();
        const step = (o.step ?? 1) * (e.shiftKey ? 10 : 1) * (e.key === 'ArrowUp' ? 1 : -1);
        this.input.value = this.format(this.clamp(this.parse() ?? this.value) + step);
        this.take();
      } else if (e.key === 'Escape' && this.input.value !== this.format(this.value)) {
        e.stopPropagation();
        this.input.value = this.format(this.value);
      }
    });
  }

  private parse(): number | null {
    const v = Number(this.input.value.replace(',', '.').trim());
    return this.input.value.trim() !== '' && Number.isFinite(v) ? v : null;
  }

  private clamp(v: number): number {
    const c = Math.min(this.o.max, Math.max(this.o.min, v));
    return this.o.integer ? Math.round(c) : c;
  }

  private format(v: number): string {
    if (this.o.integer) return String(Math.round(v));
    const d = this.o.digits ?? 2;
    return String(Number(v.toFixed(d)));
  }

  private take(): void {
    const v = this.parse();
    if (v === null) { this.input.value = this.format(this.value); return; }
    const c = this.clamp(v);
    this.input.value = this.format(c);
    if (c !== this.value) { this.value = c; this.o.commit(c); }
  }

  set(v: number): void {
    this.value = v;
    setValue(this.input, this.format(v));
  }

  disable(off: boolean): void { setDisabled(this.input, off); setAttr(this.el, 'aria-disabled', off ? 'true' : null); }
}

export class Segmented<T extends string> {
  readonly el: HTMLElement;
  private readonly inputs = new Map<T, HTMLInputElement>();

  constructor(label: string, options: ReadonlyArray<readonly [T, string, boolean?]>, private readonly commit: (v: T) => void) {
    const name = nextId('seg');
    this.el = el(`<div class="fsh-render-row" role="radiogroup"><span class="fsh-render-label" id="${name}-l"></span><div class="fsh-render-seg" style="--fsh-render-seg-n: ${options.length}"></div></div>`);
    setText(q(this.el, '.fsh-render-label'), t(label));
    setAttr(this.el, 'aria-labelledby', `${name}-l`);
    const box = q(this.el, '.fsh-render-seg');
    for (const [value, text, raw] of options) {
      const opt = el(`<label class="fsh-render-seg-opt"><input type="radio" name="${name}" value="${escapeHtml(value)}"><span${raw ? ' data-no-i18n' : ''}></span></label>`);
      setText(q(opt, 'span'), raw ? text : t(text));
      const input = q<HTMLInputElement>(opt, 'input');
      input.addEventListener('change', () => { if (input.checked) this.commit(value); });
      this.inputs.set(value, input);
      box.appendChild(opt);
    }
  }

  set(v: T): void { for (const [k, input] of this.inputs) setChecked(input, k === v); }
  disable(off: boolean, which?: T): void {
    for (const [k, input] of this.inputs) if (which === undefined || k === which) setDisabled(input, off);
  }
}

export class Check {
  readonly el: HTMLElement;
  readonly input: HTMLInputElement;

  constructor(label: string, commit: (on: boolean) => void, cls = '') {
    this.el = el(`<label class="fsh-render-check${cls ? ' ' + cls : ''}"><input type="checkbox"><span></span></label>`);
    setText(q(this.el, 'span'), t(label));
    this.input = q<HTMLInputElement>(this.el, 'input');
    this.input.addEventListener('change', () => commit(this.input.checked));
  }

  set(on: boolean, mixed = false): void {
    setChecked(this.input, on);
    if (this.input.indeterminate !== mixed) this.input.indeterminate = mixed;
  }

  disable(off: boolean): void { setDisabled(this.input, off); }
}

export function section(title: string, cls: string): HTMLElement {
  const id = nextId('sec');
  const s = el(`<section class="fsh-render-sec ${cls}" aria-labelledby="${id}"><h3 class="fsh-render-sec-head" id="${id}"></h3></section>`);
  setText(q(s, 'h3'), t(title));
  return s;
}
