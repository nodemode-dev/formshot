const KEY = 'formshot.import.recent';
const MAX = 8;

export interface RecentImport { name: string; path: string; at: number }

export function recentImports(): RecentImport[] {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) ?? '[]') as unknown;
    if (!Array.isArray(raw)) return [];
    return raw.filter((r): r is RecentImport => !!r && typeof r === 'object' && typeof (r as RecentImport).path === 'string' && typeof (r as RecentImport).name === 'string').slice(0, MAX);
  } catch {
    return [];
  }
}

function store(list: RecentImport[]): void {
  try { localStorage.setItem(KEY, JSON.stringify(list.slice(0, MAX))); } catch { return; }
}

export function rememberImport(name: string, path: string): void {
  if (!path) return;
  store([{ name, path, at: Date.now() }, ...recentImports().filter((r) => r.path !== path)]);
}

export function forgetImports(): void { store([]); }
