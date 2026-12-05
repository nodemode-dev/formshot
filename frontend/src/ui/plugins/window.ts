import '../graph/graph.css';
import './plugins.css';
import { el, patchList, pendingClass, q, setAttr, setChecked, setClass, setDisabled, setHidden, setText, setTitle, type Disposer } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { formatKeys } from '../../shell/registry';
import { onLanguage, t } from '../../i18n';
import { EditorWindow } from '../graph/window';
import { normaliseKeys } from './commands';
import { pluginIcon } from './icons';
import type { PermissionCard } from './permission';
import type { PanelDecl, PluginCommand, PluginInfo } from './service';
import type { KeyedLine, PluginStore } from './store';

export interface WindowHooks {
  toggle(id: string, on: boolean): Promise<void>;
  allow(id: string): Promise<void>;
  restart(id: string): Promise<void>;
  remove(id: string): Promise<void>;
  run(id: string, command: string): void;
  panel(id: string, panel: string): void;
  installZip(file: File): Promise<string>;
  newPlugin(): Promise<string>;
  addExample(): Promise<string>;
}

export function stateLabel(p: PluginInfo): string {
  if (!p.enabled && p.state !== 'needs_permission' && p.state !== 'refused') return t('Off');
  if (!p.hasCode) return t('On');
  switch (p.state) {
    case 'running': return t('Running');
    case 'starting': return t('Starting');
    case 'crashed': return t('Crashed');
    case 'needs_permission': return t('Needs permission');
    case 'refused': return t('Not allowed');
    default: return t('Stopped');
  }
}

export function stateTone(p: PluginInfo): string {
  if (!p.enabled && p.state !== 'needs_permission' && p.state !== 'refused') return 'off';
  if (!p.hasCode) return 'ok';
  return p.state === 'running' ? 'ok' : p.state === 'starting' ? 'busy' : p.state === 'crashed' || p.state === 'refused' ? 'bad' : p.state === 'needs_permission' ? 'ask' : 'off';
}

function stateLine(p: PluginInfo): string {
  const kind = p.hasCode ? t('Python plugin') : t('Material pack');
  const state = stateLabel(p);
  return p.reason ? `${kind} · ${state}: ${p.reason}` : `${kind} · ${state}`;
}

const NEAR_BOTTOM_PX = 24;

export class PluginsWindow {
  private readonly win: EditorWindow;
  private readonly root: HTMLElement;
  private readonly list: HTMLElement;
  private readonly empty: HTMLElement;
  private readonly none: HTMLElement;
  private readonly info: HTMLElement;
  private readonly cmds: HTMLElement;
  private readonly cmdsEmpty: HTMLElement;
  private readonly panels: HTMLElement;
  private readonly panelsEmpty: HTMLElement;
  private readonly log: HTMLElement;
  private readonly logEmpty: HTMLElement;
  private readonly sw: HTMLInputElement;
  private readonly allowBtn: HTMLButtonElement;
  private readonly restartBtn: HTMLButtonElement;
  private readonly removeBtn: HTMLButtonElement;
  private readonly file: HTMLInputElement;
  private readonly folder: HTMLElement;
  private readonly count: HTMLElement;
  private selected = '';
  private readonly busy = new Set<string>();
  private loadingOff: Disposer | null = null;
  private logFor = '';

