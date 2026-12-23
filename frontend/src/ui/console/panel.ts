import { api, type CatalogueEntry } from '../../shell/api';
import { el, pendingClass, q, setAttr, setHidden, setPressed, setStyleVar, setText } from '../../shell/dom';
import { events } from '../../shell/events';
import { refreshState } from '../../shell/registry';
import { t } from '../../i18n';
import { glyph } from './icons';
import { parse, splitLines } from './parse';
import { SOURCES, SOURCE_LABEL, clip, pretty, type Entry, type Source } from './traffic';

const OPEN_KEY = 'formshot.console.open';
const HEIGHT_KEY = 'formshot.console.height';
const HIDE_KEY = 'formshot.console.hidden';
const HISTORY_KEY = 'formshot.console.history';
const HISTORY_MAX = 200;
const ROWS_MAX = 500;
const LIST_MAX = 60;
const MIN_H = 120;
const DEFAULT_H = 260;
const ROOM_PX = 48;

interface Alias { name?: unknown; target?: unknown }

function readJson(key: string): unknown {
  try { return JSON.parse(localStorage.getItem(key) ?? 'null') as unknown; } catch { return null; }
}

function writeJson(key: string, v: unknown): void {
  try { localStorage.setItem(key, JSON.stringify(v)); } catch { return; }
}

const isObject = (v: unknown): v is Record<string, unknown> => !!v && typeof v === 'object' && !Array.isArray(v);
const pad = (n: number): string => String(n).padStart(2, '0');

