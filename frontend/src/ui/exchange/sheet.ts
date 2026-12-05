import './exchange.css';
import { delayedIndicator, el, patchList, q, setAttr, setClass, setDisabled, setHidden, setStyleVar, setText } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';

export type Phase = 'ready' | 'running' | 'done' | 'failed';

let uid = 0;

interface Note { key: string; text: string }

export abstract class ExchangeDialog {
  readonly scrim: HTMLElement;
  readonly body: HTMLElement;
  protected phase: Phase = 'ready';
  private readonly note: HTMLElement;
  private readonly warnList: HTMLElement;
  private readonly bar: HTMLElement;
  private readonly plan: HTMLElement;
  private readonly cancelBtn: HTMLButtonElement;
  private readonly resultBtn: HTMLButtonElement;
  private readonly goBtn: HTMLButtonElement;
  private before: Element | null = null;
  private indicator: (() => void) | null = null;
  private resultOn = false;

  constructor(title: string, goLabel: string, cls: string, resultText = '') {
    const id = `fsh-xch-title-${++uid}`;
    this.scrim = el(`<div class="fsh-scrim fsh-xch-scrim" hidden><div class="fsh-dialog fsh-xch-dlg ${cls}" role="dialog" aria-modal="true" aria-labelledby="${id}">
<header class="fsh-dialog-head"><h2 class="fsh-dialog-title" id="${id}"></h2><button type="button" class="fsh-icon-btn fsh-dialog-x" aria-label="Close" title="Close">${icon('close', 16)}</button></header>
<div class="fsh-dialog-body fsh-xch-body"></div>
<section class="fsh-xch-status" aria-live="polite">
<div class="fsh-xch-progress"><span class="fsh-xch-stage" data-no-i18n></span><span class="fsh-xch-bar"><span class="fsh-xch-fill"></span></span><span class="fsh-xch-pct fsh-tabular" data-no-i18n></span></div>
<div class="fsh-xch-notes"><p class="fsh-xch-note" data-no-i18n></p><ul class="fsh-xch-warnings" data-no-i18n></ul></div>
</section>
<footer class="fsh-xch-foot"><p class="fsh-xch-plan" role="status" data-no-i18n></p>
<button type="button" class="fsh-btn fsh-xch-cancel" data-no-i18n></button>
<button type="button" class="fsh-btn fsh-xch-result" data-off="true" data-no-i18n></button>
<button type="button" class="fsh-btn is-primary fsh-xch-go" data-no-i18n></button></footer>
</div></div>`);
    setText(q(this.scrim, '.fsh-dialog-title'), t(title));
    this.body = q(this.scrim, '.fsh-xch-body');
    this.note = q(this.scrim, '.fsh-xch-note');
    this.warnList = q(this.scrim, '.fsh-xch-warnings');
    this.bar = q(this.scrim, '.fsh-xch-progress');
    this.plan = q(this.scrim, '.fsh-xch-plan');
    this.cancelBtn = q<HTMLButtonElement>(this.scrim, '.fsh-xch-cancel');
    this.resultBtn = q<HTMLButtonElement>(this.scrim, '.fsh-xch-result');
    this.goBtn = q<HTMLButtonElement>(this.scrim, '.fsh-xch-go');
    setText(this.goBtn, t(goLabel));
    setText(this.resultBtn, resultText ? t(resultText) : '');
    q(this.scrim, '.fsh-dialog-x').addEventListener('click', () => this.close());
    this.cancelBtn.addEventListener('click', () => { if (this.phase === 'running') this.stop(); else this.close(); });
    this.resultBtn.addEventListener('click', () => { if (this.phase === 'done') this.result(); });
    this.goBtn.addEventListener('click', () => this.tryGo());
    this.scrim.addEventListener('pointerdown', (e) => { if (e.target === this.scrim) this.close(); });
    this.scrim.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && !e.defaultPrevented) { e.stopPropagation(); this.close(); return; }
      if (e.key === 'Enter' && e.target instanceof HTMLInputElement && e.target.type !== 'checkbox' && e.target.type !== 'radio') {
        e.preventDefault();
        e.target.dispatchEvent(new Event('change'));
        this.tryGo();
      }
    });
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.scrim);
  }

  get isOpen(): boolean { return !this.scrim.hidden; }

  open(): void {
    if (!this.isOpen) {
      this.before = document.activeElement;
      setHidden(this.scrim, false);
    }
    this.opened();
    this.sync();
    const first = this.body.querySelector<HTMLElement>('input:not(:disabled), select:not(:disabled)');
    (first ?? this.goBtn).focus();
  }

  close(): void {
    if (!this.isOpen) return;
    setHidden(this.scrim, true);
    if (this.phase === 'done' || this.phase === 'failed') this.reset();
    if (this.before instanceof HTMLElement && this.before.isConnected) this.before.focus();
    this.before = null;
  }

  protected abstract go(): void;
  protected abstract blocked(): string;
  protected opened(): void { return; }
  protected stop(): void { return; }
  protected stoppable(): boolean { return false; }
  protected result(): void { return; }
  protected planText(): string { return ''; }

  protected reset(): void {
    this.phase = 'ready';
    this.resultOn = false;
    this.progress(null);
    this.notes(this.readyNote(), []);
    this.sync();
  }

  protected readyNote(): string { return ''; }

  protected setPhase(phase: Phase, result = false): void {
    this.phase = phase;
    this.resultOn = phase === 'done' && result;
    if (phase !== 'running') this.progress(null);
    this.sync();
    if ((phase === 'done' || phase === 'failed') && this.isOpen) (this.resultOn ? this.resultBtn : this.cancelBtn).focus();
  }

  protected progress(stage: string | null, fraction: number | null = null): void {
    if (stage === null) {
      this.indicator?.();
      this.indicator = null;
      return;
    }
    setText(q(this.bar, '.fsh-xch-stage'), stage);
    setClass(this.bar, 'is-indeterminate', fraction === null);
    setStyleVar(this.bar, '--fsh-xch-fraction', String(Math.min(1, Math.max(0, fraction ?? 0))));
    setText(q(this.bar, '.fsh-xch-pct'), fraction === null ? '' : `${Math.round(Math.min(1, Math.max(0, fraction)) * 100)}%`);
    if (!this.indicator) this.indicator = delayedIndicator(() => setClass(this.bar, 'is-on', true), () => setClass(this.bar, 'is-on', false));
  }

  protected notes(text: string, warnings: readonly string[]): void {
    setText(this.note, text);
    const items: Note[] = warnings.map((w, i) => ({ key: `${i}:${w}`, text: w }));
    patchList(this.warnList, items, {
      key: (n) => n.key,
      create: (n) => { const li = document.createElement('li'); li.textContent = n.text; return li; },
      update: (node, n) => setText(node, n.text),
    });
  }

  protected sync(): void {
    const running = this.phase === 'running';
    const reason = running ? '' : this.blocked();
    setDisabled(this.goBtn, running || reason !== '');
    setAttr(this.goBtn, 'title', reason || null);
    setText(this.cancelBtn, t(running ? 'Stop' : this.phase === 'ready' ? 'Cancel' : 'Close'));
    setDisabled(this.cancelBtn, running && !this.stoppable());
    setAttr(this.cancelBtn, 'title', running && !this.stoppable() ? t('This export cannot be stopped once it has started; closing the window leaves it running.') : null);
    setAttr(this.resultBtn, 'data-off', this.resultOn ? null : 'true');
    setDisabled(this.resultBtn, !this.resultOn);
    setText(this.plan, reason || this.planText());
    setClass(this.plan, 'is-error', reason !== '');
    for (const c of this.body.querySelectorAll<HTMLInputElement | HTMLSelectElement>('input, select')) {
      if (running) { if (!c.disabled) { c.disabled = true; c.dataset.xchHeld = '1'; } }
      else if (c.dataset.xchHeld) { delete c.dataset.xchHeld; c.disabled = false; }
    }
    if (!running) this.paint();
  }

  protected paint(): void { return; }

  private tryGo(): void {
    if (this.phase === 'running' || this.blocked()) return;
    this.go();
  }
}
