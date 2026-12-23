import '../dock/dock.css';
import '../styles/dock-tokens.css';
import type {
  ConsentChoice, ConsentRequest, DockAdapter, DockAgentStatus, DockChannel, DockErrorKind, DockKind, DockTerminal, StoredChoice, StoredChoiceState,
} from '../dock/adapter';
import { Dock } from '../dock/dock';
import type { ModuleContext } from './app-shell';
import { api, ApiError } from './api';
import { ChatPane } from './chat-pane';
import { el, isMac, q, setChecked, setHidden } from './dom';
import { events } from './events';
import {
  callCommand, comboOf, commandForCombo, getCommand, keyLabel, refreshState, registerCommands, registerMenu, registerSettingsPage,
  registerTopbarButton, runCommand, type CommandSpec,
} from './registry';
import { onTheme } from './themes';
import { keyMessage, windowKeyReady } from './window-key';
import { onLanguage, t } from '../i18n';
import { androidTabs, onAndroid } from '../ui/android';
import { DOCK_STORE, setDockTourSeen } from './dock-tour';
import { anyDialogOpen } from './menu';

export type AgentKind = 'antigravity' | 'grok' | 'opencode' | 'ollama';
type Kind = DockKind | AgentKind;

const homeShown = (): boolean => document.getElementById('fsh-home')?.hidden === false;
const settingsShown = (): boolean => !!document.querySelector('.fsh-settings-scrim:not([hidden])');
const KINDS_SINCE = '2.2.0';
const GROK_SINCE = '2.3.0';
const SETTINGS_PAGE = 'dock.agents';
const EXIT = '{"type": "exit"}';
const FULL: Kind[] = ['chat', 'shell', 'claude', 'codex', 'opencode', 'grok', 'cursor', 'antigravity', 'ollama'];
const SINCE_GROK: Kind[] = ['grok', 'opencode', 'ollama'];
const ANDROID: Kind[] = ['chat'];
const ANDROID_COMMANDS = new Set(['view.dock', 'agent.chat', 'agent.guide', 'agent.guideAgain', 'agent.outside']);
const BASIC: Kind[] = ['chat', 'shell', 'claude'];
const INSTALLS: Array<['claude' | 'codex' | 'cursor' | AgentKind, string]> = [
  ['claude', 'Claude Code'], ['codex', 'Codex'], ['opencode', 'OpenCode'], ['grok', 'Grok Build'], ['cursor', 'Cursor'], ['antigravity', 'Antigravity'],
  ['ollama', 'Ollama'],
];
const PASS = new Set(['edit.palette', 'app.settings', 'app.shortcuts', 'agent.claude', 'agent.chat', 'view.terminal']);
const WORDS = { app: 'FormShot', noun: 'scene', example: 'put the model on a white studio backdrop with soft light', start: './formshot boot' };
const LEAD ="Ask Claude about your scene in the line below: import a model, set up materials, lights and the camera, render a shot. It works through FormShot's tools, every change shows here and in the viewport, and each one can be undone.";
const CHOICES: Array<[StoredChoice, string, string]> = [
  ['ask', 'Ask each time', 'FormShot shows a question in the window whenever an outside agent wants to make a change.'],
  ['allowed', 'Allow all outside agents', 'Outside agents on this computer may change your scene without asking.'],
  ['blocked', 'Block all outside agents', "Every outside agent is refused, FormShot's own Chat and agent tabs included."],
];

function atLeast(have: unknown, want: string): boolean {
  if (typeof have !== 'string') return false;
  const a = have.split('.').map(Number);
  const b = want.split('.').map(Number);
  for (let i = 0; i < 3; i += 1) {
    const x = a[i] ?? 0;
    const y = b[i] ?? 0;
    if (x !== y) return x > y;
  }
  return true;
}

function errorKind(err: unknown): DockErrorKind | null {
  if (err instanceof TypeError) return 'unreachable';
  if (!(err instanceof ApiError)) return null;
  if (err.status === 0) return err.code === 'aborted' ? null : 'unreachable';
  if (err.status === 403) return 'refused';
  if (err.status === 424) return 'notInstalled';
  if (err.status === 405 || (err.status === 404 && /^(Unknown command|Not Found$)/i.test(err.message))) return 'oldEngine';
  if (err.status === 409) return 'busy';
  return err.status >= 502 && err.status <= 504 ? 'unreachable' : null;
}