function clock(ms: number): string {
  const d = new Date(ms);
  return `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
}

function changeEvent(name: string): string {
  if (name.startsWith('file.') || name.startsWith('document.')) return 'document.changed';
  if (name.startsWith('selection.')) return 'selection.changed';
  if (name.startsWith('history.')) return 'history.changed';
  return 'scene.changed';
}

function errText(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

function argLines(entry: CatalogueEntry): string[] {
  const schema = isObject(entry.args) ? entry.args : isObject(entry.inputSchema) ? entry.inputSchema : {};
  const props = isObject(schema.properties) ? schema.properties : {};
  const required = new Set(Array.isArray(schema.required) ? schema.required.map(String) : []);
  return Object.entries(props).map(([name, raw]) => {
    const p = isObject(raw) ? raw : {};
    const type = Array.isArray(p.type) ? p.type.join(' or ') : typeof p.type === 'string' ? p.type : Array.isArray(p.enum) ? 'choice' : p.anyOf ? 'any' : '';
    const choices = Array.isArray(p.enum) ? ` [${p.enum.map(String).join(', ')}]` : '';
    const desc = typeof p.description === 'string' ? `  ${p.description}` : '';
    return `${name}${required.has(name) ? '' : '?'}: ${type}${choices}${desc}`;
  });
}

export class Console {
  open: boolean;
  readonly root: HTMLElement;
  private readonly log: HTMLElement;
  private readonly input: HTMLInputElement;
  private readonly line: HTMLElement;
  private readonly chips = new Map<Source, HTMLButtonElement>();
  private readonly hiddenSources: Set<Source>;
  private queue: Entry[] = [];
  private flushQueued = false;
  private history: string[];
  private at: number;
  private draft = '';
  private commands: Map<string, CatalogueEntry> | null = null;
  private aliases = new Map<string, string>();
  private loading: Promise<void> | null = null;
  private running: Promise<void> = Promise.resolve();
  private seq = 0;
  private height: number;

  constructor() {
    this.open = readJson(OPEN_KEY) === true;
    const h = Number(readJson(HEIGHT_KEY));
    this.height = Number.isFinite(h) && h >= MIN_H ? Math.round(h) : DEFAULT_H;
    const stored = readJson(HISTORY_KEY);
    this.history = Array.isArray(stored) ? stored.filter((s): s is string => typeof s === 'string').slice(-HISTORY_MAX) : [];
    this.at = this.history.length;
    const hide = readJson(HIDE_KEY);
    this.hiddenSources = new Set(Array.isArray(hide) ? hide.filter((s): s is Source => (SOURCES as readonly unknown[]).includes(s)) : []);
    this.root = el(`<div class="fsh-con" role="region" aria-label="Console">
<div class="fsh-con-grip" role="separator" aria-orientation="horizontal" aria-label="Resize the console" title="Resize the console"></div>
<div class="fsh-con-head">
  <span class="fsh-con-title">${glyph('console')}<span>Console</span></span>
  <div class="fsh-con-filters" role="group" aria-label="Show in the console"></div>
  <span class="fsh-con-gap"></span>
  <button class="fsh-icon-btn fsh-con-clear" type="button" title="Clear the console" aria-label="Clear the console">${glyph('clear')}</button>
  <button class="fsh-icon-btn fsh-con-close" type="button" title="Close the console" aria-label="Close the console">${glyph('close')}</button>
</div>
<div class="fsh-con-log" role="log" aria-live="polite" tabindex="0" data-no-i18n translate="no"></div>
<label class="fsh-con-line"><span class="fsh-con-prompt">${glyph('prompt')}</span><input class="fsh-con-input" type="text" spellcheck="false" autocomplete="off" autocapitalize="off" placeholder="Type a command and its arguments, such as scene.summary, or help" aria-label="Command"><span class="fsh-con-busy" aria-hidden="true"></span></label>
</div>`);
    this.log = q(this.root, '.fsh-con-log');
    this.input = q<HTMLInputElement>(this.root, '.fsh-con-input');
    this.line = q(this.root, '.fsh-con-line');
    const filters = q(this.root, '.fsh-con-filters');
    for (const s of SOURCES) {
      const b = el<HTMLButtonElement>(`<button class="fsh-con-chip" type="button" data-source="${s}"><span class="fsh-con-dot" aria-hidden="true"></span><span></span></button>`);
      setText(b.lastElementChild, t(SOURCE_LABEL[s]));
      setAttr(b, 'title', t('Show or hide {what} in the console', { what: t(SOURCE_LABEL[s]) }));
      b.addEventListener('click', () => this.toggleSource(s));
      filters.appendChild(b);
      this.chips.set(s, b);
    }
    setStyleVar(this.root, '--fsh-con-h', `${this.height}px`);
    this.paintFilters();
    setHidden(this.root, !this.open);
    this.wire();
  }

  mount(host: HTMLElement): void {
    host.classList.add('fsh-con-host');
    host.appendChild(this.root);
    if (this.open) this.toBottom();
  }

  setOpen(open: boolean): void {
    if (open === this.open) return;
    this.open = open;
    writeJson(OPEN_KEY, open);
    setHidden(this.root, !open);
    if (open) {
      this.toBottom();
      void this.loadCatalogue();
      this.input.focus({ preventScroll: true });
    } else if (this.root.contains(document.activeElement)) {
      (document.activeElement as HTMLElement).blur();
    }
    refreshState();
  }

  toggle(): void {
    if (this.open && !this.root.contains(document.activeElement)) { this.input.focus({ preventScroll: true }); return; }
    this.setOpen(!this.open);
  }

  clear(): void {
    this.queue = [];
    while (this.log.lastElementChild) this.log.lastElementChild.remove();
  }

  push(e: Entry): void {
    this.queue.push(e);
    if (this.queue.length > ROWS_MAX) this.queue.splice(0, this.queue.length - ROWS_MAX);
    if (this.flushQueued) return;
    this.flushQueued = true;
    requestAnimationFrame(() => this.flush());
  }

  run(text: string): Promise<void> {
    const lines = splitLines(text);
    for (const l of lines) this.remember(l);
    for (const l of lines) this.running = this.running.then(() => this.exec(l));
    return this.running;
  }

  private wire(): void {
    q(this.root, '.fsh-con-clear').addEventListener('click', () => { this.clear(); this.input.focus({ preventScroll: true }); });
    q(this.root, '.fsh-con-close').addEventListener('click', () => this.setOpen(false));
    this.input.addEventListener('keydown', (e) => this.key(e));
    this.input.addEventListener('paste', (e) => {
      const text = e.clipboardData?.getData('text/plain') ?? '';
      if (!/\r?\n/.test(text.trim())) return;
      e.preventDefault();
      const head = this.input.value;
      this.input.value = '';
      void this.run(head ? `${head}${text}` : text);
    });
    this.grip();
  }

  private key(e: KeyboardEvent): void {
    if (e.isComposing) return;
    if (e.key === 'Enter') {
      e.preventDefault();
      const text = this.input.value;
      this.input.value = '';
      this.draft = '';
      if (text.trim()) void this.run(text);
      return;
    }
    if (e.key === 'ArrowUp' && !e.altKey && !e.shiftKey) { e.preventDefault(); this.recall(-1); return; }
    if (e.key === 'ArrowDown' && !e.altKey && !e.shiftKey) { e.preventDefault(); this.recall(1); return; }
    if (e.key === 'Tab' && !e.shiftKey && !e.altKey && !e.ctrlKey && !e.metaKey) { e.preventDefault(); void this.complete(); return; }
    if (e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      if (this.input.value) { this.input.value = ''; this.at = this.history.length; }
      else this.setOpen(false);
      return;
    }
    if (e.key === 'l' && e.ctrlKey && !e.metaKey && !e.altKey) { e.preventDefault(); this.clear(); }
  }

  private recall(step: number): void {
    const len = this.history.length;
    if (!len) return;
    if (this.at === len) this.draft = this.input.value;
    const next = Math.max(0, Math.min(len, this.at + step));
    if (next === this.at) return;
    this.at = next;
    this.input.value = next === len ? this.draft : this.history[next];
    const end = this.input.value.length;
    this.input.setSelectionRange(end, end);
  }

  private remember(line: string): void {
    if (this.history[this.history.length - 1] !== line) {
      this.history.push(line);
      if (this.history.length > HISTORY_MAX) this.history.splice(0, this.history.length - HISTORY_MAX);
      writeJson(HISTORY_KEY, this.history);
    }
    this.at = this.history.length;
  }

  private names(): string[] {
    return [...(this.commands?.keys() ?? []), ...this.aliases.keys()].sort();
  }

  private async complete(): Promise<void> {
    const value = this.input.value;
    const caret = this.input.selectionStart ?? value.length;
    const head = /^\S*/.exec(value)?.[0] ?? '';
    if (caret > head.length || value.trimStart() !== value) return;
    await this.loadCatalogue();
    const hits = this.names().filter((n) => n.startsWith(head));
    if (!hits.length) return;
    let common = hits[0];
    for (const n of hits) while (!n.startsWith(common)) common = common.slice(0, -1);
    const rest = value.slice(head.length);
    if (hits.length === 1) {
      const next = `${hits[0]}${rest.startsWith(' ') ? rest : ` ${rest}`}`;
      this.input.value = next;
      const at = hits[0].length + 1;
      this.input.setSelectionRange(at, at);
      return;
    }
    if (common.length > head.length) {
      this.input.value = common + rest;
      this.input.setSelectionRange(common.length, common.length);
      return;
    }
    this.info(t('{n} commands start with {prefix}', { n: String(hits.length), prefix: head || '...' }), this.listing(hits));
  }

  private listing(names: string[]): string {
    const shown = names.slice(0, LIST_MAX).map((n) => {
      const d = this.commands?.get(n)?.description;
      const target = this.aliases.get(n);
      const note = typeof d === 'string' ? clip(d.split('\n')[0], 100) : target ? t('same as {name}', { name: target }) : '';
      return note ? `${n.padEnd(28)} ${note}` : n;
    });
    if (names.length > LIST_MAX) shown.push(t('and {n} more', { n: String(names.length - LIST_MAX) }));
    return shown.join('\n');
  }

  loadCatalogue(): Promise<void> {
    if (this.commands) return Promise.resolve();
    if (this.loading) return this.loading;
    this.loading = api.catalogue().then((cat) => {
      const map = new Map<string, CatalogueEntry>();
      for (const c of cat.commands) if (c && typeof c.name === 'string') map.set(c.name, c);
      const aliases = new Map<string, string>();
      const raw = (cat as { aliases?: unknown }).aliases;
      if (Array.isArray(raw)) for (const a of raw as Alias[]) if (typeof a.name === 'string' && typeof a.target === 'string') aliases.set(a.name, a.target);
      this.commands = map;
      this.aliases = aliases;
    }).catch(() => undefined).finally(() => { this.loading = null; });
    return this.loading;
  }

  private now(): number { return Date.now(); }

  private info(text: string, body?: string): void {
    this.push({ kind: 'info', source: 'window', time: this.now(), chip: '', who: '', text, body });
  }

  private fail(text: string): void {
    this.push({ kind: 'error', source: 'window', time: this.now(), chip: '', who: '', text, ok: false });
  }

  private async exec(line: string): Promise<void> {
    const p = parse(line);
    if (p.kind === 'empty') return;
    this.push({ kind: 'input', source: 'window', time: this.now(), chip: '', who: '', text: line });
    if (p.kind === 'error') { this.fail(t(p.message, p.detail)); return; }
    if (p.kind === 'local') {
      if (p.word === 'clear') { this.clear(); return; }
      await this.help(p.topic);
      return;
    }
    const done = pendingClass(this.line);
    const started = performance.now();
    try {
      const result = await api.dispatch<unknown>(p.name, p.args);
      const ms = Math.round(performance.now() - started);
      const failed = isObject(result) && result.ok === false;
      this.push({ kind: failed ? 'error' : 'result', source: 'window', time: this.now(), chip: '', who: '', text: p.name, ms, ok: !failed, body: pretty(result) });
      if (!failed) await this.announce(p.name, isObject(result) ? result.change : undefined);
    } catch (err) {
      const ms = Math.round(performance.now() - started);
      this.push({ kind: 'error', source: 'window', time: this.now(), chip: '', who: '', text: `${p.name} · ${errText(err)}`, ms, ok: false });
    } finally {
      done();
    }
  }

  private async announce(name: string, change: unknown): Promise<void> {
    await this.loadCatalogue();
    const target = this.aliases.get(name) ?? name;
    const entry = this.commands?.get(target);
    const shown = typeof change === 'string' && change !== 'none';
    if (!target.startsWith('selection.') && !shown && entry && entry.mutates === false) return;
    events.emit({ type: changeEvent(target), source: 'console', command: target });
  }

  private async help(topic: string): Promise<void> {
    if (!topic) {
      this.info(t('How to type commands'), [
        `scene.summary                     ${t('runs an engine command')}`,
        `camera.set focal_length_mm=85     ${t('name=value; values are read as JSON where they parse, otherwise as text')}`,
        `material.set_params key=3 values.roughness=0.2   ${t('a dotted name fills a nested object')}`,
        `node.rename id=4 name="Front cover"   ${t('quote text with spaces')}`,
        `selection.set {"ids": [4, 7]}     ${t('the arguments as one JSON object')}`,
        `{"name": "history.undo", "args": {}}   ${t('a raw JSON line')}`,
        `help camera.set                   ${t('a command, its description and its arguments')}`,
        `help material.                    ${t('the commands that start with a prefix')}`,
        `clear                             ${t('empties the console (also Ctrl+L)')}`,
        '',
        t('Up and Down recall earlier lines, Tab completes a command name, Esc clears the line or closes the console.'),
      ].join('\n'));
      return;
    }
    await this.loadCatalogue();
    if (!this.commands) { this.fail(t('The command list is not available: the engine did not answer')); return; }
    const exact = this.commands.get(this.aliases.get(topic) ?? topic);
    if (exact && !topic.endsWith('.')) {
      const lines = [typeof exact.description === 'string' ? exact.description : '', ''];
      const args = argLines(exact);
      lines.push(args.length ? t('Arguments (? marks optional ones):') : t('No arguments.'), ...args);
      if (exact.mutates === false) lines.push('', t('Reads only: it does not change the document.'));
      this.info(exact.name, lines.join('\n').trim());
      return;
    }
    const hits = this.names().filter((n) => n.startsWith(topic));
    if (!hits.length) { this.fail(t('No command starts with {prefix}', { prefix: topic })); return; }
    this.info(t('{n} commands start with {prefix}', { n: String(hits.length), prefix: topic }), this.listing(hits));
  }

  private flush(): void {
    this.flushQueued = false;
    const list = this.queue.splice(0);
    if (!list.length) return;
    const log = this.log;
    const stick = log.scrollHeight - log.scrollTop - log.clientHeight < 24;
    const frag = document.createDocumentFragment();
    for (const e of list) frag.appendChild(this.row(e));
    log.appendChild(frag);
    while (log.childElementCount > ROWS_MAX) log.firstElementChild?.remove();
    if (stick) log.scrollTop = log.scrollHeight;
  }

  private toBottom(): void {
    requestAnimationFrame(() => { this.log.scrollTop = this.log.scrollHeight; });
  }

  private row(e: Entry): HTMLElement {
    const n = document.createElement('div');
    n.className = 'fsh-con-row';
    this.seq += 1;
    n.dataset.key = String(this.seq);
    n.dataset.kind = e.kind;
    n.dataset.source = e.source;
    if (e.ok !== undefined) n.dataset.ok = e.ok ? 'true' : 'false';
    const time = document.createElement('span');
    time.className = 'fsh-con-time fsh-tabular';
    time.textContent = clock(e.time);
    const chip = document.createElement('span');
    chip.className = 'fsh-con-src';
    if (e.kind === 'input') chip.innerHTML = glyph('prompt', 12);
    else if (e.kind === 'result' || e.kind === 'error') chip.innerHTML = glyph(e.ok === false ? 'failed' : 'ok', 12);
    else chip.textContent = e.chip;
    const main = document.createElement('span');
    main.className = 'fsh-con-text';
    if (e.who) {
      const who = document.createElement('span');
      who.className = 'fsh-con-who';
      who.textContent = e.who;
      main.appendChild(who);
    }
    main.appendChild(document.createTextNode(e.text));
    const ms = document.createElement('span');
    ms.className = 'fsh-con-ms fsh-tabular';
    if (e.ms !== undefined) ms.textContent = `${e.ms} ms`;
    if (e.kind === 'traffic' && e.ok === false) ms.textContent = ms.textContent ? `${t('failed')} · ${ms.textContent}` : t('failed');
    n.append(time, chip, main, ms);
    if (e.body) {
      const body = document.createElement('pre');
      body.className = 'fsh-con-body';
      body.textContent = e.body;
      n.appendChild(body);
    }
    return n;
  }

  private toggleSource(s: Source): void {
    if (this.hiddenSources.has(s)) this.hiddenSources.delete(s);
    else this.hiddenSources.add(s);
    writeJson(HIDE_KEY, [...this.hiddenSources]);
    this.paintFilters();
  }

  private paintFilters(): void {
    setAttr(this.root, 'data-hide', this.hiddenSources.size ? [...this.hiddenSources].join(' ') : null);
    for (const [s, b] of this.chips) setPressed(b, !this.hiddenSources.has(s));
  }

  private grip(): void {
    const grip = q(this.root, '.fsh-con-grip');
    let startY = 0;
    let startH = 0;
    let frame = 0;
    let next = 0;
    const room = (): number => {
      const host = this.root.parentElement;
      const reserved = parseFloat(host ? getComputedStyle(host).getPropertyValue('--fsh-tl-reserved') : '') || 0;
      return Math.max(MIN_H, (host?.clientHeight ?? 600) - reserved - ROOM_PX);
    };
    const apply = (): void => {
      frame = 0;
      this.height = next;
      setStyleVar(this.root, '--fsh-con-h', `${next}px`);
    };
    grip.addEventListener('pointerdown', (e) => {
      if (e.button !== 0) return;
      e.preventDefault();
      grip.setPointerCapture(e.pointerId);
      startY = e.clientY;
      startH = this.root.getBoundingClientRect().height;
      this.root.classList.add('is-resizing');
    });
    grip.addEventListener('pointermove', (e) => {
      if (!grip.hasPointerCapture(e.pointerId)) return;
      next = Math.round(Math.max(MIN_H, Math.min(room(), startH + startY - e.clientY)));
      if (!frame) frame = requestAnimationFrame(apply);
    });
    const end = (e: PointerEvent): void => {
      if (!grip.hasPointerCapture(e.pointerId)) return;
      grip.releasePointerCapture(e.pointerId);
      this.root.classList.remove('is-resizing');
      if (frame) { cancelAnimationFrame(frame); apply(); }
      writeJson(HEIGHT_KEY, this.height);
    };
    grip.addEventListener('pointerup', end);
    grip.addEventListener('pointercancel', end);
  }
}
