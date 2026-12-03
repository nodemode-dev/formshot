import { api } from '../../shell/api';
import { inTauri } from '../../shell/dom';
import { t } from '../../i18n';

const ROUTE = '/api/textures';
const EXTS = ['png', 'jpg', 'jpeg', 'hdr', 'exr'];

let route: Promise<boolean> | null = null;

function hasRoute(): Promise<boolean> {
  if (!route) {
    route = fetch(api.url(ROUTE), { method: 'POST', body: new FormData(), cache: 'no-store' }).then((r) => r.status !== 404 && r.status !== 405).catch(() => false);
    route.then((ok) => { if (!ok) route = null; }).catch(() => undefined);
  }
  return route;
}

function chooseFile(): Promise<File | null> {
  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = EXTS.map((e) => `.${e}`).join(',');
    input.hidden = true;
    let done = false;
    const finish = (f: File | null): void => { if (done) return; done = true; input.remove(); resolve(f); };
    input.addEventListener('change', () => finish(input.files?.[0] ?? null));
    input.addEventListener('cancel', () => finish(null));
    document.body.appendChild(input);
    input.click();
  });
}

async function upload(file: File): Promise<string> {
  const form = new FormData();
  form.append('file', file, file.name);
  const res = await fetch(api.url(ROUTE), { method: 'POST', body: form });
  const body = await res.json().catch(() => ({})) as { path?: unknown; detail?: unknown };
  if (!res.ok || typeof body.path !== 'string') throw new Error(typeof body.detail === 'string' ? body.detail : t('The image could not be stored ({status})', { status: res.status }));
  return body.path;
}

async function desktopPath(): Promise<string | null> {
  const { invoke } = await import('@tauri-apps/api/core');
  const picked = await invoke<string | string[] | null>('plugin:dialog|open', {
    options: { multiple: false, directory: false, title: t('Add image'), filters: [{ name: t('Images'), extensions: EXTS }] },
  });
  return Array.isArray(picked) ? picked[0] ?? null : picked;
}

export async function pickImage(): Promise<string | null> {
  if (await hasRoute()) {
    const file = await chooseFile();
    return file ? upload(file) : null;
  }
  if (inTauri()) return desktopPath();
  throw new Error(t('Adding images needs the desktop app or a service that stores uploads.'));
}
