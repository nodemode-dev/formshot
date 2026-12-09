import '../graph/graph.css';
import './lightgroups.css';
import type { ModuleContext } from '../../shell/app-shell';
import { api } from '../../shell/api';
import { el, q, setAttr, setDisabled, setText } from '../../shell/dom';
import { t } from '../../i18n';
import { EditorWindow } from '../graph/window';
import { jobs } from '../render/jobs';
import { errorText, rendersFolder, store } from '../render/store';

export const LIGHT_GROUPS_COMMAND = 'render.lightGroups';
const GROUP_KEY = 'light.group';
const MIX_DELAY_MS = 150;

interface GroupInfo { name: string; kind: string; lights: number[]; light_names: string[] }
interface Mix { on: boolean; exposure: number; tint: string }
interface LightRow { id: number; name: string; group: string }

const sep = (dir: string): string => (dir.includes('\\') && !dir.includes('/') ? '\\' : '/');
const hexToTint = (hex: string): number[] => [1, 3, 5].map((i) => (parseInt(hex.slice(i, i + 2), 16) / 255) ** 2.2);

class LightGroupsWindow {
  private readonly win: EditorWindow;
  private readonly groupsEl: HTMLElement;
  private readonly lightsEl: HTMLElement;
  private readonly preview: HTMLImageElement;
  private readonly note: HTMLElement;
  private readonly renderBtn: HTMLButtonElement;
  private readonly saveBtn: HTMLButtonElement;
  private groups: GroupInfo[] = [];
  private readonly mixes = new Map<string, Mix>();
  private shape = '';
  private lightShape = '';
  private timer = 0;
  private seq = 0;

  constructor(host: HTMLElement, private readonly ctx: ModuleContext) {
    this.win = new EditorWindow(host, 'formshot.lightgroups.window', 'fsh-lg-title');
    this.win.root.classList.add('fsh-lg-win');
    this.win.setTitle(t('Light Groups'));
    const root = el(`<div class="fsh-lg">
<div class="fsh-lg-side">
<h4 class="fsh-lg-sec" data-k="groups"></h4>
<div class="fsh-lg-groups"></div>
<h4 class="fsh-lg-sec" data-k="lights"></h4>
<p class="fsh-lg-hint" data-k="hint"></p>
<div class="fsh-lg-lights"></div>
</div>
<div class="fsh-lg-main">
<div class="fsh-lg-frame"><img class="fsh-lg-img" alt=""></div>
<p class="fsh-lg-note" data-no-i18n></p>
<div class="fsh-lg-actions"><button type="button" class="fsh-btn" data-a="render"></button><button type="button" class="fsh-btn" data-a="save"></button></div>
</div>
</div>`);
    setText(q(root, '[data-k="groups"]'), t('Groups'));
    setText(q(root, '[data-k="lights"]'), t('Lights'));
    setText(q(root, '[data-k="hint"]'), t('Each light belongs to the group named here, or to a group of its own. The environment and glowing materials are groups of their own.'));
    this.groupsEl = q(root, '.fsh-lg-groups');
    this.lightsEl = q(root, '.fsh-lg-lights');
    this.preview = q<HTMLImageElement>(root, '.fsh-lg-img');
    this.note = q(root, '.fsh-lg-note');
    this.renderBtn = q<HTMLButtonElement>(root, '[data-a="render"]');
    this.saveBtn = q<HTMLButtonElement>(root, '[data-a="save"]');
    setText(this.renderBtn, t('Render groups'));
    setText(this.saveBtn, t('Save picture'));
    this.renderBtn.addEventListener('click', () => void this.renderGroups());
    this.saveBtn.addEventListener('click', () => void this.compose(true));
    this.win.body.appendChild(root);
  }

  get open(): boolean { return this.win.open; }
  close(): void { this.win.close(); }

  show(): void {
    this.win.show();
    void this.reload();
  }

