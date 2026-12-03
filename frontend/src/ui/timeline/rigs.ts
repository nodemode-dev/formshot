import { el, escapeHtml, patchList, q, setAttr, setDisabled, setHidden, setHtml, setStyleVar, setText, setTitle } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import { glyph } from './glyphs';
import { body, CMD, frameOf, obj, rigKindLabel, rigSignature, seconds, type RigInfo } from './model';
import type { Timeline } from './panel';
import { Popover } from './popover';
import { fraction } from './view';

type Vec3 = [number, number, number];

const DEFAULT_FRAMES = 36;

function vec3(v: unknown): Vec3 | null {
  return Array.isArray(v) && v.length === 3 && v.every((x) => typeof x === 'number') ? [v[0], v[1], v[2]] : null;
}

function num(input: HTMLInputElement, fallback: number): number {
  const v = parseFloat(input.value.replace(',', '.'));
  return Number.isFinite(v) ? v : fallback;
}

export class Rigs {
  private readonly button: HTMLButtonElement;
  private readonly menu: Popover;
  private readonly editor: Popover;
  private editing: string | null = null;
  private pending: { point: Vec3; time: number } | null = null;
  private currentPath: string | null = null;
  private readonly pointTimes = new Map<string, number[]>();

  constructor(private readonly tl: Timeline) {
    this.button = el<HTMLButtonElement>(`<button class="fsh-ws-tool fsh-tl-menu-btn" type="button" aria-haspopup="menu" aria-expanded="false" title="Add a turntable, a camera orbit or a camera path" aria-label="Add a turntable, a camera orbit or a camera path">${glyph('rig')}<span class="fsh-ws-tool-text">Rigs</span></button>`);
    tl.menus.appendChild(this.button);
    this.menu = new Popover('fsh-tl-rigmenu', 'Add a turntable, a camera orbit or a camera path');
    this.menu.root.innerHTML = `<form class="fsh-tl-form" data-form="turntable">
<p class="fsh-tl-menu-title">Turntable</p>
<label class="fsh-tl-form-row"><span>Frames</span><input type="number" data-k="frames" min="2" step="1" value="${DEFAULT_FRAMES}"></label>
<label class="fsh-tl-form-row"><span>Turns</span><input type="number" data-k="turns" step="0.25" value="1"></label>
<label class="fsh-tl-form-row"><span>Direction</span><select data-k="direction"><option value="ccw">Counterclockwise</option><option value="cw">Clockwise</option></select></label>
<label class="fsh-tl-form-row"><span>What turns</span><select data-k="node"></select></label>
<div class="fsh-tl-form-foot"><button type="submit" class="fsh-btn fsh-tl-primary">Add turntable</button></div>
</form>
<div class="fsh-tl-menu-sep" role="separator"></div>
<form class="fsh-tl-form" data-form="orbit">
<p class="fsh-tl-menu-title">Camera orbit</p>
<label class="fsh-tl-form-row"><span>Turns</span><input type="number" data-k="turns" step="0.25" value="1"></label>
<label class="fsh-tl-form-row"><span>Direction</span><select data-k="direction"><option value="ccw">Counterclockwise</option><option value="cw">Clockwise</option></select></label>
<div class="fsh-tl-form-foot"><button type="submit" class="fsh-btn">Add camera orbit</button></div>
</form>
<div class="fsh-tl-menu-sep" role="separator"></div>
<div class="fsh-tl-form" data-form="path">
<p class="fsh-tl-menu-title">Camera path</p>
<p class="fsh-tl-form-note fsh-tl-path-note"></p>
<div class="fsh-tl-form-foot"><button type="button" class="fsh-btn" data-act="new-path">Start a new path</button><button type="button" class="fsh-btn" data-act="point">${glyph('point', 14)}<span>Add camera position here</span></button></div>
</div>`;
    this.editor = new Popover('fsh-tl-rigedit', 'Edit rig');
    tl.view.rigRows.addEventListener('click', (e) => this.rowClick(e));
    this.button.addEventListener('click', () => this.toggleMenu());
    this.menu.onClose(() => setAttr(this.button, 'aria-expanded', 'false'));
    this.editor.onClose(() => { this.editing = null; });
    q(this.menu.root, '[data-form="turntable"]').addEventListener('submit', (e) => { e.preventDefault(); void this.addTurntable(); });
    q(this.menu.root, '[data-form="orbit"]').addEventListener('submit', (e) => { e.preventDefault(); void this.addOrbit(); });
    q(this.menu.root, '[data-act="point"]').addEventListener('click', () => { void this.addPoint(); });
    q(this.menu.root, '[data-act="new-path"]').addEventListener('click', () => { this.pending = null; this.currentPath = null; this.paintMenu(); });
    tl.store.onChange(() => { this.sync(); this.paintMenu(); });
    tl.ws.client.onSummary(() => this.paintMenu());
    tl.ws.client.onCatalogue(() => this.paint());
    tl.ws.client.onState(() => this.paint());
    this.sync();
    this.paint();
  }