async function channel(id: string): Promise<DockChannel> {
  await windowKeyReady();
  const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
  const socket = new WebSocket(`${proto}//${location.host}${api.url(`/api/terminal/${encodeURIComponent(id)}`)}`);
  let data = (_chunk: string | Uint8Array): void => undefined;
  let exit = (): void => undefined;
  let closed = (): void => undefined;
  socket.addEventListener('open', () => {
    socket.send(keyMessage());
    data('');
  });
  socket.addEventListener('message', (msg) => {
    const text = String(msg.data);
    if (text === EXIT) exit(); else data(text);
  });
  socket.addEventListener('close', () => closed());
  const send = (text: string): void => {
    if (socket.readyState === WebSocket.OPEN) socket.send(text);
    else if (socket.readyState === WebSocket.CONNECTING) socket.addEventListener('open', () => socket.send(text), { once: true });
  };
  return {
    send: (chunk) => send(JSON.stringify({ type: 'input', data: chunk })),
    resize: (cols, rows) => send(JSON.stringify({ type: 'resize', cols, rows })),
    onData: (handler) => { data = handler; },
    onExit: (handler) => { exit = handler; },
    onClose: (handler) => { closed = handler; },
    close: () => socket.close(),
  };
}

function asRequest(raw: unknown): ConsentRequest | null {
  if (!raw || typeof raw !== 'object') return null;
  const r = raw as Record<string, unknown>;
  if (typeof r.id !== 'string' || !r.id || r.kind === 'plugin') return null;
  const offers =(Array.isArray(r.offers) ? r.offers : []).filter((o): o is ConsentChoice => o === 'deny' || o === 'once' || o === 'always');
  const request: ConsentRequest = {
    id: r.id,
    agent: typeof r.agent === 'string' ? r.agent : '',
    what: typeof r.what === 'string' ? r.what : '',
    offers: offers.length ? offers : ['deny', 'once'],
    always: r.always === 'agent' ? 'agent' : 'all',
  };
  if (typeof r.expires === 'number') request.expires = r.expires;
  if (r.escape === 'deny') request.escape = 'deny';
  if (Array.isArray(r.notes)) request.notes = r.notes.filter((n): n is string => typeof n === 'string');
  return request;
}

const consent: NonNullable<DockAdapter['consent']> = {
  subscribe(add, withdraw) {
    const shown = new Set<string>();
    const put = (r: ConsentRequest | null): void => {
      if (!r || shown.has(r.id)) return;
      shown.add(r.id);
      add(r);
    };
    const gone = (id: string): void => { if (shown.delete(id)) withdraw(id); };
    const recover = async (): Promise<void> => {
      try {
        const s = await api.get<{ requests?: unknown[] }>('/api/agent/consent');
        const live = new Set<string>();
        for (const raw of s.requests ?? []) {
          const r = asRequest(raw);
          if (!r) continue;
          live.add(r.id);
          put(r);
        }
        for (const id of [...shown]) if (!live.has(id)) gone(id);
      } catch { return; }
    };
    events.on('consent.asked', (e) => put(asRequest(e.request)));
    events.on('consent.withdrawn', (e) => gone(String(e.id ?? '')));
    events.on('consent.answered', (e) => gone(String(e.id ?? '')));
    events.on('hello', () => void recover());
    events.on('resync', () => void recover());
    void recover();
  },
  async answer(id, choice) {
    try {
      await api.post(`/api/agent/consent/${encodeURIComponent(id)}`, { answer: choice });
    } catch (err) {
      if (err instanceof ApiError && err.status === 404) return;
      throw err;
    }
  },
};

const storedChoice: NonNullable<DockAdapter['storedChoice']> = {
  async get(): Promise<StoredChoiceState> {
    const s = await api.get<{ choice?: unknown; changedOutside?: unknown }>('/api/agent/consent');
    const value: StoredChoice = s.choice === 'allowed' || s.choice === 'blocked' ? s.choice : 'ask';
    return { value, changedOutside: s.changedOutside === true };
  },
  async set(value) {
    await api.post('/api/agent/consent-choice', { choice: value });
  },
};

async function projectNote(): Promise<string> {
  try {
    const r = await callCommand('workspace.state');
    const s = r.result as { hasDocument?: unknown; title?: unknown } | undefined;
    return s && s.hasDocument === true && typeof s.title === 'string' && s.title ? `FormShot window: open project ${s.title}` : '';
  } catch {
    return '';
  }
}

function comboId(e: KeyboardEvent): string | undefined {
  const combo = comboOf(e);
  if ((e.ctrlKey || e.metaKey) && ((e.ctrlKey && e.metaKey) || !combo.includes('Mod+'))) return undefined;
  return commandForCombo(combo)?.id;
}

