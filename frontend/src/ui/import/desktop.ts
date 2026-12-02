import { api } from '../../shell/api';
import { inTauri } from '../../shell/dom';
import { t } from '../../i18n';
import { isModel, MODEL_EXTS } from './formats';

export type NativeDrop =
  | { type: 'enter'; paths: string[] }
  | { type: 'over'; x: number; y: number }
  | { type: 'drop'; paths: string[]; x: number; y: number }
  | { type: 'leave' };

export const desktop = (): boolean => inTauri();

export async function pickPaths(): Promise<string[] | null> {
  if (!desktop()) return null;
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const picked = await invoke<string | string[] | null>('plugin:dialog|open', {
      options: { multiple: true, directory: false, title: t('Import Model'), filters: [{ name: t('3D models'), extensions: [...MODEL_EXTS] }] },
    });
    if (picked === null) return [];
    return Array.isArray(picked) ? picked : [picked];
  } catch {
    return null;
  }
}

export async function expandPaths(paths: readonly string[]): Promise<string[]> {
  try {
    const out = await api.post<{ files?: Array<{ path?: unknown }> }>('/api/imports/scan', { paths });
    const found = (out.files ?? []).map((f) => f.path).filter((p): p is string => typeof p === 'string');
    if (found.length || !paths.some(isModel)) return found;
  } catch {
    return paths.filter(isModel);
  }
  return paths.filter(isModel);
}

export async function listenNativeDrop(fn: (e: NativeDrop) => void): Promise<() => void> {
  if (!desktop()) return () => undefined;
  try {
    const { getCurrentWebview } = await import('@tauri-apps/api/webview');
    const ratio = (): number => window.devicePixelRatio || 1;
    return await getCurrentWebview().onDragDropEvent((event) => {
      const p = event.payload;
      if (p.type === 'enter') fn({ type: 'enter', paths: p.paths });
      else if (p.type === 'over') fn({ type: 'over', x: p.position.x / ratio(), y: p.position.y / ratio() });
      else if (p.type === 'drop') fn({ type: 'drop', paths: p.paths, x: p.position.x / ratio(), y: p.position.y / ratio() });
      else fn({ type: 'leave' });
    });
  } catch {
    return () => undefined;
  }
}
