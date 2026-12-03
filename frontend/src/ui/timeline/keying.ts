import { el, escapeHtml, q, setDisabled, setHidden, setHtml, setText, setTitle } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { glyph } from './glyphs';
import { CAMERA_FIELD, CMD, fieldText, INTERP_LABEL, INTERPS, LIGHT_FIELD, obj, seconds, TRANSFORM_FIELD, type Target, type TargetKind } from './model';
import type { Timeline } from './panel';
import { Popover } from './popover';

const KINDS: readonly TargetKind[] = ['material', 'light', 'visibility', 'camera', 'transform'];
const KIND_LABEL: Record<TargetKind, string> = {
  material: 'Material parameter',
  light: 'Light',
  visibility: 'Shown or hidden',
  camera: 'Camera setting',
  transform: 'Part placement',
};

type Fields = Partial<Record<TargetKind, string[]>>;

const MOVE_PART = 'scene.set_transform';
const MOVE_CAMERA = 'camera.set';

function nodeArg(id: string | number): number | string {
  const n = Number(id);
  return Number.isInteger(n) && String(n) === String(id) ? n : id;
}

export function parseValue(text: string): unknown {
  const s = text.trim();
  if (!s) return undefined;
  if (s.startsWith('#')) return s;
  if (/^(true|on|yes)$/i.test(s)) return 1;
  if (/^(false|off|no)$/i.test(s)) return 0;
  const parts = s.split(/[\s,;]+/).filter(Boolean).map(Number);
  if (!parts.length || parts.some((n) => !Number.isFinite(n))) return null;
  return parts.length === 1 ? parts[0] : parts;
}

export class Keying {
  private readonly pop: Popover;
  private readonly button: HTMLButtonElement;
  private readonly list: HTMLElement;
  private readonly form: HTMLElement;
  private kind: HTMLSelectElement;
  private object: HTMLSelectElement;
  private field: HTMLSelectElement;
  private value: HTMLInputElement;
  private interp: HTMLSelectElement;
  private readonly movedParts = new Set<string>();
  private readonly movedCameras = new Set<string>();