  constructor(host: HTMLElement, private readonly store: PluginStore, private readonly hooks: WindowHooks, private readonly card: PermissionCard) {
    this.win = new EditorWindow(host, 'formshot.plugins.window', 'fsh-plg-title');
    this.win.root.classList.add('fsh-plg-win');
    this.root = el(`<div class="fsh-plg">
<div class="fsh-plg-bar">
<button type="button" class="fsh-btn is-sm" data-a="zip">${pluginIcon('zip', 14)}<span class="fsh-plg-btn-text"></span></button>
<button type="button" class="fsh-btn is-sm" data-a="template">${pluginIcon('template', 14)}<span class="fsh-plg-btn-text"></span></button>
<button type="button" class="fsh-btn is-sm" data-a="example">${pluginIcon('example', 14)}<span class="fsh-plg-btn-text"></span></button>
<span class="fsh-plg-gap"></span>
<button type="button" class="fsh-icon-btn" data-a="reload">${icon('refresh', 14)}</button>
</div>
<div class="fsh-plg-main">
<div class="fsh-plg-listbox">
<div class="fsh-plg-list" role="listbox"></div>
<p class="fsh-plg-empty"><span class="fsh-plg-loading"></span><span class="fsh-plg-empty-text"></span></p>
</div>
<div class="fsh-plg-detail">
<p class="fsh-plg-none"></p>
<div class="fsh-plg-info" hidden>
<header class="fsh-plg-info-head">
<span class="fsh-plg-info-mark"></span>
<div class="fsh-plg-info-titles"><h3 class="fsh-plg-info-name fsh-selectable" data-no-i18n></h3><p class="fsh-plg-info-state" data-no-i18n></p></div>
<span class="fsh-plg-chip fsh-plg-info-chip"></span>
</header>
<div class="fsh-plg-info-scroll">
<p class="fsh-plg-info-by fsh-selectable" data-no-i18n></p>
<p class="fsh-plg-info-desc fsh-selectable" data-no-i18n></p>
<div class="fsh-plg-actions">
<label class="fsh-plg-on"><span class="fsh-plg-switch"><input type="checkbox" role="switch"><span class="fsh-plg-track" aria-hidden="true"></span></span><span class="fsh-plg-on-text"></span></label>
<button type="button" class="fsh-btn is-sm" data-a="restart">${pluginIcon('restart', 14)}<span class="fsh-plg-btn-text"></span></button>
<button type="button" class="fsh-btn is-sm" data-a="remove">${icon('trash', 14)}<span class="fsh-plg-btn-text"></span></button>
<button type="button" class="fsh-btn is-sm is-primary fsh-plg-allow" data-a="allow"><span class="fsh-plg-btn-text"></span></button>
</div>
<h4 class="fsh-plg-sec fsh-plg-sec-cmds"></h4>
<div class="fsh-plg-cmds" role="list"></div>
<p class="fsh-plg-sec-empty fsh-plg-cmds-empty"></p>
<h4 class="fsh-plg-sec fsh-plg-sec-panels"></h4>
<div class="fsh-plg-panels" role="list"></div>
<p class="fsh-plg-sec-empty fsh-plg-panels-empty"></p>
</div>
<div class="fsh-plg-logbox">
<h4 class="fsh-plg-sec fsh-plg-sec-log">${pluginIcon('log', 14)}<span class="fsh-plg-sec-log-text"></span></h4>
<div class="fsh-plg-log fsh-selectable" role="log" data-no-i18n></div>
<p class="fsh-plg-log-empty"></p>
</div>
</div>
</div>
</div>
<input type="file" accept=".zip,application/zip" hidden>
</div>`);
    this.win.body.appendChild(this.root);
    this.list = q(this.root, '.fsh-plg-list');
    this.empty = q(this.root, '.fsh-plg-empty');
    this.none = q(this.root, '.fsh-plg-none');
    this.info = q(this.root, '.fsh-plg-info');
    this.cmds = q(this.root, '.fsh-plg-cmds');
    this.cmdsEmpty = q(this.root, '.fsh-plg-cmds-empty');
    this.panels = q(this.root, '.fsh-plg-panels');
    this.panelsEmpty = q(this.root, '.fsh-plg-panels-empty');
    this.log = q(this.root, '.fsh-plg-log');
    this.logEmpty = q(this.root, '.fsh-plg-log-empty');
    this.sw = q<HTMLInputElement>(this.root, '.fsh-plg-on input');
    this.allowBtn = q<HTMLButtonElement>(this.root, '[data-a="allow"]');
    this.restartBtn = q<HTMLButtonElement>(this.root, '[data-a="restart"]');
    this.removeBtn = q<HTMLButtonElement>(this.root, '[data-a="remove"]');
    this.file = q<HTMLInputElement>(this.root, 'input[type="file"]');
    this.folder = el('<span class="fsh-plg-folder fsh-selectable" data-no-i18n></span>');
    this.count = el('<span class="fsh-plg-count fsh-tabular"></span>');
    this.win.status.append(this.count, this.folder);
    q(this.root, '.fsh-plg-detail').appendChild(card.root);
    card.onChange = () => { if (this.win.open) this.paint(); };
    this.wire();
    this.label();
    onLanguage(() => { this.label(); this.paint(); });
    store.on('list', () => { if (this.win.open) this.paint(); });
    store.on('log', (id) => { if (this.win.open && id === this.selected) this.paintLog(); });
    this.win.root.addEventListener('keydown', (e) => {
      if (e.key !== 'Escape' || e.defaultPrevented) return;
      e.stopPropagation();
      this.win.close();
    });
  }

