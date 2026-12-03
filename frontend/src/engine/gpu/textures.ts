import { api } from '../../shell/api';
import type { WasmEngine, WasmSession } from './wasm';
import type { WorkerReply, WorkerRequest } from './texture-worker';

const TEXTURE_ROUTE = '/api/engine/texture';
const WORKER_IDLE_MS = 15000;
const WORKER_START_MS = 20000;

interface Listed {
  path: string;
  colour_space: string;
  mipmaps: boolean;
  embedded: boolean;
  state: 'ready' | 'failed' | 'pending';
  reason: string | null;
}

export interface TextureProblem { path: string; reason: string }

export interface TextureReport {
  count: number;
  ready: number;
  pending: number;
  failed: TextureProblem[];
  bytes: number;
  fetched: number;
  unchanged: number;
  decoded: number;
  decodeMs: number;
  worker: 'worker' | 'window' | 'none';
}

type Job = { resolve: (packed: ArrayBuffer) => void; reject: (reason: Error) => void };

function message(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

function nextTask(): Promise<void> {
  return new Promise((resolve) => { window.setTimeout(resolve, 0); });
}

class Decoder {
  private worker: Worker | null = null;
  private ready: Promise<boolean> | null = null;
  private readonly jobs = new Map<number, Job>();
  private nextId = 1;
  private idle: number | undefined;
  broken = false;

  constructor(private readonly engine: WasmEngine) {}

  private start(): Promise<boolean> {
    if (this.ready) return this.ready;
    const module = this.engine.compiled();
    if (!module || typeof Worker === 'undefined') { this.broken = true; return Promise.resolve(false); }
    this.ready = new Promise<boolean>((resolve) => {
      let worker: Worker;
      try {
        worker = new Worker(new URL('./texture-worker.ts', import.meta.url), { type: 'module' });
      } catch {
        this.broken = true;
        resolve(false);
        return;
      }
      this.worker = worker;
      const timer = window.setTimeout(() => { this.broken = true; this.close(); resolve(false); }, WORKER_START_MS);
      worker.onmessage = (e: MessageEvent<WorkerReply>): void => {
        const r = e.data;
        if (r.type === 'ready') { window.clearTimeout(timer); resolve(true); return; }
        if (r.type === 'broken') { window.clearTimeout(timer); this.broken = true; this.close(); resolve(false); return; }
        const job = this.jobs.get(r.id);
        if (!job) return;
        this.jobs.delete(r.id);
        if (r.type === 'done') job.resolve(r.packed);
        else job.reject(new Error(r.reason));
        this.rest();
      };
      worker.onerror = (): void => { window.clearTimeout(timer); this.broken = true; this.close(); resolve(false); };
      const init: WorkerRequest = { type: 'init', module };
      worker.postMessage(init);
    });
    return this.ready;
  }

  private rest(): void {
    window.clearTimeout(this.idle);
    if (this.jobs.size === 0) this.idle = window.setTimeout(() => this.close(), WORKER_IDLE_MS);
  }

  async decode(path: string, colourSpace: string, mipmaps: boolean, bytes: ArrayBuffer): Promise<ArrayBuffer | null> {
    if (this.broken || !(await this.start()) || !this.worker) return null;
    window.clearTimeout(this.idle);
    const id = this.nextId++;
    const worker = this.worker;
    return new Promise<ArrayBuffer>((resolve, reject) => {
      this.jobs.set(id, { resolve, reject });
      const job: WorkerRequest = { type: 'decode', id, path, colourSpace, mipmaps, bytes };
      worker.postMessage(job, [bytes]);
    });
  }

  close(): void {
    window.clearTimeout(this.idle);
    this.worker?.terminate();
    this.worker = null;
    this.ready = null;
    for (const job of this.jobs.values()) job.reject(new Error('the decoding worker stopped'));
    this.jobs.clear();
  }
}

export class TextureFeed {
  report: TextureReport = { count: 0, ready: 0, pending: 0, failed: [], bytes: 0, fetched: 0, unchanged: 0, decoded: 0, decodeMs: 0, worker: 'none' };
  private readonly tags = new Map<string, string>();
  private readonly decoder: Decoder;
  private closed = false;

  constructor(private readonly session: WasmSession, engine: WasmEngine) {
    this.decoder = new Decoder(engine);
  }

  private list(): Listed[] {
    try {
      const o = JSON.parse(this.session.textures()) as { textures?: Listed[]; bytes?: number };
      this.report.bytes = typeof o.bytes === 'number' ? o.bytes : 0;
      return Array.isArray(o.textures) ? o.textures : [];
    } catch {
      return [];
    }
  }

  private summarise(list: Listed[]): void {
    const r = this.report;
    r.count = list.length;
    r.ready = list.filter((e) => e.state === 'ready').length;
    r.pending = list.filter((e) => e.state === 'pending').length;
    r.failed = list.filter((e) => e.state === 'failed').map((e) => ({ path: e.path, reason: e.reason ?? '' }));
  }

  private async file(path: string, settled: boolean): Promise<{ bytes: ArrayBuffer; fresh: boolean } | 'unchanged'> {
    const headers: Record<string, string> = {};
    const tag = this.tags.get(path);
    if (tag && settled) headers['If-None-Match'] = tag;
    const res = await fetch(`${api.url(TEXTURE_ROUTE)}?path=${encodeURIComponent(path)}`, { headers, cache: 'no-store' });
    if (res.status === 304) { this.report.unchanged++; return 'unchanged'; }
    if (!res.ok) {
      let detail = '';
      try { const b = await res.json() as { detail?: unknown }; detail = typeof b.detail === 'string' ? b.detail : ''; } catch { detail = ''; }
      this.tags.delete(path);
      throw new Error(detail || `HTTP ${res.status}`);
    }
    const bytes = await res.arrayBuffer();
    const etag = res.headers.get('ETag');
    if (etag) this.tags.set(path, etag);
    else this.tags.delete(path);
    this.report.fetched++;
    return { bytes, fresh: !etag || etag !== tag };
  }

  private async decodeOne(e: Listed, bytes: ArrayBuffer): Promise<boolean> {
    const begun = performance.now();
    const was = e.state === 'ready';
    let packed: ArrayBuffer | null = null;
    try {
      packed = await this.decoder.decode(e.path, e.colour_space, e.mipmaps, bytes);
    } catch (err) {
      if (this.closed) return false;
      this.session.fail_texture(e.path, e.colour_space, e.mipmaps, message(err));
      return was;
    }
    if (this.closed) return false;
    let put = true;
    if (packed) {
      this.report.worker = 'worker';
      try {
        this.session.put_texture(e.path, e.colour_space, e.mipmaps, new Uint8Array(packed));
      } catch (err) {
        this.session.fail_texture(e.path, e.colour_space, e.mipmaps, message(err));
        put = false;
      }
    } else {
      this.report.worker = 'window';
      await nextTask();
      if (this.closed) return false;
      put = this.session.decode_texture(e.path, e.colour_space, e.mipmaps, new Uint8Array(bytes)) == null;
    }
    this.report.decoded++;
    this.report.decodeMs += performance.now() - begun;
    return put || was;
  }

  async load(): Promise<boolean> {
    const list = this.list();
    let changed = false;
    const byPath = new Map<string, Listed[]>();
    for (const e of list) byPath.set(e.path, [...(byPath.get(e.path) ?? []), e]);
    for (const path of [...this.tags.keys()]) if (!byPath.has(path)) this.tags.delete(path);
    for (const [path, entries] of byPath) {
      if (this.closed) return changed;
      const todo = entries.filter((e) => e.state === 'pending');
      let bytes: ArrayBuffer | null = null;
      let targets = todo;
      const embedded = entries[0]?.embedded ?? false;
      if (embedded) {
        if (!todo.length) continue;
        try {
          const b = this.session.take_embedded(path);
          bytes = b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer;
        } catch (err) {
          for (const e of todo) this.session.fail_texture(e.path, e.colour_space, e.mipmaps, message(err));
          continue;
        }
      } else {
        try {
          const got = await this.file(path, todo.length === 0);
          if (got === 'unchanged') continue;
          bytes = got.bytes;
          if (got.fresh) targets = entries;
        } catch (err) {
          const reason = message(err);
          for (const e of entries) {
            if (e.state === 'failed' && e.reason === reason) continue;
            this.session.fail_texture(e.path, e.colour_space, e.mipmaps, reason);
            if (e.state === 'ready') changed = true;
          }
          continue;
        }
      }
      if (this.closed) return changed;
      for (let i = 0; i < targets.length; i++) {
        const copy = i === targets.length - 1 ? bytes : bytes.slice(0);
        if (await this.decodeOne(targets[i], copy)) changed = true;
        if (this.closed) return changed;
      }
    }
    this.summarise(this.list());
    return changed;
  }

  close(): void {
    this.closed = true;
    this.decoder.close();
  }
}
