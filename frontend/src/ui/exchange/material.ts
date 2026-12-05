import { api } from '../../shell/api';
import { el, escapeHtml, patchList, q, setAttr, setDisabled, setHidden, setText } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { toast } from '../../shell/toast';
import { keyMessage, WINDOW_KEY_HEADER, windowKeyReady } from '../../shell/window-key';
import { t } from '../../i18n';
import { Segmented } from '../render/fields';
import { catalogue, errorText } from '../import/engine';
import { bytesText } from '../import/formats';
import type { LocalFile } from '../import/upload';
import { baseOf } from './files';
import { ExchangeDialog } from './sheet';

export const MATERIAL_COMMANDS = { probe: 'material.probe_import', mtlx: 'material.import_mtlx', maps: 'material.import_maps' } as const;

export const MATERIAL_EXTS: readonly string[] = ['mtlx', 'zip'];
export const MAP_EXTS: readonly string[] = ['png', 'jpg', 'jpeg', 'exr', 'hdr', 'tif', 'tiff', 'tga', 'bmp', 'webp'];
const SIDE_EXTS: readonly string[] = ['json'];

export type MaterialSource =
  | { kind: 'path'; path: string; name: string }
  | { kind: 'browser'; files: LocalFile[]; name: string; main?: string };

export interface MaterialHooks { imported(name: string, keys: string[]): void }

type Projection = 'triplanar' | 'uv';

interface Row { key: string; name: string; roles: string; side: string; warn: boolean; pick: boolean }

interface Probe {
  kind: 'materialx' | 'maps';
  container: string;
  rows: Row[];
  warnings: string[];
  materialx: string[];
  empty: string;
}

const ROLE_WORDS: Record<string, string> = {
  base_colour: 'base colour', base_color: 'base colour', roughness: 'roughness', glossiness: 'glossiness', metalness: 'metalness',
  normal: 'normal', height: 'height', occlusion: 'occlusion', opacity: 'opacity', emission: 'emission', specular: 'specular',
  sheen: 'sheen', coat: 'coat', occlusion_roughness_metalness: 'packed occlusion-roughness-metalness',
};

const KIND_WORDS: Record<string, string> = {
  materialx: 'MaterialX document', folder: 'Folder of maps', zip: 'ZIP archive of maps', file: 'One map of a set',
};

type Obj = Record<string, unknown>;
const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
const list = (v: unknown): Obj[] => (Array.isArray(v) ? v.map(obj) : []);
const str = (v: unknown): string => (typeof v === 'string' ? v : '');
const strings = (v: unknown): string[] => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : []);

export const extOf = (name: string): string => (/\.([a-z0-9]+)$/i.exec(name)?.[1] ?? '').toLowerCase();
export const isMapFile = (name: string): boolean => MAP_EXTS.includes(extOf(name));
export const isMaterialFile = (name: string): boolean => MATERIAL_EXTS.includes(extOf(name)) || isMapFile(name) || SIDE_EXTS.includes(extOf(name));

function roleText(role: string): string {
  return t(ROLE_WORDS[role] ?? role.replace(/_/g, ' '));
}

function metres(v: unknown): string {
  const s = Array.isArray(v) ? v.map(Number).filter(Number.isFinite) : [];
  if (s.length < 2) return '';
  const f = (n: number): string => (n >= 1 ? `${Number(n.toFixed(2))} m` : `${Number((n * 100).toFixed(1))} cm`);
  return `${f(s[0])} × ${f(s[1])}`;
}

