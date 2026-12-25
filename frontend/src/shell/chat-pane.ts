import type { Api } from './api';
import { events, type EngineEvent } from './events';
import { el, q, setClass, setHidden, setText } from './dom';
import { icon } from './icons';
import { streamTicket } from './window-key';
import { t } from '../i18n';

interface Part { kind: 'text' | 'tool'; text?: string; id?: string; name?: string; input?: string; status?: string; images?: string[] }
interface Meta { seconds?: number; turns?: number | null; costUsd?: number | null; inputTokens?: number; outputTokens?: number }
interface Message { role: 'user' | 'assistant'; text?: string; note?: string; parts?: Part[]; error?: string; meta?: Meta }
interface Usage { input: number; output: number; costUsd: number; context: number; window: number; model: string }
interface State { busy: boolean; messages: Message[]; turn: number; session: string; usage?: Usage }

const NO_USAGE: Usage = { input: 0, output: 0, costUsd: 0, context: 0, window: 0, model: '' };
const INLINE = /(`[^`\n]+`)|(\*\*[^*\n]+\*\*)|(__[^_\n]+__)|(\*[^*\s][^*\n]*\*)|(_[^_\s][^_\n]*_)|(\[[^\]\n]+\]\([^)\s]+\))/g;
const LIST = /^\s*(?:[-*+]|\d+[.)])\s+/;
const ORDERED = /^\s*\d+[.)]\s+/;
const ROW = /^\s*\|.*\|\s*$/;
const RULE = /^\s*\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)*\|?\s*$/;
const FENCE = /^\s*```/;
const HEADING = /^(#{1,4})\s+(.*)$/;

function tokens(n: number): string {
  if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(n % 1_000_000 ? 1 : 0)}M`;
  if (n >= 1000) return `${(n / 1000).toFixed(n >= 100_000 ? 0 : 1)}k`;
  return String(n);
}

function inline(text: string, into: HTMLElement): void {
  let last = 0;
  for (const m of text.matchAll(INLINE)) {
    const at = m.index ?? 0;
    if (at > last) into.appendChild(document.createTextNode(text.slice(last, at)));
    const whole = m[0];
    let node: HTMLElement;
    if (m[1]) { node = document.createElement('code'); node.textContent = whole.slice(1, -1); }
    else if (m[2] || m[3]) { node = document.createElement('strong'); inline(whole.slice(2, -2), node); }
    else if (m[4] || m[5]) { node = document.createElement('em'); inline(whole.slice(1, -1), node); }
    else {
      const parts = /^\[([^\]]+)\]\(([^)]+)\)$/.exec(whole);
      node = document.createElement('span');
      node.className = 'fl-md-link';
      node.textContent = parts?.[1] ?? whole;
      node.title = parts?.[2] ?? '';
    }
    into.appendChild(node);
    last = at + whole.length;
  }
  if (last < text.length) into.appendChild(document.createTextNode(text.slice(last)));
}

function cells(line: string): string[] {
  return line.trim().replace(/^\||\|$/g, '').split('|').map((c) => c.trim());
}

function renderMarkdown(text: string): HTMLElement[] {
  const out: HTMLElement[] = [];
  const lines = text.replace(/\r/g, '').split('\n');
  const at = (n: number): string => lines[n] ?? '';
  let i = 0;
  while (i < lines.length) {
    const line = at(i);
    if (!line.trim()) { i += 1; continue; }
    if (FENCE.test(line)) {
      const pre = document.createElement('pre');
      const code = document.createElement('code');
      const body: string[] = [];
      i += 1;
      while (i < lines.length && !FENCE.test(at(i))) { body.push(at(i)); i += 1; }
      i += 1;
      code.textContent = body.join('\n');
      pre.appendChild(code);
      out.push(pre);
      continue;
    }
    const h = HEADING.exec(line);
    if (h) {
      const node = document.createElement('div');
      node.className = `fl-md-h fl-md-h${Math.min(3, (h[1] ?? '#').length)}`;
      inline(h[2] ?? '', node);
      out.push(node);
      i += 1;
      continue;
    }
    if (/^\s*(-{3,}|\*{3,})\s*$/.test(line)) { out.push(document.createElement('hr')); i += 1; continue; }
    if (LIST.test(line)) {
      const list = document.createElement(ORDERED.test(line) ? 'ol' : 'ul');
      while (i < lines.length && (LIST.test(at(i)) || (/^\s{2,}\S/.test(at(i)) && list.lastElementChild))) {
        if (LIST.test(at(i))) {
          const li = document.createElement('li');
          inline(at(i).replace(LIST, ''), li);
          list.appendChild(li);
        } else if (list.lastElementChild) {
          inline(` ${at(i).trim()}`, list.lastElementChild as HTMLElement);
        }
        i += 1;
      }
      out.push(list);
      continue;
    }
    if (ROW.test(line)) {
      const table = document.createElement('table');
      let head = true;
      while (i < lines.length && ROW.test(at(i))) {
        if (RULE.test(at(i))) { i += 1; continue; }
        const tr = document.createElement('tr');
        for (const c of cells(at(i))) { const td = document.createElement(head ? 'th' : 'td'); inline(c, td); tr.appendChild(td); }
        table.appendChild(tr);
        head = false;
        i += 1;
      }
      const wrap = document.createElement('div');
      wrap.className = 'fl-md-table';
      wrap.appendChild(table);
      out.push(wrap);
      continue;
    }
    const p = document.createElement('p');
    const para: string[] = [];
    while (i < lines.length && at(i).trim() && !LIST.test(at(i)) && !ROW.test(at(i)) && !FENCE.test(at(i)) && !/^#{1,4}\s/.test(at(i))) { para.push(at(i).trim()); i += 1; }
    inline(para.join(' '), p);
    out.push(p);
  }
  return out;
}

class MarkdownStream {
  readonly root: HTMLElement;
  private buffer = '';
  private tail: HTMLElement | null = null;

  constructor(className: string) {
    this.root = document.createElement('div');
    this.root.className = className;
  }

  push(text: string): void {
    this.buffer += text;
    const cut = this.boundary();
    if (cut > 0) {
      const done = this.buffer.slice(0, cut);
      this.buffer = this.buffer.slice(cut);
      for (const n of renderMarkdown(done)) this.root.insertBefore(n, this.tail);
    }
    this.showTail();
  }

  end(): void {
    for (const n of renderMarkdown(this.buffer)) this.root.insertBefore(n, this.tail);
    this.buffer = '';
    this.tail?.remove();
    this.tail = null;
  }

  private boundary(): number {
    let at = this.buffer.lastIndexOf('\n\n');
    while (at > 0) {
      const fences = (this.buffer.slice(0, at).match(/^\s*```/gm) ?? []).length;
      if (fences % 2 === 0) return at + 2;
      at = this.buffer.lastIndexOf('\n\n', at - 1);
    }
    return 0;
  }

  private showTail(): void {
    if (!this.buffer) { this.tail?.remove(); this.tail = null; return; }
    if (!this.tail) {
      this.tail = document.createElement('p');
      this.tail.className = 'fl-md-live';
      this.root.appendChild(this.tail);
    }
    if (this.tail.textContent !== this.buffer) this.tail.textContent = this.buffer;
  }
}