function formshotDock(ctx: ModuleContext, dock: () => Dock<AgentKind>, builtin: () => Kind[]): DockAdapter<AgentKind> {
  let pane: ChatPane | null = null;
  const fail = (err: unknown): void => ctx.toast(err instanceof Error ? err.message : String(err), 'error');
  const tell = async (text: string, tab: Kind | null): Promise<boolean> => {
    if (tab === 'chat' && pane) {
      if (pane.isBusy()) return false;
      const chat = pane;
      await chat.send(text, await projectNote());
      return true;
    }
    const extra = await projectNote();
    return dock().claude(extra ? `${text} (${extra})` : text);
  };
  return {
    words: { ...WORDS, lead: LEAD },
    strings: { grok: 'Grok Build', tourClose: 'Skip' },
    firstRun: () => {
      if (homeShown() || settingsShown() || anyDialogOpen()) return false;
      setDockTourSeen(true);
      return true;
    },
    placement: {
      mode: 'own',
      storage: { key: DOCK_STORE },
      sizes: { minHeight: 140, maxHeightShare: 0.7, defaultHeight: 280, minWidth: 320, maxWidthShare: 0.6, defaultWidth: 440 },
    },
    isDockChord: (e) => comboId(e) === 'view.dock',
    chordLabel: () => {
      const cmd = getCommand('view.dock');
      return (cmd && keyLabel(cmd)) || `${isMac ? 'Cmd' : 'Ctrl'}+J`;
    },
    passKey: (e) => {
      const id = comboId(e);
      return id !== undefined && PASS.has(id);
    },
    tabs: () => ({ builtin: builtin(), own: androidTabs() }),
    classes: { iconButton: 'fsh-icon-btn', button: 'fsh-btn is-sm', primaryButton: 'is-primary', input: 'fsh-input', select: 'fsh-input', note: 'fsh-note' },
    t: (_key, english) => t(english.replace(/\{(app|noun|example|start)\}/g, (m, name: string) => WORDS[name as keyof typeof WORDS] ?? m)),
    onTheme: (handler) => {
      onTheme(handler);
      onLanguage(handler);
    },
    errors: {
      message: (err) => (err instanceof ApiError ? err.message : null),
      kind: errorKind,
    },
    terminal: {
      list: async () => (await api.cmd<{ terminals: DockTerminal<AgentKind>[] }>('terminal.list')).terminals,
      open: async (kind, o) => {
        if (kind === 'shell') return api.cmd<DockTerminal<AgentKind>>('terminal.open', { cols: o.cols, rows: o.rows });
        if (kind === 'claude') {
          return api.cmd<DockTerminal<AgentKind>>('claudecode.open', {
            cols: o.cols, rows: o.rows, ...(o.prompt ? { prompt: o.prompt } : {}), ...(o.resume ? { resume: o.resume } : {}),
          });
        }
        return api.cmd<DockTerminal<AgentKind>>('agents.open', { kind, cols: o.cols, rows: o.rows });
      },
      restart: async (id) => { await api.cmd('terminal.restart', { id }); },
      close: async (id) => { await api.cmd('terminal.close', { id }); },
      channel,
    },
    agentStatus: async () => {
      try {
        const s = await api.cmd<DockAgentStatus<AgentKind> & { contract?: string }>('agents.status');
        const { contract, ...programs } = s;
        if (atLeast(contract, KINDS_SINCE)) return programs;
        return { claude: programs.claude ?? { installed: false, version: null, install: '', signedIn: null } };
      } catch (err) {
        if (errorKind(err) === 'unreachable') return null;
        const old = await api.cmd<{ installed?: boolean; version?: string | null; install?: string }>('claudecode.status').catch(() => null);
        return old ? { claude: { installed: old.installed === true, version: old.version ?? null, install: old.install ?? '', signedIn: null } } : null;
      }
    },
    install: async (kind, o) => api.cmd<DockTerminal<AgentKind>>('agents.install', { kind, cols: o.cols, rows: o.rows }),
    chat: {
      pane: (box) => {
        const chat = new ChatPane(api);
        chat.onFail = fail;
        chat.onHandoff = (session) => { void dock().claude(undefined, session); };
        chat.root.hidden = false;
        box.appendChild(chat.root);
        pane = chat;
        return {
          shown: () => { void chat.load(); },
          busy: () => chat.isBusy(),
          send: (text) => tell(text, 'chat'),
        };
      },
      ask: { send: (text, tab) => tell(text, tab) },
    },
    consent,
    storedChoice,
    openSettings: () => { runCommand('app.settings', { page: SETTINGS_PAGE }); },
  };
}

