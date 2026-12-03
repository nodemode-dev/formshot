import { api } from '../../shell/api';
import { body, obj, parseRigs, type RigInfo } from './model';

const ROUTE = '/api/engine/snapshot';
const COMMAND = 'file.snapshot';
const ENTRY = 'scene.json';
const LOCAL = 0x04034b50;
const CENTRAL = 0x02014b50;
const END = 0x06054b50;

class Bytes {
  parts: Uint8Array[] = [];
  length = 0;
  push(b: Uint8Array): void { this.parts.push(b); this.length += b.byteLength; }
  flat(): Uint8Array {
    if (this.parts.length === 1) return this.parts[0];
    const out = new Uint8Array(this.length);
    let at = 0;
    for (const p of this.parts) { out.set(p, at); at += p.byteLength; }
    this.parts = [out];
    return out;
  }
}

async function inflate(data: Uint8Array, method: number): Promise<Uint8Array | null> {
  if (method === 0) return data;
  if (method !== 8 || typeof DecompressionStream !== 'function') return null;
  const stream = new Blob([data as BlobPart]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
  return new Uint8Array(await new Response(stream).arrayBuffer());
}

type Found = { method: number; data: Uint8Array } | 'missing' | 'more' | 'unsized';

function scanLocal(b: Uint8Array): Found {
  const v = new DataView(b.buffer, b.byteOffset, b.byteLength);
  let at = 0;
  for (;;) {
    if (at + 30 > b.byteLength) return 'more';
    if (v.getUint32(at, true) !== LOCAL) return 'missing';
    const flags = v.getUint16(at + 6, true);
    const method = v.getUint16(at + 8, true);
    const size = v.getUint32(at + 18, true);
    const nameLen = v.getUint16(at + 26, true);
    const extraLen = v.getUint16(at + 28, true);
    if (at + 30 + nameLen > b.byteLength) return 'more';
    if (flags & 8) return 'unsized';
    const name = new TextDecoder().decode(b.subarray(at + 30, at + 30 + nameLen));
    const start = at + 30 + nameLen + extraLen;
    if (name === ENTRY) return start + size <= b.byteLength ? { method, data: b.subarray(start, start + size) } : 'more';
    at = start + size;
  }
}

function scanCentral(b: Uint8Array): { method: number; data: Uint8Array } | null {
  const v = new DataView(b.buffer, b.byteOffset, b.byteLength);
  let end = -1;
  for (let i = b.byteLength - 22; i >= Math.max(0, b.byteLength - 65557); i--) if (v.getUint32(i, true) === END) { end = i; break; }
  if (end < 0) return null;
  const count = v.getUint16(end + 10, true);
  let at = v.getUint32(end + 16, true);
  for (let n = 0; n < count && at + 46 <= b.byteLength; n++) {
    if (v.getUint32(at, true) !== CENTRAL) return null;
    const method = v.getUint16(at + 10, true);
    const size = v.getUint32(at + 20, true);
    const nameLen = v.getUint16(at + 28, true);
    const extraLen = v.getUint16(at + 30, true);
    const commentLen = v.getUint16(at + 32, true);
    const local = v.getUint32(at + 42, true);
    const name = new TextDecoder().decode(b.subarray(at + 46, at + 46 + nameLen));
    if (name === ENTRY) {
      const ln = v.getUint16(local + 26, true);
      const le = v.getUint16(local + 28, true);
      const start = local + 30 + ln + le;
      return { method, data: b.subarray(start, start + size) };
    }
    at += 46 + nameLen + extraLen + commentLen;
  }
  return null;
}

async function fromRoute(): Promise<{ method: number; data: Uint8Array } | null | 'absent'> {
  const res = await fetch(api.url(ROUTE), { cache: 'no-store' });
  if (res.status === 404 || res.status === 405) return 'absent';
  if (!res.ok || !res.body) throw new Error(`${ROUTE} failed (${res.status})`);
  const reader = res.body.getReader();
  const got = new Bytes();
  let unsized = false;
  for (;;) {
    const { done, value } = await reader.read();
    if (value) got.push(value);
    if (!unsized) {
      const found = scanLocal(got.flat());
      if (typeof found === 'object') { void reader.cancel().catch(() => undefined); return found; }
      if (found === 'missing') { void reader.cancel().catch(() => undefined); return null; }
      if (found === 'unsized') unsized = true;
    }
    if (done) break;
  }
  return scanCentral(got.flat());
}

function decode64(s: string): Uint8Array {
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

export async function readRigs(): Promise<RigInfo[]> {
  let entry = await fromRoute();
  if (entry === 'absent') {
    const o = body(await api.dispatch(COMMAND, {}, { timeoutMs: 60000 }));
    const bytes = typeof o.fshot_b64 === 'string' ? decode64(o.fshot_b64) : new Uint8Array(0);
    const local = scanLocal(bytes);
    entry = typeof local === 'object' ? local : scanCentral(bytes);
  }
  if (!entry) return [];
  const raw = await inflate(entry.data, entry.method);
  if (!raw) return [];
  const scene = obj(JSON.parse(new TextDecoder().decode(raw)));
  return parseRigs(scene?.animation);
}
