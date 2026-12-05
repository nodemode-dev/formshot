import { api } from '../../shell/api';
import { keyMessage, WINDOW_KEY_HEADER, windowKeyReady } from '../../shell/window-key';
import { t } from '../../i18n';
import { extOf, isModel, isSibling } from './formats';

export interface Uploaded { id: string; path: string; name: string; files: string[]; bytes: number }

export interface LocalFile { file: File; rel: string }

export interface BrowserJob { main: File; siblings: Array<{ file: File; name: string }> }

const ROUTE = '/api/imports';
const REFERS: readonly string[] = ['gltf', 'obj', 'usd', 'usda', 'usdc'];

const dirOf = (rel: string): string => { const i = rel.lastIndexOf('/'); return i > 0 ? rel.slice(0, i) : ''; };

export function groupFiles(items: readonly LocalFile[]): BrowserJob[] {
  const models = items.filter((x) => isModel(x.file.name));
  const extras = items.filter((x) => !isModel(x.file.name) && isSibling(x.file.name));
  return models.map((m) => {
    if (!REFERS.includes(extOf(m.file.name))) return { main: m.file, siblings: [] };
    const dir = dirOf(m.rel);
    const siblings = extras
      .filter((x) => !dir || x.rel.startsWith(`${dir}/`))
      .map((x) => ({ file: x.file, name: dir ? x.rel.slice(dir.length + 1) : x.rel }));
    return { main: m.file, siblings };
  });
}

async function entryFiles(entry: FileSystemEntry, out: LocalFile[], depth: number): Promise<void> {
  if (entry.isFile) {
    const file = await new Promise<File | null>((resolve) => (entry as FileSystemFileEntry).file(resolve, () => resolve(null)));
    if (file) out.push({ file, rel: entry.fullPath.replace(/^\/+/, '') });
    return;
  }
  if (!entry.isDirectory || depth <= 0) return;
  const reader = (entry as FileSystemDirectoryEntry).createReader();
  for (;;) {
    const batch = await new Promise<FileSystemEntry[]>((resolve) => reader.readEntries(resolve, () => resolve([])));
    if (!batch.length) break;
    for (const child of batch) if (!child.name.startsWith('.')) await entryFiles(child, out, depth - 1);
  }
}

export async function droppedFiles(data: DataTransfer): Promise<LocalFile[]> {
  const entries = Array.from(data.items ?? [])
    .map((item) => (item.kind === 'file' && typeof item.webkitGetAsEntry === 'function' ? item.webkitGetAsEntry() : null))
    .filter((e): e is FileSystemEntry => e !== null);
  if (!entries.length) return Array.from(data.files ?? []).map((file) => ({ file, rel: file.name }));
  const out: LocalFile[] = [];
  for (const e of entries) await entryFiles(e, out, 6);
  return out;
}

function windowKey(): string {
  try { return (JSON.parse(keyMessage()) as { key?: unknown }).key as string || ''; } catch { return ''; }
}

export class Sending {
  readonly done: Promise<Uploaded>;
  private readonly xhr = new XMLHttpRequest();
  private aborted = false;

  constructor(job: BrowserJob, onProgress: (fraction: number) => void) {
    this.done = this.send(job, onProgress);
  }

  abort(): void {
    this.aborted = true;
    this.xhr.abort();
  }

  private async send(job: BrowserJob, onProgress: (fraction: number) => void): Promise<Uploaded> {
    await windowKeyReady();
    if (this.aborted) throw new Error(t('The upload was cancelled'));
    const form = new FormData();
    form.append('main', job.main, job.main.name);
    for (const s of job.siblings) form.append('files', s.file, s.name);
    const xhr = this.xhr;
    return new Promise<Uploaded>((resolve, reject) => {
      xhr.open('POST', api.url(ROUTE));
      const key = windowKey();
      if (key) xhr.setRequestHeader(WINDOW_KEY_HEADER, key);
      xhr.responseType = 'text';
      xhr.upload.onprogress = (e) => { if (e.lengthComputable && e.total > 0) onProgress(e.loaded / e.total); };
      xhr.onabort = () => reject(new Error(t('The upload was cancelled')));
      xhr.onerror = () => reject(new Error(t('The FormShot service is not reachable')));
      xhr.onload = () => {
        let body: Record<string, unknown> = {};
        try { body = JSON.parse(xhr.responseText) as Record<string, unknown>; } catch { body = {}; }
        if (xhr.status >= 200 && xhr.status < 300 && typeof body.path === 'string' && typeof body.id === 'string') {
          resolve(body as unknown as Uploaded);
          return;
        }
        const detail = typeof body.detail === 'string' ? body.detail : t('The upload failed ({status})', { status: xhr.status });
        reject(new Error(detail));
      };
      xhr.send(form);
    });
  }
}

export function removeUpload(id: string): void {
  void api.del(`${ROUTE}/${encodeURIComponent(id)}`).catch(() => undefined);
}
