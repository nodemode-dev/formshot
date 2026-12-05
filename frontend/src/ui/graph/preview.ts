import { delayedIndicator, el, escapeHtml, q, setClass, setText, setTitle, swapMedia, type Disposer } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';

const COMMAND = 'graph.preview';
const SIZE = 256;
const SAMPLES = 32;
const DEBOUNCE_MS = 450;
const POLL_MS = 250;
const ENV_KEY = 'formshot.graph.previewEnv';

interface Reply { state?: string; png_base64?: string; error?: string }

const sleep = (ms: number): Promise<void> => new Promise((r) => window.setTimeout(r, ms));

export class LivePreview {
  readonly el: HTMLElement;
  private readonly box: HTMLElement;
  private readonly img: HTMLImageElement;
  private readonly note: HTMLElement;
  private readonly env: HTMLSelectElement;
  private token = 0;
  private timer: number | undefined;
  private busy: Disposer | null = null;
  private shownFor: string | null = null;
  onReady: (() => void) | null = null;

  constructor(private readonly ws: Workspace, private readonly material: () => string | null) {
    this.el = el(`<section class="fsh-graph-live" aria-label="${escapeHtml(t('Live preview'))}">
<div class="fsh-graph-live-box is-empty"><img alt="" decoding="async" draggable="false"><span class="fsh-graph-live-busy">${escapeHtml(t('Updating'))}</span><p class="fsh-graph-live-note"></p></div>
<label class="fsh-graph-field is-select fsh-graph-live-env"><span class="fsh-graph-field-label">${escapeHtml(t('Light'))}</span><select class="fsh-input fsh-graph-select" aria-label="${escapeHtml(t('Preview light'))}"><option value="studio">${escapeHtml(t('Studio'))}</option><option value="document">${escapeHtml(t('Scene environment'))}</option></select></label>
</section>`);
    this.box = q(this.el, '.fsh-graph-live-box');
    this.img = q<HTMLImageElement>(this.el, 'img');
    this.img.alt = t('Material preview');
    this.note = q(this.el, '.fsh-graph-live-note');
    this.env = q<HTMLSelectElement>(this.el, 'select');
    try { if (sessionStorage.getItem(ENV_KEY) === 'document') this.env.value = 'document'; } catch { this.env.value = 'studio'; }
    this.env.addEventListener('change', () => {
      try { sessionStorage.setItem(ENV_KEY, this.env.value); } catch { return; }
      this.schedule(0);
    });
  }

  get available(): boolean { return this.ws.client.has(COMMAND); }

  schedule(delay = DEBOUNCE_MS): void {
    window.clearTimeout(this.timer);
    const token = ++this.token;
    this.timer = window.setTimeout(() => { void this.run(token); }, delay);
  }

  stop(): void {
    window.clearTimeout(this.timer);
    this.token++;
    this.idle();
  }

  private idle(): void {
    this.busy?.();
    this.busy = null;
  }

  private say(text: string): void {
    setText(this.note, text);
    setTitle(this.note, text);
    setClass(this.box, 'has-note', text !== '');
  }

  private async run(token: number): Promise<void> {
    const key = this.material();
    if (!key) return;
    if (!this.available) { this.say(t('This engine has no live preview.')); return; }
    if (this.shownFor !== key) {
      this.shownFor = key;
      setClass(this.box, 'is-stale', true);
    }
    if (!this.busy) this.busy = delayedIndicator(() => setClass(this.box, 'is-busy', true), () => setClass(this.box, 'is-busy', false));
    const args = { key: Number(key), size: SIZE, samples: SAMPLES, environment: this.env.value, wait_ms: 0 };
    for (;;) {
      let r: Reply;
      try {
        r = (await this.ws.client.dispatch(COMMAND, args)) as Reply;
      } catch (err) {
        if (token !== this.token) return;
        this.say(err instanceof Error ? err.message : String(err));
        this.idle();
        return;
      }
      if (token !== this.token) return;
      if (r.state === 'ready' && typeof r.png_base64 === 'string') {
        try { await swapMedia(this.img, `data:image/png;base64,${r.png_base64}`); } catch { return; }
        if (token !== this.token) return;
        setClass(this.box, 'is-empty', false);
        setClass(this.box, 'is-stale', false);
        this.say('');
        this.idle();
        this.onReady?.();
        return;
      }
      if (r.state === 'failed' || r.state === 'dropped') {
        if (r.state === 'failed') this.say(t('The preview could not be rendered: {reason}', { reason: r.error ?? '' }));
        this.idle();
        if (r.state === 'dropped') this.schedule(POLL_MS);
        return;
      }
      await sleep(POLL_MS);
      if (token !== this.token) return;
    }
  }
}
