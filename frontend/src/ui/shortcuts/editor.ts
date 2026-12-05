import { confirmDialog } from '../../shell/dialog';
import { el, isMac, patchList, q, setAttr, setClass, setHidden, setPressed, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { comboOf, commandLabel, formatKeys, getCommand, onRegistryChange, type CommandSpec } from '../../shell/registry';
import { toast } from '../../shell/toast';
import { onLanguage, t } from '../../i18n';
import { askConflict } from './conflict';
import { KEYMAP_FILE, download, pickText, showReport } from './files';
import { glyph } from './glyphs';
import {
  KeymapFileError, choosePreset, clearChord, commitPlan, currentPreset, editable, exportMap, foreignModifier, groupOf, groupRank,
  importMap, isDefault, isModifierKey, onSaveError, ownerOf, planChord, presetChanged, presetTarget, resetAll, resetCommand, resetTakes,
  sameKeys,
} from './keymap';
import { PRESETS, presetById } from './presets';

type Item = { kind: 'group'; key: string; group: string } | { kind: 'cmd'; key: string; cmd: CommandSpec; group: string };
interface Cap { key: string; slot: number; text: string; pending: boolean }

const MAX_KEYS = 4;
const editors = new Set<KeyMapEditor>();

onSaveError((err) => toast(t('Could not save the preference: {error}', { error: err instanceof Error ? err.message : String(err) }), 'error'));

const nameOf = (c: CommandSpec): string => t(commandLabel(c));
const plain = (e: KeyboardEvent): boolean => !e.shiftKey && !e.altKey && !e.ctrlKey && !e.metaKey;

export class KeyMapEditor {
  readonly root: HTMLElement;
  private readonly find: HTMLInputElement;
  private readonly findBtn: HTMLButtonElement;
  private readonly preset: HTMLSelectElement;
  private readonly hint: HTMLElement;
  private readonly list: HTMLElement;
  private readonly empty: HTMLElement;
  private recording: { id: string; slot: number } | null = null;
  private finding = false;
  private found: string | null = null;
  private release: (() => void) | null = null;
  private dirty = true;
  private raf = 0;
  onChange: (() => void) | null = null;

  constructor(readonly where: 'window' | 'page') {
    this.root = el(`<div class="fsh-keys is-${where}">
<div class="fsh-keys-bar">
<span class="fsh-keys-find">${icon('search', 14)}<input class="fsh-input" type="search" spellcheck="false" autocomplete="off"></span>
<button class="fsh-btn is-sm fsh-keys-findkeys" type="button" data-a="findkeys" aria-pressed="false">${glyph('findKeys', 14)}<span class="fsh-keys-btn-text"></span></button>
</div>
<div class="fsh-keys-bar">
<label class="fsh-keys-map"><span class="fsh-keys-map-label"></span><select class="fsh-input fsh-keys-preset"></select></label>
<span class="fsh-keys-gap"></span>
<button class="fsh-btn is-sm" type="button" data-a="export">${icon('export', 14)}<span class="fsh-keys-btn-text"></span></button>
<button class="fsh-btn is-sm" type="button" data-a="import">${icon('import', 14)}<span class="fsh-keys-btn-text"></span></button>
<button class="fsh-btn is-sm" type="button" data-a="resetall"></button>
</div>
<p class="fsh-keys-hint" aria-live="polite"></p>
<div class="fsh-keys-list" role="list"></div>
<p class="fsh-keys-empty" hidden></p>
</div>`);
    this.find = q<HTMLInputElement>(this.root, '.fsh-keys-find input');
    this.findBtn = q<HTMLButtonElement>(this.root, '[data-a="findkeys"]');
    this.preset = q<HTMLSelectElement>(this.root, '.fsh-keys-preset');
    this.hint = q(this.root, '.fsh-keys-hint');
    this.list = q(this.root, '.fsh-keys-list');
    this.empty = q(this.root, '.fsh-keys-empty');
    for (const p of PRESETS) {
      const o = document.createElement('option');
      o.value = p.id;
      this.preset.appendChild(o);
    }
    this.label();
    this.wire();
    editors.add(this);
    onRegistryChange('commands', () => this.queue());
    onLanguage(() => { this.label(); this.queue(); });
  }

  private label(): void {
    this.find.placeholder = this.finding ? t('Press keys to see what they run') : t('Find a command');
    setAttr(this.find, 'aria-label', t('Find a command'));
    setText(q(this.findBtn, '.fsh-keys-btn-text'), t('Find by keys'));
    setTitle(this.findBtn, t('Press a key combination to see which command it runs'));
    setText(q(this.root, '.fsh-keys-map-label'), t('Key map'));
    for (const o of Array.from(this.preset.options)) setText(o, t(presetById(o.value)?.label ?? o.value));
    setText(q(this.root, '[data-a="export"] .fsh-keys-btn-text'), t('Export...'));
    setTitle(q(this.root, '[data-a="export"]'), t('Save the key map as a JSON file'));
    setText(q(this.root, '[data-a="import"] .fsh-keys-btn-text'), t('Import...'));
    setTitle(q(this.root, '[data-a="import"]'), t('Read a key map from a JSON file'));
    setText(q(this.root, '[data-a="resetall"]'), t('Reset All'));
    setTitle(q(this.root, '[data-a="resetall"]'), t('Every shortcut goes back to the FormShot key map.'));
    setText(this.empty, t('No command matches.'));
  }

  private wire(): void {
    this.find.addEventListener('input', () => { if (!this.finding) this.sync(); });
    this.find.addEventListener('keydown', (e) => { if (!this.finding) e.stopPropagation(); });
    this.findBtn.addEventListener('click', () => this.setFinding(!this.finding));
    this.preset.addEventListener('change', () => void this.pickPreset());
    q(this.root, '[data-a="export"]').addEventListener('click', () => this.exportFile());
    q(this.root, '[data-a="import"]').addEventListener('click', () => void this.importFile());
    q(this.root, '[data-a="resetall"]').addEventListener('click', () => void this.resetEverything());
    this.list.addEventListener('click', (e) => {
      const target = e.target as HTMLElement;
      const row = target.closest<HTMLElement>('.fsh-keys-row');
      const id = row?.dataset.id;
      if (!id) return;
      const action = target.closest<HTMLElement>('[data-a]')?.dataset.a;
      if (action === 'cap') {
        const slot = Number(target.closest<HTMLElement>('.fsh-keys-cap')?.dataset.slot ?? '-1');
        if (this.recording?.id === id && this.recording.slot === slot) this.stop(t('Nothing changed.'));
        else this.record(id, slot);
      } else if (action === 'add') {
        if (this.recording?.id === id && this.recording.slot < 0) this.stop(t('Nothing changed.'));
        else this.record(id, -1);
      } else if (action === 'undo') void this.resetOne(id);
    });
  }

  private say(text: string): void { setText(this.hint, text); }

  private record(id: string, slot: number): void {
    for (const ed of editors) ed.stop();
    this.setFinding(false);
    const cmd = getCommand(id);
    if (!cmd) return;
    this.recording = { id, slot };
    const grab = (e: KeyboardEvent): void => {
      e.preventDefault();
      e.stopPropagation();
      if (e.repeat || isModifierKey(e)) return;
      if (e.key === 'Escape' && plain(e)) { this.stop(t('Nothing changed.')); return; }
      if ((e.key === 'Backspace' || e.key === 'Delete') && plain(e)) {
        if (slot >= 0) { clearChord(id, slot); this.stop(t('{command} has one shortcut less.', { command: nameOf(cmd) })); }
        else this.stop(t('Nothing changed.'));
        return;
      }
      if (foreignModifier(e)) { this.say(this.foreignNote()); return; }
      const combo = comboOf(e);
      this.stop('');
      void this.assign(id, slot, combo);
    };
    const away = (e: PointerEvent): void => {
      const n = e.target as HTMLElement | null;
      if (n?.closest('.fsh-keys-cap, .fsh-keys-add') && this.root.contains(n)) return;
      this.stop(t('Nothing changed.'));
    };
    const blur = (): void => this.stop(t('Nothing changed.'));
    window.addEventListener('keydown', grab, true);
    window.addEventListener('keyup', swallow, true);
    window.addEventListener('pointerdown', away, true);
    window.addEventListener('blur', blur);
    this.release = () => {
      window.removeEventListener('keydown', grab, true);
      window.removeEventListener('keyup', swallow, true);
      window.removeEventListener('pointerdown', away, true);
      window.removeEventListener('blur', blur);
      this.release = null;
      this.recording = null;
    };
    this.say(t('Press the new keys for {command}. Escape cancels, Backspace clears.', { command: nameOf(cmd) }));
    this.sync();
  }

  stop(message?: string): void {
    if (this.recording) {
      this.release?.();
      if (message !== undefined) this.say(message);
      this.sync();
    }
  }

  private foreignNote(): string {
    return isMac ? t('Control is not used in shortcuts on a Mac. Use Command instead.') : t('The Windows key is not used in shortcuts. Use Ctrl instead.');
  }

  private async assign(id: string, slot: number, combo: string): Promise<void> {
    const cmd = getCommand(id);
    if (!cmd) return;
    const plan = planChord(id, slot, combo);
    const keys = formatKeys(combo);
    if (!plan) { this.say(t('{keys} already runs {command}.', { keys, command: nameOf(cmd) })); return; }
    if (!plan.owner) {
      commitPlan(plan);
      this.say(t('{keys} now runs {command}.', { keys, command: nameOf(cmd) }));
      return;
    }
    const other = nameOf(plan.owner);
    const old = plan.old ? formatKeys(plan.old) : '';
    const answer = await askConflict({
      title: t('{keys} is taken', { keys }),
      lines: [t('{keys} already runs {other}. Give it to {command}?', { keys, other, command: nameOf(cmd) })],
      swap: plan.old ? t('{command} gets {keys} and {other} gets {old}.', { command: nameOf(cmd), keys, other, old }) : null,
      swapOff: t('Swap needs a shortcut to give back. Change an existing shortcut of {command} to swap.', { command: nameOf(cmd) }),
      replace: t('{command} gets {keys} and {other} loses it.', { command: nameOf(cmd), keys, other }),
    });
    if (!answer) { this.say(t('Nothing changed.')); return; }
    const fresh = planChord(id, slot, combo);
    if (!fresh) return;
    commitPlan(fresh, answer);
    this.say(answer === 'swap'
      ? t('{keys} now runs {command}, and {old} runs {other}.', { keys, command: nameOf(cmd), old, other })
      : t('{keys} now runs {command}; {other} no longer has it.', { keys, command: nameOf(cmd), other }));
  }

  private async resetOne(id: string): Promise<void> {
    this.stop();
    const cmd = getCommand(id);
    if (!cmd || isDefault(id)) return;
    const takes = resetTakes(id);
    if (takes.length) {
      const keys = takes.map((x) => formatKeys(x.combo)).join(', ');
      const others = [...new Set(takes.map((x) => nameOf(x.owner)))].join(', ');
      const answer = await askConflict({
        title: t('{keys} is taken', { keys }),
        lines: [t('Resetting {command} takes {keys} back from {other}.', { command: nameOf(cmd), keys, other: others })],
        swap: null,
        replace: t('{command} gets {keys} and {other} loses it.', { command: nameOf(cmd), keys, other: others }),
      });
      if (answer !== 'replace') { this.say(t('Nothing changed.')); return; }
    }
    resetCommand(id);
    this.say(t('{command} has its shortcut from the key map again.', { command: nameOf(cmd) }));
  }

  setFinding(on: boolean): void {
    if (on === this.finding) return;
    if (on) for (const ed of editors) { ed.stop(); if (ed !== this) ed.setFinding(false); }
    this.finding = on;
    this.found = null;
    this.find.value = '';
    this.find.readOnly = on;
    setPressed(this.findBtn, on);
    setClass(this.root, 'is-finding', on);
    this.label();
    if (on) {
      const grab = (e: KeyboardEvent): void => {
        if (!this.visible()) return;
        e.preventDefault();
        e.stopPropagation();
        if (e.repeat || isModifierKey(e)) return;
        if (e.key === 'Escape' && plain(e)) { this.setFinding(false); return; }
        if (foreignModifier(e)) { this.say(this.foreignNote()); return; }
        const combo = comboOf(e);
        this.found = combo;
        this.find.value = formatKeys(combo);
        const owner = ownerOf(combo);
        this.say(owner ? t('{keys} runs {command}.', { keys: formatKeys(combo), command: nameOf(owner) }) : t('{keys} is free.', { keys: formatKeys(combo) }));
        this.sync();
      };
      const away = (e: PointerEvent): void => { if (!this.root.contains(e.target as Node)) this.setFinding(false); };
      window.addEventListener('keydown', grab, true);
      window.addEventListener('keyup', swallow, true);
      window.addEventListener('pointerdown', away, true);
      this.endFinding = () => {
        window.removeEventListener('keydown', grab, true);
        window.removeEventListener('keyup', swallow, true);
        window.removeEventListener('pointerdown', away, true);
      };
      this.find.focus();
      this.say(t('Press a key combination. Escape ends the search.'));
    } else {
      this.endFinding?.();
      this.endFinding = null;
      this.say('');
    }
    this.sync();
  }

  private endFinding: (() => void) | null = null;

  private async pickPreset(): Promise<void> {
    this.stop();
    const p = presetById(this.preset.value);
    if (!p) return;
    if (presetChanged()) {
      const ok = await confirmDialog('Change the key map?', 'Your own changes to the shortcuts are replaced by the key map you chose.', { ok: 'Change' });
      if (!ok) { this.preset.value = currentPreset().id; return; }
    }
    choosePreset(p);
    this.say(p.id === PRESETS[0].id ? t('The FormShot key map is in use.') : t('The {name} key map is in use. Reset All goes back to FormShot.', { name: t(p.label) }));
  }

  private async resetEverything(): Promise<void> {
    this.stop();
    this.setFinding(false);
    const fresh = currentPreset().id === PRESETS[0].id && !presetChanged();
    if (!fresh) {
      const ok = await confirmDialog('Reset all shortcuts?', 'Every shortcut goes back to the FormShot key map.', { ok: 'Reset All', danger: true });
      if (!ok) return;
    }
    resetAll();
    this.say(t('The FormShot key map is in use.'));
  }

  private exportFile(): void {
    this.stop();
    download(KEYMAP_FILE, exportMap());
    this.say(t('Exported the key map as {name}.', { name: KEYMAP_FILE }));
  }

  private async importFile(): Promise<void> {
    this.stop();
    const file = await pickText();
    if (!file) return;
    try {
      const report = importMap(file.text);
      if (report.skipped.length) showReport(file.name, report, formatKeys);
      this.say(t('{name}: {n} commands set, {m} entries skipped.', { name: file.name, n: report.applied, m: report.skipped.length }));
    } catch (err) {
      if (!(err instanceof KeymapFileError)) throw err;
      this.say(t('{name} is not a FormShot key map file.', { name: file.name }));
      toast(t('{name} is not a FormShot key map file.', { name: file.name }), 'error');
    }
  }

  visible(): boolean { return this.root.isConnected && this.root.getClientRects().length > 0; }

  private queue(): void {
    this.dirty = true;
    if (this.raf || !this.visible()) return;
    this.raf = requestAnimationFrame(() => { this.raf = 0; if (this.dirty) this.sync(); });
  }

  shown(): void { if (this.dirty) this.sync(); }

  hidden(): void { this.stop(); this.setFinding(false); }

  private items(): Item[] {
    const cmds = editable().map((cmd) => ({ cmd, group: groupOf(cmd), name: nameOf(cmd) }));
    cmds.sort((a, b) => groupRank(a.group) - groupRank(b.group) || t(a.group).localeCompare(t(b.group)) || a.name.localeCompare(b.name) || a.cmd.id.localeCompare(b.cmd.id));
    const out: Item[] = [];
    let last = '';
    for (const c of cmds) {
      if (c.group !== last) { out.push({ kind: 'group', key: `g:${c.group}`, group: c.group }); last = c.group; }
      out.push({ kind: 'cmd', key: `c:${c.cmd.id}`, cmd: c.cmd, group: c.group });
    }
    return out;
  }

  private matches(cmd: CommandSpec, group: string, needle: string): boolean {
    const keys = cmd.keys ?? [];
    if (this.finding) return this.found === null || keys.includes(this.found);
    if (!needle) return true;
    return nameOf(cmd).toLowerCase().includes(needle) || t(group).toLowerCase().includes(needle) || cmd.id.toLowerCase().includes(needle)
      || keys.some((k) => formatKeys(k).toLowerCase().includes(needle));
  }

  sync(): void {
    this.dirty = false;
    const needle = this.finding ? '' : this.find.value.trim().toLowerCase();
    this.target = presetTarget(currentPreset());
    const items = this.items();
    const visibleGroups = new Set<string>();
    const hits = new Map<string, boolean>();
    for (const it of items) {
      if (it.kind !== 'cmd') continue;
      const hit = this.matches(it.cmd, it.group, needle);
      hits.set(it.cmd.id, hit);
      if (hit) visibleGroups.add(it.group);
    }
    const paint = (node: HTMLElement, it: Item): void => {
      if (it.kind === 'group') {
        setText(node, t(it.group));
        setHidden(node, !visibleGroups.has(it.group));
        return;
      }
      this.paintRow(node, it.cmd, hits.get(it.cmd.id) === true);
    };
    patchList(this.list, items, {
      key: (it) => it.key,
      create: (it) => {
        const node = it.kind === 'group'
          ? el('<h4 class="fsh-keys-group" role="presentation"></h4>')
          : el(`<div class="fsh-keys-row" role="listitem"><span class="fsh-keys-name"></span><span class="fsh-keys-caps"></span><button class="fsh-icon-btn fsh-keys-add" type="button" data-a="add">${icon('plus', 14)}</button><button class="fsh-icon-btn fsh-keys-undo" type="button" data-a="undo">${icon('undo', 14)}</button></div>`);
        paint(node, it);
        return node;
      },
      update: paint,
    });
    setHidden(this.empty, visibleGroups.size > 0);
    const p = currentPreset();
    if (this.preset.value !== p.id) this.preset.value = p.id;
    setTitle(this.preset, t(p.description));
    this.changed = items.reduce((n, it) => n + (it.kind === 'cmd' && !this.atTarget(it.cmd) ? 1 : 0), 0);
    setClass(this.root, 'is-changed', this.changed > 0);
    this.onChange?.();
  }

  changed = 0;
  private target = new Map<string, string[]>();

  private atTarget(cmd: CommandSpec): boolean { return sameKeys(cmd.keys ?? [], this.target.get(cmd.id) ?? []); }

  private paintRow(node: HTMLElement, cmd: CommandSpec, hit: boolean): void {
    if (node.dataset.id !== cmd.id) node.dataset.id = cmd.id;
    setHidden(node, !hit);
    if (!hit) return;
    const name = nameOf(cmd);
    const nameEl = q(node, '.fsh-keys-name');
    setText(nameEl, name);
    setTitle(nameEl, cmd.description ? `${name} · ${t(cmd.description)}` : name);
    const keys = cmd.keys ?? [];
    const rec = this.recording?.id === cmd.id ? this.recording.slot : null;
    const caps: Cap[] = keys.map((k, i) => ({ key: `s${i}`, slot: i, text: rec === i ? t('Press keys') : formatKeys(k), pending: rec === i }));
    if (rec === -1 || (keys.length === 0 && rec === null)) caps.push({ key: 'new', slot: -1, text: rec === -1 ? t('Press keys') : t('None'), pending: rec === -1 });
    const paintCap = (cap: HTMLElement, c: Cap): void => {
      if (cap.dataset.slot !== String(c.slot)) cap.dataset.slot = String(c.slot);
      setText(cap, c.text);
      setClass(cap, 'is-recording', c.pending);
      setClass(cap, 'is-empty', c.slot < 0 && !c.pending);
      setAttr(cap, 'aria-label', c.slot < 0 ? t('Add a shortcut for {command}', { command: name }) : t('Change the shortcut {keys} of {command}', { keys: c.text, command: name }));
      setTitle(cap, c.slot < 0 ? t('Add a shortcut') : t('Click, then press the new keys. Backspace clears.'));
    };
    patchList(q(node, '.fsh-keys-caps'), caps, {
      key: (c) => c.key,
      create: (c) => {
        const cap = el('<button class="fsh-keys-cap fsh-tabular" type="button" data-a="cap" data-no-i18n></button>');
        paintCap(cap, c);
        return cap;
      },
      update: paintCap,
    });
    const add = q(node, '.fsh-keys-add');
    setClass(add, 'is-idle', keys.length === 0 || keys.length >= MAX_KEYS || rec === -1);
    setAttr(add, 'aria-label', t('Add a shortcut for {command}', { command: name }));
    setTitle(add, t('Add a shortcut'));
    const undo = q(node, '.fsh-keys-undo');
    const same = this.atTarget(cmd);
    setClass(undo, 'is-idle', same);
    setAttr(undo, 'aria-label', t('Restore the default'));
    setTitle(undo, t('Restore the default'));
    setClass(node, 'is-changed', !same);
    setClass(node, 'is-found', this.finding && this.found !== null);
  }
}

function swallow(e: KeyboardEvent): void {
  if (e.key === 'Alt' || e.key === 'Meta' || e.key === 'Control') e.stopPropagation();
}
