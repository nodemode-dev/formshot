import { api } from '../../shell/api';
import { el, escapeHtml, patchList, q, setDisabled, setHidden, setText, setValue } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { DockAppTab } from '../../dock/adapter';
import type { ProviderList } from '../providers';

export type FormFactor = 'desktop' | 'tablet' | 'phone';

interface Platform { os?: string; form?: string; keyboard?: boolean }

interface Bridge {
  saveUrl(token: string, url: string, name: string, mime: string): void;
  saveData(token: string, name: string, mime: string, base64: string): void;
  termuxProbe(token: string): void;
  termuxAllow(token: string): void;
  termuxStart(token: string, id: string): void;
}

type Win = Window & {
  __FORM_PLATFORM__?: Platform;
  FormshotAndroid?: Bridge;
  __formshotAndroidDone?: (token: string, text: string) => void;
  __formshotOpen?: (paths: string[]) => void;
};

const WAIT_MS = 120000;
const waiting = new Map<string, (text: string) => void>();
let serial = 0;
const TERMUX_SVG = '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 9l3 3-3 3M12 15h5"/></svg>';
const OLLAMA_SVG = '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><circle cx="12" cy="12" r="8"/><path d="M4 12h16M12 4c2.5 2.2 3.8 5 3.8 8s-1.3 5.8-3.8 8c-2.5-2.2-3.8-5-3.8-8S9.5 6.2 12 4z"/></svg>';

const platform = (): Platform | undefined => (window as Win).__FORM_PLATFORM__;

export const onAndroid = (): boolean => platform()?.os === 'android';

export function formFactor(): FormFactor {
  const form = platform()?.form;
  return form === 'desktop' || form === 'tablet' ? form : 'phone';
}

const bridge = (): Bridge | undefined => (window as Win).FormshotAndroid;

function ask(send: (token: string) => void, wait = WAIT_MS): Promise<string> {
  const token = `t${++serial}`;
  return new Promise((done) => {
    const timer = window.setTimeout(() => { waiting.delete(token); done(''); }, wait);
    waiting.set(token, (text) => { window.clearTimeout(timer); done(text); });
    send(token);
  });
}

function paint(): void {
  const root = document.documentElement;
  const form = formFactor();
  if (root.getAttribute('data-platform') !== 'android') root.setAttribute('data-platform', 'android');
  if (root.getAttribute('data-form') !== form) root.setAttribute('data-form', form);
  root.toggleAttribute('data-keys', platform()?.keyboard === true);
}

function base64(bytes: Uint8Array): string {
  let text = '';
  for (let i = 0; i < bytes.length; i += 0x8000) text += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(text);
}

