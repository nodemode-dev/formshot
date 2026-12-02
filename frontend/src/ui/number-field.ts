import { el, q, setAttr, setClass, setHidden, setStyleVar, setText, setTitle } from '../shell/dom';
import { t } from '../i18n';

export interface NumberFieldOptions {
  label: string;
  min?: number;
  max?: number;
  step: number;
  integer?: boolean;
  unit?: string;
  onInput?: (value: number) => void;
  onCommit: (value: number) => void;
}

const DRAG_SLOP_PX = 3;

function decimalsOf(step: number): number {
  const s = String(step);
  const i = s.indexOf('.');
  return i < 0 ? 0 : Math.min(6, s.length - i - 1);
}

export class NumberField {
  readonly root: HTMLElement;
  private readonly valueNode: HTMLElement;
  private readonly input: HTMLInputElement;
  private value = 0;
  private editing = false;
  private scrubbing = false;
  private disabled = false;
  private readonly decimals: number;

  constructor(private readonly opts: NumberFieldOptions) {
    this.decimals = opts.integer ? 0 : decimalsOf(opts.step);
    this.root = el(`<div class="fsh-ws-num" role="spinbutton" tabindex="0">
<span class="fsh-ws-num-fill" aria-hidden="true"></span>
<span class="fsh-ws-num-label"></span>
<span class="fsh-ws-num-value fsh-tabular" data-no-i18n></span>
<input class="fsh-ws-num-input" type="text" inputmode="decimal" spellcheck="false" autocomplete="off" data-no-i18n hidden>
</div>`);
    this.valueNode = q(this.root, '.fsh-ws-num-value');
    this.input = q<HTMLInputElement>(this.root, '.fsh-ws-num-input');
    setText(q(this.root, '.fsh-ws-num-label'), t(opts.label));
    setAttr(this.root, 'aria-label', t(opts.label));
    setClass(this.root, 'has-range', opts.min !== undefined && opts.max !== undefined);
    if (opts.min !== undefined) setAttr(this.root, 'aria-valuemin', String(opts.min));
    if (opts.max !== undefined) setAttr(this.root, 'aria-valuemax', String(opts.max));
    this.paint();
    this.listen();
  }

  set(value: number): void {
    if (this.editing || this.scrubbing || !Number.isFinite(value) || value === this.value) return;
    this.value = value;
    this.paint();
  }

  setDisabled(disabled: boolean, why = ''): void {
    this.disabled = disabled;
    setAttr(this.root, 'aria-disabled', disabled ? 'true' : null);
    setAttr(this.root, 'tabindex', disabled ? '-1' : '0');
    setTitle(this.root, why);
  }

  private clampValue(v: number): number {
    let out = v;
    if (this.opts.min !== undefined) out = Math.max(this.opts.min, out);
    if (this.opts.max !== undefined) out = Math.min(this.opts.max, out);
    if (this.opts.integer) out = Math.round(out);
    return +out.toFixed(this.decimals);
  }

  private text(v: number): string {
    const n = v.toFixed(this.decimals);
    return this.opts.unit ? `${n} ${this.opts.unit}` : n;
  }

  private paint(): void {
    setText(this.valueNode, this.text(this.value));
    setAttr(this.root, 'aria-valuenow', String(this.value));
    const { min, max } = this.opts;
    if (min !== undefined && max !== undefined && max > min) {
      setStyleVar(this.root, '--fsh-ws-fill', String(Math.min(1, Math.max(0, (this.value - min) / (max - min)))));
    }
  }

  private change(v: number, commit: boolean): void {
    const next = this.clampValue(v);
    if (next === this.value && !commit) return;
    this.value = next;
    this.paint();
    if (commit) this.opts.onCommit(next);
    else this.opts.onInput?.(next);
  }

  private listen(): void {
    let startX = 0, startValue = 0, moved = false, pointer = -1;
    this.root.addEventListener('pointerdown', (e) => {
      if (this.disabled || this.editing || e.button !== 0) return;
      pointer = e.pointerId;
      startX = e.clientX;
      startValue = this.value;
      moved = false;
      this.root.setPointerCapture(e.pointerId);
      e.preventDefault();
      this.root.focus();
    });
    this.root.addEventListener('pointermove', (e) => {
      if (e.pointerId !== pointer) return;
      const dx = e.clientX - startX;
      if (!moved && Math.abs(dx) < DRAG_SLOP_PX) return;
      if (!moved) { moved = true; this.scrubbing = true; setClass(this.root, 'is-scrubbing', true); }
      this.change(startValue + dx * this.opts.step * (e.shiftKey ? 0.1 : 1), false);
    });
    const end = (e: PointerEvent): void => {
      if (e.pointerId !== pointer) return;
      pointer = -1;
      if (moved) {
        this.scrubbing = false;
        setClass(this.root, 'is-scrubbing', false);
        this.opts.onCommit(this.value);
      } else if (e.type === 'pointerup') this.beginEdit();
    };
    this.root.addEventListener('pointerup', end);
    this.root.addEventListener('pointercancel', end);
    this.root.addEventListener('keydown', (e) => {
      if (this.disabled || this.editing) return;
      const big = e.shiftKey ? 10 : e.altKey ? 0.1 : 1;
      if (e.key === 'ArrowUp' || e.key === 'ArrowRight') this.change(this.value + this.opts.step * big, true);
      else if (e.key === 'ArrowDown' || e.key === 'ArrowLeft') this.change(this.value - this.opts.step * big, true);
      else if (e.key === 'Enter' || e.key === 'F2') this.beginEdit();
      else return;
      e.preventDefault();
      e.stopPropagation();
    });
    this.input.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') { e.preventDefault(); this.endEdit(true); this.root.focus(); }
      else if (e.key === 'Escape') { e.preventDefault(); this.endEdit(false); this.root.focus(); }
      e.stopPropagation();
    });
    this.input.addEventListener('blur', () => { if (this.editing) this.endEdit(true); });
    this.input.addEventListener('pointerdown', (e) => e.stopPropagation());
  }

  private beginEdit(): void {
    if (this.disabled) return;
    this.editing = true;
    setClass(this.root, 'is-editing', true);
    this.input.value = this.value.toFixed(this.decimals);
    setHidden(this.input, false);
    this.input.focus();
    this.input.select();
  }

  private endEdit(commit: boolean): void {
    if (!this.editing) return;
    const parsed = parseFloat(this.input.value.replace(',', '.'));
    this.editing = false;
    setHidden(this.input, true);
    setClass(this.root, 'is-editing', false);
    if (commit && Number.isFinite(parsed)) this.change(parsed, true);
  }
}