  private folder(): string {
    const dir = rendersFolder(store.path);
    return dir ? `${dir}${sep(dir)}lightgroups` : '';
  }

  private say(text: string, bad = false): void {
    setText(this.note, text);
    setAttr(this.note, 'data-tone', bad ? 'bad' : null);
  }

  async reload(): Promise<void> {
    if (!this.win.open) return;
    try {
      await store.reload();
      const list = await api.dispatch<{ groups?: GroupInfo[] }>('lightgroup.list', {});
      this.groups = Array.isArray(list.groups) ? list.groups : [];
      this.paintGroups();
      this.paintLights(this.lightsOf());
      if (!this.groups.length) this.say(t('No light, environment or glowing material lights this scene.'));
      else if (!this.folder()) this.say(t('Save the project first: the group pictures go into its renders folder.'));
      setDisabled(this.renderBtn, !this.groups.length || !this.folder());
      this.queueMix();
    } catch (err) {
      this.say(errorText(err), true);
    }
  }

  private lightsOf(): LightRow[] {
    const rows: LightRow[] = [];
    for (const g of this.groups) {
      g.lights.forEach((id, i) => rows.push({ id, name: g.light_names[i] ?? String(id), group: g.name }));
    }
    return rows.sort((a, b) => a.name.localeCompare(b.name));
  }

  private mixOf(name: string): Mix {
    let m = this.mixes.get(name);
    if (!m) { m = { on: true, exposure: 0, tint: '#ffffff' }; this.mixes.set(name, m); }
    return m;
  }

  private paintGroups(): void {
    const shape = this.groups.map((g) => g.name).join('\n');
    if (shape === this.shape) return;
    this.shape = shape;
    const rows = this.groups.map((g) => {
      const m = this.mixOf(g.name);
      const row = el(`<div class="fsh-lg-group">
<label class="fsh-lg-on"><input type="checkbox"><span class="fsh-lg-name" data-no-i18n></span></label>
<input class="fsh-lg-exp" type="range" min="-4" max="4" step="0.1">
<span class="fsh-lg-exp-val fsh-tabular" data-no-i18n></span>
<input class="fsh-lg-tint" type="color">
</div>`);
      setText(q(row, '.fsh-lg-name'), g.name);
      const on = q<HTMLInputElement>(row, 'input[type="checkbox"]');
      const exp = q<HTMLInputElement>(row, '.fsh-lg-exp');
      const val = q(row, '.fsh-lg-exp-val');
      const tint = q<HTMLInputElement>(row, '.fsh-lg-tint');
      on.checked = m.on; exp.value = String(m.exposure); tint.value = m.tint;
      setAttr(on, 'aria-label', t('On'));
      setAttr(exp, 'aria-label', t('Exposure'));
      setAttr(tint, 'aria-label', t('Colour'));
      const stops = (): void => setText(val, `${m.exposure >= 0 ? '+' : ''}${m.exposure.toFixed(1)} EV`);
      stops();
      on.addEventListener('change', () => { m.on = on.checked; this.queueMix(); });
      exp.addEventListener('input', () => { m.exposure = Number(exp.value); stops(); this.queueMix(); });
      exp.addEventListener('dblclick', () => { m.exposure = 0; exp.value = '0'; stops(); this.queueMix(); });
      tint.addEventListener('input', () => { m.tint = tint.value; this.queueMix(); });
      return row;
    });
    this.groupsEl.replaceChildren(...rows);
  }

  private paintLights(lights: LightRow[]): void {
    const shape = lights.map((l) => `${l.id}:${l.name}:${l.group}`).join('\n');
    if (shape === this.lightShape) return;
    this.lightShape = shape;
    const rows = lights.map((l) => {
      const row = el(`<label class="fsh-lg-light"><span class="fsh-lg-name" data-no-i18n></span><input class="fsh-input" type="text" maxlength="60" spellcheck="false"></label>`);
      setText(q(row, '.fsh-lg-name'), l.name);
      const input = q<HTMLInputElement>(row, 'input');
      setAttr(input, 'aria-label', t('Group'));
      input.placeholder = l.name;
      input.value = l.group === l.name ? '' : l.group;
      input.addEventListener('change', () => void this.assign(l.id, input.value.trim()));
      return row;
    });
    this.lightsEl.replaceChildren(...rows);
  }

