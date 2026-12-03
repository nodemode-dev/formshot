import { inTauri } from '../../shell/dom';
import { t } from '../../i18n';
import { discardUpload, uploadImage } from '../material/image';

export type FileKind = 'ies' | 'image' | 'preset';

const EXTS: Record<FileKind, readonly string[]> = {
  ies: ['ies'],
  image: ['png', 'jpg', 'jpeg', 'hdr', 'exr'],
  preset: ['json'],
};

const TITLES: Record<FileKind, readonly [string, string]> = {
  ies: ['Choose an IES profile', 'IES profiles'],
  image: ['Choose a picture', 'Images'],
  preset: ['Choose a studio preset file', 'Studio presets'],
};

export interface Chosen { path: string; name: string; upload: string | null; text: string | null }

async function desktopOpen(kind: FileKind): Promise<string | null | undefined> {
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const [title, filter] = TITLES[kind];
    const picked = await invoke<string | string[] | null>('plugin:dialog|open', {
      options: { multiple: false, directory: false, title: t(title), filters: [{ name: t(filter), extensions: [...EXTS[kind]] }] },
    });
    if (picked === null) return null;
    return Array.isArray(picked) ? picked[0] ?? null : picked;
  } catch {
    return undefined;
  }
}

function browserOpen(kind: FileKind): Promise<File | null> {
  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = EXTS[kind].map((e) => `.${e}`).join(',');
    input.hidden = true;
    let done = false;
    const finish = (f: File | null): void => { if (done) return; done = true; input.remove(); resolve(f); };
    input.addEventListener('change', () => finish(input.files?.[0] ?? null));
    input.addEventListener('cancel', () => finish(null));
    document.body.appendChild(input);
    input.click();
  });
}

const baseName = (p: string): string => p.split(/[\\/]/).pop() ?? p;

export async function chooseFile(kind: FileKind, busy: (on: boolean) => void): Promise<Chosen | null> {
  if (inTauri()) {
    const path = await desktopOpen(kind);
    if (path === null) return null;
    if (typeof path === 'string') return { path, name: baseName(path), upload: null, text: null };
  }
  const file = await browserOpen(kind);
  if (!file) return null;
  if (kind === 'preset') return { path: '', name: file.name, upload: null, text: await file.text() };
  busy(true);
  try {
    const up = await uploadImage(file);
    return { path: up.path, name: up.name, upload: up.upload, text: null };
  } finally {
    busy(false);
  }
}

export function forget(chosen: Chosen | null): void { if (chosen?.upload) void discardUpload(chosen.upload); }

export async function savePath(name: string): Promise<string | null | undefined> {
  if (!inTauri()) return undefined;
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const picked = await invoke<string | null>('plugin:dialog|save', {
      options: { title: t('Save the studio preset'), defaultPath: `${name}.json`, filters: [{ name: t('Studio presets'), extensions: ['json'] }] },
    });
    return picked ?? null;
  } catch {
    return undefined;
  }
}

export function download(name: string, text: string): void {
  const url = URL.createObjectURL(new Blob([text], { type: 'application/json' }));
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  a.hidden = true;
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export function slug(name: string): string {
  return name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 64) || 'studio';
}