async function save(a: HTMLAnchorElement): Promise<void> {
  const b = bridge();
  if (!b) return;
  const name = a.download || a.href.split(/[?#]/)[0].split('/').pop() || 'FormShot';
  let said: string;
  if (a.href.startsWith('blob:') || a.href.startsWith('data:')) {
    const blob = await (await fetch(a.href)).blob();
    const data = base64(new Uint8Array(await blob.arrayBuffer()));
    said = await ask((token) => b.saveData(token, name, blob.type || 'application/octet-stream', data));
  } else {
    said = await ask((token) => b.saveUrl(token, new URL(a.href, location.href).href, name, 'application/octet-stream'));
  }
  if (said) toast(t('Saved {name} to the device.', { name: said }), 'info');
}

export function startAndroid(): void {
  if (!onAndroid()) return;
  const w = window as Win;
  w.__formshotAndroidDone = (token, text) => {
    const cb = waiting.get(token);
    waiting.delete(token);
    cb?.(text);
  };
  const click = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function (this: HTMLAnchorElement): void {
    if (this.hasAttribute('download') && bridge()) { void save(this).catch(() => toast(t('The file was not saved.'), 'error')); return; }
    click.call(this);
  };
  paint();
  window.addEventListener('form-platform', paint);
  if (formFactor() === 'phone') {
    document.documentElement.setAttribute('data-fsh-library', 'closed');
    document.documentElement.setAttribute('data-fsh-inspector', 'closed');
  }
}

export function listenAndroidOpens(fn: (paths: string[]) => void): void {
  if (onAndroid()) (window as Win).__formshotOpen = (paths) => { if (Array.isArray(paths) && paths.length) fn(paths.filter((p) => typeof p === 'string')); };
}

interface TermuxAgent { id: string; program: string; label: string }
interface TermuxState { installed: boolean; permitted: boolean; answered: boolean; agents: TermuxAgent[]; steps: string[]; note: string }

function mountTermux(host: HTMLElement): void {
  host.appendChild(el(`<div class="fsh-android-tab">
<p class="fsh-note">${escapeHtml(t('Claude Code, Codex, OpenCode and Grok Build run on this device inside Termux. Each one Termux has gets a Start button here and opens in a Termux session. Chat works without Termux, through the provider chosen in Preferences.'))}</p>
<p class="fsh-note" data-t="said" role="status">&nbsp;</p>
<ol class="fsh-android-steps" hidden></ol>
<div class="fsh-android-acts"><button type="button" class="fsh-btn is-sm" data-a="allow" hidden>${escapeHtml(t('Allow running commands in Termux'))}</button><button type="button" class="fsh-btn is-sm" data-a="again">${escapeHtml(t('Check again'))}</button></div>
<div class="fsh-android-acts" data-t="agents"></div>
</div>`));
  const said = q(host, '[data-t="said"]');
  const steps = q<HTMLOListElement>(host, '.fsh-android-steps');
  const allow = q<HTMLButtonElement>(host, '[data-a="allow"]');
  const list = q(host, '[data-t="agents"]');
  const b = bridge();
  const show = (st: TermuxState | null): void => {
    if (!st) { setText(said, t('Asking Termux which agents it has.')); return; }
    const none = st.answered && !st.agents.length;
    setText(said, !st.installed ? t('Termux is not installed. Install it from F-Droid or GitHub, then come back.') : st.note ? t(st.note)
      : none ? t('Termux answered, and none of Claude Code, Codex, OpenCode or Grok Build is installed in it. Install one inside Termux, then check again.') : ' ');
    setHidden(steps, !st.installed || !st.steps.length);
    patchList(steps, st.steps, { key: (s) => s, create: (s) => { const li = document.createElement('li'); setText(li, t(s)); return li; }, update: () => undefined });
    setHidden(allow, !st.installed || st.permitted);
    patchList(list, st.agents, {
      key: (a) => a.id,
      create: (a) => {
        const go = document.createElement('button');
        go.type = 'button';
        go.className = 'fsh-btn is-sm is-primary';
        setText(go, t('Start {name}', { name: a.label }));
        go.addEventListener('click', () => {
          if (b) void ask((token) => b.termuxStart(token, a.id), 20000).then((ok) => setText(said, ok ? t('{name} opened in Termux.', { name: a.label }) : t('Termux did not start {name}.', { name: a.label })));
        });
        return go;
      },
      update: () => undefined,
    });
  };
  const probe = (): void => {
    show(null);
    if (!b) return;
    void ask((token) => b.termuxProbe(token), 20000).then((text) => {
      try { show(JSON.parse(text) as TermuxState); } catch { show({ installed: true, permitted: true, answered: false, agents: [], steps: [], note: 'Termux did not answer the check.' }); }
    });
  };
  allow.addEventListener('click', () => { if (b) void ask((token) => b.termuxAllow(token)).then(probe); });
  q(host, '[data-a="again"]').addEventListener('click', probe);
  probe();
}

interface ProvidersView { providers: ProviderList; assistant: { enabled: boolean } }

function mountOllama(host: HTMLElement): void {
  host.appendChild(el(`<div class="fsh-android-tab">
<p class="fsh-note">${escapeHtml(t('Ollama on another computer, or in Termux on this device, reached by its address. Chat uses its models when Ollama is the chosen provider.'))}</p>
<label class="fsh-android-field"><span></span><input class="fsh-input" type="text" spellcheck="false" placeholder="http://192.168.1.20:11434/v1" data-no-i18n></label>
<p class="fsh-note" data-t="said" role="status">&nbsp;</p>
<div class="fsh-android-acts"><button type="button" class="fsh-btn is-sm" data-a="check">${escapeHtml(t('Check again'))}</button><button type="button" class="fsh-btn is-sm is-primary" data-a="use">${escapeHtml(t('Use Ollama in Chat'))}</button></div>
</div>`));
  setText(q(host, '.fsh-android-field > span'), t('Address'));
  const box = q<HTMLInputElement>(host, 'input');
  const said = q(host, '[data-t="said"]');
  const use = q<HTMLButtonElement>(host, '[data-a="use"]');
  let view: ProvidersView | null = null;
  const entry = (): ProviderList['list'][number] | undefined => view?.providers.list.find((p) => p.id === 'ollama');
  const check = async (): Promise<void> => {
    const address = entry()?.base_url ?? '';
    try {
      const r = await api.cmd<{ models: string[] }>('providers.models', { id: 'ollama' });
      setText(said, t('Ollama answers at {address} with {count} models.', { address, count: r.models.length }));
    } catch {
      setText(said, t('Nothing answers at {address}.', { address }));
    }
  };
  const read = async (): Promise<void> => {
    view = await api.cmd<ProvidersView>('providers.get');
    setValue(box, entry()?.base_url ?? '');
    setDisabled(use, view.assistant.enabled && view.providers.active === 'ollama');
    await check();
  };
  box.addEventListener('change', () => {
    if (!view) return;
    const list = { active: view.providers.active, list: view.providers.list.map((p) => (p.id === 'ollama' ? { ...p, base_url: box.value.trim() } : p)) };
    void api.cmd<ProvidersView>('providers.save', { value: list }).then((v) => { view = v; void check(); }, (err: unknown) => setText(said, err instanceof Error ? err.message : String(err)));
  });
  q(host, '[data-a="check"]').addEventListener('click', () => void check());
  use.addEventListener('click', () => {
    if (!view) return;
    const list = { active: 'ollama', list: view.providers.list };
    void api.cmd('providers.save', { value: list }).then(() => api.cmd('providers.assistant', { enabled: true })).then(() => read(), (err: unknown) => setText(said, err instanceof Error ? err.message : String(err)));
  });
  void read().catch(() => setText(said, t('The FormShot service is not reachable')));
}

export function androidTabs(): DockAppTab[] {
  if (!onAndroid()) return [];
  return [
    { id: 'termux', label: 'Termux', icon: TERMUX_SVG, mount: mountTermux },
    { id: 'ollama', label: 'Ollama', icon: OLLAMA_SVG, mount: mountOllama },
  ];
}
