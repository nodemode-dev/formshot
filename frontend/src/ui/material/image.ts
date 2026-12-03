import { api, ApiError } from '../../shell/api';
import { inTauri } from '../../shell/dom';
import { t } from '../../i18n';

export const IMAGE_EXTS = ['png', 'jpg', 'jpeg', 'hdr', 'exr'] as const;

export interface ChosenImage { path: string; upload: string | null; name: string }

async function desktopPick(): Promise<string | null | undefined> {
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const picked = await invoke<string | string[] | null>('plugin:dialog|open', {
      options: { multiple: false, directory: false, title: t('Choose a texture image'), filters: [{ name: t('Images'), extensions: [...IMAGE_EXTS] }] },
    });
    if (picked === null) return null;
    return Array.isArray(picked) ? picked[0] ?? null : picked;
  } catch {
    return undefined;
  }
}

function browserPick(): Promise<File | null> {
  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = IMAGE_EXTS.map((e) => `.${e}`).join(',');
    input.hidden = true;
    let done = false;
    const finish = (f: File | null): void => { if (done) return; done = true; input.remove(); resolve(f); };
    input.addEventListener('change', () => finish(input.files?.[0] ?? null));
    input.addEventListener('cancel', () => finish(null));
    document.body.appendChild(input);
    input.click();
  });
}

export async function uploadImage(file: File): Promise<ChosenImage> {
  const form = new FormData();
  form.append('file', file, file.name);
  let res: Response;
  try {
    res = await fetch(api.url('/api/textures'), { method: 'POST', body: form });
  } catch {
    throw new ApiError(t('The FormShot service is not reachable'), 0, 'unreachable');
  }
  const body = await res.json().catch(() => ({})) as { path?: unknown; id?: unknown; name?: unknown; detail?: unknown };
  if (!res.ok || typeof body.path !== 'string') {
    throw new ApiError(typeof body.detail === 'string' ? body.detail : t('The image could not be uploaded ({status})', { status: res.status }), res.status, '');
  }
  return { path: body.path, upload: typeof body.id === 'string' ? body.id : null, name: typeof body.name === 'string' ? body.name : file.name };
}

export async function discardUpload(id: string | null): Promise<void> {
  if (!id) return;
  try { await api.del(`/api/textures/${encodeURIComponent(id)}`); } catch { return; }
}

export async function chooseImage(onUpload: (busy: boolean) => void): Promise<ChosenImage | null> {
  if (inTauri()) {
    const path = await desktopPick();
    if (path === null) return null;
    if (typeof path === 'string') return { path, upload: null, name: baseName(path) };
  }
  const file = await browserPick();
  if (!file) return null;
  onUpload(true);
  try {
    return await uploadImage(file);
  } finally {
    onUpload(false);
  }
}

export function baseName(path: string): string {
  const clean = path.startsWith('fshot:') ? path.slice(6) : path;
  const name = clean.split(/[\\/]/).pop() ?? clean;
  return name.replace(/^[0-9a-f]{16}-\d+\./, 'embedded.');
}