  constructor(private readonly tl: Timeline) {
    this.watchEdits();
    this.button = el<HTMLButtonElement>(`<button class="fsh-ws-tool fsh-tl-menu-btn" type="button" aria-haspopup="menu" aria-expanded="false" title="Add keys at the current frame" aria-label="Add keys at the current frame">${glyph('key')}<span class="fsh-ws-tool-text">Keys</span></button>`);
    tl.menus.appendChild(this.button);
    this.pop = new Popover('fsh-tl-keying', 'Add keys at the current frame');
    this.pop.root.innerHTML = `<div class="fsh-tl-keying-list">
<p class="fsh-tl-menu-title fsh-tl-keying-at" data-no-i18n></p>
<button type="button" class="fsh-tl-menu-item" data-act="transform">${glyph('key', 14)}<span class="fsh-tl-item-text"><span>Key transform</span><span class="fsh-tl-item-note" data-note="transform"></span></span></button>
<button type="button" class="fsh-tl-menu-item" data-act="camera">${glyph('key', 14)}<span class="fsh-tl-item-text"><span>Key camera</span><span class="fsh-tl-item-note" data-note="camera"></span></span></button>
<div class="fsh-tl-menu-sep" role="separator"></div>
<button type="button" class="fsh-tl-menu-item" data-act="pick">${glyph('more', 14)}<span class="fsh-tl-item-text"><span>Key a material, light or other setting...</span></span></button>
</div>
<form class="fsh-tl-form fsh-tl-keying-form" hidden>
<label class="fsh-tl-form-row"><span>What</span><select data-k="kind"></select></label>
<label class="fsh-tl-form-row"><span>Which</span><select data-k="object"></select></label>
<label class="fsh-tl-form-row"><span>Setting</span><select data-k="field"></select></label>
<label class="fsh-tl-form-row"><span>Value</span><input data-k="value" type="text" spellcheck="false" autocomplete="off" placeholder="Leave empty to keep the current value"></label>
<label class="fsh-tl-form-row"><span>Interpolation</span><select data-k="interp"></select></label>
<p class="fsh-tl-form-note">Numbers are separated by commas; colours may be #rrggbb; rotations are degrees about X, Y and Z.</p>
<div class="fsh-tl-form-foot"><button type="button" class="fsh-btn" data-act="back">Back</button><button type="submit" class="fsh-btn fsh-tl-primary" data-act="add">Add key</button></div>
</form>`;
    this.list = q(this.pop.root, '.fsh-tl-keying-list');
    this.form = q(this.pop.root, '.fsh-tl-keying-form');
    this.kind = q<HTMLSelectElement>(this.form, '[data-k="kind"]');
    this.object = q<HTMLSelectElement>(this.form, '[data-k="object"]');
    this.field = q<HTMLSelectElement>(this.form, '[data-k="field"]');
    this.value = q<HTMLInputElement>(this.form, '[data-k="value"]');
    this.interp = q<HTMLSelectElement>(this.form, '[data-k="interp"]');
    setHtml(this.kind, KINDS.map((k) => `<option value="${k}">${escapeHtml(t(KIND_LABEL[k]))}</option>`).join(''), 'kinds');
    setHtml(this.interp, INTERPS.map((i) => `<option value="${i}"${i === 'smooth' ? ' selected' : ''}>${escapeHtml(t(INTERP_LABEL[i]))}</option>`).join(''), 'interps');
    this.pop.onClose(() => { this.button.setAttribute('aria-expanded', 'false'); this.showForm(false); });
    this.button.addEventListener('click', () => this.toggle());
    this.list.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act]');
      if (!b || b.disabled) return;
      if (b.dataset.act === 'transform') { this.pop.close(); void this.keyTransform(); }
      else if (b.dataset.act === 'camera') { this.pop.close(); void this.keyCamera(); }
      else if (b.dataset.act === 'pick') this.showForm(true);
    });
    this.kind.addEventListener('change', () => { this.fillObjects(); this.fillFields(); });
    this.object.addEventListener('change', () => this.fillFields());
    q(this.form, '[data-act="back"]').addEventListener('click', () => this.showForm(false));
    this.form.addEventListener('submit', (e) => { e.preventDefault(); void this.addPicked(); });
    tl.ws.client.onSummary(() => this.paint());
    tl.ws.client.onCatalogue(() => this.paint());
    tl.ws.client.onState(() => this.paint());
    tl.store.onChange(() => this.paint());
    this.paint();
  }

  get anchor(): HTMLButtonElement { return this.button; }

  toggle(): void {
    if (this.pop.isOpen) { this.pop.close(); return; }
    this.button.setAttribute('aria-expanded', 'true');
    this.pop.open(this.button);
    this.paint();
    this.pop.place();
  }

  openPicker(): void {
    if (!this.pop.isOpen) this.toggle();
    this.showForm(true);
  }

  private selection(): string[] {
    const s = this.tl.ws.client.summary;
    return (s?.selection ?? []).map(String).filter((id) => s?.nodes.some((n) => String(n.id) === id));
  }

  private paint(): void {
    const can = this.tl.ws.canRun(CMD.key);
    setDisabled(this.button, !can);
    setTitle(this.button, can ? t('Add keys at the current frame') : this.tl.ws.why(CMD.key));
    if (!this.pop.isOpen) return;
    setText(q(this.pop.root, '.fsh-tl-keying-at'), t('At frame {frame} ({time})', { frame: this.frame(), time: seconds(this.tl.player.displayTime()) }));
    const sel = this.selection();
    const tBtn = q<HTMLButtonElement>(this.list, '[data-act="transform"]');
    setDisabled(tBtn, !can || sel.length === 0);
    setText(q(this.list, '[data-note="transform"]'), sel.length === 0 ? t('Select one or more parts first') : sel.length === 1 ? t('Position, rotation and scale of 1 selected part') : t('Position, rotation and scale of {n} selected parts', { n: sel.length }));
    const cam = this.tl.ws.client.summary?.camera;
    setDisabled(q<HTMLButtonElement>(this.list, '[data-act="camera"]'), !can || !cam);
    setText(q(this.list, '[data-note="camera"]'), t('Position, look-at point and focal length of {name}', { name: typeof cam?.name === 'string' ? cam.name : t('the active camera') }));
  }

  private frame(): number {
    const s = this.tl.store.status;
    return Math.round((this.tl.player.displayTime() - s.start) * s.fps);
  }

  private showForm(on: boolean): void {
    setHidden(this.form, !on);
    setHidden(this.list, on);
    if (on) {
      const sel = this.selection();
      const nodes = this.tl.ws.client.summary?.nodes ?? [];
      const light = sel.find((id) => nodes.find((n) => String(n.id) === id)?.kind === 'light');
      if (light) this.kind.value = 'light';
      this.fillObjects();
      this.fillFields();
      this.value.value = '';
      this.pop.place();
      this.kind.focus();
    } else this.pop.place();
  }

  private fields(): Fields {
    const out: Fields = {};
    const args = obj(this.tl.ws.client.entry(CMD.key)?.args);
    const target = obj(obj(args?.properties)?.target);
    for (const item of Array.isArray(target?.oneOf) ? target.oneOf : []) {
      const props = obj(obj(item)?.properties);
      const kind = obj(props?.kind)?.const;
      if (typeof kind !== 'string') continue;
      const list = obj(props?.field)?.enum ?? obj(props?.param)?.enum;
      out[kind as TargetKind] = Array.isArray(list) ? list.map(String) : [];
    }
    if (!out.transform) out.transform = Object.keys(TRANSFORM_FIELD);
    if (!out.camera) out.camera = Object.keys(CAMERA_FIELD);
    if (!out.light) out.light = Object.keys(LIGHT_FIELD);
    if (!out.visibility) out.visibility = [];
    return out;
  }

  private fillObjects(): void {
    const kind = this.kind.value as TargetKind;
    const s = this.tl.ws.client.summary;
    const sel = this.selection();
    let options: [string, string][] = [];
    let pick = '';
    if (kind === 'material') {
      options = (s?.materials ?? []).map((m) => [String(m.key), typeof m.name === 'string' ? m.name : String(m.key)]);
      const part = s?.nodes.find((n) => sel.includes(String(n.id)) && typeof n.raw.material === 'string');
      pick = part ? String(part.raw.material) : '';
    } else if (kind === 'camera') {
      options = (s?.cameras ?? []).map((c) => [String(c.index), typeof c.name === 'string' ? c.name : String(c.index)]);
      pick = String(s?.camera?.index ?? '');
    } else {
      const want = kind === 'light' ? (k: string) => k === 'light' : (k: string) => k !== 'light';
      options = (s?.nodes ?? []).filter((n) => want(n.kind)).map((n) => [String(n.id), n.name]);
      pick = sel.find((id) => options.some(([v]) => v === id)) ?? '';
    }
    const key = `${kind}:${JSON.stringify(options)}`;
    setHtml(this.object, options.map(([v, label]) => `<option value="${escapeHtml(v)}">${escapeHtml(label)}</option>`).join(''), key);
    if (pick && options.some(([v]) => v === pick)) this.object.value = pick;
    setDisabled(this.object, options.length === 0);
  }

  private fillFields(): void {
    const kind = this.kind.value as TargetKind;
    const list = this.fields()[kind] ?? [];
    const label = (f: string): string => t(fieldText({ kind, field: f, param: f }));
    setHtml(this.field, list.map((f) => `<option value="${escapeHtml(f)}">${escapeHtml(label(f))}</option>`).join(''), `${kind}:${list.join(',')}`);
    setHidden(this.field.closest('label') as HTMLElement, kind === 'visibility');
    setDisabled(q<HTMLButtonElement>(this.form, '[data-act="add"]'), this.object.options.length === 0 || !this.tl.ws.canRun(CMD.key));
  }

  private target(): Target | null {
    const kind = this.kind.value as TargetKind;
    const which = this.object.value;
    if (!which) return null;
    switch (kind) {
      case 'material': return { kind, material: nodeArg(which), param: this.field.value };
      case 'camera': return { kind, camera: Number(which), field: this.field.value };
      case 'light': return { kind, node: nodeArg(which), field: this.field.value };
      case 'transform': return { kind, node: nodeArg(which), field: this.field.value };
      case 'visibility': return { kind, node: nodeArg(which) };
    }
    return null;
  }

  private async addPicked(): Promise<void> {
    const target = this.target();
    if (!target) return;
    const value = parseValue(this.value.value);
    if (value === null) { toast(t('The value is not a number, a list of numbers or a #rrggbb colour'), 'error'); this.value.focus(); return; }
    const args: Record<string, unknown> = { target, time: this.tl.player.displayTime(), interpolation: this.interp.value };
    if (value !== undefined) args.value = value;
    const done = await this.tl.edits.once(CMD.key, args);
    if (done !== undefined) { this.pop.close(); this.reveal(); }
  }

  private reveal(): void {
    this.tl.setOpen(true);
    this.tl.store.schedule(0);
  }

  private watchEdits(): void {
    this.tl.ws.client.onDispatch((n) => {
      if (n.name === MOVE_PART && n.args.id !== undefined) this.movedParts.add(String(n.args.id));
      else if (n.name === MOVE_CAMERA) this.movedCameras.add(String(n.args.index ?? this.tl.ws.client.summary?.camera?.index ?? 0));
    });
  }

  async keyTransform(): Promise<void> {
    const sel = this.selection();
    if (!sel.length) { toast(t('Select one or more parts first')); return; }
    const time = this.tl.player.displayTime();
    const nodes = this.tl.ws.client.summary?.nodes ?? [];
    const calls = sel.flatMap((id) => {
      const trs = this.movedParts.has(id) ? obj(nodes.find((n) => String(n.id) === id)?.raw.trs) : null;
      return (['translation', 'rotation', 'scale'] as const).map((field) => {
        const args: Record<string, unknown> = { target: { kind: 'transform', node: nodeArg(id), field }, time };
        if (Array.isArray(trs?.[field])) args.value = trs[field];
        return [CMD.key, args] as const;
      });
    });
    if (await this.tl.edits.group(calls)) { for (const id of sel) this.movedParts.delete(id); this.reveal(); }
  }

  async keyCamera(): Promise<void> {
    const cam = this.tl.ws.client.summary?.camera;
    const index = typeof cam?.index === 'number' ? cam.index : 0;
    const time = this.tl.player.displayTime();
    const moved = this.movedCameras.has(String(index));
    const stored: Record<string, unknown> = { position: cam?.position, target: cam?.target, focal_length: cam?.focal_length_mm };
    const calls = (['position', 'target', 'focal_length'] as const).map((field) => {
      const args: Record<string, unknown> = { target: { kind: 'camera', camera: index, field }, time };
      if (moved && stored[field] !== undefined) args.value = stored[field];
      return [CMD.key, args] as const;
    });
    if (await this.tl.edits.group(calls)) { this.movedCameras.delete(String(index)); this.reveal(); }
  }
}
