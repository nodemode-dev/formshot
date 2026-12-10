import { api } from '../../shell/api';
import { inTauri } from '../../shell/dom';
import { streamTicket } from '../../shell/window-key';
import { registry } from '../../shell/registry';
import { t } from '../../i18n';
import { signedUrl } from '../../shell/signed-url';

export interface Place { path: string; folder: string; exportId: string; rel: string }

export interface PlaceRequest { title: string; name: string; exts: readonly string[]; filter: string }

const FOLDER_KEY = 'formshot.exchange.folder';

export const desktop = (): boolean => inTauri();

export function safeName(raw: string, fallback: string): string {
  const s = raw.replace(/[\\/:*?"<>|\u0000-\u001f]+/g, '_').replace(/^[.\s]+/, '').trim().slice(0, 120).trim();
  return s || fallback;
}

const sep = (p: string): string => (p.includes('\\') && !p.includes('/') ? '\\' : '/');
const join = (dir: string, name: string): string => dir + (dir.endsWith('/') || dir.endsWith('\\') ? '' : sep(dir)) + name;
export const dirOf = (p: string): string => { const i = Math.max(p.lastIndexOf('/'), p.lastIndexOf('\\')); return i > 0 ? p.slice(0, i) : p; };
export const baseOf = (p: string): string => p.split(/[\\/]/).pop() ?? p;

function lastFolder(): string { try { return localStorage.getItem(FOLDER_KEY) ?? ''; } catch { return ''; } }
function rememberFolder(dir: string): void { try { localStorage.setItem(FOLDER_KEY, dir); } catch { return; } }

async function savePanel(req: PlaceRequest, file: string): Promise<string | null | undefined> {
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const dir = lastFolder();
    const options: Record<string, unknown> = { title: t(req.title), defaultPath: dir ? join(dir, file) : file };
    if (req.exts.length) options.filters = [{ name: t(req.filter), extensions: [...req.exts] }];
    const picked = await invoke<string | null>('plugin:dialog|save', { options });
    return picked ?? null;
  } catch {
    return undefined;
  }
}

async function serviceFolder(file: string): Promise<Place> {
  const made = await api.post<{ id?: unknown; folder?: unknown }>('/api/exchange/exports', {});
  const id = typeof made?.id === 'string' ? made.id : '';
  const folder = typeof made?.folder === 'string' ? made.folder : '';
  if (!id || !folder) throw new Error(t('The FormShot service gave no export folder'));
  return { path: join(folder, file), folder, exportId: id, rel: file };
}

export async function choosePlace(req: PlaceRequest): Promise<Place | null> {
  const ext = req.exts[0] ?? '';
  const file = ext ? `${req.name}.${ext}` : req.name;
  if (desktop()) {
    const picked = await savePanel(req, file);
    if (picked === null) return null;
    if (typeof picked === 'string') {
      const lower = picked.toLowerCase();
      const path = ext && !req.exts.some((x) => lower.endsWith(`.${x}`)) ? `${picked}.${ext}` : picked;
      const folder = dirOf(path);
      rememberFolder(folder);
      return { path, folder: ext ? folder : path, exportId: '', rel: '' };
    }
  }
  return serviceFolder(file);
}

export function discard(place: Place | null): void {
  if (place?.exportId) void api.del(`/api/exchange/exports/${encodeURIComponent(place.exportId)}`).catch(() => undefined);
}

export async function download(place: Place, opts: { zip: boolean; whole?: boolean; name?: string }): Promise<void> {
  const ticket = await streamTicket();
  const qs = new URLSearchParams({ path: opts.whole ? '' : place.rel, ticket });
  if (opts.zip) qs.set('zip', 'true');
  if (opts.name) qs.set('name', opts.name);
  const a = document.createElement('a');
  a.href = signedUrl(api.url(`/api/exchange/exports/${encodeURIComponent(place.exportId)}/download?${qs.toString()}`));
  a.download = opts.zip ? `${opts.name || place.rel || 'export'}.zip` : place.rel;
  a.hidden = true;
  document.body.appendChild(a);
  a.click();
  a.remove();
}

export async function showFolder(folder: string): Promise<void> {
  await api.post('/api/output/open', { folder }, { timeoutMs: 15000 });
}

export async function documentTitle(): Promise<{ open: boolean; title: string }> {
  try {
    const out = await registry.callCommand('workspace.state');
    const s = out.result && typeof out.result === 'object' ? out.result as Record<string, unknown> : {};
    return { open: s.hasDocument === true, title: typeof s.title === 'string' ? s.title : '' };
  } catch {
    return { open: false, title: '' };
  }
}
