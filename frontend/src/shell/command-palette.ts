import { el, patchList, q, setClass, setHidden, setText } from './dom';
import {
  commandEnabled, commandLabel, commands, keyLabel, menus, onRegistryChange, runCommand, type CommandSpec, type MenuEntry,
} from './registry';
import { t } from '../i18n';

export function fuzzyScore(query: string, text: string): number | null {
  const qs = query.toLowerCase().trim(), s = text.toLowerCase();
  if (!qs) return 0;
  let score = 0, at = 0, prev = -2;
  for (const ch of qs) {
    if (ch === ' ') continue;
    const i = s.indexOf(ch, at);
    if (i < 0) return null;
    score += 1 + (i === prev + 1 ? 6 : 0) + (i === 0 || /[\s>(\-.]/.test(s[i - 1]) ? 4 : 0);
    prev = i;
    at = i + 1;
  }
  return score - s.length / 8;
}

function pathsOf(): Map<string, string> {
  const out = new Map<string, string>();
  const walk = (items: MenuEntry[], trail: string): void => {
    for (const item of items) {
      if ('command' in item) { if (!out.has(item.command)) out.set(item.command, trail); continue; }
      walk(item.items, `${trail} > ${t(item.label)}`);
    }
  };
  for (const m of menus()) if (!m.id.startsWith('context.')) walk(m.items, t(m.label));
  return out;
}

interface Row { cmd: CommandSpec; label: string; path: string; keys: string; score: number }

export class CommandPalette {
  private readonly scrim: HTMLElement;
  private readonly input: HTMLInputElement;
  private readonly list: HTMLElement;
  private readonly empty: HTMLElement;
  private rows: Row[] = [];
  private shown: Row[] = [];
  private index = 0;
  private returnFocus: HTMLElement | null = null;

  constructor(host: HTMLElement) {
    this.scrim = el(`<div class="fsh-scrim fsh-palette-scrim" hidden><div class="fsh-palette" role="dialog" aria-modal="true" aria-label="Command Palette">
<input class="fsh-palette-input" type="text" spellcheck="false" autocomplete="off" placeholder="Type a command" aria-label="Type a command">
<div class="fsh-palette-list" role="listbox"></div>
<p class="fsh-palette-empty" hidden>No matching commands</p>
</div></div>`);
    this.input = q<HTMLInputElement>(this.scrim, '.fsh-palette-input');
    this.list = q(this.scrim, '.fsh-palette-list');
    this.empty = q(this.scrim, '.fsh-palette-empty');
    this.input.addEventListener('input', () => this.filter());
    this.input.addEventListener('keydown', (e) => this.key(e));
    this.scrim.addEventListener('pointerdown', (e) => { if (e.target === this.scrim) this.close(); });
    this.list.addEventListener('click', (e) => {
      const row = (e.target as HTMLElement).closest<HTMLElement>('.fsh-palette-row');
      if (row?.dataset.key) this.run(row.dataset.key);
    });
    this.list.addEventListener('pointermove', (e) => {
      const row = (e.target as HTMLElement).closest<HTMLElement>('.fsh-palette-row');
      const i = row ? this.shown.findIndex((r) => r.cmd.id === row.dataset.key) : -1;
      if (i >= 0 && i !== this.index) { this.index = i; this.mark(false); }
    });
    onRegistryChange('commands', () => { if (this.isOpen) this.collect(); });
    host.appendChild(this.scrim);
  }

  get isOpen(): boolean { return !this.scrim.hidden; }

  open(): void {
    if (this.isOpen) { this.input.select(); return; }
    this.returnFocus = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    this.input.value = '';
    this.collect();
    setHidden(this.scrim, false);
    this.input.focus();
  }

  close(): void {
    if (!this.isOpen) return;
    setHidden(this.scrim, true);
    this.returnFocus?.focus?.();
    this.returnFocus = null;
  }

  private collect(): void {
    const paths = pathsOf();
    this.rows = commands()
      .filter((c) => c.palette !== false && c.id !== 'edit.palette' && commandEnabled(c))
      .map((cmd) => ({ cmd, label: t(commandLabel(cmd)), path: paths.get(cmd.id) ?? (cmd.group ? t(cmd.group) : ''), keys: keyLabel(cmd), score: 0 }));
    this.filter();
  }

  private filter(): void {
    const query = this.input.value;
    const scored: Row[] = [];
    for (const r of this.rows) {
      const a = fuzzyScore(query, r.label), b = fuzzyScore(query, `${r.path} ${r.label} ${r.cmd.id}`);
      const s = a === null ? (b === null ? null : b - 3) : a;
      if (s !== null) scored.push({ ...r, score: s });
    }
    this.shown = query.trim() ? scored.sort((x, y) => y.score - x.score) : scored.sort((x, y) => x.path.localeCompare(y.path) || x.label.localeCompare(y.label));
    patchList(this.list, this.shown, {
      key: (r) => r.cmd.id,
      create: (r) => {
        const node = el(`<div class="fsh-palette-row" role="option"><span class="fsh-palette-label"></span><span class="fsh-palette-path"></span><span class="fsh-palette-keys" data-no-i18n></span></div>`);
        this.paintRow(node, r);
        return node;
      },
      update: (node, r) => this.paintRow(node, r),
    });
    setHidden(this.empty, this.shown.length > 0);
    this.index = 0;
    this.mark(true);
  }

  private paintRow(node: HTMLElement, r: Row): void {
    setText(q(node, '.fsh-palette-label'), r.label);
    setText(q(node, '.fsh-palette-path'), r.path);
    setText(q(node, '.fsh-palette-keys'), r.keys);
    if (node.title !== (r.cmd.description ?? '')) node.title = r.cmd.description ?? '';
  }

  private mark(scroll: boolean): void {
    const nodes = Array.from(this.list.children) as HTMLElement[];
    nodes.forEach((n, i) => { setClass(n, 'is-on', i === this.index); n.setAttribute('aria-selected', i === this.index ? 'true' : 'false'); });
    if (scroll) nodes[this.index]?.scrollIntoView({ block: 'nearest' });
  }

  private key(e: KeyboardEvent): void {
    if (e.key === 'ArrowDown') { this.index = Math.min(this.shown.length - 1, this.index + 1); this.mark(true); }
    else if (e.key === 'ArrowUp') { this.index = Math.max(0, this.index - 1); this.mark(true); }
    else if (e.key === 'Enter') { const r = this.shown[this.index]; if (r) this.run(r.cmd.id); }
    else if (e.key === 'Escape') this.close();
    else { e.stopPropagation(); return; }
    e.preventDefault();
    e.stopPropagation();
  }

  private run(id: string): void {
    this.close();
    runCommand(id);
  }
}