  get anchor(): HTMLButtonElement { return this.button; }

  toggleMenu(): void {
    if (this.menu.isOpen) { this.menu.close(); return; }
    this.paintMenu();
    setAttr(this.button, 'aria-expanded', 'true');
    this.menu.open(this.button);
  }

  openTurntable(): void {
    if (!this.menu.isOpen) this.toggleMenu();
    q<HTMLInputElement>(this.menu.root, '[data-form="turntable"] [data-k="frames"]').focus();
  }

  private paint(): void {
    const can = this.tl.ws.canRun(CMD.addRig) || this.tl.ws.canRun(CMD.turntable);
    setDisabled(this.button, !can);
    setTitle(this.button, can ? t('Add a turntable, a camera orbit or a camera path') : this.tl.ws.why(CMD.turntable));
  }

  private paintMenu(): void {
    if (!this.menu.isOpen) return;
    const s = this.tl.ws.client.summary;
    const sel = (s?.selection ?? []).map(String);
    const nodes = (s?.nodes ?? []).filter((n) => sel.includes(String(n.id)) && n.kind !== 'light');
    const opts = [`<option value="">${escapeHtml(t('The whole product'))}</option>`, ...nodes.map((n) => `<option value="${escapeHtml(String(n.id))}">${escapeHtml(n.name)}</option>`)];
    const select = q<HTMLSelectElement>(this.menu.root, '[data-form="turntable"] [data-k="node"]');
    const before = select.value;
    setHtml(select, opts.join(''), JSON.stringify(nodes.map((n) => [n.id, n.name])));
    if ([...select.options].some((o) => o.value === before)) select.value = before;
    const st = this.tl.store.status;
    const path = this.currentPath ? this.tl.store.rigs.find((r) => r.id === this.currentPath) : undefined;
    const frame = frameOf(st, this.tl.player.displayTime());
    let note: string;
    if (path) note = t('Adding to {name}: {n} points. Move the view, go to another frame and add the camera position again.', { name: path.name, n: Array.isArray(path.raw.points) ? path.raw.points.length : 0 });
    else if (this.pending) note = t('First point kept at frame {frame}. Move the view, go to another frame and add the next point.', { frame: frameOf(st, this.pending.time) });
    else note = t('Adds the current camera position as a point at frame {frame}; two points make a path.', { frame });
    setText(q(this.menu.root, '.fsh-tl-path-note'), note);
    setHidden(q(this.menu.root, '[data-act="new-path"]'), !path && !this.pending);
    for (const b of this.menu.root.querySelectorAll<HTMLButtonElement>('button')) setDisabled(b, !this.tl.ws.canRun(CMD.addRig));
    this.menu.place();
  }

  private async addTurntable(): Promise<void> {
    const f = q(this.menu.root, '[data-form="turntable"]');
    const frames = Math.max(2, Math.round(num(q<HTMLInputElement>(f, '[data-k="frames"]'), DEFAULT_FRAMES)));
    const args: Record<string, unknown> = {
      frames,
      turns: num(q<HTMLInputElement>(f, '[data-k="turns"]'), 1),
      direction: q<HTMLSelectElement>(f, '[data-k="direction"]').value,
    };
    const node = q<HTMLSelectElement>(f, '[data-k="node"]').value;
    if (node) args.node = Number(node);
    this.menu.close();
    await this.addTurntableWith(args);
  }

