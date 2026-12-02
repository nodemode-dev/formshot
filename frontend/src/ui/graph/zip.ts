const EOCD = 0x06054b50;
const CENTRAL = 0x02014b50;
const LOCAL = 0x04034b50;

export function zipMembers(bytes: Uint8Array, want: (name: string) => boolean): Map<string, Uint8Array> {
  const out = new Map<string, Uint8Array>();
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let end = -1;
  for (let i = bytes.byteLength - 22; i >= Math.max(0, bytes.byteLength - 22 - 65535); i--) {
    if (dv.getUint32(i, true) === EOCD) { end = i; break; }
  }
  if (end < 0) throw new Error('not a project file');
  const total = dv.getUint16(end + 10, true);
  let at = dv.getUint32(end + 16, true);
  const decoder = new TextDecoder();
  for (let i = 0; i < total; i++) {
    if (at + 46 > bytes.byteLength || dv.getUint32(at, true) !== CENTRAL) throw new Error('damaged project file');
    const method = dv.getUint16(at + 10, true);
    const size = dv.getUint32(at + 20, true);
    const nlen = dv.getUint16(at + 28, true);
    const elen = dv.getUint16(at + 30, true);
    const clen = dv.getUint16(at + 32, true);
    const local = dv.getUint32(at + 42, true);
    const name = decoder.decode(bytes.subarray(at + 46, at + 46 + nlen));
    at += 46 + nlen + elen + clen;
    if (method !== 0 || !want(name)) continue;
    if (dv.getUint32(local, true) !== LOCAL) continue;
    const start = local + 30 + dv.getUint16(local + 26, true) + dv.getUint16(local + 28, true);
    out.set(name, bytes.subarray(start, start + size));
  }
  return out;
}

export function memberJson(members: Map<string, Uint8Array>, name: string): unknown {
  const b = members.get(name);
  if (!b) return null;
  try { return JSON.parse(new TextDecoder().decode(b)) as unknown; } catch { return null; }
}
