import { el, q, setDisabled, setHidden, setText, setValue } from '../../shell/dom';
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
  tiffPages: boolean;
  exrPrecision: 'half' | 'float';
  exrCompression: 'none' | 'zips' | 'zip' | 'piz';
  exrMultipart: boolean;
  psdDepth: IntDepth;
  transparent: boolean;
  name: string;
  folder: string;
}

export const FORMATS: ReadonlyArray<readonly [FormatName, string, string]> = [
  ['png', 'PNG', 'png'], ['jpeg', 'JPEG', 'jpg'], ['tiff', 'TIFF', 'tif'], ['exr', 'OpenEXR', 'exr'], ['psd', 'PSD', 'psd'],
];

export const DEFAULT_NAME = '{project}_{camera}_{date}-{time}';

const OUTPUT_KEY = 'formshot.render.output';

const DEFAULT_OUTPUT: OutputSettings = {
  format: 'png', pngDepth: 8, jpegQuality: 90, tiffDepth: 16, tiffCompression: 'deflate', tiffPages: true,
  exrPrecision: 'half', exrCompression: 'zip', exrMultipart: false, psdDepth: 16, transparent: false, name: DEFAULT_NAME, folder: '',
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

  holdsPasses(): boolean {
    const v = this.value;
    return v.format === 'exr' || v.format === 'psd' || (v.format === 'tiff' && v.tiffPages);
  }

  options(): Record<string, unknown> {
    const v = this.value;
    switch (v.format) {
      case 'png': return { depth: v.pngDepth };
      case 'jpeg': return { quality: v.jpegQuality };
      case 'tiff': return { depth: v.tiffDepth === 32 ? 'float' : v.tiffDepth, compression: v.tiffCompression, pages: v.tiffPages };
      case 'exr': return { precision: v.exrPrecision, compression: v.exrCompression, multipart: v.exrMultipart };
      case 'psd': return { depth: v.psdDepth };
    }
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
  const tiffPages = new Check('Passes as pages in the same file', (on) => output.set({ tiffPages: on }));
  tiff.append(tiffDepth.el, tiffComp.el, tiffPages.el);

  const exr = group('exr');
  const exrPrec = new Segmented<'half' | 'float'>('Precision', [['half', 'Half float (16-bit)'], ['float', 'Full float (32-bit)']], (v) => output.set({ exrPrecision: v }));
  const exrComp = new Segmented<'none' | 'zips' | 'zip' | 'piz'>('Compression', [['none', 'Uncompressed'], ['zips', 'ZIPS', true], ['zip', 'ZIP', true], ['piz', 'PIZ', true]], (v) => output.set({ exrCompression: v }));
  const exrMulti = new Check('One part per layer (multi-part)', (on) => output.set({ exrMultipart: on }));
  exr.append(exrPrec.el, exrComp.el, exrMulti.el);

  const psd = group('psd');
  const psdDepth = new Segmented<'8' | '16'>('Bit depth', [['8', '8-bit'], ['16', '16-bit']], (v) => output.set({ psdDepth: Number(v) as IntDepth }));
  psd.append(psdDepth.el);

  const transparent = new Check('Transparent background', (on) => output.set({ transparent: on }));
  const note = el('<p class="fsh-render-line fsh-render-format-note"></p>');
  sec.append(format.el, opts, transparent.el, note);
  host.appendChild(sec);

  const paint = (): void => {
    const v = output.value;
    format.set(v.format);
    for (const g of opts.querySelectorAll<HTMLElement>('.fsh-render-opt-group')) setHidden(g, g.dataset.format !== v.format);
    pngDepth.set(String(v.pngDepth) as '8' | '16');
    jpegQuality.set(v.jpegQuality);
    tiffDepth.set(String(v.tiffDepth) as '8' | '16' | '32');
    tiffComp.set(v.tiffCompression);
    tiffPages.set(v.tiffPages);
    exrPrec.set(v.exrPrecision);
    exrComp.set(v.exrCompression);
    exrMulti.set(v.exrMultipart);
    psdDepth.set(String(v.psdDepth) as '8' | '16');
    transparent.set(v.transparent);
    transparent.disable(v.format === 'jpeg');
    let text: string;
    if (v.format === 'jpeg') text = t('JPEG has no transparency: a transparent background is matted over white. Passes are written as files of their own.');
    else if (v.format === 'exr') text = t('Scene-linear values; the picture and every pass go into one file.');
    else if (v.format === 'psd') text = t('The picture is the visible layer; each pass is a hidden layer above it.');
    else if (v.format === 'tiff' && v.tiffDepth === 32) text = v.tiffPages ? t('Scene-linear values; each pass is a page of the same file.') : t('Scene-linear values; passes are written as files of their own.');
    else if (v.format === 'tiff') text = v.tiffPages ? t('Display-referred values; each pass is a page of the same file.') : t('Display-referred values; passes are written as files of their own.');
    else text = t('Display-referred values; passes are written as files of their own.');
    setText(note, text);
  };
  paint();
  return output.onChange(paint);
}

const TOKENS: ReadonlyArray<readonly [string, string]> = [
  ['{project}', 'Project name'], ['{camera}', 'Camera name'], ['{date}', 'Date'], ['{time}', 'Time'],
  ['{width}', 'Width'], ['{height}', 'Height'], ['{samples}', 'Samples'], ['{counter}', 'Counter'],
];

const pad = (n: number): string => String(n).padStart(2, '0');

export function previewName(template: string, vars: Record<string, string | number>): string {
  const now = new Date();
  const all: Record<string, string> = {
    date: `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`,
    time: `${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`,
    counter: '0001',
    ...Object.fromEntries(Object.entries(vars).map(([k, v]) => [k, String(v)])),
  };
  const raw = (template.trim() || DEFAULT_NAME).replace(/\{([a-z]+)\}/g, (m, k: string) => all[k] ?? m);
  return raw.replace(/[\\/:*?"<>|]+/g, '_');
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
  sec.append(row, tokens, preview, folderRow);
  host.appendChild(sec);

  const paint = (): void => {
    const v = output.value;
    setValue(name, v.name);
    name.placeholder = DEFAULT_NAME;
    setValue(folder, v.folder);
    const def = hooks.defaultFolder();
    folder.placeholder = def || t('The project folder');
    setText(preview, `${previewName(v.name, hooks.vars())}.${output.extension()}`);
    setDisabled(open, !hooks.canOpen());
  };
  paint();
  const off = output.onChange(paint);
  return { paint, dispose: off };
}
