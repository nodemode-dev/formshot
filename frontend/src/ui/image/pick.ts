import { api } from '../../shell/api';
import { inTauri } from '../../shell/dom';
import { t } from '../../i18n';

const RECENT_KEY = 'formshot.image.ocioRecent';
const RECENT_MAX = 8;

export const canPick = (): boolean => inTauri();

export async function pickConfig(): Promise<string | null | undefined> {
  if (!inTauri()) return undefined;
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const picked = await invoke<string | string[] | null>('plugin:dialog|open', {
      options: { multiple: false, directory: false, title: t('Choose an OpenColorIO config'), filters: [{ name: t('OpenColorIO configs'), extensions: ['ocio'] }] },
    });
    if (picked === null) return null;
    return Array.isArray(picked) ? picked[0] ?? null : picked;
  } catch {
    return undefined;
  }
}

export function recentConfigs(): string[] {
  try {
    const raw = JSON.parse(localStorage.getItem(RECENT_KEY) ?? '[]') as unknown;
    return Array.isArray(raw) ? raw.filter((x): x is string => typeof x === 'string' && x !== '').slice(0, RECENT_MAX) : [];
  } catch {
    return [];
  }
}

export function rememberConfig(path: string): string[] {
  const list = [path, ...recentConfigs().filter((p) => p !== path)].slice(0, RECENT_MAX);
  try { localStorage.setItem(RECENT_KEY, JSON.stringify(list)); } catch { return list; }
  return list;
}

export interface ConfigFile { file: File; name: string }

export function chooseConfigFiles(folder: boolean): Promise<ConfigFile[]> {
  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    if (folder) { input.webkitdirectory = true; input.multiple = true; } else input.accept = '.zip,application/zip';
    input.addEventListener('change', () => {
      resolve(Array.from(input.files ?? []).map((file) => ({ file, name: file.webkitRelativePath || file.name })));
    }, { once: true });
    input.addEventListener('cancel', () => resolve([]), { once: true });
    input.click();
  });
}

export async function uploadConfig(files: readonly ConfigFile[]): Promise<{ path: string; name: string }> {
  const form = new FormData();
  for (const f of files) form.append('file', f.file, f.name);
  let res: Response;
  try {
    res = await fetch(api.url('/api/ocio'), { method: 'POST', body: form });
  } catch {
    throw new Error(t('The FormShot service is not reachable'));
  }
  const body = await res.json().catch(() => ({})) as { path?: unknown; name?: unknown; detail?: unknown };
  if (!res.ok || typeof body.path !== 'string') throw new Error(typeof body.detail === 'string' ? body.detail : t('Upload failed ({status})', { status: res.status }));
  return { path: body.path, name: typeof body.name === 'string' ? body.name : fileName(body.path) };
}

export function fileName(path: string): string {
  return path.split(/[\\/]/).pop() ?? path;
}
