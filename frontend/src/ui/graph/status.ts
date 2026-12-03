import { el, q, setClass, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';

const NOTE_MS = 4000;

export class StatusLine {
  private readonly message: HTMLElement;
  private readonly revert: HTMLButtonElement;
  private readonly zoom: HTMLElement;
  private readonly count: HTMLElement;
  private hint = '';
  private err = '';
  private fade: number | undefined;

  constructor(host: HTMLElement, onRevert: () => void) {
    host.appendChild(el(`<span class="fsh-graph-msg"></span>`));
    host.appendChild(el(`<button type="button" class="fsh-btn is-sm fsh-graph-revert" hidden></button>`));
    host.appendChild(el(`<span class="fsh-graph-count fsh-tabular" data-no-i18n></span>`));
    host.appendChild(el(`<span class="fsh-graph-zoom fsh-tabular" data-no-i18n></span>`));
    this.message = q(host, '.fsh-graph-msg');
    this.revert = q<HTMLButtonElement>(host, '.fsh-graph-revert');
    this.zoom = q(host, '.fsh-graph-zoom');
    this.count = q(host, '.fsh-graph-count');
    setText(this.revert, t('Revert'));
    setTitle(this.revert, t('Go back to the last graph the engine accepted'));
    this.revert.addEventListener('click', onRevert);
  }

  note(text: string, fade = false): void {
    window.clearTimeout(this.fade);
    this.hint = text;
    this.paint();
    if (fade && text) this.fade = window.setTimeout(() => { if (this.hint === text) this.note(''); }, NOTE_MS);
  }

  error(text: string): void {
    this.err = text;
    this.paint();
  }

  setZoom(z: number): void { setText(this.zoom, `${Math.round(z * 100)}%`); }
  setCount(nodes: number, links: number): void { setText(this.count, t('{nodes} nodes, {links} links', { nodes, links })); }

  private paint(): void {
    const text = this.err || this.hint;
    setText(this.message, text);
    setTitle(this.message, text);
    setClass(this.message, 'is-error', this.err !== '');
    if (this.revert.hidden !== !this.err) this.revert.hidden = !this.err;
  }
}
