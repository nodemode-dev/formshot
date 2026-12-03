import { el, q, setAttr, setClass, setDisabled, setHidden, setText, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import { Check, NumberField, Segmented, section } from './fields';

export type FormatName = 'png' | 'jpeg' | 'tiff' | 'exr' | 'psd';
export type IntDepth = 8 | 16;
export type TiffDepth = 8 | 16 | 32;

export interface OutputSettings {
  format: FormatName;
  pngDepth: IntDepth;
  jpegQuality: number;
  tiffDepth: TiffDepth;
  tiffCompression: 'none' | 'deflate';
  exrPrecision: 'half' | 'float';
  exrCompression: 'none' | 'zips' | 'zip' | 'piz';
  psdDepth: IntDepth;
  transparent: boolean;
  overwrite: boolean;
  camera: string;
  name: string;
  folder: string;
}

export const FORMATS: ReadonlyArray<readonly [FormatName, string, string]> = [
  ['png', 'PNG', 'png'], ['jpeg', 'JPEG', 'jpg'], ['tiff', 'TIFF', 'tif'], ['exr', 'OpenEXR', 'exr'], ['psd', 'PSD', 'psd'],
];

export const DEFAULT_NAME = '{project}_{camera}_{pass}';

const OUTPUT_KEY = 'formshot.render.output';

const DEFAULT_OUTPUT: OutputSettings = {
  format: 'png', pngDepth: 8, jpegQuality: 90, tiffDepth: 16, tiffCompression: 'deflate',
  exrPrecision: 'half', exrCompression: 'zip', psdDepth: 16, transparent: false, overwrite: false, camera: 'active', name: DEFAULT_NAME, folder: '',
};

function readOutput(): OutputSettings {
  try {
    const raw = JSON.parse(localStorage.getItem(OUTPUT_KEY) ?? 'null') as Partial<OutputSettings> | null;
    const v: OutputSettings = { ...DEFAULT_OUTPUT, ...(raw && typeof raw === 'object' ? raw : {}) };
    if (!FORMATS.some(([f]) => f === v.format)) v.format = 'png';
    v.jpegQuality = Math.min(100, Math.max(1, Math.round(Number(v.jpegQuality) || 90)));
    return v;
  } catch {
    return { ...DEFAULT_OUTPUT };
  }
}

type Listener = () => void;

class OutputStore {
  value: OutputSettings = readOutput();
  private readonly fns = new Set<Listener>();

  onChange(fn: Listener): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  set(patch: Partial<OutputSettings>): void {
    this.value = { ...this.value, ...patch };
    for (const fn of this.fns) fn();
    try { localStorage.setItem(OUTPUT_KEY, JSON.stringify(this.value)); } catch { return; }
  }

  extension(): string { return FORMATS.find(([f]) => f === this.value.format)?.[2] ?? 'png'; }

  holdsPasses(): boolean { return this.value.format === 'exr' || this.value.format === 'psd'; }

  options(): Record<string, unknown> {
    const v = this.value;
    switch (v.format) {
      case 'png': return { depth: v.pngDepth };
      case 'jpeg': return { quality: v.jpegQuality };
      case 'tiff': return v.tiffDepth === 32 ? { float: true, compression: v.tiffCompression } : { depth: v.tiffDepth, compression: v.tiffCompression };
      case 'exr': return { precision: v.exrPrecision, compression: v.exrCompression };
      case 'psd': return { depth: v.psdDepth };
    }
  }

  job(folder: string): Record<string, unknown> {
    const v = this.value;
    const camera = /^\d+$/.test(v.camera) ? Number(v.camera) : v.camera === 'all' ? 'all' : 'active';
    return { folder, format: v.format, ...this.options(), name: v.name.trim() || DEFAULT_NAME, transparent: v.transparent, overwrite: v.overwrite, camera };
  }
}

export const output = new OutputStore();

export function mountFormat(host: HTMLElement): () => void {
  const sec = section('Image file', 'fsh-render-format');
  const format = new Segmented<FormatName>('Format', FORMATS.map(([f, label]) => [f, label, true] as const), (v) => output.set({ format: v }));
  const opts = el('<div class="fsh-render-opts"></div>');
  const group = (f: FormatName): HTMLElement => { const g = el(`<div class="fsh-render-opt-group" data-format="${f}"></div>`); opts.appendChild(g); return g; };

  const png = group('png');
  const pngDepth = new Segmented<'8' | '16'>('Bit depth', [['8', '8-bit'], ['16', '16-bit']], (v) => output.set({ pngDepth: Number(v) as IntDepth }));
  png.append(pngDepth.el);

  const jpeg = group('jpeg');
  const jpegQuality = new NumberField({ label: 'JPEG quality', min: 1, max: 100, step: 1, integer: true, commit: (v) => output.set({ jpegQuality: v }) });
  jpeg.append(jpegQuality.el);

  const tiff = group('tiff');
  const tiffDepth = new Segmented<'8' | '16' | '32'>('Bit depth', [['8', '8-bit'], ['16', '16-bit'], ['32', '32-bit float']], (v) => output.set({ tiffDepth: Number(v) as TiffDepth }));
  const tiffComp = new Segmented<'none' | 'deflate'>('Compression', [['none', 'Uncompressed'], ['deflate', 'Deflate', true]], (v) => output.set({ tiffCompression: v }));
  tiff.append(tiffDepth.el, tiffComp.el);

  const exr = group('exr');
  const exrPrec = new Segmented<'half' | 'float'>('Precision', [['half', 'Half float (16-bit)'], ['float', 'Full float (32-bit)']], (v) => output.set({ exrPrecision: v }));
  const exrComp = new Segmented<'none' | 'zips' | 'zip' | 'piz'>('Compression', [['none', 'Uncompressed'], ['zips', 'ZIPS', true], ['zip', 'ZIP', true], ['piz', 'PIZ', true]], (v) => output.set({ exrCompression: v }));
  exr.append(exrPrec.el, exrComp.el);

  const psd = group('psd');
  const psdDepth = new Segmented<'8' | '16'>('Bit depth', [['8', '8-bit'], ['16', '16-bit']], (v) => output.set({ psdDepth: Number(v) as IntDepth }));
  psd.append(psdDepth.el);

  const transparent = new Check('Transparent background', (on) => output.set({ transparent: on }));
  const overwrite = new Check('Replace files that have the same name', (on) => output.set({ overwrite: on }));
  const checks = el('<div class="fsh-render-checks"></div>');
  checks.append(transparent.el, overwrite.el);
  const note = el('<p class="fsh-render-line fsh-render-format-note"></p>');
  sec.append(format.el, opts, checks, note);
  host.appendChild(sec);

  const paint = (): void => {
    const v = output.value;
    format.set(v.format);
    for (const g of opts.querySelectorAll<HTMLElement>('.fsh-render-opt-group')) setHidden(g, g.dataset.format !== v.format);
    pngDepth.set(String(v.pngDepth) as '8' | '16');
    jpegQuality.set(v.jpegQuality);
    tiffDepth.set(String(v.tiffDepth) as '8' | '16' | '32');
    tiffComp.set(v.tiffCompression);
    exrPrec.set(v.exrPrecision);
    exrComp.set(v.exrCompression);
    psdDepth.set(String(v.psdDepth) as '8' | '16');
    transparent.set(v.transparent);
    transparent.disable(v.format === 'jpeg');
    overwrite.set(v.overwrite);
    let text: string;
    if (v.format === 'jpeg') text = t('JPEG has no transparency: a transparent background is matted over white. Passes are written as files of their own.');
    else if (v.format === 'exr') text = t('Scene-linear values; the picture and every pass go into one file.');
    else if (v.format === 'psd') text = t('The picture is the visible layer; each pass is a hidden layer above it.');
    else if (v.format === 'tiff' && v.tiffDepth === 32) text = t('Scene-linear values; passes are written as files of their own.');
    else text = t('Display-referred values; passes are written as files of their own.');
    setText(note, text);
  };
  paint();
  return output.onChange(paint);
}

const TOKENS: ReadonlyArray<readonly [string, string]> = [
  ['{project}', 'Project name'], ['{camera}', 'Camera name'], ['{pass}', 'Pass name'], ['{date}', 'Date'], ['{time}', 'Time'],
  ['{frame}', 'Frame number'], ['{width}', 'Width'], ['{height}', 'Height'], ['{samples}', 'Samples'],
];

const KNOWN_TOKENS = new Set(['project', 'camera', 'pass', 'date', 'time', 'frame', 'job', 'width', 'height', 'samples']);
const pad = (n: number): string => String(n).padStart(2, '0');
const safe = (s: string): string => s.replace(/[^\p{L}\p{N} \-_.()]/gu, '_');

export function nameProblem(template: string): string {
  const s = template.trim();
  if (!s) return '';
  if (/[\\/]/.test(s) || s.includes('..')) return t('A file name cannot hold a slash or two dots in a row.');
  for (const m of s.matchAll(/\{([^}]*)\}/g)) if (!KNOWN_TOKENS.has(m[1])) return t('{token} is not a name part FormShot knows.', { token: m[0] });
  return '';
}

