import { api, ApiError } from '../../shell/api';
import { el, q, setDisabled, setText, setTitle } from '../../shell/dom';
import type { EngineEvent, Events } from '../../shell/events';
import { onLanguage, t } from '../../i18n';
import { pluginIcon } from './icons';
import type { PluginInfo } from './service';

export type PermissionAnswer = 'once' | 'deny' | 'gone';

interface Pending { request: string; resolve: (a: PermissionAnswer) => void }

export class PermissionCard {
  readonly root: HTMLElement;
  private readonly pending = new Map<string, Pending>();
  private readonly err: HTMLElement;
  private readonly allow: HTMLButtonElement;
  private readonly deny: HTMLButtonElement;
  private shownFor = '';
  private sending = false;
  onChange: (() => void) | null = null;

  constructor(events: Events, private readonly lookup: (id: string) => PluginInfo | undefined) {
    this.root = el(`<section class="fsh-plg-ask" role="alertdialog" aria-modal="false" hidden>
<div class="fsh-plg-ask-head"><span class="fsh-plg-ask-mark">${pluginIcon('code', 18)}</span><div class="fsh-plg-ask-who"><h4 class="fsh-plg-ask-title" data-no-i18n></h4><p class="fsh-plg-ask-by" data-no-i18n></p></div></div>
<p class="fsh-plg-ask-text"></p>
<p class="fsh-plg-ask-list"><span class="fsh-plg-ask-k"></span> <span class="fsh-plg-ask-v" data-no-i18n></span></p>
<div class="fsh-plg-ask-foot"><p class="fsh-plg-ask-err" role="alert"></p><button type="button" class="fsh-btn" data-a="deny"></button><button type="button" class="fsh-btn is-primary" data-a="once"></button></div>
</section>`);
    this.err = q(this.root, '.fsh-plg-ask-err');
    this.allow = q<HTMLButtonElement>(this.root, '[data-a="once"]');
    this.deny = q<HTMLButtonElement>(this.root, '[data-a="deny"]');
    this.allow.addEventListener('click', () => void this.send('once'));
    this.deny.addEventListener('click', () => void this.send('deny'));
    const gone = (e: EngineEvent): void => {
      const rid = String(e.id ?? '');
      for (const [id, p] of this.pending) if (p.request === rid) this.settle(id, e.type === 'consent.answered' && (e.answer === 'once' || e.answer === 'always') ? 'once' : e.type === 'consent.answered' ? 'deny' : 'gone');
    };
    events.on('consent.answered', gone);
    events.on('consent.withdrawn', gone);
    this.label();
    onLanguage(() => { this.label(); this.show(this.shownFor); });
  }

  private label(): void {
    setText(q(this.root, '.fsh-plg-ask-text'), t('This plugin runs its own Python code as a separate process on this computer, with the same powers as a script: it can change the open document, render, and read and write files. Allow it only if you trust where it came from.'));
    setText(q(this.root, '.fsh-plg-ask-k'), t('Adds:'));
    setText(this.deny, t("Don't Allow"));
    setText(this.allow, t('Allow'));
  }

  waiting(id: string): boolean { return this.pending.has(id); }

  ask(id: string, request: string): Promise<PermissionAnswer> {
    const had = this.pending.get(id);
    if (had?.request === request) return new Promise((resolve) => { const prev = had.resolve; had.resolve = (a) => { prev(a); resolve(a); }; });
    if (had) this.settle(id, 'gone');
    return new Promise((resolve) => {
      this.pending.set(id, { request, resolve });
      this.onChange?.();
    });
  }

  show(id: string): void {
    const p = this.pending.has(id) ? this.lookup(id) : undefined;
    if (!p) {
      this.shownFor = '';
      if (!this.root.hidden) this.root.hidden = true;
      return;
    }
    const fresh = this.shownFor !== id;
    this.shownFor = id;
    setText(q(this.root, '.fsh-plg-ask-title'), t('Allow {name} to run?', { name: p.version ? `${p.name} ${p.version}` : p.name }));
    setText(q(this.root, '.fsh-plg-ask-by'), [p.author ? t('By {author}', { author: p.author }) : '', p.id].filter(Boolean).join(' · '));
    const wants = [...p.commands.map((c) => c.title), ...p.panels.map((x) => x.title)];
    setText(q(this.root, '.fsh-plg-ask-v'), wants.length ? wants.join(', ') : t('nothing to the menus'));
    if (fresh) setText(this.err, '');
    setDisabled(this.allow, this.sending);
    setDisabled(this.deny, this.sending);
    if (this.root.hidden) {
      this.root.hidden = false;
      this.deny.focus();
    }
  }

  private settle(id: string, a: PermissionAnswer): void {
    const p = this.pending.get(id);
    if (!p) return;
    this.pending.delete(id);
    p.resolve(a);
    this.onChange?.();
  }

  private async send(answer: 'once' | 'deny'): Promise<void> {
    const id = this.shownFor;
    const p = this.pending.get(id);
    if (!p || this.sending) return;
    this.sending = true;
    this.show(id);
    try {
      await api.post(`/api/agent/consent/${encodeURIComponent(p.request)}`, { answer });
      this.settle(id, answer);
    } catch (e) {
      if (e instanceof ApiError && e.status === 404) this.settle(id, 'gone');
      else {
        setText(this.err, e instanceof Error ? e.message : String(e));
        setTitle(this.err, this.err.textContent ?? '');
      }
    } finally {
      this.sending = false;
      this.show(this.shownFor);
    }
  }
}