  async addTurntableWith(args: Record<string, unknown>): Promise<void> {
    const out = await this.tl.edits.once(CMD.turntable, args);
    if (out !== undefined) { this.tl.setOpen(true); this.tl.store.changed('anim.turntable'); this.tl.player.seek(this.tl.store.status.start); }
  }

  private async addOrbit(): Promise<void> {
    const f = q(this.menu.root, '[data-form="orbit"]');
    const args = { turns: num(q<HTMLInputElement>(f, '[data-k="turns"]'), 1), direction: q<HTMLSelectElement>(f, '[data-k="direction"]').value };
    this.menu.close();
    const out = await this.tl.edits.once(CMD.orbit, args);
    if (out !== undefined) { this.tl.setOpen(true); this.tl.store.changed('anim.orbit'); }
  }

  private async addPoint(): Promise<void> {
    const cam = this.tl.ws.client.summary?.camera;
    const point = vec3(cam?.position);
    if (!point) return;
    const time = this.tl.player.displayTime();
    const path = this.currentPath ? this.tl.store.rigs.find((r) => r.id === this.currentPath) : undefined;
    if (path) { await this.extendPath(path, point, time); return; }
    if (!this.pending) { this.pending = { point, time }; this.paintMenu(); return; }
    if (Math.abs(this.pending.time - time) < 1e-4) { toast(t('Go to another frame before adding the next point')); return; }
    const pts = [this.pending, { point, time }].sort((a, b) => a.time - b.time);
    const args: Record<string, unknown> = { points: pts.map((p) => p.point), start: pts[0].time, end: pts[1].time };
    if (typeof cam?.index === 'number') args.camera = cam.index;
    const out = obj(body(await this.tl.edits.once(CMD.cameraPath, args)));
    if (!out) return;
    this.pending = null;
    const id = typeof out.id === 'string' ? out.id : null;
    if (id) { this.currentPath = id; this.pointTimes.set(id, pts.map((p) => p.time)); }
    this.tl.setOpen(true);
    this.tl.store.changed('anim.camera_path');
  }

  private async extendPath(path: RigInfo, point: Vec3, time: number): Promise<void> {
    const points = (Array.isArray(path.raw.points) ? path.raw.points : []).map(vec3).filter((p): p is Vec3 => p !== null);
    let times = this.pointTimes.get(path.id);
    if (!times || times.length !== points.length) {
      times = points.map((_, i) => path.start + ((path.end - path.start) * i) / Math.max(1, points.length - 1));
    }
    if (times.some((x) => Math.abs(x - time) < 1e-4)) { toast(t('Go to another frame before adding the next point')); return; }
    const all = points.map((p, i) => ({ point: p, time: times[i] })).concat({ point, time }).sort((a, b) => a.time - b.time);
    const values = { points: all.map((p) => p.point), start: all[0].time, end: all[all.length - 1].time };
    const out = await this.tl.edits.once(CMD.setRig, { id: path.id, values });
    if (out === undefined) return;
    this.pointTimes.set(path.id, all.map((p) => p.time));
    this.tl.store.changed('anim.set_rig');
  }

  sync(): void {
    const rigs = this.tl.store.rigs;
    const s = this.tl.store.status;
    patchList(this.tl.view.rigRows, rigs, {
      key: (r) => r.id,
      create: (r) => this.createRow(r),
      update: (n, r) => this.updateRow(n, r),
    });
    for (const n of this.tl.view.rigRows.children) {
      const r = rigs.find((x) => x.id === (n as HTMLElement).dataset.key);
      if (r) this.placeBar(n as HTMLElement, r, `${s.start}:${s.end}:${s.fps}`);
    }
    if (this.currentPath && !rigs.some((r) => r.id === this.currentPath) && this.tl.store.status.rigs === rigs.length) this.currentPath = null;
    if (this.editing) {
      const r = rigs.find((x) => x.id === this.editing);
      if (r) this.fillEditor(r); else this.editor.close();
    }
  }

