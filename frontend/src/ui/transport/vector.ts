import { el, escapeHtml, q, setAttr, setClass, setHidden, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { NumberField } from '../number-field';
import type { Rgb } from '../material/model';

export class VectorRow {
  readonly root: HTMLElement;
  private readonly fields: NumberField[] = [];
  private value: Rgb = [0, 0, 0];
  private readonly tag: HTMLElement;

  constructor(label: string, names: readonly [string, string, string], min: number, max: number, private readonly send: (v: Rgb, final: boolean) => void) {
    this.root = el(`<div class="fsh-mat-prow fsh-tr-vector"><span class="fsh-tr-vector-label">${escapeHtml(t(label))}</span><div class="fsh-tr-vector-fields"></div><span class="fsh-mat-tag" hidden></span></div>`);
    this.tag = q(this.root, '.fsh-mat-tag');
    const box = q(this.root, '.fsh-tr-vector-fields');
    const step = (max - min) / 200;
    names.forEach((name, i) => {
      const f = new NumberField({
        label: name, min, max, step,
        onInput: (v) => this.change(i, v, false),
        onCommit: (v) => this.change(i, v, true),
      });
      f.root.setAttribute('data-no-i18n', '');
      this.fields.push(f);
      box.appendChild(f.root);
    });
  }

  private change(i: number, v: number, final: boolean): void {
    const next: Rgb = [...this.value];
    next[i] = v;
    this.value = next;
    this.send(next, final);
  }

  set(v: Rgb): void {
    this.value = [v[0], v[1], v[2]];
    this.fields.forEach((f, i) => f.set(v[i]));
  }

  setDisabled(d: boolean, why = ''): void {
    for (const f of this.fields) f.setDisabled(d, why);
    setClass(this.root, 'is-disabled', d);
  }

  setTag(text: string, why = ''): void {
    setText(this.tag, text);
    setTitle(this.tag, why);
    setHidden(this.tag, text === '');
    setAttr(this.root, 'data-tagged', text ? 'true' : null);
  }
}
