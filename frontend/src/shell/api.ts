export class ApiError extends Error {
  constructor(message: string, readonly status: number, readonly code = '') { super(message); }
}

export interface RequestOptions {
  signal?: AbortSignal;
  timeoutMs?: number;
}

export interface Health {
  ok: boolean;
  version?: string;
  engine?: string;
  [key: string]: unknown;
}

export interface CatalogueEntry {
  name: string;
  summary?: string;
  group?: string;
  args?: unknown;
  mutates?: boolean;
  [key: string]: unknown;
}

export interface EngineCatalogue {
  version?: string;
  commands: CatalogueEntry[];
  [key: string]: unknown;
}

type ErrorBody = { detail?: unknown; error?: unknown; message?: unknown; code?: unknown };

function messageOf(body: ErrorBody, fallback: string): string {
  for (const v of [body.detail, body.error, body.message]) {
    if (typeof v === 'string' && v) return v;
    if (v && typeof v === 'object' && typeof (v as { message?: unknown }).message === 'string') return (v as { message: string }).message;
  }
  return fallback;
}

function codeOf(body: ErrorBody): string {
  if (typeof body.code === 'string') return body.code;
  const e = body.error;
  if (e && typeof e === 'object' && typeof (e as { code?: unknown }).code === 'string') return (e as { code: string }).code;
  return '';
}

function withTimeout(opts: RequestOptions): { signal: AbortSignal | undefined; done: () => void } {
  if (!opts.timeoutMs) return { signal: opts.signal, done: () => undefined };
  const ctl = new AbortController();
  const timer = window.setTimeout(() => ctl.abort(new DOMException('timeout', 'TimeoutError')), opts.timeoutMs);
  const relay = (): void => ctl.abort(opts.signal?.reason);
  opts.signal?.addEventListener('abort', relay, { once: true });
  return { signal: ctl.signal, done: () => { window.clearTimeout(timer); opts.signal?.removeEventListener('abort', relay); } };
}

async function request<T>(method: 'GET' | 'POST' | 'PUT' | 'DELETE', path: string, body: unknown, opts: RequestOptions = {}): Promise<T> {
  const { signal, done } = withTimeout(opts);
  let res: Response;
  try {
    const init: RequestInit = { method };
    if (signal) init.signal = signal;
    if (body !== undefined) { init.headers = { 'content-type': 'application/json' }; init.body = JSON.stringify(body); }
    res = await fetch(api.url(path), init);
  } catch (err) {
    done();
    if (err instanceof DOMException && err.name === 'TimeoutError') throw new ApiError('The FormShot service did not answer in time', 0, 'timeout');
    if (err instanceof DOMException && err.name === 'AbortError') throw new ApiError('The request was cancelled', 0, 'aborted');
    throw new ApiError('The FormShot service is not reachable', 0, 'unreachable');
  }
  done();
  const text = await res.text();
  let parsed: unknown = undefined;
  if (text) { try { parsed = JSON.parse(text); } catch { parsed = text; } }
  if (!res.ok) {
    const b = (parsed && typeof parsed === 'object' ? parsed : {}) as ErrorBody;
    throw new ApiError(messageOf(b, `${path} failed (${res.status})`), res.status, codeOf(b));
  }
  return parsed as T;
}

export const api = {
  url(path: string): string { return path; },
  get<T = unknown>(path: string, opts?: RequestOptions): Promise<T> { return request<T>('GET', path, undefined, opts); },
  post<T = unknown>(path: string, body: unknown = {}, opts?: RequestOptions): Promise<T> { return request<T>('POST', path, body, opts); },
  put<T = unknown>(path: string, body: unknown = {}, opts?: RequestOptions): Promise<T> { return request<T>('PUT', path, body, opts); },
  del<T = unknown>(path: string, opts?: RequestOptions): Promise<T> { return request<T>('DELETE', path, undefined, opts); },
  async cmd<T = unknown>(id: string, params: Record<string, unknown> = {}, opts?: RequestOptions): Promise<T> {
    const body = await request<{ result?: T }>('POST', `/api/commands/${encodeURIComponent(id)}`, params, opts);
    return (body && typeof body === 'object' ? body.result : undefined) as T;
  },
  health(opts: RequestOptions = { timeoutMs: 4000 }): Promise<Health> { return request<Health>('GET', '/api/health', undefined, opts); },
  async catalogue(opts?: RequestOptions): Promise<EngineCatalogue> {
    const raw = await request<unknown>('GET', '/api/engine/catalogue', undefined, opts);
    if (Array.isArray(raw)) return { commands: raw as CatalogueEntry[] };
    const obj = (raw && typeof raw === 'object' ? raw : {}) as Partial<EngineCatalogue>;
    return { ...obj, commands: Array.isArray(obj.commands) ? obj.commands : [] };
  },
  dispatch<T = unknown>(name: string, args: Record<string, unknown> = {}, opts?: RequestOptions): Promise<T> {
    return request<T>('POST', '/api/engine/dispatch', { name, args }, opts);
  },
};

export type Api = typeof api;
