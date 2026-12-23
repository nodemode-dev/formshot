import '../styles/menu.css';
import '../styles/topbar.css';
import type { ModuleContext } from './app-shell';
import { inTauri, mountOnce, patchList, q, setAttr, setClass, setDisabled, setHidden, setText, setTitle } from './dom';
import { iconEl, setIcon, type IconName } from './icons';
import {
  commandChecked, commandEnabled, commandLabel, getCommand, getMenu, keyLabel, onCommandRun, onRegistryChange,
  registerTopbarButton, topbarButtons, type TopbarButtonSpec,
} from './registry';
import { ContextMenus, MenuBar, setPendingInfo } from './menu';
import { NativeMenus, wantsNativeMenus } from './native-menu';
import { pendingInfo, registerMenuCommands, registerMenus, registerTextEditCommands } from './menus';
import { APP_NAME } from './brand';
import { startCaption } from './caption';
import { onAndroid } from '../ui/android';
import { onLanguage, t } from '../i18n';

const BUTTONS: TopbarButtonSpec[] = [
  { id: 'palette', command: 'edit.palette', zone: 'end', icon: 'search', title: 'Command Palette', order: 10 },
  { id: 'terminal', command: 'view.terminal', zone: 'end', icon: 'terminal', title: 'Terminal', order: 20 },
  { id: 'claude', command: 'agent.claude', zone: 'end', icon: 'agent', title: 'Claude Code', order: 30 },
  { id: 'chat', command: 'agent.chat', zone: 'end', icon: 'chat', title: 'Chat with Claude', order: 40 },
  { id: 'render', command: 'render.start', zone: 'end', icon: 'render', label: 'Render', title: 'Render the current view', order: 100, primary: true },
  { id: 'settings', command: 'app.settings', zone: 'end', icon: 'settings', title: 'Preferences', order: 1000 },
];

const DESKTOP_ONLY = new Set(['terminal', 'claude']);

type Item = { key: string; spec: TopbarButtonSpec | null };

const ownDrag = (): boolean => ['has-overlay-titlebar', 'has-own-titlebar'].some((c) => document.documentElement.classList.contains(c));

interface DocState { hasDocument: boolean; title: string; dirty: boolean }

class Topbar {
  private readonly start: HTMLElement;
  private readonly end: HTMLElement;
  private readonly doc: HTMLElement;
  private readonly docName: HTMLElement;
  private readonly docDot: HTMLElement;
  private docTimer = 0;
  private docSeq = 0;
  private shownTitle = '';
  private stateQueued = false;

  constructor(private readonly ctx: ModuleContext) {
    mountOnce(ctx.slots.topbarStart, '<div class="fsh-tb-btns"></div><div class="fsh-tb-doc" hidden><span class="fsh-tb-doc-name" data-no-i18n translate="no"></span><span class="fsh-tb-doc-dot" role="img" aria-label="Unsaved changes" title="Unsaved changes" hidden></span></div>');
    this.start = q(ctx.slots.topbarStart, '.fsh-tb-btns');
    this.end = ctx.slots.topbarEnd;
    this.doc = q(ctx.slots.topbarStart, '.fsh-tb-doc');
    this.docName = q(this.doc, '.fsh-tb-doc-name');
    this.docDot = q(this.doc, '.fsh-tb-doc-dot');
    if (ownDrag()) this.doc.setAttribute('data-tauri-drag-region', '');
    onRegistryChange('topbar', () => this.sync());
    onRegistryChange('commands', () => { this.sync(); this.queueDoc(); });
    onRegistryChange('state', () => this.queueState());
    onCommandRun(() => this.queueDoc());
    ctx.events.on('*', () => this.queueDoc());
    onLanguage(() => this.sync());
    this.sync();
    this.queueDoc();
  }

  private queueState(): void {
    if (this.stateQueued) return;
    this.stateQueued = true;
    requestAnimationFrame(() => { this.stateQueued = false; this.sync(); this.queueDoc(); });
  }

  sync(): void {
    this.fill(this.start, topbarButtons('start'));
    this.fill(this.end, topbarButtons('end'));
  }

  private fill(host: HTMLElement, specs: TopbarButtonSpec[]): void {
    const items: Item[] = [];
    let plain = false;
    for (const s of specs) {
      if (s.primary && plain && !items.some((i) => i.spec === null)) items.push({ key: 'sep', spec: null });
      if (!s.primary) plain = true;
      items.push({ key: s.id, spec: s });
    }
    patchList(host, items, {
      key: (i) => i.key,
      create: (i) => this.create(i),
      update: (node, i) => this.update(node, i),
    });
  }