function parseProbe(raw: unknown): Probe {
  const o = obj(raw);
  const warnings = strings(o.warnings);
  if (str(o.kind) === 'materialx') {
    const rows = list(o.materials).map((m): Row => {
      const maps = list(m.maps);
      const roles = maps.map((x) => roleText(str(x.role) || str(x.input))).filter(Boolean);
      const missing = maps.filter((x) => x.exists === false).map((x) => str(x.file));
      const own = strings(m.warnings);
      for (const w of own) warnings.push(`${str(m.name)}: ${w}`);
      for (const f of missing) warnings.push(t('{name}: the map {file} is missing', { name: str(m.name), file: f }));
      const side = [str(m.model)];
      const noted = own.length + missing.length;
      if (noted) side.push(noted === 1 ? t('one note') : t('{n} notes', { n: noted }));
      return { key: str(m.name), name: str(m.name), roles: roles.length ? roles.join(', ') : t('constant values only'), side: side.filter(Boolean).join(' · '), warn: own.length + missing.length > 0, pick: true };
    });
    for (const s of list(o.skipped)) warnings.push(t('{name} was skipped: FormShot does not read {model} surfaces', { name: str(s.name), model: str(s.model) }));
    return { kind: 'materialx', container: 'materialx', rows, warnings, materialx: [], empty: t('The document holds no material FormShot can read.') };
  }
  const rows = list(o.sets).map((s): Row => {
    const maps = list(s.maps);
    const roles = maps.map((m) => roleText(str(m.role)) + (m.directx === true ? ` (${t('DirectX')})` : ''));
    const skipped = list(s.skipped);
    for (const k of skipped) warnings.push(`${str(s.name)}: ${str(k.file)}: ${str(k.reason)}`);
    const size = metres(s.size_m);
    return { key: str(s.key) || str(s.name), name: str(s.name), roles: roles.join(', '), side: [size, skipped.length ? t('{n} skipped', { n: skipped.length }) : ''].filter(Boolean).join(' · '), warn: skipped.length > 0, pick: false };
  });
  const unmatched = strings(o.unmatched);
  if (unmatched.length) warnings.push(t('Images without a role word in their names, left out: {files}', { files: unmatched.join(', ') }));
  const materialx = strings(o.materialx);
  const container = str(o.container) || 'folder';
  if (materialx.length && container === 'zip') warnings.push(t('The archive also holds MaterialX documents ({files}); unpack it and import the .mtlx file to use them.', { files: materialx.map(baseOf).join(', ') }));
  return { kind: 'maps', container, rows, warnings, materialx: container === 'zip' ? [] : materialx, empty: t('No maps whose names carry a role word (such as basecolor, roughness or normal).') };
}

function windowKey(): string {
  try { return (JSON.parse(keyMessage()) as { key?: unknown }).key as string || ''; } catch { return ''; }
}

interface Sent { id: string; path: string }

function commonTop(files: readonly LocalFile[]): string {
  const tops = new Set(files.map((f) => (f.rel.includes('/') ? f.rel.split('/')[0] : '')));
  return tops.size === 1 ? [...tops][0] : '';
}

class Upload {
  private readonly xhr = new XMLHttpRequest();
  readonly done: Promise<Sent>;

  constructor(files: readonly LocalFile[], main: string, progress: (f: number) => void) {
    this.done = this.send(files, main, progress);
  }

  abort(): void { this.xhr.abort(); }

  private async send(files: readonly LocalFile[], main: string, progress: (f: number) => void): Promise<Sent> {
    await windowKeyReady();
    const form = new FormData();
    for (const f of files) form.append('files', f.file, f.rel || f.file.name);
    const xhr = this.xhr;
    return new Promise<Sent>((resolve, reject) => {
      xhr.open('POST', api.url('/api/exchange/materials'));
      const key = windowKey();
      if (key) xhr.setRequestHeader(WINDOW_KEY_HEADER, key);
      xhr.upload.onprogress = (e) => { if (e.lengthComputable && e.total > 0) progress(e.loaded / e.total); };
      xhr.onabort = () => reject(new Error(t('The upload was cancelled')));
      xhr.onerror = () => reject(new Error(t('The FormShot service is not reachable')));
      xhr.onload = () => {
        let body: Obj = {};
        try { body = obj(JSON.parse(xhr.responseText)); } catch { body = {}; }
        const id = str(body.id), folder = str(body.folder), sent = strings(body.files);
        if (xhr.status >= 200 && xhr.status < 300 && id && folder) {
          const at = main ? files.findIndex((f) => (f.rel || f.file.name) === main) : -1;
          const rel = at >= 0 && sent[at] ? sent[at] : sent.length === 1 ? sent[0] : commonTop(files);
          resolve({ id, path: rel ? `${folder}/${rel}` : folder });
          return;
        }
        reject(new Error(str(body.detail) || t('The upload failed ({status})', { status: xhr.status })));
      };
      xhr.send(form);
    });
  }
}