export class ChatPane {
  readonly root: HTMLElement;
  onBusy: (busy: boolean) => void = () => undefined;
  onFail: (err: unknown) => void = () => undefined;
  onHandoff: (session: string) => void = () => undefined;
  private readonly log: HTMLElement;
  private readonly empty: HTMLElement;
  private readonly meter: HTMLElement;
  private reply: HTMLElement | null = null;
  private md: MarkdownStream | null = null;
  private usage: Usage = { ...NO_USAGE };
  private readonly chips = new Map<string, HTMLElement>();
  private busy = false;
  private loaded = false;

  constructor(private readonly api: Api) {
    this.root = el(`<div class="fl-chat" hidden>
<div class="fl-chat-bar"><span class="fl-chat-status fsh-note"></span><span class="fl-chat-usage fsh-tabular" title="Memory: how much of Claude's working memory this conversation uses (it reads all of it again with each message). Reply: tokens written so far. Chat: everything sent and written in this conversation, and what it has cost."></span><span class="fl-dock-spacer"></span>
<button type="button" class="fsh-btn is-sm fl-chat-stop" hidden>Stop</button>
<button type="button" class="fsh-btn is-sm fl-chat-adopt" title="Bring a conversation you had in a Claude Code tab into this chat">From Claude Code...</button>
<button type="button" class="fsh-btn is-sm fl-chat-handoff" title="Continue this conversation in a Claude Code terminal tab">Open in Claude Code</button>
<button type="button" class="fsh-btn is-sm fl-chat-new">New Chat</button></div>
<div class="fl-chat-log" role="log" aria-live="polite"><p class="fl-chat-empty fsh-note">Ask Claude about your scene in the line below: import a model, set up materials, lights and the camera, render a shot. It works through FormShot's tools, every change shows here and in the viewport, and each one can be undone.</p></div>
</div>`);
    this.log = q(this.root, '.fl-chat-log');
    this.empty = q(this.root, '.fl-chat-empty');
    this.meter = q(this.root, '.fl-chat-usage');
    q(this.root, '.fl-chat-stop').addEventListener('click', () => void this.api.cmd('chat.cancel').catch((e: unknown) => this.onFail(e)));
    q(this.root, '.fl-chat-new').addEventListener('click', () => void this.api.cmd('chat.reset').catch((e: unknown) => this.onFail(e)));
    q(this.root, '.fl-chat-handoff').addEventListener('click', () => void this.handoff());
    q(this.root, '.fl-chat-adopt').addEventListener('click', () => void this.adopt());
    events.on('chat.usage', (e) => this.showUsage({ ...this.usage, context: Number(e.context ?? 0), window: Number(e.window ?? 0) || this.usage.window, model: String(e.model ?? this.usage.model) }, Number(e.output ?? 0)));
    events.on('chat.adopted', () => { this.clear(); this.loaded = false; void this.load(); });
    events.on('resync', () => { if (!this.loaded) return; this.clear(); this.loaded = false; void this.load(); });
    events.on('chat.start', (e) => { this.user(String(e.text ?? ''), String(e.note ?? '')); this.begin(); });
    events.on('chat.delta', (e) => this.delta(String(e.text ?? '')));
    events.on('chat.tool', (e) => this.tool({ kind: 'tool', id: String(e.id ?? ''), name: String(e.name ?? ''), input: String(e.input ?? ''), status: 'running' }));
    events.on('chat.toolDone', (e) => {
      const chip = this.chips.get(String(e.id ?? ''));
      if (!chip) return;
      this.status(chip, String(e.status ?? 'done'));
      if (Array.isArray(e.images) && e.images.length) this.images(chip, e.images.map(String));
    });
    events.on('chat.done', (e) => { this.finish(e); if (e.usage && typeof e.usage === 'object') this.showUsage(e.usage as Usage, -1); });
    events.on('chat.reset', () => { this.clear(); this.showUsage({ ...NO_USAGE }, -1); });
  }

