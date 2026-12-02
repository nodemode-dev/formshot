import type { Vec3 } from '../types';

export const PREVIEW_COMMAND = 'material.preview_maps';
export const PREVIEW_SIZES = { smooth: 64, balanced: 128, sharp: 256 } as const;
export const PREVIEW_DEFAULT = 128;

export type MapName = 'base_color' | 'roughness' | 'metalness' | 'normal';
export const MAP_NAMES: readonly MapName[] = ['base_color', 'roughness', 'metalness', 'normal'];

export interface PreviewValues { base: Vec3; roughness: number; metalness: number; opacity: number }

export interface PreviewMaps {
  key: string;
  revision: number;
  size: number;
  constant: boolean;
  values: PreviewValues;
  images: Record<MapName, ImageBitmap> | null;
}

type Dispatch = (name: string, args: Record<string, unknown>) => Promise<unknown>;

const obj = (v: unknown): Record<string, unknown> | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : null);
const num = (v: unknown, d: number): number => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const clamp01 = (v: number): number => Math.min(1, Math.max(0, v));

function values(v: unknown): PreviewValues {
  const o = obj(v) ?? {};
  const c = Array.isArray(o.base_color) ? o.base_color : [];
  return {
    base: [clamp01(num(c[0], 0.8)), clamp01(num(c[1], 0.8)), clamp01(num(c[2], 0.8))],
    roughness: clamp01(num(o.roughness, 0.5)),
    metalness: clamp01(num(o.metalness, 0)),
    opacity: clamp01(num(o.opacity, 1)),
  };
}

async function decode(b64: unknown): Promise<ImageBitmap> {
  if (typeof b64 !== 'string' || !b64) throw new Error('The preview map is missing');
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return createImageBitmap(new Blob([bytes], { type: 'image/png' }), { premultiplyAlpha: 'none', colorSpaceConversion: 'none' });
}

export async function parsePreview(raw: unknown, key: string, revision: number): Promise<PreviewMaps> {
  const top = obj(raw);
  const o = obj(top?.result) ?? top ?? {};
  const constant = o.constant === true;
  const size = num(o.size, PREVIEW_DEFAULT);
  const maps = obj(o.maps);
  let images: PreviewMaps['images'] = null;
  if (!constant && maps) {
    const list = await Promise.all(MAP_NAMES.map((n) => decode(maps[n])));
    images = { base_color: list[0], roughness: list[1], metalness: list[2], normal: list[3] };
  }
  return { key, revision, size, constant, values: values(o.values), images };
}

export function closePreview(p: PreviewMaps): void {
  if (!p.images) return;
  for (const n of MAP_NAMES) p.images[n].close();
  p.images = null;
}

export class MaterialSource {
  private readonly inflight = new Map<string, Promise<PreviewMaps>>();
  private readonly failed = new Map<string, string>();

  constructor(private readonly dispatch: Dispatch, private readonly has: (name: string) => boolean) {}

  available(): boolean { return this.has(PREVIEW_COMMAND); }

  failure(key: string, revision: number, size: number): string | null { return this.failed.get(`${key}@${revision}x${size}`) ?? null; }

  maps(key: string, revision: number, size: number): Promise<PreviewMaps> {
    const id = `${key}@${revision}x${size}`;
    const running = this.inflight.get(id);
    if (running) return running;
    const job = this.dispatch(PREVIEW_COMMAND, { key, size })
      .then((raw) => parsePreview(raw, key, revision))
      .catch((err: unknown) => {
        this.failed.set(id, err instanceof Error ? err.message : String(err));
        throw err;
      })
      .finally(() => this.inflight.delete(id));
    this.inflight.set(id, job);
    return job;
  }

  forget(keep: ReadonlySet<string>): void {
    for (const id of [...this.failed.keys()]) if (!keep.has(id.slice(0, id.indexOf('@')))) this.failed.delete(id);
  }
}
