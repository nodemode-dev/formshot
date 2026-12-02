import type { Rgb } from './model';

const TO_SRGB: readonly number[] = [1.70505, -0.62179, -0.08326, -0.13026, 1.1408, -0.01055, -0.024, -0.12897, 1.15297];
const TO_ACESCG: readonly number[] = [0.6131, 0.33952, 0.04738, 0.07019, 0.91636, 0.01345, 0.02062, 0.10958, 0.8698];

function mul(m: readonly number[], c: Rgb): Rgb {
  return [m[0] * c[0] + m[1] * c[1] + m[2] * c[2], m[3] * c[0] + m[4] * c[1] + m[5] * c[2], m[6] * c[0] + m[7] * c[1] + m[8] * c[2]];
}

const encode = (v: number): number => (v <= 0.0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - 0.055);
const decode = (v: number): number => (v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4));
const clamp01 = (v: number): number => (Number.isFinite(v) ? Math.min(1, Math.max(0, v)) : 0);

export function displayRgb(acescg: Rgb): Rgb {
  return mul(TO_SRGB, acescg).map((v) => clamp01(encode(clamp01(v)))) as Rgb;
}

export function hexOf(acescg: Rgb): string {
  return '#' + displayRgb(acescg).map((v) => Math.round(v * 255).toString(16).padStart(2, '0')).join('');
}

export function cssOf(acescg: Rgb): string {
  const [r, g, b] = displayRgb(acescg).map((v) => Math.round(v * 255));
  return `rgb(${r} ${g} ${b})`;
}

export function fromHex(hex: string): Rgb {
  const m = /^#?([0-9a-f]{6})$/i.exec(hex.trim());
  if (!m) return [0, 0, 0];
  const n = parseInt(m[1], 16);
  const lin: Rgb = [decode(((n >> 16) & 255) / 255), decode(((n >> 8) & 255) / 255), decode((n & 255) / 255)];
  return mul(TO_ACESCG, lin).map((v) => Math.round(Math.max(0, v) * 1e5) / 1e5) as Rgb;
}

export function lerpRgba(a: number[], b: number[], f: number): number[] {
  return a.map((v, i) => v + ((b[i] ?? v) - v) * f);
}