  get open(): boolean { return this.win.open; }

  show(select?: string): void {
    if (select) this.selected = select;
    if (!this.win.open) {
      this.paint();
      this.win.show();
      if (!this.store.loaded) this.loadingOff ??= pendingClass(q(this.root, '.fsh-plg-loading'));
      void this.store.refresh();
    } else this.paint();
    (this.list.querySelector<HTMLElement>('.fsh-plg-row.is-selected') ?? this.list.querySelector<HTMLElement>('.fsh-plg-row'))?.focus();
  }

  select(id: string): void {
    if (this.selected === id) return;
    this.selected = id;
    this.paint();
  }

  private label(): void {
    this.win.setTitle(t('Plugins'));
    setText(q(this.root, '[data-a="zip"] .fsh-plg-btn-text'), t('Install ZIP...'));
    setText(q(this.root, '[data-a="template"] .fsh-plg-btn-text'), t('New Plugin...'));
    setText(q(this.root, '[data-a="example"] .fsh-plg-btn-text'), t('Add Example...'));
    setTitle(q(this.root, '[data-a="zip"]'), t('Install a plugin from a ZIP file'));
    setTitle(q(this.root, '[data-a="template"]'), t('Start a new plugin from the template'));
    setTitle(q(this.root, '[data-a="example"]'), t('Copy one of the example plugins into your plugins folder'));
    const reload = q(this.root, '[data-a="reload"]');
    setTitle(reload, t('Read the plugins folder again'));
    setAttr(reload, 'aria-label', t('Read the plugins folder again'));
    setText(q(this.root, '.fsh-plg-loading'), t('Reading the plugins folder...'));
    setText(this.none, t('Choose a plugin to see its commands, panels and log.'));
    setText(q(this.root, '.fsh-plg-on-text'), t('On'));
    setText(q(this.restartBtn, '.fsh-plg-btn-text'), t('Restart'));
    setText(q(this.removeBtn, '.fsh-plg-btn-text'), t('Remove...'));
    setText(q(this.allowBtn, '.fsh-plg-btn-text'), t('Allow...'));
    setTitle(this.restartBtn, t('Stop the plugin process and start it again'));
    setTitle(this.allowBtn, t('Ask again for permission to run this plugin'));
    setText(q(this.root, '.fsh-plg-sec-cmds'), t('Commands'));
    setText(q(this.root, '.fsh-plg-sec-panels'), t('Panels'));
    setText(q(this.root, '.fsh-plg-sec-log-text'), t('Log'));
    setText(this.cmdsEmpty, t('No commands.'));
    setText(this.panelsEmpty, t('No panels.'));
  }

