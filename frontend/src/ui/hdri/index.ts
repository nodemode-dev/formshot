import '../graph/graph.css';
import './hdri.css';
import type { ModuleContext } from '../../shell/app-shell';
import { api } from '../../shell/api';
import { el, q, setAttr, setDisabled, setText } from '../../shell/dom';
import { t } from '../../i18n';
import { EditorWindow } from '../graph/window';
import { errorText, store } from '../render/store';

export const HDRI_COMMAND = 'scene.hdriEditor';
const PREVIEW_DELAY_MS = 180;

interface Slider { key: string; label: string; min: number; max: number; step: number; def: number; unit: string }

const SLIDERS: readonly Slider[] = [
  { key: 'exposure', label: 'Exposure', min: -4, max: 4, step: 0.1, def: 0, unit: ' EV' },
  { key: 'temperature', label: 'Temperature', min: -1, max: 1, step: 0.05, def: 0, unit: '' },
  { key: 'tint', label: 'Tint', min: -1, max: 1, step: 0.05, def: 0, unit: '' },
  { key: 'saturation', label: 'Saturation', min: 0, max: 2, step: 0.05, def: 1, unit: '' },
  { key: 'contrast', label: 'Contrast', min: 0.5, max: 2, step: 0.05, def: 1, unit: '' },
  { key: 'blur', label: 'Blur', min: 0, max: 30, step: 0.5, def: 0, unit: '°' },
  { key: 'rotate', label: 'Rotate', min: -180, max: 180, step: 1, def: 0, unit: '°' },
];

const folderOf = (path: string): string => path.replace(/[\\/][^\\/]*$/, '');
const sep = (dir: string): string => (dir.includes('\\') && !dir.includes('/') ? '\\' : '/');
const stamp = (): string => new Date().toISOString().replace(/[-:]/g, '').replace('T', '-').slice(0, 15);

class HdriWindow {
  private readonly win: EditorWindow;
  private readonly preview: HTMLImageElement;
  private readonly note: HTMLElement;
  private readonly bake: HTMLInputElement;
  private readonly saveBtn: HTMLButtonElement;
  private readonly values = new Map<string, number>();
  private readonly inputs = new Map<string, [HTMLInputElement, HTMLElement]>();
  private timer = 0;
  private seq = 0;

  constructor(host: HTMLElement, private readonly ctx: ModuleContext) {
    this.win = new EditorWindow(host, 'formshot.hdri.window', 'fsh-hdri-title');
    this.win.root.classList.add('fsh-hdri-win');
    this.win.setTitle(t('HDRI Editor'));
    const root = el(`<div class="fsh-hdri">
<div class="fsh-hdri-side"><div class="fsh-hdri-rows"></div>
<label class="fsh-hdri-check"><input type="checkbox" checked><span data-k="bake"></span></label>
<p class="fsh-hdri-hint" data-k="hint"></p></div>
<div class="fsh-hdri-main"><div class="fsh-hdri-frame"><img class="fsh-hdri-img" alt=""></div>
<p class="fsh-hdri-note" data-no-i18n></p>
<div class="fsh-hdri-actions"><button type="button" class="fsh-btn" data-a="reset"></button><button type="button" class="fsh-btn is-primary" data-a="save"></button></div></div>
</div>`);
    const rows = q(root, '.fsh-hdri-rows');
    for (const s of SLIDERS) {
      this.values.set(s.key, s.def);
      const row = el(`<label class="fsh-hdri-row"><span class="fsh-hdri-label"></span><input type="range"><span class="fsh-hdri-val fsh-tabular" data-no-i18n></span></label>`);
      setText(q(row, '.fsh-hdri-label'), t(s.label));
      const input = q<HTMLInputElement>(row, 'input');
      input.min = String(s.min); input.max = String(s.max); input.step = String(s.step); input.value = String(s.def);
      const val = q(row, '.fsh-hdri-val');
      this.inputs.set(s.key, [input, val]);
      input.addEventListener('input', () => { this.values.set(s.key, Number(input.value)); this.paintValue(s); this.queue(); });
      input.addEventListener('dblclick', () => { this.values.set(s.key, s.def); input.value = String(s.def); this.paintValue(s); this.queue(); });
      this.paintValue(s);
      rows.appendChild(row);
    }
    this.bake = q<HTMLInputElement>(root, '.fsh-hdri-check input');
    setText(q(root, '[data-k="bake"]'), t('Bake the pins into the picture'));
    setText(q(root, '[data-k="hint"]'), t('Edits the environment picture (an HDRI, the studio or a colour) with its brightness. Save makes a new HDR file in the project folder and lights the scene with it; Undo goes back.'));
    this.bake.addEventListener('change', () => this.queue());
    this.preview = q<HTMLImageElement>(root, '.fsh-hdri-img');
    this.note = q(root, '.fsh-hdri-note');
    const reset = q<HTMLButtonElement>(root, '[data-a="reset"]');
    this.saveBtn = q<HTMLButtonElement>(root, '[data-a="save"]');
    setText(reset, t('Reset'));
    setText(this.saveBtn, t('Save as new HDRI'));
    reset.addEventListener('click', () => this.reset(true));
    this.saveBtn.addEventListener('click', () => void this.run(true));
    this.win.body.appendChild(root);
  }