  async load(): Promise<void> {
    if (this.loaded) return;
    this.loaded = true;
    try {
      const s = await this.api.cmd<State>('chat.state');
      for (const m of s.messages) {
        if (m.role === 'user') { this.user(m.text ?? '', m.note ?? ''); continue; }
        this.begin();
        for (const p of m.parts ?? []) {
          if (p.kind === 'text') this.delta(p.text ?? '');
          else this.tool(p);
        }
        this.close(m.error ?? '', m.meta ?? {});
      }
      if (s.usage) this.showUsage(s.usage, -1);
      if (s.busy) { this.begin(); this.setBusy(true); }
    } catch (err) {
      this.loaded = false;
      this.onFail(err);
    }
  }

  async send(text: string, context = '', note = ''): Promise<boolean> {
    try { await this.api.cmd('chat.send', { text, context, note }); return true; } catch (err) { this.onFail(err); return false; }
  }

  isBusy(): boolean { return this.busy; }

  private clear(): void {
    this.log.replaceChildren(this.empty);
    setHidden(this.empty, false);
    this.reply = null;
    this.md = null;
    this.chips.clear();
    this.setBusy(false);
  }

  private setBusy(on: boolean): void {
    this.busy = on;
    setHidden(q(this.root, '.fl-chat-stop'), !on);
    setText(q(this.root, '.fl-chat-status'), on ? t('Claude is working...') : '');
    this.onBusy(on);
  }

  private scroll(): void {
    const l = this.log;
    if (l.scrollHeight - l.scrollTop - l.clientHeight < 80) l.scrollTop = l.scrollHeight;
  }

  private user(text: string, note = ''): void {
    setHidden(this.empty, true);
    const n = el('<div class="fl-chat-msg is-user"><span class="fl-chat-said"></span></div>');
    setText(q(n, '.fl-chat-said'), text);
    if (note) { const m = el('<span class="fl-chat-note"></span>'); setText(m, note); n.appendChild(m); }
    this.log.appendChild(n);
    this.scroll();
  }

  private begin(): void {
    setHidden(this.empty, true);
    this.endText();
    this.reply = el('<div class="fl-chat-msg is-claude"></div>');
    this.log.appendChild(this.reply);
    this.setBusy(true);
    this.scroll();
  }

  private delta(text: string): void {
    if (!this.reply) this.begin();
    if (!this.md) {
      this.md = new MarkdownStream('fl-chat-text fl-md');
      this.reply?.appendChild(this.md.root);
    }
    this.md.push(text);
    this.scroll();
  }

  private endText(): void {
    this.md?.end();
    this.md = null;
  }