  private wire(): void {
    q(this.root, '[data-a="zip"]').addEventListener('click', () => this.file.click());
    this.file.addEventListener('change', () => {
      const f = this.file.files?.[0];
      this.file.value = '';
      if (f) void this.after(this.hooks.installZip(f));
    });
    q(this.root, '[data-a="template"]').addEventListener('click', () => void this.after(this.hooks.newPlugin()));
    q(this.root, '[data-a="example"]').addEventListener('click', () => void this.after(this.hooks.addExample()));
    q(this.root, '[data-a="reload"]').addEventListener('click', () => void this.store.refresh());
    this.list.addEventListener('click', (e) => {
      const target = e.target as HTMLElement;
      const row = target.closest<HTMLElement>('.fsh-plg-row');
      if (!row?.dataset.key) return;
      if (target.closest('.fsh-plg-switch')) return;
      this.select(row.dataset.key);
    });
    this.list.addEventListener('change', (e) => {
      const input = e.target as HTMLInputElement;
      const row = input.closest<HTMLElement>('.fsh-plg-row');
      if (row?.dataset.key && input.type === 'checkbox') void this.toggle(row.dataset.key, input.checked);
    });
    this.list.addEventListener('keydown', (e) => {
      const rows = Array.from(this.list.querySelectorAll<HTMLElement>('.fsh-plg-row'));
      const at = rows.findIndex((r) => r.dataset.key === this.selected);
      const next = e.key === 'ArrowDown' ? rows[Math.min(rows.length - 1, at + 1)] : e.key === 'ArrowUp' ? rows[Math.max(0, at - 1)] : null;
      if (!next?.dataset.key) return;
      e.preventDefault();
      this.select(next.dataset.key);
      next.focus();
    });
    this.sw.addEventListener('change', () => { if (this.selected) void this.toggle(this.selected, this.sw.checked); });
    this.allowBtn.addEventListener('click', () => { if (this.selected) void this.act(this.selected, this.hooks.allow(this.selected)); });
    this.restartBtn.addEventListener('click', () => { if (this.selected) void this.act(this.selected, this.hooks.restart(this.selected)); });
    this.removeBtn.addEventListener('click', () => { if (this.selected) void this.act(this.selected, this.hooks.remove(this.selected)); });
    this.cmds.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-plg-item-go');
      const row = b?.closest<HTMLElement>('.fsh-plg-item');
      if (row?.dataset.key && this.selected) this.hooks.run(this.selected, row.dataset.key);
    });
    this.panels.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-plg-item-go');
      const row = b?.closest<HTMLElement>('.fsh-plg-item');
      if (row?.dataset.key && this.selected) this.hooks.panel(this.selected, row.dataset.key);
    });
  }

  private async after(p: Promise<string>): Promise<void> {
    try {
      const id = await p;
      if (id) { this.selected = id; this.paint(); }
    } catch { return; }
  }

  private async toggle(id: string, on: boolean): Promise<void> {
    await this.act(id, this.hooks.toggle(id, on));
  }

  private async act(id: string, p: Promise<void>): Promise<void> {
    this.busy.add(id);
    this.paint();
    try { await p; } finally {
      this.busy.delete(id);
      this.paint();
    }
  }

  private paint(): void {
    const all = this.store.plugins;
    if (this.store.loaded && this.loadingOff) { this.loadingOff(); this.loadingOff = null; }
    if (this.selected && !this.store.get(this.selected)) this.selected = '';
    if (!this.selected && all.length) this.selected = all[0].id;
    patchList(this.list, all, {
      key: (p) => p.id,
      create: (p) => {
        const row = el(`<div class="fsh-plg-row" role="option" tabindex="-1">
<span class="fsh-plg-row-mark"></span>
<span class="fsh-plg-row-text"><span class="fsh-plg-row-name" data-no-i18n></span><span class="fsh-plg-row-desc" data-no-i18n></span></span>
<span class="fsh-plg-chip"></span>
<span class="fsh-plg-switch"><input type="checkbox" role="switch"><span class="fsh-plg-track" aria-hidden="true"></span></span>
</div>`);
        this.paintRow(row, p);
        return row;
      },
      update: (row, p) => this.paintRow(row, p),
    });
    const showEmpty = this.store.loaded ? all.length === 0 : true;
    setHidden(this.empty, !showEmpty);
    setText(q(this.empty, '.fsh-plg-empty-text'), !this.store.loaded ? ''
      : this.store.failed ? t('Could not read the plugins: {reason}', { reason: this.store.failed })
      : t('No plugins yet. Install one from a ZIP file, start a new one from the template or add an example.'));
    const running = all.filter((p) => p.enabled && (p.state === 'running' || !p.hasCode)).length;
    setText(this.count, this.store.loaded ? t('{n} plugins · {m} on', { n: all.length, m: running }) : '');
    setText(this.folder, this.store.folder);
    setTitle(this.folder, this.store.folder);
    this.paintDetail();
  }

  private paintRow(row: HTMLElement, p: PluginInfo): void {
    const mark = q(row, '.fsh-plg-row-mark');
    const kind = p.hasCode ? 'code' : 'material';
    if (mark.dataset.kind !== kind) {
      mark.dataset.kind = kind;
      mark.innerHTML = p.hasCode ? pluginIcon('code', 16) : icon('material', 16);
    }
    setText(q(row, '.fsh-plg-row-name'), p.version ? `${p.name} ${p.version}` : p.name);
    setText(q(row, '.fsh-plg-row-desc'), p.description || p.id);
    setTitle(row, p.description);
    const chip = q(row, '.fsh-plg-chip');
    const asking = this.card.waiting(p.id);
    setText(chip, asking ? t('Needs permission') : stateLabel(p));
    setAttr(chip, 'data-tone', asking ? 'ask' : stateTone(p));
    setTitle(chip, p.reason);
    const sel = p.id === this.selected;
    setClass(row, 'is-selected', sel);
    setAttr(row, 'aria-selected', sel ? 'true' : 'false');
    setAttr(row, 'tabindex', sel ? '0' : '-1');
    setClass(row, 'is-example', p.source === 'example');
    const input = q<HTMLInputElement>(row, 'input');
    setChecked(input, p.enabled);
    setDisabled(input, this.busy.has(p.id));
    setAttr(input, 'aria-label', p.enabled ? t('Turn {name} off', { name: p.name }) : t('Turn {name} on', { name: p.name }));
    setAttr(row, 'aria-busy', this.busy.has(p.id) ? 'true' : null);
  }

  private paintDetail(): void {
    const p = this.selected ? this.store.get(this.selected) : undefined;
    setHidden(this.none, !!p);
    setHidden(this.info, !p);
    this.card.show(p ? p.id : '');
    if (!p) { this.logFor = ''; return; }
    const mark = q(this.info, '.fsh-plg-info-mark');
    const kind = p.hasCode ? 'code' : 'material';
    if (mark.dataset.kind !== kind) {
      mark.dataset.kind = kind;
      mark.innerHTML = p.hasCode ? pluginIcon('code', 20) : icon('material', 20);
    }
    setText(q(this.info, '.fsh-plg-info-name'), p.version ? `${p.name} ${p.version}` : p.name);
    const line = stateLine(p);
    setText(q(this.info, '.fsh-plg-info-state'), line);
    setTitle(q(this.info, '.fsh-plg-info-state'), line);
    const chip = q(this.info, '.fsh-plg-info-chip');
    setText(chip, p.source === 'example' ? t('Example') : t('Installed'));
    setText(q(this.info, '.fsh-plg-info-by'), [p.author ? t('By {author}', { author: p.author }) : '', p.id].filter(Boolean).join(' · '));
    setText(q(this.info, '.fsh-plg-info-desc'), p.description);
    const busy = this.busy.has(p.id);
    setChecked(this.sw, p.enabled);
    setDisabled(this.sw, busy);
    setDisabled(this.restartBtn, busy || !p.enabled || !p.hasCode);
    setTitle(this.restartBtn, !p.hasCode ? t('A material pack has no process to restart') : !p.enabled ? t('Turn the plugin on first') : t('Stop the plugin process and start it again'));
    setDisabled(this.removeBtn, busy);
    setTitle(this.removeBtn, p.source === 'example' ? t('Remove this example from the list') : t('Delete this plugin from your plugins folder'));
    const canAsk = (p.state === 'needs_permission' || p.state === 'refused') && !this.card.waiting(p.id);
    setClass(this.allowBtn, 'is-idle', !canAsk);
    setDisabled(this.allowBtn, busy || !canAsk);
    this.paintItems(this.cmds, this.cmdsEmpty, p.commands.map((c) => ({ key: c.id, title: c.title, note: noteOf(c), go: t('Run') })), !(p.enabled && (p.state === 'running' || !p.hasCode)));
    this.paintItems(this.panels, this.panelsEmpty, p.panels.map((x) => ({ key: x.id, title: x.title, note: panelNote(x), go: t('Show') })), !p.enabled);
    if (this.logFor !== p.id) {
      this.logFor = p.id;
      setText(this.logEmpty, '');
      setHidden(this.logEmpty, false);
      void this.store.loadLog(p.id).catch((err: unknown) => {
        if (this.logFor === p.id) setText(this.logEmpty, t('Could not read the log: {reason}', { reason: err instanceof Error ? err.message : String(err) }));
      });
    }
    this.paintLog();
  }

  private paintItems(host: HTMLElement, empty: HTMLElement, items: Array<{ key: string; title: string; note: string; go: string }>, off: boolean): void {
    patchList(host, items, {
      key: (i) => i.key,
      create: (i) => {
        const row = el(`<div class="fsh-plg-item" role="listitem"><span class="fsh-plg-item-title" data-no-i18n></span><span class="fsh-plg-item-note" data-no-i18n></span><button type="button" class="fsh-btn is-sm fsh-plg-item-go"></button></div>`);
        this.paintItem(row, i, off);
        return row;
      },
      update: (row, i) => this.paintItem(row, i, off),
    });
    setHidden(empty, items.length > 0);
  }

  private paintItem(row: HTMLElement, i: { title: string; note: string; go: string }, off: boolean): void {
    setText(q(row, '.fsh-plg-item-title'), i.title);
    setText(q(row, '.fsh-plg-item-note'), i.note);
    const b = q<HTMLButtonElement>(row, '.fsh-plg-item-go');
    setText(b, i.go);
    setDisabled(b, off);
    setTitle(b, off ? t('Turn the plugin on first') : '');
  }

  private paintLog(): void {
    const id = this.selected;
    if (!id || this.logFor !== id) return;
    const lines = this.store.lines(id);
    const stick = this.log.scrollTop + this.log.clientHeight >= this.log.scrollHeight - NEAR_BOTTOM_PX;
    patchList<KeyedLine>(this.log, lines, {
      key: (l) => String(l.seq),
      create: (l) => {
        const n = document.createElement('div');
        n.className = `fsh-plg-line is-${/^(error|warning|warn|debug)$/.test(l.level) ? l.level : 'info'}`;
        n.textContent = l.text;
        return n;
      },
      update: () => undefined,
    });
    if (lines.length) setHidden(this.logEmpty, true);
    else if (!this.logEmpty.textContent) { setText(this.logEmpty, t('Nothing logged yet.')); setHidden(this.logEmpty, false); }
    if (stick) this.log.scrollTop = this.log.scrollHeight;
  }
}

function noteOf(c: PluginCommand): string {
  const keys = c.keys ? normaliseKeys(c.keys) : '';
  const menu = c.menu === 'Plugins' ? t('Plugins menu') : c.menu === 'Render' ? t('Render menu') : c.menu === 'Scene' ? t('Scene menu') : t('Plugins and part menus');
  return keys ? `${menu} · ${formatKeys(keys)}` : menu;
}

function panelNote(p: PanelDecl): string {
  return p.fields.length === 1 ? t('1 field') : t('{n} fields', { n: p.fields.length });
}
