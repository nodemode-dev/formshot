import '../graph/graph.css';
import './shortcuts.css';
import type { ModuleContext } from '../../shell/app-shell';
import { setText } from '../../shell/dom';
import { onLanguage, t } from '../../i18n';
import { EditorWindow } from '../graph/window';
import { KeyMapEditor } from './editor';
import { currentPreset } from './keymap';

class ShortcutsWindow {
  private readonly win: EditorWindow;
  private readonly editor: KeyMapEditor;
  private readonly count: HTMLElement;

  constructor(host: HTMLElement) {
    this.win = new EditorWindow(host, 'formshot.shortcuts.window', 'fsh-keys-title');
    this.win.root.classList.add('fsh-keys-win');
    this.editor = new KeyMapEditor('window');
    this.win.body.appendChild(this.editor.root);
    this.count = document.createElement('span');
    this.count.className = 'fsh-keys-count';
    this.win.status.appendChild(this.count);
    this.editor.onChange = () => this.paintStatus();
    this.win.onClose = () => this.editor.hidden();
    this.win.root.addEventListener('keydown', (e) => {
      if (e.key !== 'Escape' || e.defaultPrevented) return;
      e.stopPropagation();
      this.win.close();
    });
    this.label();
    onLanguage(() => this.label());
  }

  private label(): void { this.win.setTitle(t('Keyboard Shortcuts')); }

  private paintStatus(): void {
    const p = currentPreset();
    setText(this.count, this.editor.changed
      ? t('{name} key map · {n} commands changed', { name: t(p.label), n: this.editor.changed })
      : t('{name} key map', { name: t(p.label) }));
  }

  open(): void {
    if (!this.win.open) {
      this.editor.sync();
      this.win.show();
    }
    this.editor.shown();
    this.editor.root.querySelector<HTMLInputElement>('.fsh-keys-find input')?.focus();
  }
}

export function mount(ctx: ModuleContext): void {
  let win: ShortcutsWindow | null = null;
  const open = (): void => {
    win ??= new ShortcutsWindow(ctx.slots.overlayRoot);
    win.open();
  };
  const taken = ctx.registry.getCommand('app.shortcuts');
  if (taken) {
    taken.run = open;
    taken.description = 'Show and change the keyboard shortcuts.';
    return;
  }
  ctx.registry.registerCommand({ id: 'app.shortcuts', label: 'Keyboard Shortcuts...', group: 'App', description: 'Show and change the keyboard shortcuts.', run: open });
}
