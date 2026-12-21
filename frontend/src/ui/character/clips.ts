import '../graph/graph.css';
import '../lighting/lighting.css';
import './character.css';
import type { NodeSummary } from '../../engine/types';
import { el, escapeHtml, patchList, q, setDisabled, setHidden, setStyleVar, setText } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { EditorWindow } from '../graph/window';
import { numberRow, selectRow, textRow, toggleRow } from '../lighting/rows';
import { buttons, errorText, fillSelect, heading, isObj, nodeLabel, note } from './common';

export const CLIP_CMD = { info: 'anim.clip_info', apply: 'anim.apply_clip' } as const;

interface Joint { name: string; parent: string | null; depth: number }
interface Info { name: string; fps: number; frames: number; duration: number; looping: boolean; root: string; joints: Joint[] }

function parseInfo(out: unknown): Info | null {
  if (!isObj(out) || !Array.isArray(out.joints)) return null;
  const raw = out.joints.filter(isObj).map((j) => ({ name: String(j.name ?? ''), parent: typeof j.parent === 'string' ? j.parent : null }));
  const depth = new Map<string, number>();
  const joints: Joint[] = raw.map((j) => {
    const d = j.parent !== null ? (depth.get(j.parent) ?? 0) + 1 : 0;
    depth.set(j.name, d);
    return { ...j, depth: Math.min(d, 12) };
  });
  const n = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : 0);
  return { name: String(out.name ?? ''), fps: n(out.fps), frames: n(out.frames), duration: n(out.duration), looping: out.looping === true, root: String(out.root ?? ''), joints };
}

function toBase64(buf: ArrayBuffer): string {
  const bytes = new Uint8Array(buf);
  let s = '';
  for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(s);
}

export class ClipWindow {
  private readonly win: EditorWindow;
  private path = '';
  private clip = '';
  private fileName = '';
  private info: Info | null = null;
  private mode: 'names' | 'list' = 'names';
  private root = '';
  private space = '';
  private start = 0;
  private cycles = 1;
  private inPlace = false;
  private readonly bound = new Map<string, string>();
  private readonly facts: HTMLElement;
  private readonly joints: HTMLElement;
  private readonly rootRow: HTMLElement;
  private readonly rootSel: HTMLSelectElement;
  private readonly spaceSel: HTMLSelectElement;
  private readonly applyBtn: HTMLButtonElement;
  private readonly readBtn: HTMLButtonElement;
  private readonly fileInput: HTMLInputElement;
  private readonly say: (text: string, bad?: boolean) => void;
  private readonly sayFile: (text: string, bad?: boolean) => void;