  private images(after: HTMLElement, paths: string[]): void {
    const row = el('<div class="fl-chat-images"></div>');
    for (const path of paths.slice(0, 6)) {
      const img = el<HTMLImageElement>('<img decoding="async" draggable="false">');
      img.alt = t('What Claude looked at');
      void streamTicket().then((ticket) => {
        img.src = this.api.url(`/api/chat/image?path=${encodeURIComponent(path)}&ticket=${encodeURIComponent(ticket)}`);
      });
      row.appendChild(img);
    }
    after.after(row);
    this.scroll();
  }

  private showUsage(u: Usage, reply: number): void {
    this.usage = u;
    if (!u.context && !u.input && reply < 0) { setText(this.meter, ''); setClass(this.meter, 'is-high', false); return; }
    const parts: string[] = [];
    if (u.context) parts.push(u.window ? t('Memory {used} of {total}', { used: tokens(u.context), total: tokens(u.window) }) : t('Memory {used}', { used: tokens(u.context) }));
    if (reply >= 0) parts.push(t('Reply {n} tokens', { n: tokens(reply) }));
    if (u.input || u.output) parts.push(t('Chat {n} tokens', { n: tokens(u.input + u.output) }));
    if ((u.input || u.output) && u.costUsd) parts.push(`$${u.costUsd.toFixed(u.costUsd < 1 ? 3 : 2)}`);
    setText(this.meter, parts.join(' · '));
    setClass(this.meter, 'is-high', !!u.window && u.context / u.window > 0.8);
  }

  private async handoff(): Promise<void> {
    try {
      const s = await this.api.cmd<State>('chat.state');
      if (!s.session) { this.onFail(new Error('Start a conversation here first; then it can continue in Claude Code')); return; }
      if (s.busy) { this.onFail(new Error('Wait for Claude to finish, or press Stop, before moving the conversation')); return; }
      this.onHandoff(s.session);
    } catch (err) {
      this.onFail(err);
    }
  }

  private async adopt(): Promise<void> {
    try {
      const r = await this.api.cmd<{ sessions: Array<{ id: string; title: string; modified: number; current: boolean }> }>('chat.sessions');
      const pick = r.sessions.find((s) => !s.current);
      if (!pick) { this.onFail(new Error('No other Claude Code conversation in FormShot yet: open one with the Claude Code button first')); return; }
      await this.api.cmd('chat.adopt', { session: pick.id });
    } catch (err) {
      this.onFail(err);
    }
  }

  private tool(p: Part): void {
    if (!this.reply) this.begin();
    this.endText();
    const chip = el(`<div class="fl-chat-tool"><span class="fl-chat-tool-mark">${icon('terminal', 11)}</span><span class="fl-chat-tool-name"></span><span class="fl-chat-tool-input"></span></div>`);
    setText(q(chip, '.fl-chat-tool-name'), p.name ?? '');
    setText(q(chip, '.fl-chat-tool-input'), p.input ?? '');
    chip.title = p.input ?? '';
    this.status(chip, p.status ?? 'running');
    if (p.id) this.chips.set(p.id, chip);
    this.reply?.appendChild(chip);
    if (p.images?.length) this.images(chip, p.images);
    this.scroll();
  }

  private status(chip: HTMLElement, s: string): void {
    for (const k of ['running', 'done', 'error']) setClass(chip, `is-${k}`, s === k);
  }

  private finish(e: EngineEvent): void {
    this.close(String(e.error ?? ''), (e.meta && typeof e.meta === 'object' ? e.meta : {}) as Meta);
  }

  private close(error: string, meta: Meta): void {
    if (!this.reply) this.begin();
    this.endText();
    for (const c of this.reply?.querySelectorAll<HTMLElement>('.fl-chat-tool.is-running') ?? []) this.status(c, 'done');
    if (error) {
      const n = el('<div class="fl-chat-error"></div>');
      setText(n, error);
      this.reply?.appendChild(n);
    }
    if (meta.seconds !== undefined) {
      const n = el('<div class="fl-chat-meta"></div>');
      const bits = [`${meta.seconds} s`];
      if (meta.turns) bits.push(t('{n} steps', { n: meta.turns }));
      if (meta.inputTokens || meta.outputTokens) bits.push(t('{n} tokens', { n: tokens((meta.inputTokens ?? 0) + (meta.outputTokens ?? 0)) }));
      if (meta.costUsd) bits.push(`$${meta.costUsd.toFixed(3)}`);
      setText(n, bits.join(' · '));
      this.reply?.appendChild(n);
    }
    this.reply = null;
    this.setBusy(false);
    this.scroll();
  }
}