function agentsPage(host: HTMLElement): void {
  const root = el(`<div class="fsh-dock-agents">
  <p class="fsh-note">Outside agents are AI programs on this computer, such as Claude Code, Codex, Cursor, Antigravity or Grok, that reach FormShot through its MCP server.</p>
  <div class="fsh-dock-agents-list" role="radiogroup" aria-label="Outside agents"></div>
  <p class="fsh-note fsh-dock-agents-error" role="status" hidden>The FormShot service is not reachable, so this setting cannot be read or changed now.</p>
</div>`);
  const list = q(root, '.fsh-dock-agents-list');
  const error = q(root, '.fsh-dock-agents-error');
  const inputs = new Map<StoredChoice, HTMLInputElement>();
  for (const [value, label, note] of CHOICES) {
    const row = el(`<label class="fsh-dock-agents-row"><input type="radio" name="fsh-dock-agents" value="${value}"><span class="fsh-dock-agents-text"><span class="fsh-dock-agents-label">${label}</span><span class="fsh-note">${note}</span></span></label>`);
    const input = q<HTMLInputElement>(row, 'input');
    input.addEventListener('change', () => {
      if (!input.checked) return;
      void storedChoice.set(value).then(() => setHidden(error, true), () => { setHidden(error, false); void read(); });
    });
    inputs.set(value, input);
    list.appendChild(row);
  }
  const read = async (): Promise<void> => {
    try {
      const s = await storedChoice.get();
      for (const [value, input] of inputs) setChecked(input, value === s.value);
      setHidden(error, true);
    } catch {
      setHidden(error, false);
    }
  };
  host.appendChild(root);
  void read();
}