  get open(): boolean { return this.win.open; }
  close(): void { this.win.close(); }
  show(): void { this.win.show(); void store.reload().then(() => this.queue()); }

  private paintValue(s: Slider): void {
    const v = this.values.get(s.key) ?? s.def;
    const pair = this.inputs.get(s.key);
    if (pair) setText(pair[1], `${s.key === 'exposure' && v > 0 ? '+' : ''}${v.toFixed(s.step < 1 ? (s.step < 0.1 ? 2 : 1) : 0)}${s.unit}`);
  }

  private reset(clear = true): void {
    if (clear) this.say('');
    for (const s of SLIDERS) {
      this.values.set(s.key, s.def);
      const pair = this.inputs.get(s.key);
      if (pair) pair[0].value = String(s.def);
      this.paintValue(s);
    }
    this.bake.checked = true;
    this.queue();
  }

  queue(): void {
    if (!this.win.open) return;
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.run(false), PREVIEW_DELAY_MS);
  }

  private say(text: string, bad = false): void {
    setText(this.note, text);
    setAttr(this.note, 'data-tone', bad ? 'bad' : null);
  }

  private async run(save: boolean): Promise<void> {
    const args: Record<string, unknown> = { bake_pins: this.bake.checked, preview: 768 };
    for (const [k, v] of this.values) args[k] = v;
    if (save) {
      if (!store.path) { this.say(t('Save the project first: the new HDRI goes into its folder.'), true); return; }
      const dir = folderOf(store.path);
      args.path = `${dir}${sep(dir)}hdri${sep(dir)}environment-${stamp()}.hdr`;
      args.apply = true;
      setDisabled(this.saveBtn, true);
    }
    const seq = ++this.seq;
    try {
      const out = await api.dispatch<{ png_base64?: string; path?: string | null }>('environment.edit', args, { timeoutMs: 120000 });
      if (seq !== this.seq) return;
      if (out.png_base64) this.preview.src = `data:image/png;base64,${out.png_base64}`;
      if (save && out.path) {
        this.say(t('Saved {file} and lit the scene with it', { file: out.path }));
        this.ctx.events.emit({ type: 'document.changed', source: 'hdri' });
        this.reset(false);
      } else if (!save && this.note.getAttribute('data-tone') === 'bad') this.say('');
    } catch (err) {
      if (seq === this.seq) this.say(errorText(err), true);
    } finally {
      if (save) setDisabled(this.saveBtn, false);
    }
  }
}

export function mount(ctx: ModuleContext): void {
  let win: HdriWindow | null = null;
  for (const type of ['document.changed', 'scene.changed', 'ui.workspace.loaded']) ctx.events.on(type, (e) => {
    if (win?.open && (e as { source?: string }).source !== 'hdri') win.queue();
  });
  ctx.registry.registerCommand({
    id: HDRI_COMMAND,
    label: 'HDRI Editor...',
    group: 'Scene',
    description: 'Adjust the environment picture: exposure, white balance, saturation, contrast, blur and rotation, with its pins baked in, saved as a new HDR file.',
    checked: () => win?.open === true,
    run: (args) => {
      if (win?.open && args?.open !== true) { win.close(); return; }
      if (!win) win = new HdriWindow(ctx.slots.overlayRoot, ctx);
      win.show();
    },
  });
  ctx.registry.registerMenu({ id: 'scene', items: [{ command: HDRI_COMMAND, section: 3 }] });
}
