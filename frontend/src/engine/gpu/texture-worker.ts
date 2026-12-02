interface DecoderModule {
  initSync(input: { module: WebAssembly.Module }): unknown;
  decode_texture(bytes: Uint8Array, path: string, colourSpace: string, mipmaps: boolean): Uint8Array;
}

export interface DecodeJob { type: 'decode'; id: number; path: string; colourSpace: string; mipmaps: boolean; bytes: ArrayBuffer }
export type WorkerRequest = { type: 'init'; module: WebAssembly.Module } | DecodeJob;
export type WorkerReply =
  | { type: 'ready' }
  | { type: 'broken'; reason: string }
  | { type: 'done'; id: number; packed: ArrayBuffer; ms: number }
  | { type: 'failed'; id: number; reason: string };

const found = import.meta.glob<DecoderModule>('../pkg/fsh_wasm.js', { eager: true });
const scope = self as unknown as { onmessage: ((e: MessageEvent<WorkerRequest>) => void) | null; postMessage(m: WorkerReply, transfer?: Transferable[]): void };
let decoder: DecoderModule | null = null;

function reason(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}

scope.onmessage = (e: MessageEvent<WorkerRequest>): void => {
  const msg = e.data;
  if (msg.type === 'init') {
    const mod = Object.values(found)[0];
    if (!mod) { scope.postMessage({ type: 'broken', reason: 'no package' }); return; }
    try {
      mod.initSync({ module: msg.module });
      decoder = mod;
      scope.postMessage({ type: 'ready' });
    } catch (err) {
      scope.postMessage({ type: 'broken', reason: reason(err) });
    }
    return;
  }
  if (!decoder) { scope.postMessage({ type: 'failed', id: msg.id, reason: 'the decoder is not ready' }); return; }
  const begun = performance.now();
  try {
    const out = decoder.decode_texture(new Uint8Array(msg.bytes), msg.path, msg.colourSpace, msg.mipmaps);
    const packed = out.byteOffset === 0 && out.byteLength === out.buffer.byteLength ? out.buffer as ArrayBuffer : out.slice().buffer as ArrayBuffer;
    scope.postMessage({ type: 'done', id: msg.id, packed, ms: performance.now() - begun }, [packed]);
  } catch (err) {
    scope.postMessage({ type: 'failed', id: msg.id, reason: reason(err) });
  }
};