function dropUpload(id: string): void {
  if (id) void api.del(`/api/imports/${encodeURIComponent(id)}`).catch(() => undefined);
}

export class MaterialImport extends ExchangeDialog {
  private sources: MaterialSource[] = [];
  private index = 0;
  private path = '';
  private uploadId = '';
  private upload: Upload | null = null;
  private probed: Probe | null = null;
  private token = 0;
  private preparing = false;
  private projection: Projection = 'triplanar';
  private readonly picks = new Map<string, boolean>();
  private readonly fileName: HTMLElement;
  private readonly fileMeta: HTMLElement;
  private readonly fileCount: HTMLElement;
  private readonly head: HTMLElement;
  private readonly rows: HTMLElement;
  private readonly empty: HTMLElement;
  private readonly opts: HTMLElement;
  private readonly name: HTMLInputElement;
  private readonly proj: Segmented<Projection>;

  constructor(private readonly hooks: MaterialHooks) {
    super('Import Material', 'Import', 'fsh-xch-material');
    const file = el(`<div class="fsh-xmat-file"><span class="fsh-xmat-file-icon">${icon('file', 18)}</span><span class="fsh-xmat-file-text"><span class="fsh-xmat-name" data-no-i18n></span><span class="fsh-xmat-meta" data-no-i18n></span></span><span class="fsh-xmat-count fsh-tabular" data-no-i18n></span></div>`);
    this.fileName = q(file, '.fsh-xmat-name');
    this.fileMeta = q(file, '.fsh-xmat-meta');
    this.fileCount = q(file, '.fsh-xmat-count');
    const found = el(`<section class="fsh-render-sec"><h3 class="fsh-render-sec-head" data-no-i18n></h3><div class="fsh-xmat-wrap"><ul class="fsh-xmat-list" aria-label="${escapeHtml(t('What will be imported'))}"></ul></div></section>`);
    this.head = q(found, 'h3');
    this.rows = q(found, 'ul');
    this.empty = el('<p class="fsh-xmat-empty" data-no-i18n hidden></p>');
    q(found, '.fsh-xmat-wrap').appendChild(this.empty);
    this.rows.addEventListener('change', (e) => {
      const box = e.target instanceof HTMLInputElement ? e.target : null;
      const key = box?.closest<HTMLElement>('li')?.dataset.key;
      if (!box || key === undefined) return;
      this.picks.set(key, box.checked);
      this.sync();
    });
    this.opts = el('<section class="fsh-render-sec fsh-xmat-opts" data-off="true"><h3 class="fsh-render-sec-head">Options</h3></section>');
    const nameRow = el('<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-xmat-name">Material name</label><input id="fsh-xmat-name" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n></div>');
    this.name = q<HTMLInputElement>(nameRow, 'input');
    this.proj = new Segmented<Projection>('Placement', [['triplanar', 'Three planes, real-world size'], ['uv', 'The part\'s UVs']], (p) => { this.projection = p; this.sync(); });
    this.opts.append(nameRow, this.proj.el);
    this.body.append(file, found, this.opts);
    this.reset();
  }

  start(sources: MaterialSource[]): void {
    if (this.phase === 'running') { toast(t('A material import is still running.'), 'error'); this.open(); return; }
    this.cleanup();
    this.sources = sources;
    this.show(0);
    this.open();
  }

  protected opened(): void {
    if (catalogue.state === 'unknown') void catalogue.load().then(() => this.sync());
  }

  private show(i: number): void {
    this.index = i;
    const src = this.sources[i];
    const token = ++this.token;
    this.path = src.kind === 'path' ? src.path : '';
    this.uploadId = '';
    this.probed = null;
    this.picks.clear();
    this.name.value = '';
    this.phase = 'ready';
    setText(this.fileName, src.name);
    const bytes = src.kind === 'browser' ? bytesText(src.files.reduce((s, f) => s + f.file.size, 0)) : '';
    const count = src.kind === 'browser' && src.files.length > 1 ? t('{n} files', { n: src.files.length }) : '';
    setText(this.fileMeta, [bytes, count].filter(Boolean).join(' · '));
    setText(this.fileCount, this.sources.length > 1 ? t('{i} of {n}', { i: i + 1, n: this.sources.length }) : '');
    this.fill(null);
    this.notes(t('Reading...'), []);
    this.preparing = true;
    this.sync();
    void this.prepare(src, token);
  }

