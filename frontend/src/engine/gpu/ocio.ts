import { api } from '../../shell/api';
import type { WasmSession } from './wasm';

const FILE_ROUTE = '/api/ocio/file';

interface OcioSession {
  ocio_wanted?(): string | undefined;
  ocio_config?(path: string, text: string): string;
  ocio_file?(path: string, file: string, bytes: Uint8Array): boolean;
}

export interface OcioReport {
  path: string;
  ready: boolean;
  files: number;
  missing: number;
  error: string;
}

function message(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

async function fetchFile(path: string): Promise<Uint8Array | null> {
  const res = await fetch(api.url(`${FILE_ROUTE}?path=${encodeURIComponent(path)}`));
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`${FILE_ROUTE} answered ${res.status} for ${path}`);
  return new Uint8Array(await res.arrayBuffer());
}

export class OcioFeed {
  report: OcioReport | null = null;
  private readonly tried = new Set<string>();

  constructor(private readonly session: OcioSession) {}

  async load(): Promise<boolean> {
    const s = this.session;
    if (!s.ocio_wanted || !s.ocio_config || !s.ocio_file) return false;
    const wanted = s.ocio_wanted();
    if (!wanted || this.tried.has(wanted)) return false;
    this.tried.add(wanted);
    const report: OcioReport = { path: wanted, ready: false, files: 0, missing: 0, error: '' };
    this.report = report;
    try {
      const text = await fetchFile(wanted);
      if (!text) { report.error = 'not served'; return false; }
      const info = JSON.parse(s.ocio_config(wanted, new TextDecoder().decode(text))) as { files?: unknown; ready?: unknown };
      report.ready = info.ready === true;
      const files = Array.isArray(info.files) ? info.files.filter((f): f is string => typeof f === 'string') : [];
      for (const file of files) {
        const bytes = await fetchFile(file);
        if (!bytes) { report.missing++; continue; }
        report.ready = s.ocio_file(wanted, file, bytes);
        report.files++;
      }
      return true;
    } catch (err) {
      report.error = message(err);
      console.warn(`WebGPU viewport OpenColorIO config ${wanted}: ${report.error}`);
      return false;
    }
  }
}

const feeds = new WeakMap<WasmSession, OcioFeed>();

export function ocioFeed(session: WasmSession): OcioFeed {
  let feed = feeds.get(session);
  if (!feed) { feed = new OcioFeed(session as unknown as OcioSession); feeds.set(session, feed); }
  return feed;
}
