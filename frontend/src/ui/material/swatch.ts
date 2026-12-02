import type { Workspace } from '../context';
import { acescgToLinearSrgb, isObj, keyArg, rgbOf, type MaterialDoc, type Rgb } from './model';
import { CMD, type MaterialStore } from './store';

export const SWATCH_PX = 56;
const PREVIEW_SIZE = 64;
const PARALLEL = 2;
const CACHE_LIMIT = 256;
const DELAY_MS = 160;

interface Look { albedo: Rgb; roughness: number; metalness: number; opacity: number; map: Uint8ClampedArray | null; mapSize: number }

const decode = (x: number): number => x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
const encode = (x: number): number => x <= 0.0031308 ? 12.92 * x : 1.055 * Math.pow(x, 1 / 2.4) - 0.055;
const num = (v: unknown, d: number): number => typeof v === 'number' && Number.isFinite(v) ? v : d;

function shade(look: Look, size: number): ImageData {
  const img = new ImageData(size, size);
  const px = img.data;
  const L = [-0.45, 0.62, 0.64];
  const H = [L[0], L[1], L[2] + 1];
  const hl = Math.hypot(H[0], H[1], H[2]);
  const r = Math.min(1, Math.max(0.02, look.roughness));
  const exponent = 2 / (r * r * r * r + 1e-3);
  const specScale = Math.min(6, (exponent + 2) / 8);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const u = ((x + 0.5) / size) * 2 - 1;
      const v = 1 - ((y + 0.5) / size) * 2;
      const d2 = u * u + v * v;
      const i = (y * size + x) * 4;
      if (d2 > 1) { px[i + 3] = 0; continue; }
      const z = Math.sqrt(1 - d2);
      let a: Rgb = look.albedo;
      if (look.map) {
        const mx = Math.min(look.mapSize - 1, Math.floor(((u + 1) / 2) * look.mapSize));
        const my = Math.min(look.mapSize - 1, Math.floor(((1 - v) / 2) * look.mapSize));
        const j = (my * look.mapSize + mx) * 4;
        a = [decode(look.map[j] / 255), decode(look.map[j + 1] / 255), decode(look.map[j + 2] / 255)];
      }
      const ndl = Math.max(0, u * L[0] + v * L[1] + z * L[2]);
      const ndh = Math.max(0, (u * H[0] + v * H[1] + z * H[2]) / hl);
      const fres = Math.pow(1 - z, 5);
      const spec = Math.pow(ndh, exponent) * specScale * ndl;
      const out = [0, 0, 0];
      for (let c = 0; c < 3; c++) {
        const f0 = look.metalness * a[c] + (1 - look.metalness) * 0.04;
        const f = f0 + (1 - f0) * fres * (1 - r) * 0.6;
        const diffuse = a[c] * (1 - look.metalness) * (0.12 + 0.88 * ndl);
        const env = f * (0.35 + 0.25 * v);
        out[c] = diffuse + spec * f + env;
      }
      px[i] = Math.round(Math.min(1, encode(Math.max(0, out[0]))) * 255);
      px[i + 1] = Math.round(Math.min(1, encode(Math.max(0, out[1]))) * 255);
      px[i + 2] = Math.round(Math.min(1, encode(Math.max(0, out[2]))) * 255);
      const edge = Math.min(1, (1 - Math.sqrt(d2)) * size * 0.5);
      px[i + 3] = Math.round(255 * edge * (0.35 + 0.65 * Math.min(1, Math.max(0, look.opacity))));
    }
  }
  return img;
}

function localLook(d: MaterialDoc): Look | null {
  if (d.graph || Object.keys(d.slots).length) return null;
  const base = rgbOf(d.params.base_color) ?? [0.8, 0.8, 0.8];
  return {
    albedo: acescgToLinearSrgb(base).map((x) => Math.max(0, x)) as Rgb,
    roughness: num(d.params.specular_roughness, 0.3),
    metalness: num(d.params.base_metalness, 0),
    opacity: num(d.params.geometry_opacity, 1) * (1 - 0.6 * num(d.params.transmission_weight, 0)),
    map: null,
    mapSize: 0,
  };
}

