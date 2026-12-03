import { el, q, setDisabled, setHidden, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { appName, contentsText, kindText, mapsText, offerLine } from './describe';
import { service, type Answer, type Inspection, type Offer, type OpenMode } from './service';

export interface PromptHost {
  opened: (offer: Offer, mode: OpenMode) => void;
  failed: (message: string) => void;
}

export class Prompt {
  private readonly root: HTMLElement;
  private readonly queue: Offer[] = [];
  private readonly details = new Map<string, Inspection | string>();
  private readonly loading = new Set<string>();
  private readonly before: { el: Element | null } = { el: null };
  private busy = false;

  constructor(private readonly host: PromptHost) {
    this.root = el(`<div class="fsh-scrim fsh-handoff-scrim" hidden>
  <div class="fsh-dialog fsh-handoff" role="alertdialog" aria-modal="true" aria-labelledby="fsh-handoff-title" aria-describedby="fsh-handoff-lede">
    <header class="fsh-dialog-head"><h2 class="fsh-dialog-title" id="fsh-handoff-title">A Form app is handing something over</h2><span class="fsh-handoff-count fsh-tabular" data-no-i18n></span></header>
    <div class="fsh-dialog-body">
      <p class="fsh-handoff-lede" id="fsh-handoff-lede"></p>
      <dl class="fsh-handoff-facts">
        <dt>Sent as</dt><dd class="fsh-handoff-kind"></dd>
        <dt>Contents</dt><dd class="fsh-handoff-contents"></dd>
        <dt>Maps</dt><dd class="fsh-handoff-maps"></dd>
        <dt>From</dt><dd class="fsh-handoff-path fsh-selectable" data-no-i18n></dd>
      </dl>
      <fieldset class="fsh-handoff-mode">
        <legend class="fsh-handoff-legend">Open it</legend>
        <label class="fsh-handoff-choice"><input type="radio" name="fsh-handoff-mode" value="add" checked><span>Add to this document</span></label>
        <label class="fsh-handoff-choice"><input type="radio" name="fsh-handoff-mode" value="new"><span>As a new document</span></label>
      </fieldset>
      <p class="fsh-note fsh-handoff-note">Nothing is opened until you choose. Textures stay where the app wrote them and are referenced by role.</p>
      <p class="fsh-handoff-error" role="status" hidden></p>
    </div>
    <footer class="fsh-dialog-foot">
      <button type="button" class="fsh-btn fsh-handoff-btn" data-answer="deny">Decline</button>
      <button type="button" class="fsh-btn fsh-handoff-btn" data-answer="once">Open once</button>
      <button type="button" class="fsh-btn is-primary fsh-handoff-btn fsh-handoff-always" data-answer="always"></button>
    </footer>
  </div>
</div>`);
    for (const b of this.root.querySelectorAll<HTMLButtonElement>('.fsh-handoff-btn')) {
      b.addEventListener('click', () => void this.answer(b.dataset.answer as Answer));
    }
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.stopPropagation(); void this.answer('deny'); }
    });
    (document.getElementById('overlay-root') ?? document.body).appendChild(this.root);
  }

  get waiting(): number { return this.queue.length; }

  set(offers: Offer[]): void {
    const ids = new Set(offers.map((o) => o.id));
    for (let i = this.queue.length - 1; i >= 0; i--) if (!ids.has(this.queue[i].id)) this.queue.splice(i, 1);
    for (const o of offers) if (!this.queue.some((x) => x.id === o.id)) this.queue.push(o);
    this.render();
  }

  add(offer: Offer): void {
    const at = this.queue.findIndex((o) => o.id === offer.id || o.key === offer.key);
    if (at >= 0) this.queue.splice(at, 1, offer);
    else this.queue.push(offer);
    this.render();
  }

  withdraw(id: string): void {
    const at = this.queue.findIndex((o) => o.id === id);
    if (at < 0) return;
    this.queue.splice(at, 1);
    this.details.delete(id);
    this.render();
  }

  private mode(): OpenMode {
    return (this.root.querySelector<HTMLInputElement>('input[name="fsh-handoff-mode"]:checked')?.value as OpenMode) || 'add';
  }

  private render(): void {
    const offer = this.queue[0];
    const wasHidden = this.root.hidden;
    if (!offer) {
      setHidden(this.root, true);
      if (!wasHidden && this.before.el instanceof HTMLElement) this.before.el.focus();
      return;
    }
    const app = appName(offer);
    setText(q(this.root, '.fsh-handoff-count'), this.queue.length > 1 ? t('1 of {count}', { count: this.queue.length }) : '');
    setText(q(this.root, '.fsh-handoff-lede'), t('{app} is handing over {title}: {what}.', { app, title: offer.title, what: offerLine(offer) }));
    setText(q(this.root, '.fsh-handoff-always'), t('Always allow {app}', { app }));
    setHidden(q(this.root, '.fsh-handoff-always'), !offer.app);
    const path = offer.item ? `${offer.path}/${offer.item}` : offer.path;
    setText(q(this.root, '.fsh-handoff-path'), path);
    setTitle(q(this.root, '.fsh-handoff-path'), path);
    this.showDetails(offer);
    this.error(offer.error ?? '');
    if (wasHidden) {
      this.before.el = document.activeElement;
      setHidden(this.root, false);
      q<HTMLButtonElement>(this.root, '.fsh-handoff-btn[data-answer="once"]').focus();
    }
    void this.load(offer);
  }

  private showDetails(offer: Offer): void {
    const d = this.details.get(offer.id);
    const kind = q(this.root, '.fsh-handoff-kind');
    const contents = q(this.root, '.fsh-handoff-contents');
    const maps = q(this.root, '.fsh-handoff-maps');
    if (d === undefined) {
      for (const n of [kind, contents, maps]) setText(n, t('Reading...'));
    } else if (typeof d === 'string') {
      setText(kind, t('Could not be read'));
      setText(contents, d);
      setText(maps, '');
    } else {
      setText(kind, kindText(d));
      setText(contents, contentsText(d));
      setText(maps, mapsText(d));
    }
  }

  private async load(offer: Offer): Promise<void> {
    if (this.details.has(offer.id) || this.loading.has(offer.id)) return;
    this.loading.add(offer.id);
    let found: Inspection | string;
    try {
      found = await service.inspect(offer.path, offer.item);
    } catch (err) {
      found = err instanceof Error ? err.message : String(err);
    }
    this.loading.delete(offer.id);
    this.details.set(offer.id, found);
    if (this.queue[0]?.id === offer.id) this.showDetails(offer);
  }

  private error(text: string): void {
    const n = q(this.root, '.fsh-handoff-error');
    setText(n, text);
    setHidden(n, !text);
  }

  private async answer(answer: Answer): Promise<void> {
    const offer = this.queue[0];
    if (!offer || this.busy) return;
    this.busy = true;
    const buttons = [...this.root.querySelectorAll<HTMLButtonElement>('.fsh-handoff-btn')];
    for (const b of buttons) setDisabled(b, true);
    const mode = this.mode();
    try {
      await service.answer(offer.id, answer, mode);
      this.withdraw(offer.id);
      if (answer !== 'deny') this.host.opened(offer, mode);
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      this.error(message);
      if (/no longer waiting/.test(message)) this.withdraw(offer.id);
      else this.host.failed(message);
    } finally {
      this.busy = false;
      for (const b of buttons) setDisabled(b, false);
    }
  }
}
