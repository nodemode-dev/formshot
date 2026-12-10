const HEADER = 'X-Formshot-Window-Key';
const STORE = 'formshot-window-key';
const CLAIM_STORE = 'formshot-window-claim';
const inPage = typeof window !== 'undefined' && typeof window.fetch === 'function';
const plain: typeof fetch = inPage ? window.fetch.bind(window) : (...args: Parameters<typeof fetch>) => fetch(...args);

let key = '';
let signing: Uint8Array | null = null;

function remembered(): string {
  try { return sessionStorage.getItem(STORE) ?? ''; } catch { return ''; }
}

function remember(value: string): void {
  try { sessionStorage.setItem(STORE, value); } catch { return; }
}

async function keyWorks(value: string): Promise<boolean> {
  try { return (await plain('/api/commands/prefs.get', { method: 'POST', headers: { [HEADER]: value, 'content-type': 'application/json' }, body: '{}' })).ok; } catch { return false; }
}

function claimCode(): string {
  const found = /(?:^#|&)claim=([A-Za-z0-9_-]{16,})/.exec(location.hash);
  if (found) {
    try { sessionStorage.setItem(CLAIM_STORE, found[1]); } catch { void 0; }
    const rest = location.hash.replace(/(?:^#|&)claim=[A-Za-z0-9_-]+/, '').replace(/^&/, '');
    history.replaceState(history.state, '', location.pathname + location.search + (rest ? `#${rest}` : ''));
    return found[1];
  }
  try { return sessionStorage.getItem(CLAIM_STORE) ?? ''; } catch { return ''; }
}

async function load(): Promise<void> {
  const holder = window as unknown as { __FORMSHOT_WINDOW_KEY?: unknown };
  const given = holder.__FORMSHOT_WINDOW_KEY;
  delete holder.__FORMSHOT_WINDOW_KEY;
  if (typeof given === 'string' && given) { key = given; return; }
  const kept = remembered();
  if (kept && await keyWorks(kept)) { key = kept; return; }
  const code = claimCode();
  if (!code) { key = ''; return; }
  try {
    const res = await plain('/api/window/key', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ code }) });
    const body = res.ok ? await res.json() as { key?: unknown } : {};
    if (typeof body.key === 'string' && body.key) { key = body.key; remember(key); return; }
  } catch { key = ''; }
  key = '';
}

async function loadSigningKey(): Promise<void> {
  if (!key) return;
  try {
    const res = await plain('/api/window/signing-key', { method: 'POST', headers: { [HEADER]: key } });
    const body = res.ok ? await res.json() as { key?: unknown } : {};
    if (typeof body.key !== 'string' || !body.key) return;
    const raw = atob(body.key.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat((4 - (body.key.length % 4)) % 4));
    signing = Uint8Array.from(raw, (c) => c.charCodeAt(0));
  } catch { signing = null; }
}

const ready: Promise<void> = inPage ? load().then(loadSigningKey) : Promise.resolve();

function ours(input: RequestInfo | URL): boolean {
  const url = typeof input === 'string' ? input : input instanceof URL ? input.href : input.url;
  try { return new URL(url, location.href).origin === location.origin; } catch { return false; }
}

if (inPage) {
  window.fetch = async (input: RequestInfo | URL, init?: RequestInit): Promise<Response> => {
    if (!ours(input)) return plain(input, init);
    await ready;
    if (!key) return plain(input, init);
    const headers = new Headers(init?.headers ?? (input instanceof Request ? input.headers : undefined));
    headers.set(HEADER, key);
    return plain(input, { ...init, headers });
  };
}

export const WINDOW_KEY_HEADER = HEADER;

export const windowKey = (): string => key;

export const signingKey = (): Uint8Array | null => signing;

export const windowKeyReady = (): Promise<void> => ready;

export const keyMessage = (): string => JSON.stringify({ type: 'key', key });

export async function streamTicket(): Promise<string> {
  await ready;
  try {
    const res = await window.fetch('/api/window/ticket', { method: 'POST' });
    const body = res.ok ? await res.json() as { ticket?: unknown } : {};
    return typeof body.ticket === 'string' ? body.ticket : '';
  } catch { return ''; }
}
