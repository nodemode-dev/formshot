import { api, ApiError } from '../../shell/api';
import { inTauri } from '../../shell/dom';
import { t } from '../../i18n';

export const IMAGE_EXTS = ['png', 'jpg', 'jpeg', 'hdr', 'exr'] as const;
const ROUTE = '/api/textures';

export interface PickedImage { path: string; size: [number, number] | null }

export type ImageSource = 'desktop' | 'upload' | 'none';

let routeProbe: Promise<boolean> | null = null;

function uploadRoute(): Promise<boolean> {
  if (!routeProbe) {
    routeProbe = fetch(api.url(ROUTE), { method: 'POST', body: new FormData(), cache: 'no-store' })
      .then((r) => r.status !== 404 && r.status !== 405)
      .catch(() => false);
  }
  return routeProbe;
}

export async function imageSource(): Promise<ImageSource> {
  if (inTauri()) return 'desktop';
  return (await uploadRoute()) ? 'upload' : 'none';
}

export function noSourceReason(): string {
  return t('Choosing an image in the browser needs the service texture upload (POST /api/textures), which this service does not offer yet.');
}

async function pickDesktop(): Promise<PickedImage | null> {
  const { invoke } = await import('@tauri-apps/api/core');
  const picked = await invoke<string | string[] | null>('plugin:dialog|open', {
    options: { multiple: false, directory: false, title: t('Choose Label Image'), filters: [{ name: t('Images'), extensions: [...IMAGE_EXTS] }] },
  });
  const path = Array.isArray(picked) ? picked[0] : picked;
  return path ? { path, size: null } : null;
}

function chooseFile(): Promise<File | null> {
  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = IMAGE_EXTS.map((e) => `.${e}`).join(',');
    input.addEventListener('change', () => resolve(input.files?.[0] ?? null), { once: true });
    input.addEventListener('cancel', () => resolve(null), { once: true });
    input.click();
  });
}

async function pixelSize(file: File): Promise<[number, number] | null> {
  try {
    const bmp = await createImageBitmap(file);
    const size: [number, number] = [bmp.width, bmp.height];
    bmp.close();
    return size[0] > 0 && size[1] > 0 ? size : null;
  } catch {
    return null;
  }
}

export function isImagePath(name: string): boolean {
  const ext = name.toLowerCase().split('.').pop() ?? '';
  return (IMAGE_EXTS as readonly string[]).includes(ext);
}

async function pickUpload(): Promise<PickedImage | null> {
  const file = await chooseFile();
  return file ? uploadImage(file) : null;
}

export async function uploadImage(file: File): Promise<PickedImage> {
  const size = await pixelSize(file);
  const form = new FormData();
  form.append('file', file, file.name);
  const res = await fetch(api.url(ROUTE), { method: 'POST', body: form });
  const body = await res.json().catch(() => ({})) as { path?: unknown; detail?: unknown };
  if (!res.ok || typeof body.path !== 'string') {
    const why = typeof body.detail === 'string' ? body.detail : t('The image could not be uploaded');
    throw new ApiError(why, res.status);
  }
  return { path: body.path, size };
}

export async function pickImage(): Promise<PickedImage | null> {
  const source = await imageSource();
  if (source === 'desktop') return pickDesktop();
  if (source === 'upload') return pickUpload();
  throw new Error(noSourceReason());
}