export function mount(ctx: ModuleContext): void {
  let made: Dock<AgentKind> | null = null;
  const android = onAndroid();
  let builtin: Kind[] = android ? ANDROID : FULL;
  const dock = (): Dock<AgentKind> => made as Dock<AgentKind>;
  made = new Dock<AgentKind>(formshotDock(ctx, dock, () => builtin));
  const d = made;
  d.onChange = refreshState;
  d.onTab = refreshState;
  d.mount(ctx.slots.dock);
  const kept = <T extends { id?: string; command?: string }>(list: T[]): T[] => (android ? list.filter((c) => ANDROID_COMMANDS.has(c.id ?? c.command ?? '')) : list);

  registerCommands(kept<CommandSpec>([
    {
      id: 'view.dock', label: () => (d.isOpen() ? 'Hide Agent Dock' : 'Show Agent Dock'), keys: ['Mod+J'], group: 'View', icon: 'panelBottom', allowInField: true,
      description: 'Shows or hides the agent dock under the viewport or at its right; programs keep running while it is hidden.',
      checked: () => d.isOpen(), run: () => d.toggle(),
    },
    {
      id: 'view.terminal', label: 'Terminal', group: 'View', icon: 'terminal', allowInField: true,
      description: 'Brings a shell tab of the agent dock forward, opening one when there is none.',
      checked: () => d.isShowing('shell'), run: () => d.show('shell'),
    },
    {
      id: 'view.newTerminal', label: 'New Terminal', group: 'View', icon: 'plus',
      description: 'Opens a new shell tab in the agent dock.',
      run: () => d.newTerminal(),
    },
    {
      id: 'agent.claude', label: 'Claude Code', keys: ['Shift+Mod+J'], group: 'Agent', icon: 'agent', allowInField: true,
      description: "Starts Claude Code in the agent dock, connected to FormShot's tools, or brings its running tab forward.",
      checked: () => d.isShowing('claude'), run: () => d.show('claude'),
    },
    {
      id: 'agent.chat', label: 'Chat with Claude', keys: ['Alt+Mod+J'], group: 'Agent', icon: 'chat', allowInField: true,
      description: "Opens the Chat tab, where Claude answers in plain language and works through FormShot's tools.",
      checked: () => d.isShowing('chat'), run: () => d.show('chat'),
    },
    {
      id: 'agent.codex', label: 'Codex', group: 'Agent', icon: 'terminal',
      description: 'Opens Codex in a tab of the agent dock when it is installed on this computer.',
      checked: () => d.isShowing('codex'), run: () => d.show('codex'),
    },
    {
      id: 'agent.cursor', label: 'Cursor', group: 'Agent', icon: 'terminal',
      description: 'Opens the Cursor agent in a tab of the agent dock when it is installed on this computer.',
      checked: () => d.isShowing('cursor'), run: () => d.show('cursor'),
    },
    {
      id: 'agent.antigravity', label: 'Antigravity', group: 'Agent', icon: 'terminal',
      description: 'Opens Antigravity in a tab of the agent dock when it is installed on this computer.',
      checked: () => d.isShowing('antigravity'), run: () => d.show('antigravity'),
    },
    {
      id: 'agent.grok', label: 'Grok Build', group: 'Agent', icon: 'terminal',
      description: 'Opens Grok Build in a tab of the agent dock when it is installed on this computer.',
      checked: () => d.isShowing('grok'), run: () => d.show('grok'),
    },
    {
      id: 'agent.opencode', label: 'OpenCode', group: 'Agent', icon: 'terminal',
      description: 'Opens OpenCode in a tab of the agent dock when it is installed on this computer.',
      checked: () => d.isShowing('opencode'), run: () => d.show('opencode'),
    },
    {
      id: 'agent.ollama', label: 'Ollama', group: 'Agent', icon: 'terminal',
      description: 'Opens Ollama in a tab of the agent dock with the model chosen under Providers, when it is installed on this computer.',
      checked: () => d.isShowing('ollama'), run: () => d.show('ollama'),
    },
    ...INSTALLS.map(([kind, name]): CommandSpec => ({
      id: `agent.install.${kind}`, label: `Install ${name}`, group: 'Agent', icon: 'import',
      description: `Runs the maker's install command for ${name} in a new terminal tab of the agent dock, with the command shown.`,
      run: () => { void d.install(kind); },
    })),
    {
      id: 'agent.guide', label: 'Show Me Around the Agent Dock', group: 'Agent', icon: 'help',
      description: 'Walks through the agent dock step by step.',
      run: () => d.guide(),
    },
    {
      id: 'agent.guideAgain', label: 'Show agent dock tour again', group: 'Agent', palette: false,
      description: 'Shows the agent dock tour now when the dock is open, else the next time it opens.',
      run: () => {
        const now = d.isOpen() && !homeShown();
        setDockTourSeen(now);
        if (!now) { ctx.toast(t('The tour starts the next time you open the agent dock.')); return; }
        if (settingsShown()) runCommand('app.settings');
        void d.guide();
      },
    },
    {
      id: 'agent.outside', label: 'Outside Agents...', group: 'Agent', icon: 'lock',
      description: 'Chooses whether outside agents are asked about, allowed or blocked.',
      run: () => runCommand('app.settings', { page: SETTINGS_PAGE }),
    },
  ]));

  registerMenu({
    id: 'view',
    items: kept([
      { command: 'view.dock', section: 80 },
      { command: 'view.terminal', section: 80 },
      { command: 'view.newTerminal', section: 80 },
    ]),
  });
  registerMenu({
    id: 'agent',
    label: 'Agent',
    items: kept([
      { command: 'agent.claude', section: 10 },
      { command: 'agent.chat', section: 10 },
      { command: 'agent.codex', section: 20 },
      { command: 'agent.opencode', section: 20 },
      { command: 'agent.grok', section: 20 },
      { command: 'agent.cursor', section: 20 },
      { command: 'agent.antigravity', section: 20 },
      { command: 'agent.ollama', section: 20 },
      ...INSTALLS.map(([kind]) => ({ command: `agent.install.${kind}`, section: 25 })),
      { command: 'agent.outside', section: 30 },
      { command: 'agent.guide', section: 30 },
    ]),
  });

  if (!android) registerTopbarButton({ id: 'dock.claude', command: 'agent.claude', zone: 'end', icon: 'agent', label: 'Claude Code', title: 'Claude Code', order: 60 });
  registerTopbarButton({ id: 'dock.chat', command: 'agent.chat', zone: 'end', icon: 'chat', label: 'Chat with Claude', title: 'Chat with Claude', order: 61 });

  registerSettingsPage({
    id: SETTINGS_PAGE, title: 'Outside agents', icon: 'agent', order: 70, group: 'Agents',
    keywords: ['agents', 'MCP', 'consent', 'permission', 'Claude Code', 'Codex', 'OpenCode', 'Grok Build', 'Cursor', 'Antigravity', 'Ollama'],
    mount: agentsPage,
  });

  events.on('terminal.opened', () => void d.sync());
  void api.health().then((h) => {
    if (android || atLeast(h.contract, GROK_SINCE)) return;
    builtin = atLeast(h.contract, KINDS_SINCE) ? FULL.filter((k) => !SINCE_GROK.includes(k)) : BASIC;
    d.refresh();
  }, () => undefined);
}