  private createRow(r: RigInfo): HTMLElement {
    const node = el(`<div class="fsh-tl-row fsh-tl-lane fsh-tl-rigrow">
<div class="fsh-tl-lanehead">
  <span class="fsh-tl-lane-name"><span class="fsh-tl-lane-obj" data-no-i18n></span><span class="fsh-tl-lane-field"></span></span>
  <span class="fsh-tl-lane-tools"><button type="button" class="fsh-tl-mini" data-act="edit" title="Edit this rig" aria-label="Edit this rig">${glyph('more', 14)}</button><button type="button" class="fsh-tl-mini" data-act="remove-rig" title="Remove this rig" aria-label="Remove this rig">${glyph('remove', 14)}</button></span>
</div>
<div class="fsh-tl-track"><button type="button" class="fsh-tl-bar" data-act="edit"><span class="fsh-tl-bar-text" data-no-i18n></span></button></div>
</div>`);
    this.updateRow(node, r);
    return node;
  }

  private updateRow(node: HTMLElement, r: RigInfo): void {
    const sig = rigSignature(r);
    if (node.dataset.sig === sig) return;
    node.dataset.sig = sig;
    node.dataset.kind = r.kind;
    setText(q(node, '.fsh-tl-lane-obj'), r.name);
    setTitle(q(node, '.fsh-tl-lane-name'), `${r.name}: ${t(rigKindLabel(r.kind))}`);
    const range = `${seconds(r.start)} - ${seconds(r.end)}`;
    setText(q(node, '.fsh-tl-bar-text'), `${r.name}  ${range}`);
    setTitle(q(node, '.fsh-tl-bar'), t('{name} from {start} to {end}; choose to edit', { name: r.name, start: seconds(r.start), end: seconds(r.end) }));
    delete node.dataset.place;
  }

  private placeBar(node: HTMLElement, r: RigInfo, rangeKey: string): void {
    const key = `${r.start}:${r.end}:${rangeKey}`;
    if (node.dataset.place === key) return;
    node.dataset.place = key;
    const s = this.tl.store.status;
    const bar = q(node, '.fsh-tl-bar');
    setStyleVar(bar, '--a', String(fraction(s, r.start)));
    setStyleVar(bar, '--b', String(fraction(s, r.end)));
  }