async function pixelsOf(b64: string): Promise<{ data: Uint8ClampedArray; size: number } | null> {
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  const bmp = await createImageBitmap(new Blob([bytes], { type: 'image/png' }));
  const c = document.createElement('canvas');
  c.width = bmp.width;
  c.height = bmp.height;
  const g = c.getContext('2d');
  if (!g) return null;
  g.drawImage(bmp, 0, 0);
  bmp.close();
  return { data: g.getImageData(0, 0, c.width, c.height).data, size: c.width };
}

export class Swatches {
  private readonly cache = new Map<string, ImageData>();
  private readonly wanted = new Map<HTMLCanvasElement, string>();
  private readonly queue = new Map<string, string>();
  private running = 0;
  private timer: number | undefined;

  constructor(private readonly ws: Workspace, private readonly store: MaterialStore) {}

  paint(canvas: HTMLCanvasElement, key: string): void {
    const sig = this.store.sig(key);
    const id = `${key}|${sig}`;
    if (this.wanted.get(canvas) === id && canvas.dataset.drawn === id) return;
    this.wanted.set(canvas, id);
    const hit = this.cache.get(id);
    if (hit) { this.draw(canvas, hit, id); return; }
    const d = this.store.doc(key);
    const look = d ? localLook(d) : null;
    if (look) {
      const img = shade(look, SWATCH_PX);
      this.remember(id, img);
      this.draw(canvas, img, id);
      return;
    }
    this.queue.set(key, id);
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => this.pump(), DELAY_MS);
  }

  private draw(canvas: HTMLCanvasElement, img: ImageData, id: string): void {
    const g = canvas.getContext('2d');
    if (!g) return;
    g.putImageData(img, 0, 0);
    canvas.dataset.drawn = id;
  }

  private remember(id: string, img: ImageData): void {
    this.cache.set(id, img);
    if (this.cache.size > CACHE_LIMIT) {
      const first = this.cache.keys().next().value;
      if (first !== undefined) this.cache.delete(first);
    }
  }

  private pump(): void {
    while (this.running < PARALLEL && this.queue.size) {
      const [key, id] = this.queue.entries().next().value as [string, string];
      this.queue.delete(key);
      this.running++;
      void this.fetch(key, id).finally(() => { this.running--; this.pump(); });
    }
  }

  private async fetch(key: string, id: string): Promise<void> {
    const { client } = this.ws;
    let look: Look | null = null;
    if (client.state === 'ready' && client.has(CMD.preview)) {
      try {
        const raw = await client.dispatch<Record<string, unknown>>(CMD.preview, { key: keyArg(key), size: PREVIEW_SIZE });
        const values = isObj(raw?.values) ? raw.values : {};
        const maps = isObj(raw?.maps) ? raw.maps : {};
        const base = rgbOf(values.base_color) ?? [0.8, 0.8, 0.8];
        let map: { data: Uint8ClampedArray; size: number } | null = null;
        if (raw?.constant !== true && typeof maps.base_color === 'string') map = await pixelsOf(maps.base_color);
        look = {
          albedo: base, roughness: num(values.roughness, 0.3), metalness: num(values.metalness, 0), opacity: num(values.opacity, 1),
          map: map?.data ?? null, mapSize: map?.size ?? 0,
        };
      } catch {
        look = null;
      }
    }
    if (!look) {
      const d = this.store.doc(key);
      const base = d ? rgbOf(d.params.base_color) : null;
      look = { albedo: base ? acescgToLinearSrgb(base) : [0.5, 0.5, 0.5], roughness: 0.5, metalness: 0, opacity: 1, map: null, mapSize: 0 };
    }
    const img = shade(look, SWATCH_PX);
    this.remember(id, img);
    for (const [canvas, want] of this.wanted) {
      if (!canvas.isConnected) { this.wanted.delete(canvas); continue; }
      if (want === id) this.draw(canvas, img, id);
    }
  }
}
