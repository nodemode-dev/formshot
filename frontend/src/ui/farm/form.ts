import { el, q, setAttr, setClass, setDisabled, setText, setTitle, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import { NumberField, Segmented, nextId } from '../render/fields';
import { JOB_CHOICES, plan, planProblem, planSummary, rangeProblem } from './plan';
import type { JobsKind } from './service';

export interface SendResult { text: string; error: boolean }

export interface FormHooks {
  send(): Promise<SendResult>;
  blocked(): string;
}

const SAID_MS = 6000;

export class PlanForm {
  readonly el: HTMLElement;
  readonly sendBtn: HTMLButtonElement;
  private readonly kinds: Segmented<JobsKind>;
  private readonly frames: HTMLInputElement;
  private readonly framesRow: HTMLElement;
  private readonly step: NumberField;
  private readonly status: HTMLElement;
  private sending = false;
  private said: SendResult | null = null;
  private saidTimer = 0;

  constructor(private readonly hooks: FormHooks, cls: string) {
    this.el = el(`<div class="fsh-farm-form ${cls}"></div>`);
    this.kinds = new Segmented<JobsKind>('Jobs', JOB_CHOICES, (v) => plan.set({ jobs: v }));
    const id = nextId('frames');
    this.framesRow = el(`<div class="fsh-render-row fsh-farm-frames"><label class="fsh-render-label" for="${id}"></label><input id="${id}" class="fsh-input fsh-tabular" autocomplete="off" spellcheck="false" inputmode="numeric" data-no-i18n></div>`);
    setText(q(this.framesRow, 'label'), t('Frames'));
    this.frames = q<HTMLInputElement>(this.framesRow, 'input');
    setAttr(this.frames, 'placeholder', '1-48');
    this.frames.addEventListener('change', () => plan.set({ frames: this.frames.value.trim() }));
    this.frames.addEventListener('input', () => this.paint());
    this.step = new NumberField({ label: 'Every nth frame', min: 1, max: 1000, integer: true, commit: (v) => plan.set({ step: v }) });
    const foot = el('<div class="fsh-farm-form-foot"><p class="fsh-farm-form-status" role="status" aria-live="polite" data-no-i18n></p><button type="button" class="fsh-btn is-primary fsh-farm-send"></button></div>');
    this.status = q(foot, '.fsh-farm-form-status');
    this.sendBtn = q<HTMLButtonElement>(foot, '.fsh-farm-send');
    setText(this.sendBtn, t('Send to Farm'));
    this.sendBtn.addEventListener('click', () => void this.send());
    this.el.append(this.kinds.el, this.framesRow, this.step.el, foot);
    plan.onChange(() => this.paint());
  }

  addButton(b: HTMLElement): void { this.sendBtn.before(b); }

  label(): void {
    setText(q(this.framesRow, 'label'), t('Frames'));
    setText(this.sendBtn, t('Send to Farm'));
  }

  private typedProblem(): string {
    if (plan.value.jobs !== 'frames' || document.activeElement !== this.frames) return '';
    return rangeProblem(this.frames.value);
  }

  problem(): string { return this.hooks.blocked() || this.typedProblem() || planProblem(); }

  paint(): void {
    const v = plan.value;
    this.kinds.set(v.jobs);
    setValue(this.frames, v.frames);
    this.step.set(v.step);
    const ranged = v.jobs === 'frames';
    setDisabled(this.frames, !ranged);
    setAttr(this.framesRow, 'aria-disabled', ranged ? null : 'true');
    this.step.disable(!ranged);
    const why = this.problem();
    const text = this.said?.text || why || planSummary();
    setText(this.status, text);
    setTitle(this.status, text);
    setClass(this.status, 'is-error', this.said ? this.said.error : why !== '');
    setDisabled(this.sendBtn, this.sending || why !== '');
    setAttr(this.sendBtn, 'aria-busy', this.sending ? 'true' : null);
  }

  private async send(): Promise<void> {
    if (this.sending || this.problem()) return;
    if (document.activeElement === this.frames) plan.set({ frames: this.frames.value.trim() });
    this.sending = true;
    this.said = null;
    this.paint();
    try {
      this.said = await this.hooks.send();
    } finally {
      this.sending = false;
      this.paint();
      window.clearTimeout(this.saidTimer);
      this.saidTimer = window.setTimeout(() => { this.said = null; this.paint(); }, SAID_MS);
    }
  }
}
