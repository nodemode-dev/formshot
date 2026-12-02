import { el, q, setChecked, setClass, setDisabled, setText, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import {
  ANGLE_MAX, ANGLE_MIN, CHORD_MAX_PERCENT, CHORD_MIN_PERCENT, PRESET_LABELS, PRESETS,
  chordPercent, isPreset, valuesOf, valuesText, validCustom, type Quality,
} from './quality';

let seq = 0;

export class QualityPicker {
  readonly el: HTMLElement;
  private readonly radios: HTMLInputElement[];
  private readonly chord: HTMLInputElement;
  private readonly angle: HTMLInputElement;
  private readonly line: HTMLElement;
  private current: Quality;

  constructor(initial: Quality, private readonly changed: (q: Quality | null) => void, label = 'Quality') {
    const name = `fsh-cad-q${++seq}`;
    this.el = el(`<div class="fsh-cad-quality">
<div class="fsh-cad-presets" role="radiogroup" aria-label="${t(label)}"></div>
<div class="fsh-cad-custom">
<label class="fsh-cad-field"><span class="fsh-cad-field-label">${t('Chord')}</span><input class="fsh-input fsh-tabular" type="number" data-v="chord" min="${CHORD_MIN_PERCENT}" max="${CHORD_MAX_PERCENT}" step="0.001" inputmode="decimal"><span class="fsh-cad-unit">${t('% of the model size')}</span></label>
<label class="fsh-cad-field"><span class="fsh-cad-field-label">${t('Angle')}</span><input class="fsh-input fsh-tabular" type="number" data-v="angle" min="${ANGLE_MIN}" max="${ANGLE_MAX}" step="1" inputmode="decimal"><span class="fsh-cad-unit">${t('degrees')}</span></label>
</div>
<p class="fsh-cad-quality-line" role="status" data-no-i18n></p>
</div>`);
    const group = q(this.el, '.fsh-cad-presets');
    for (const v of [...PRESETS, 'custom']) {
      const text = v === 'custom' ? t('Custom') : t(PRESET_LABELS[v as keyof typeof PRESET_LABELS]);
      const r = el(`<label class="fsh-cad-preset"><input type="radio" name="${name}" value="${v}"><span>${text}</span></label>`);
      group.appendChild(r);
    }
    this.radios = Array.from(group.querySelectorAll<HTMLInputElement>('input'));
    this.chord = q<HTMLInputElement>(this.el, '[data-v="chord"]');
    this.angle = q<HTMLInputElement>(this.el, '[data-v="angle"]');
    this.line = q(this.el, '.fsh-cad-quality-line');
    this.chord.setAttribute('aria-label', t('Chord as a percentage of the model size'));
    this.angle.setAttribute('aria-label', t('Angle in degrees'));
    this.current = initial;
    group.addEventListener('change', () => {
      const v = this.radios.find((r) => r.checked)?.value ?? 'medium';
      if (isPreset(v)) this.current = v;
      else this.current = validCustom({ chord: Number(this.chord.value) / 100, angle: Number(this.angle.value) }) ?? { ...valuesOf(this.current) };
      this.paint();
      this.changed(this.value());
    });
    const edit = (): void => {
      const v = this.value();
      if (v) this.current = v;
      this.paint(true);
      this.changed(this.value());
    };
    this.chord.addEventListener('input', edit);
    this.angle.addEventListener('input', edit);
    this.paint();
  }

  value(): Quality | null {
    if (this.custom()) return validCustom({ chord: Number(this.chord.value) / 100, angle: Number(this.angle.value) });
    return this.current;
  }

  set(qv: Quality): void {
    this.current = qv;
    this.paint();
  }

  setDisabled(off: boolean): void {
    for (const r of this.radios) setDisabled(r, off);
    setDisabled(this.chord, off || !this.custom());
    setDisabled(this.angle, off || !this.custom());
  }

  private custom(): boolean { return this.radios.find((r) => r.checked)?.value === 'custom'; }

  private paint(typing = false): void {
    const cur = this.current;
    const key = isPreset(cur) ? cur : 'custom';
    for (const r of this.radios) setChecked(r, r.value === key);
    const custom = key === 'custom';
    setDisabled(this.chord, !custom);
    setDisabled(this.angle, !custom);
    if (!typing) {
      const v = valuesOf(cur);
      setValue(this.chord, String(chordPercent(v.chord)));
      setValue(this.angle, String(v.angle));
    }
    const val = this.value();
    setClass(this.line, 'is-error', val === null);
    setText(this.line, val === null
      ? t('Chord must be above 0 and at most {max}% of the model size; angle from {min} to {amax} degrees.', { max: CHORD_MAX_PERCENT, min: ANGLE_MIN, amax: ANGLE_MAX })
      : valuesText(val));
  }
}