  private async prepare(src: MaterialSource, token: number): Promise<void> {
    if (src.kind === 'browser') {
      this.progress(t('Uploading'), 0);
      const up = new Upload(src.files, src.main ?? '', (f) => { if (token === this.token) this.progress(t('Uploading'), f); });
      this.upload = up;
      try {
        const sent = await up.done;
        if (token !== this.token) { dropUpload(sent.id); return; }
        this.uploadId = sent.id;
        this.path = sent.path;
      } catch (err) {
        if (token !== this.token) return;
        this.upload = null;
        this.preparing = false;
        this.progress(null);
        this.notes(t('Could not send the files: {reason}', { reason: errorText(err) }), []);
        this.sync();
        return;
      }
      this.upload = null;
      this.progress(null);
    }
    if (catalogue.state === 'unknown') await catalogue.load();
    if (token !== this.token) return;
    if (!catalogue.has(MATERIAL_COMMANDS.probe)) {
      this.preparing = false;
      this.notes(catalogue.why(MATERIAL_COMMANDS.probe), []);
      this.sync();
      return;
    }
    try {
      let p = parseProbe(await api.dispatch(MATERIAL_COMMANDS.probe, { path: this.path }, { timeoutMs: 120000 }));
      if (p.kind === 'maps' && !p.rows.length && p.materialx.length) {
        this.path = p.materialx[0];
        p = parseProbe(await api.dispatch(MATERIAL_COMMANDS.probe, { path: this.path }, { timeoutMs: 120000 }));
      }
      if (token !== this.token) return;
      this.fill(p);
    } catch (err) {
      if (token !== this.token) return;
      this.notes(t('Could not read {name}: {reason}', { name: src.name, reason: errorText(err) }), []);
    }
    this.preparing = false;
    this.sync();
  }

  private fill(p: Probe | null): void {
    this.probed = p;
    const kind = p ? (p.kind === 'materialx' ? 'materialx' : p.container) : '';
    const src = this.sources[this.index];
    const meta = [kind ? t(KIND_WORDS[kind] ?? kind) : '', src?.kind === 'browser' ? bytesText(src.files.reduce((s, f) => s + f.file.size, 0)) : ''].filter(Boolean).join(' · ');
    setText(this.fileMeta, meta);
    setText(this.head, !p ? '' : p.kind === 'materialx' ? t('Materials in the document ({n})', { n: p.rows.length }) : t('Texture sets ({n})', { n: p.rows.length }));
    const rows = p?.rows ?? [];
    for (const r of rows) if (!this.picks.has(r.key)) this.picks.set(r.key, true);
    patchList(this.rows, rows, {
      key: (r) => r.key,
      create: (r) => {
        const li = el(`<li class="fsh-xmat-item"><input type="checkbox" aria-label="${escapeHtml(t('Import this material'))}"><span class="fsh-xmat-item-text"><span class="fsh-xmat-item-name" data-no-i18n></span><span class="fsh-xmat-item-roles" data-no-i18n></span></span><span class="fsh-xmat-item-side" data-no-i18n></span></li>`);
        this.paintRow(li, r);
        return li;
      },
      update: (node, r) => this.paintRow(node, r),
    });
    setText(this.empty, p && !rows.length ? p.empty : '');
    setHidden(this.empty, !p || rows.length > 0);
    setAttr(this.opts, 'data-off', p?.kind === 'maps' && rows.length ? null : 'true');
    if (p) {
      const n = p.warnings.length;
      this.notes(n > 1 ? t('{n} notes from reading the files:', { n }) : n ? t('One note from reading the files:') : t('No warnings.'), p.warnings);
      if (p.kind === 'maps' && rows.length === 1 && !this.name.value) this.name.placeholder = rows[0].name;
      else this.name.placeholder = rows.length > 1 ? t('Each set keeps its own name') : '';
    }
  }