  private create(i: Item): HTMLElement {
    if (!i.spec) {
      const sep = document.createElement('span');
      sep.className = 'fsh-sep fsh-tb-sep';
      sep.setAttribute('aria-hidden', 'true');
      if (ownDrag()) sep.setAttribute('data-tauri-drag-region', '');
      return sep;
    }
    const b = document.createElement('button');
    b.type = 'button';
    b.dataset.tb = i.spec.id;
    if (i.spec.command === 'app.settings') {
      b.dataset.prefsOpen = '';
      b.setAttribute('aria-haspopup', 'dialog');
      b.setAttribute('aria-expanded', 'false');
    }
    if (i.spec.primary || i.spec.label) {
      b.className = `fsh-btn fsh-tb-text${i.spec.primary ? ' is-primary' : ' is-ghost'}`;
      const ic = iconEl(i.spec.icon ?? 'play', 16);
      ic.classList.add('fsh-tb-ic');
      const label = document.createElement('span');
      label.className = 'fsh-tb-label';
      b.append(ic, label);
    } else {
      b.className = 'fsh-icon-btn fsh-tb-btn';
      const ic = iconEl(i.spec.icon ?? 'more', 17);
      ic.classList.add('fsh-tb-ic');
      b.append(ic);
    }
    this.update(b, i);
    return b;
  }

  private update(node: HTMLElement, i: Item): void {
    const spec = i.spec;
    if (!spec || !(node instanceof HTMLButtonElement)) return;
    let command = spec.command, iconName: IconName | undefined = spec.icon, label = spec.label, title = spec.title;
    if (spec.command === 'render.start') {
      const stop = getCommand('render.stop');
      if (stop && commandEnabled(stop)) { command = 'render.stop'; iconName = 'stop'; label = 'Stop'; title = 'Stop the render'; }
    }
    const cmd = getCommand(command);
    setAttr(node, 'data-cmd', command);
    const ic = node.querySelector<HTMLElement>('.fsh-tb-ic');
    if (ic && iconName) setIcon(ic, iconName);
    const lab = node.querySelector('.fsh-tb-label');
    if (lab) setText(lab, t(label ?? (cmd ? commandLabel(cmd) : command)));
    const name = t(title ?? label ?? (cmd ? commandLabel(cmd) : pendingInfo(command)?.label ?? command));
    const keys = cmd ? keyLabel(cmd) : '';
    setTitle(node, keys ? `${name} (${keys})` : name);
    setAttr(node, 'aria-label', name);
    setDisabled(node, !cmd || !commandEnabled(cmd));
    const tick = cmd ? commandChecked(cmd) : undefined;
    setAttr(node, 'aria-pressed', tick === undefined || spec.primary ? null : tick ? 'true' : 'false');
  }

  private queueDoc(): void {
    if (this.docTimer) return;
    this.docTimer = window.setTimeout(() => { this.docTimer = 0; void this.readDoc(); }, 120);
  }

  private async readDoc(): Promise<void> {
    const seq = ++this.docSeq;
    const cmd = getCommand('workspace.state');
    let state: DocState | null = null;
    if (cmd) {
      try {
        const r = await cmd.run() as Partial<DocState> | undefined;
        if (r && typeof r === 'object') state = { hasDocument: !!r.hasDocument, title: typeof r.title === 'string' ? r.title : '', dirty: !!r.dirty };
      } catch {
        state = null;
      }
    }
    if (seq !== this.docSeq) return;
    this.showDoc(state);
  }

  private showDoc(state: DocState | null): void {
    const on = !!state?.hasDocument;
    const name = on ? (state?.title || t('Untitled')) : '';
    setHidden(this.doc, !on);
    setText(this.docName, name);
    setTitle(this.docName, name);
    setHidden(this.docDot, !(on && state?.dirty));
    setClass(this.doc, 'is-dirty', on && !!state?.dirty);
    const title = on ? `${name} · ${APP_NAME}` : APP_NAME;
    if (title === this.shownTitle) return;
    this.shownTitle = title;
    document.title = title;
    if (inTauri()) void import('@tauri-apps/api/core').then((m) => m.invoke('set_window_title', { title })).catch(() => undefined);
  }
}

function startNativeMenus(): void {
  if (!wantsNativeMenus()) return;
  const native = new NativeMenus(pendingInfo);
  const build = (): void => { void native.build().catch(() => undefined); };
  build();
  onRegistryChange('menus', build);
  onRegistryChange('commands', build);
  onRegistryChange('state', () => native.refresh());
  onLanguage(() => { void native.build(true).catch(() => undefined); });
}

export function mount(ctx: ModuleContext): void {
  void startCaption();
  setPendingInfo(pendingInfo);
  const context = new ContextMenus();
  registerMenuCommands((id, x, y, extra, keyboard) => {
    const m = getMenu(id);
    return !!m && context.open(m.items, x, y, extra, keyboard);
  });
  registerMenus();
  for (const b of BUTTONS) if (!onAndroid() || !DESKTOP_ONLY.has(b.id)) registerTopbarButton(b);
  new MenuBar(ctx.slots.menubar);
  const bar = new Topbar(ctx);
  ctx.onReady(() => {
    registerTextEditCommands();
    startNativeMenus();
    bar.sync();
  });
}
