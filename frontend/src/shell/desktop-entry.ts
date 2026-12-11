import { inTauri } from './dom';
import type { ToastAction, ToastKind } from './toast';

export interface DesktopEntryStatus { outcome: string; appimage: boolean; enabled: boolean; path: string }

const ADDED = 'FormShot was added to your applications menu. You can remove it now or turn this off at any time in Preferences.';
let status: DesktopEntryStatus = { outcome: 'none', appimage: false, enabled: false, path: '' };
const listeners = new Set<() => void>();

async function call(cmd: string, args?: Record<string, unknown>): Promise<DesktopEntryStatus> {
  const core = await import('@tauri-apps/api/core');
  return core.invoke<DesktopEntryStatus>(cmd, args);
}

function keep(next: DesktopEntryStatus): void {
  status = next;
  for (const fn of listeners) fn();
}

export const desktopEntry = (): DesktopEntryStatus => status;

export function onDesktopEntry(fn: () => void): void {
  listeners.add(fn);
}

export async function setDesktopEntry(on: boolean): Promise<void> {
  keep(await call('desktop_entry_set', { on }));
}

export function startDesktopEntry(toast: (text: string, kind?: ToastKind, action?: ToastAction) => void): void {
  if (!inTauri()) return;
  void call('desktop_entry_status').then((found) => {
    keep(found);
    if (found.outcome !== 'added') return;
    toast(ADDED, 'info', { label: 'Remove', run: () => { void setDesktopEntry(false).catch((err: unknown) => toast(String(err), 'error')); } });
  }, () => undefined);
}