  private paintRow(li: HTMLElement, r: Row): void {
    const box = q<HTMLInputElement>(li, 'input');
    setDisabled(box, !r.pick);
    if (box.checked !== (this.picks.get(r.key) ?? true)) box.checked = this.picks.get(r.key) ?? true;
    setText(q(li, '.fsh-xmat-item-name'), r.name);
    setText(q(li, '.fsh-xmat-item-roles'), r.roles);
    const side = q(li, '.fsh-xmat-item-side');
    setText(side, r.side);
    side.classList.toggle('is-warn', r.warn);
  }

  private chosen(): string[] {
    return (this.probed?.rows ?? []).filter((r) => this.picks.get(r.key) !== false).map((r) => r.key);
  }

  protected paint(): void {
    this.proj.set(this.projection);
  }

  protected blocked(): string {
    const p = this.probed;
    const cmd = p?.kind === 'materialx' ? MATERIAL_COMMANDS.mtlx : MATERIAL_COMMANDS.maps;
    if (this.preparing) return '';
    if (this.phase === 'done') return t('Imported');
    if (!catalogue.has(cmd)) return catalogue.why(cmd);
    if (!p) return t('Nothing to import yet');
    if (!p.rows.length) return t('Nothing FormShot can import was found');
    if (p.kind === 'materialx' && !this.chosen().length) return t('Choose at least one material');
    return '';
  }

  protected sync(): void {
    super.sync();
    if (this.preparing) this.disableGo();
  }

  private disableGo(): void {
    const go = this.scrim.querySelector<HTMLButtonElement>('.fsh-xch-go');
    if (go) setDisabled(go, true);
  }

  protected planText(): string {
    const p = this.probed;
    if (this.preparing || !p) return t('Reading what the files hold...');
    const n = p.kind === 'materialx' ? this.chosen().length : p.rows.length;
    return n === 1 ? t('Adds one material, as one undo step') : t('Adds {n} materials, as one undo step', { n });
  }

  protected readyNote(): string { return ''; }

  protected go(): void {
    const p = this.probed;
    const src = this.sources[this.index];
    if (!p || !src) return;
    const args: Record<string, unknown> = { path: this.path };
    let cmd: string = MATERIAL_COMMANDS.maps;
    if (p.kind === 'materialx') {
      cmd = MATERIAL_COMMANDS.mtlx;
      const chosen = this.chosen();
      if (chosen.length < p.rows.length) args.materials = chosen;
    } else {
      args.projection = this.projection;
      const name = this.name.value.trim();
      if (name) args.name = name;
    }
    this.setPhase('running');
    this.progress(t('Adding materials'), null);
    const uploadId = this.uploadId;
    void api.dispatch(cmd, args, { timeoutMs: 600000 }).then((raw) => {
      const o = obj(raw);
      const keys = strings(o.keys).length ? strings(o.keys) : list(o.materials).map((m) => str(m.key)).filter(Boolean);
      const warnings = [...strings(o.warnings), ...list(o.materials).flatMap((m) => strings(m.warnings).map((w) => `${str(m.name)}: ${w}`))];
      dropUpload(uploadId);
      this.uploadId = '';
      this.hooks.imported(src.name, keys);
      const n = keys.length || list(o.materials).length;
      const text = n === 1 ? t('Imported one material from {name}.', { name: src.name }) : t('Imported {n} materials from {name}.', { n, name: src.name });
      toast(warnings.length ? `${text} ${t('The sheet lists the notes.')}` : text);
      this.setPhase('done');
      if (this.index + 1 < this.sources.length) { this.show(this.index + 1); this.sync(); return; }
      if (warnings.length) { this.notes(`${text} ${t('Notes:')}`, warnings); return; }
      this.close();
    }).catch((err: unknown) => {
      this.setPhase('failed');
      this.notes(t('Could not import: {reason}', { reason: errorText(err) }), p.warnings);
    });
  }

  close(): void {
    super.close();
    if (this.phase !== 'running') this.cleanup();
  }

  private cleanup(): void {
    this.token++;
    this.upload?.abort();
    this.upload = null;
    dropUpload(this.uploadId);
    this.uploadId = '';
  }
}