  constructor(host: HTMLElement, private readonly ws: Workspace) {
    this.win = new EditorWindow(host, 'formshot.clip.window', 'fsh-clip-title');
    this.win.root.classList.add('fsh-chr-win');
    this.win.setTitle(t('Character Clip'));
    const body = el('<div class="fsh-chr-win-body"></div>');
    this.win.body.appendChild(body);

    const fileBox = el('<section class="fsh-lit-fields"></section>');
    body.appendChild(fileBox);
    heading(fileBox, 'Clip');
    fileBox.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t('An F3CLIP skeletal clip from form3d plays on parts whose names are its joints, or on the parts you bind to each joint.'))}</p>`));
    textRow(fileBox, 'Clip file path', (v) => { this.path = v; this.clip = ''; this.fileName = ''; void this.read(); });
    this.fileInput = el<HTMLInputElement>('<input type="file" accept=".f3clip" hidden>');
    fileBox.appendChild(this.fileInput);
    this.sayFile = note(fileBox);
    const fileAct = buttons(fileBox, [['choose', 'Choose a clip file...'], ['read', 'Read clip']]);
    this.readBtn = fileAct.read;
    fileAct.choose.addEventListener('click', () => this.fileInput.click());
    this.readBtn.addEventListener('click', () => void this.read());
    this.fileInput.addEventListener('change', () => {
      const f = this.fileInput.files?.[0];
      if (!f) return;
      void f.arrayBuffer().then((buf) => {
        this.clip = toBase64(buf);
        this.fileName = f.name;
        this.path = '';
        this.fileInput.value = '';
        void this.read();
      });
    });
    this.facts = el('<p class="fsh-chr-facts" data-no-i18n></p>');
    fileBox.appendChild(this.facts);

    const bindBox = el('<section class="fsh-lit-fields"></section>');
    body.appendChild(bindBox);
    heading(bindBox, 'Bindings');
    selectRow(bindBox, 'Bind parts', [['names', 'By joint name'], ['list', 'Choose for each joint']], (v) => { this.mode = v === 'list' ? 'list' : 'names'; this.paint(); }).set('names');
    const rootCtl = selectRow(bindBox, 'Look under', [['', 'The whole scene']], (v) => { this.root = v; this.autoBind(); this.paint(); });
    this.rootRow = rootCtl.root;
    this.rootSel = q<HTMLSelectElement>(rootCtl.root, 'select');
    this.joints = el('<div class="fsh-chr-joints" role="list"></div>');
    bindBox.appendChild(this.joints);
    this.joints.addEventListener('change', (e) => {
      const s = e.target as HTMLSelectElement;
      const j = s.closest<HTMLElement>('[data-joint]')?.dataset.joint;
      if (!j) return;
      if (s.value) this.bound.set(j, s.value); else this.bound.delete(j);
      this.paint();
    });

    const playBox = el('<section class="fsh-lit-fields"></section>');
    body.appendChild(playBox);
    heading(playBox, 'Playback');
    numberRow(playBox, { label: 'Start', min: 0, max: 36000, step: 0.1, unit: 's', onCommit: (v) => { this.start = v; } }).set(0);
    numberRow(playBox, { label: 'Cycles', min: 1, max: 1000, step: 1, integer: true, onCommit: (v) => { this.cycles = v; } }).set(1);
    toggleRow(playBox, 'In place', (v) => { this.inPlace = v; }).set(false);
    const spaceCtl = selectRow(playBox, 'Clip space', [['', 'World']], (v) => { this.space = v; });
    this.spaceSel = q<HTMLSelectElement>(spaceCtl.root, 'select');
    this.say = note(playBox);
    this.applyBtn = buttons(playBox, [['apply', 'Apply clip', true]]).apply;
    this.applyBtn.addEventListener('click', () => void this.apply());
  }

  get open(): boolean { return this.win.open; }
  close(): void { this.win.close(); }
  show(): void { this.win.show(); this.update(); }

  private nodes(): NodeSummary[] {
    return (this.ws.client.summary?.nodes ?? []).filter((n) => n.kind === 'part' || n.kind === 'group');
  }

  private under(): NodeSummary[] {
    const all = this.ws.client.summary?.nodes ?? [];
    if (!this.root) return this.nodes();
    const keep = new Set([this.root]);
    for (const n of all) if (n.parent !== null && keep.has(String(n.parent))) keep.add(String(n.id));
    return this.nodes().filter((n) => keep.has(String(n.id)));
  }

  private autoBind(): void {
    if (!this.info) return;
    const byName = new Map(this.under().map((n) => [n.name.toLowerCase(), String(n.id)]));
    this.bound.clear();
    for (const j of this.info.joints) { const id = byName.get(j.name.toLowerCase()); if (id) this.bound.set(j.name, id); }
  }

  private source(): Record<string, unknown> | null {
    if (this.clip) return { clip: this.clip };
    if (this.path) return { path: this.path };
    return null;
  }

  private async read(): Promise<void> {
    const src = this.source();
    if (!src) { this.sayFile(t('Choose a clip file or type its path first'), true); return; }
    setDisabled(this.readBtn, true);
    try {
      this.info = parseInfo(await this.ws.client.dispatch(CLIP_CMD.info, src));
      this.sayFile(this.fileName ? this.fileName : '');
      this.autoBind();
    } catch (err) {
      this.info = null;
      this.sayFile(errorText(err), true);
    } finally {
      setDisabled(this.readBtn, false);
      this.paint();
    }
  }

  private async apply(): Promise<void> {
    const src = this.source();
    if (!src || !this.info) return;
    const args: Record<string, unknown> = { ...src, start: this.start, cycles: this.cycles, in_place: this.inPlace };
    if (this.space) args.space = Number(this.space);
    if (this.mode === 'list') args.bindings = [...this.bound].map(([joint, node]) => ({ node: Number(node), joint }));
    else if (this.root) args.root = Number(this.root);
    setDisabled(this.applyBtn, true);
    try {
      const out = await this.ws.client.dispatch(CLIP_CMD.apply, args);
      const n = isObj(out) && Array.isArray(out.bound) ? out.bound.length : this.bound.size;
      this.say(t('The clip plays on {n} parts', { n }));
    } catch (err) {
      this.say(errorText(err), true);
    } finally {
      this.paint();
    }
  }

  update(): void {
    if (!this.win.open) return;
    const groups = (this.ws.client.summary?.nodes ?? []).filter((n) => n.kind === 'group');
    fillSelect(this.rootSel, [['', t('The whole scene')], ...groups.map((n) => [String(n.id), nodeLabel(n)] as const)]);
    fillSelect(this.spaceSel, [['', t('World')], ...this.nodes().map((n) => [String(n.id), nodeLabel(n)] as const)]);
    this.paint();
  }

  private paint(): void {
    const i = this.info;
    setText(this.facts, i ? t('{name}: {frames} frames at {fps} fps ({s} s){loop}, {n} joints, root {root}', {
      name: i.name || t('Unnamed'), frames: i.frames, fps: i.fps, s: i.duration.toFixed(2), loop: i.looping ? `, ${t('looping')}` : '', n: i.joints.length, root: i.root,
    }) : '');
    setHidden(this.rootRow, this.mode !== 'names');
    const opts = [['', t('Not bound')] as const, ...this.under().map((n) => [String(n.id), nodeLabel(n)] as const)];
    patchList(this.joints, i ? i.joints : [], {
      key: (j) => j.name,
      create: (j) => {
        const row = el(`<div class="fsh-chr-joint" role="listitem" data-joint="${escapeHtml(j.name)}"><span class="fsh-chr-joint-name" data-no-i18n></span><select class="fsh-input fsh-ws-select" aria-label="${escapeHtml(t('Part for this joint'))}"></select></div>`);
        setText(q(row, '.fsh-chr-joint-name'), j.name);
        setStyleVar(row, '--fsh-chr-depth', String(j.depth));
        return row;
      },
      update: (row, j) => {
        const s = q<HTMLSelectElement>(row, 'select');
        fillSelect(s, opts, false);
        s.value = this.bound.get(j.name) ?? '';
        setDisabled(s, this.mode !== 'list');
      },
    });
    const ready = !!i && this.ws.canRun(CLIP_CMD.apply) && (this.mode === 'names' || this.bound.size > 0);
    setDisabled(this.applyBtn, !ready);
    this.applyBtn.title = ready ? '' : !i ? t('Read a clip first') : this.mode === 'list' ? t('Bind at least one joint') : this.ws.why(CLIP_CMD.apply);
  }
}