export function previewName(template: string, vars: Record<string, string | number>): string {
  const now = new Date();
  const all: Record<string, string> = {
    date: `${now.getUTCFullYear()}-${pad(now.getUTCMonth() + 1)}-${pad(now.getUTCDate())}`,
    time: `${pad(now.getUTCHours())}${pad(now.getUTCMinutes())}${pad(now.getUTCSeconds())}`,
    frame: '0001',
    job: '1',
    pass: 'beauty',
    ...Object.fromEntries(Object.entries(vars).map(([k, v]) => [k, safe(String(v))])),
  };
  return (template.trim() || DEFAULT_NAME).replace(/\{([a-z]+)\}/g, (m, k: string) => all[k] ?? m);
}

async function pickFolder(): Promise<string | null> {
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const picked = await invoke<string | string[] | null>('plugin:dialog|open', { options: { multiple: false, directory: true, title: t('Choose the output folder') } });
    if (picked === null) return null;
    return Array.isArray(picked) ? picked[0] ?? null : picked;
  } catch {
    return null;
  }
}

export interface NameHooks {
  vars: () => Record<string, string | number>;
  defaultFolder: () => string;
  openFolder: (folder: string) => void;
  canOpen: () => boolean;
  inDesktop: boolean;
}

export function mountNaming(host: HTMLElement, hooks: NameHooks): { paint: () => void; dispose: () => void } {
  const sec = section('File name and folder', 'fsh-render-naming');
  const row = el(`<div class="fsh-render-row is-wide"><label class="fsh-render-label" for="fsh-render-name">File name</label><input id="fsh-render-name" class="fsh-input fsh-render-name" autocomplete="off" spellcheck="false" data-no-i18n></div>`);
  const name = q<HTMLInputElement>(row, 'input');
  const tokens = el('<div class="fsh-render-tokens" role="group" aria-label="Insert into the file name"></div>');
  for (const [token, label] of TOKENS) {
    const b = el<HTMLButtonElement>(`<button type="button" class="fsh-btn is-sm is-ghost fsh-render-token" data-token="${token}"></button>`);
    setText(b, t(label));
    b.title = token;
    b.setAttribute('data-no-i18n', '');
    b.addEventListener('click', () => {
      const s = name.selectionStart ?? name.value.length, e = name.selectionEnd ?? s;
      name.value = name.value.slice(0, s) + token + name.value.slice(e);
      name.focus();
      name.setSelectionRange(s + token.length, s + token.length);
      output.set({ name: name.value });
    });
    tokens.appendChild(b);
  }
  const preview = el('<p class="fsh-render-line fsh-render-preview fsh-selectable" data-no-i18n></p>');
  const folderRow = el(`<div class="fsh-render-row is-wide"><label class="fsh-render-label" for="fsh-render-folder">Output folder</label><div class="fsh-render-folder"><input id="fsh-render-folder" class="fsh-input" autocomplete="off" spellcheck="false" data-no-i18n><button type="button" class="fsh-btn is-sm fsh-render-choose">Choose...</button><button type="button" class="fsh-btn is-sm fsh-render-open">Open Folder</button></div></div>`);
  const folder = q<HTMLInputElement>(folderRow, 'input');
  const choose = q<HTMLButtonElement>(folderRow, '.fsh-render-choose');
  const open = q<HTMLButtonElement>(folderRow, '.fsh-render-open');
  setHidden(choose, !hooks.inDesktop);
  name.addEventListener('input', () => { output.set({ name: name.value }); });
  folder.addEventListener('change', () => output.set({ folder: folder.value.trim() }));
  choose.addEventListener('click', () => void pickFolder().then((p) => { if (p) output.set({ folder: p }); }));
  open.addEventListener('click', () => hooks.openFolder(output.value.folder || hooks.defaultFolder()));
  const under = (node: HTMLElement): HTMLElement => { const r = el('<div class="fsh-render-row is-wide is-under"><span></span></div>'); r.appendChild(node); return r; };
  sec.append(row, under(tokens), under(preview), folderRow);
  host.appendChild(sec);

  const paint = (): void => {
    const v = output.value;
    setValue(name, v.name);
    name.placeholder = DEFAULT_NAME;
    setValue(folder, v.folder);
    const def = hooks.defaultFolder();
    folder.placeholder = def || t('The project folder');
    const problem = nameProblem(v.name);
    setText(preview, problem || `${previewName(v.name, hooks.vars())}.${output.extension()}`);
    setClass(preview, 'is-error', problem !== '');
    setAttr(name, 'aria-invalid', problem ? 'true' : null);
    setDisabled(open, !hooks.canOpen());
  };
  paint();
  const off = output.onChange(paint);
  return { paint, dispose: off };
}
