import { output } from '../render/output';

export type SeqFormat = 'png' | 'jpeg' | 'tiff' | 'exr' | 'psd';
export type MovieFormat = 'mp4' | 'webm' | 'mov' | 'gif';
export type FrameMode = 'all' | 'range';

export interface MovieSettings {
  frames: FrameMode;
  first: number;
  last: number;
  step: number;
  format: SeqFormat;
  transparent: boolean;
  movie: boolean;
  movieFormat: MovieFormat;
  ownRate: boolean;
  fps: number;
  quality: number;
  keepFrames: boolean;
  camera: string;
  name: string;
  movieName: string;
  folder: string;
}

export const SEQ_FORMATS: ReadonlyArray<readonly [SeqFormat, string, string]> = [
  ['png', 'PNG', 'png'], ['jpeg', 'JPEG', 'jpg'], ['tiff', 'TIFF', 'tif'], ['exr', 'OpenEXR', 'exr'], ['psd', 'PSD', 'psd'],
];

export const MOVIE_FORMATS: ReadonlyArray<readonly [MovieFormat, string]> = [
  ['mp4', 'MP4'], ['webm', 'WebM'], ['mov', 'MOV (ProRes)'], ['gif', 'GIF'],
];

export const FRAME_TOKEN = '{frame}';
export const DEFAULT_FRAME_NAME = '{project}_{camera}_{frame}';

const KEY = 'formshot.movie.settings';

const DEFAULTS: MovieSettings = {
  frames: 'all', first: 1, last: 1, step: 1, format: 'png', transparent: false,
  movie: true, movieFormat: 'mp4', ownRate: true, fps: 30, quality: 80, keepFrames: false,
  camera: 'active', name: DEFAULT_FRAME_NAME, movieName: '', folder: '',
};

const int = (v: unknown, d: number, lo: number, hi: number): number => {
  const n = Math.round(Number(v));
  return Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : d;
};

function read(): MovieSettings {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) ?? 'null') as Partial<MovieSettings> | null;
    const v: MovieSettings = { ...DEFAULTS, ...(raw && typeof raw === 'object' ? raw : {}) };
    if (!SEQ_FORMATS.some(([f]) => f === v.format)) v.format = 'png';
    if (!MOVIE_FORMATS.some(([f]) => f === v.movieFormat)) v.movieFormat = 'mp4';
    if (v.frames !== 'range') v.frames = 'all';
    v.first = int(v.first, 1, 1, 1e6);
    v.last = int(v.last, v.first, 1, 1e6);
    v.step = int(v.step, 1, 1, 1e6);
    v.quality = int(v.quality, 80, 1, 100);
    v.fps = Math.min(240, Math.max(0.01, Number(v.fps) || 30));
    return v;
  } catch {
    return { ...DEFAULTS };
  }
}

export function movieFrames(format: SeqFormat): boolean { return format === 'png' || format === 'jpeg'; }

export function extensionOf(format: SeqFormat): string { return SEQ_FORMATS.find(([f]) => f === format)?.[2] ?? 'png'; }

export function frameOptions(format: SeqFormat): Record<string, unknown> {
  const o = output.value;
  switch (format) {
    case 'png': return { depth: o.pngDepth };
    case 'jpeg': return { quality: o.jpegQuality };
    case 'tiff': return o.tiffDepth === 32 ? { float: true, compression: o.tiffCompression } : { depth: o.tiffDepth, compression: o.tiffCompression };
    case 'exr': return { precision: o.exrPrecision, compression: o.exrCompression };
    case 'psd': return { depth: o.psdDepth };
  }
}

export interface Plan { first: number; last: number; step: number; count: number }

export function planOf(v: MovieSettings, total: number): Plan {
  const all = v.frames === 'all' || total < 1;
  const first = all ? 1 : Math.min(Math.max(1, v.first), Math.max(1, total));
  const last = all ? Math.max(1, total) : Math.min(Math.max(first, v.last), Math.max(1, total));
  const step = Math.max(1, v.step);
  return { first, last, step, count: Math.floor((last - first) / step) + 1 };
}

type Listener = () => void;

class MovieStore {
  value: MovieSettings = read();
  private readonly fns = new Set<Listener>();

  onChange(fn: Listener): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  set(patch: Partial<MovieSettings>): void {
    this.value = { ...this.value, ...patch };
    for (const fn of this.fns) fn();
    try { localStorage.setItem(KEY, JSON.stringify(this.value)); } catch { return; }
  }

  usesMovie(): boolean { return this.value.movie && movieFrames(this.value.format); }
}

export const movie = new MovieStore();
