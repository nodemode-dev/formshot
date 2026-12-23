export const DOCK_STORE = 'formshot.agentDock';

function kept(): Record<string, unknown> {
  try {
    const v: unknown = JSON.parse(localStorage.getItem(DOCK_STORE) ?? 'null');
    return v && typeof v === 'object' ? v as Record<string, unknown> : {};
  } catch { return {}; }
}

export function setDockTourSeen(on: boolean): void {
  const { seen: _seen, ...rest } = kept();
  try { localStorage.setItem(DOCK_STORE, JSON.stringify(on ? { ...rest, seen: true } : rest)); } catch { return; }
}