  private rowClick(e: MouseEvent): void {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act]');
    const row = b?.closest<HTMLElement>('.fsh-tl-rigrow');
    const id = row?.dataset.key;
    if (!b || !id) return;
    if (b.dataset.act === 'remove-rig') {
      if (this.currentPath === id) this.currentPath = null;
      void this.tl.edits.once(CMD.removeRig, { id }).then(() => this.tl.store.changed('anim.remove_rig'));
      return;
    }
    const r = this.tl.store.rigs.find((x) => x.id === id);
    if (!r) return;
    if (r.kind === 'camera_path') this.currentPath = r.id;
    this.openEditor(r, b);
  }

  private openEditor(r: RigInfo, anchor: HTMLElement): void {
    this.editing = r.id;
    this.editor.root.innerHTML = this.editorHtml(r);
    this.editor.root.dataset.rig = r.id;
    this.fillEditor(r);
    this.editor.root.querySelectorAll<HTMLInputElement | HTMLSelectElement>('[data-k]').forEach((input) => {
      input.addEventListener('change', () => { void this.changeField(input); });
    });
    q(this.editor.root, '[data-act="remove"]').addEventListener('click', () => {
      const id = this.editing;
      this.editor.close();
      if (id) void this.tl.edits.once(CMD.removeRig, { id }).then(() => this.tl.store.changed('anim.remove_rig'));
    });
    this.editor.root.querySelector('[data-act="point"]')?.addEventListener('click', () => {
      this.currentPath = r.id;
      void this.addPoint();
    });
    this.editor.open(anchor);
  }

  private editorHtml(r: RigInfo): string {
    const row = (label: string, input: string): string => `<label class="fsh-tl-form-row"><span>${escapeHtml(t(label))}</span>${input}</label>`;
    const numInput = (k: string, step: string, extra = ''): string => `<input type="number" data-k="${k}" step="${step}" ${extra}>`;
    const dir = `<select data-k="direction"><option value="ccw">${escapeHtml(t('Counterclockwise'))}</option><option value="cw">${escapeHtml(t('Clockwise'))}</option></select>`;
    const parts = [
      `<p class="fsh-tl-menu-title">${escapeHtml(t(rigKindLabel(r.kind)))}</p>`,
      row('Name', '<input type="text" data-k="name" spellcheck="false" autocomplete="off">'),
      row('Starts at', numInput('start', '0.01')),
      row('Ends at', numInput('end', '0.01')),
    ];
    if (r.kind !== 'camera_path') parts.push(row('Turns', numInput('turns', '0.25')), row('Direction', dir));
    if (r.kind === 'turntable') {
      const nodes = (this.tl.ws.client.summary?.nodes ?? []).filter((n) => n.kind !== 'light');
      parts.push(row('Start angle', numInput('start_angle', '1')));
      parts.push(row('What turns', `<select data-k="node"><option value="">${escapeHtml(t('The whole product'))}</option>${nodes.map((n) => `<option value="${escapeHtml(String(n.id))}">${escapeHtml(n.name)}</option>`).join('')}</select>`));
    }
    if (r.kind === 'camera_path') {
      parts.push(row('Closed loop', '<input type="checkbox" data-k="closed">'));
      parts.push(row('Roll', numInput('roll', '1')));
    }
    parts.push(row('Ease in', numInput('ease_in', '0.05', 'min="0" max="1"')), row('Ease out', numInput('ease_out', '0.05', 'min="0" max="1"')));
    if (r.kind === 'camera_path') parts.push(`<p class="fsh-tl-form-note fsh-tl-rig-points" data-no-i18n></p>`);
    parts.push(`<div class="fsh-tl-form-foot">${r.kind === 'camera_path' ? `<button type="button" class="fsh-btn" data-act="point">${escapeHtml(t('Add camera position here'))}</button>` : ''}<button type="button" class="fsh-btn" data-act="remove">${escapeHtml(t('Remove rig'))}</button></div>`);
    return `<div class="fsh-tl-form">${parts.join('')}</div>`;
  }

  private fillEditor(r: RigInfo): void {
    const root = this.editor.root;
    for (const input of root.querySelectorAll<HTMLInputElement | HTMLSelectElement>('[data-k]')) {
      if (document.activeElement === input) continue;
      const k = input.dataset.k ?? '';
      const v = r.raw[k];
      if (input instanceof HTMLInputElement && input.type === 'checkbox') input.checked = v === true;
      else if (k === 'node') input.value = v === undefined || v === null ? '' : String(v);
      else input.value = v === undefined || v === null ? '' : typeof v === 'number' ? String(Math.round(v * 10000) / 10000) : String(v);
    }
    const pts = root.querySelector('.fsh-tl-rig-points');
    if (pts) setText(pts, t('{n} points', { n: Array.isArray(r.raw.points) ? r.raw.points.length : 0 }));
  }

  private async changeField(input: HTMLInputElement | HTMLSelectElement): Promise<void> {
    const id = this.editing;
    const k = input.dataset.k;
    if (!id || !k) return;
    let value: unknown;
    if (input instanceof HTMLInputElement && input.type === 'checkbox') value = input.checked;
    else if (k === 'name' || k === 'direction') value = input.value;
    else if (k === 'node') value = input.value ? Number(input.value) : null;
    else {
      const n = parseFloat(input.value.replace(',', '.'));
      if (!Number.isFinite(n)) return;
      value = n;
    }
    await this.tl.edits.once(CMD.setRig, { id, values: { [k]: value } });
    this.tl.store.changed('anim.set_rig');
  }
}