  private async assign(id: number, group: string): Promise<void> {
    try {
      await api.dispatch('scene.set_metadata', { id, key: GROUP_KEY, value: group || null });
      this.ctx.events.emit({ type: 'document.changed', source: 'lightgroups' });
      this.lightShape = '';
      await this.reload();
    } catch (err) {
      this.say(errorText(err), true);
    }
  }

  private async renderGroups(): Promise<void> {
    const folder = this.folder();
    if (!folder) { this.say(t('Save the project first: the group pictures go into its renders folder.'), true); return; }
    const v = store.values;
    setDisabled(this.renderBtn, true);
    try {
      await api.dispatch('lightgroup.render', { folder, width: v.width, height: v.height, samples: v.samples, denoise: v.denoise }, { timeoutMs: 60000 });
      this.say(t('Rendering {n} light groups into {folder}', { n: this.groups.length, folder }));
      this.ctx.events.emit({ type: 'render.queue.changed', source: 'lightgroups' });
    } catch (err) {
      this.say(t('Could not render the groups: {reason}', { reason: errorText(err) }), true);
    } finally {
      setDisabled(this.renderBtn, !this.groups.length);
    }
  }

  queueMix(): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.compose(false), MIX_DELAY_MS);
  }

  private async compose(save: boolean): Promise<void> {
    const folder = this.folder();
    if (!folder || !this.groups.length) return;
    const mix: Record<string, unknown> = {};
    for (const g of this.groups) {
      const m = this.mixOf(g.name);
      mix[g.name] = { on: m.on, exposure: m.exposure, tint: hexToTint(m.tint) };
    }
    const path = save ? `${folder}${sep(folder)}relit.png` : undefined;
    const seq = ++this.seq;
    try {
      const out = await api.dispatch<{ png_base64?: string; path?: string | null }>('lightgroup.compose', { folder, mix, ...(path ? { path } : {}) }, { timeoutMs: 60000 });
      if (seq !== this.seq) return;
      if (out.png_base64) this.preview.src = `data:image/png;base64,${out.png_base64}`;
      if (save && out.path) this.say(t('Saved {file}', { file: out.path }));
      else if (!save) this.say('');
    } catch (err) {
      if (seq !== this.seq) return;
      const why = errorText(err);
      this.say(/lightgroups\.json|render lightgroup|finished/.test(why) ? t('Render the groups first; the mix appears here.') : t('Could not mix the groups: {reason}', { reason: why }), !/lightgroups\.json|finished/.test(why));
    }
  }
}

export function mount(ctx: ModuleContext): void {
  let win: LightGroupsWindow | null = null;
  const open = (): void => {
    if (!win) win = new LightGroupsWindow(ctx.slots.overlayRoot, ctx);
    win.show();
  };
  for (const type of ['document.changed', 'scene.changed', 'ui.workspace.loaded']) ctx.events.on(type, () => { if (win?.open) void win.reload(); });
  jobs.onEnded((job) => { if (win?.open && job.label.startsWith('Light group: ')) win.queueMix(); });
  ctx.registry.registerCommand({
    id: LIGHT_GROUPS_COMMAND,
    label: 'Light Groups...',
    group: 'Render',
    description: 'Relight a render after it is done: one picture per light group, mixed with a brightness, a colour and an on switch per group.',
    checked: () => win?.open === true,
    run: (args) => { if (win?.open && args?.open !== true) win.close(); else open(); },
  });
  ctx.registry.registerMenu({ id: 'render', items: [{ command: LIGHT_GROUPS_COMMAND, section: 2 }] });
}
