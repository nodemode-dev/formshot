import { api } from '../../shell/api';
import { events } from '../../shell/events';
import { el, setAttr, setText } from '../../shell/dom';
import { t } from '../../i18n';
import { Check, NumberField, Segmented, section } from './fields';
import { CHANGE_EVENTS, errorText, store } from './store';
import { timeline, resultOf } from '../movie/anim';
import '../movie/movie.css';

export type ShutterPosition = 'centred' | 'opening' | 'closing';

export interface MotionBlur { enabled: boolean; shutter: number; position: ShutterPosition }

export const MOTION_DEFAULTS: MotionBlur = { enabled: false, shutter: 0.5, position: 'centred' };

const SNAPSHOT_ROUTE = '/api/engine/snapshot';

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});

export function blurOf(v: unknown): MotionBlur {
  const o = obj(v);
  const shutter = typeof o.shutter === 'number' && Number.isFinite(o.shutter) ? Math.min(1, Math.max(0, o.shutter)) : MOTION_DEFAULTS.shutter;
  const position = o.position === 'opening' || o.position === 'closing' ? o.position : 'centred';
  return { enabled: o.enabled === true, shutter, position };
}

async function inflate(data: Uint8Array, method: number): Promise<Uint8Array> {
  if (method === 0) return data;
  if (method !== 8 || typeof DecompressionStream === 'undefined') throw new Error('unsupported compression');
  const stream = new Blob([data as BlobPart]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
  return new Uint8Array(await new Response(stream).arrayBuffer());
}

async function zipEntry(bytes: Uint8Array, name: string): Promise<Uint8Array | null> {
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let end = -1;
  for (let i = bytes.length - 22; i >= Math.max(0, bytes.length - 65557); i--) if (dv.getUint32(i, true) === 0x06054b50) { end = i; break; }
  if (end < 0) return null;
  const count = dv.getUint16(end + 10, true);
  let at = dv.getUint32(end + 16, true);
  const dec = new TextDecoder();
  for (let n = 0; n < count && at + 46 <= bytes.length; n++) {
    if (dv.getUint32(at, true) !== 0x02014b50) return null;
    const method = dv.getUint16(at + 10, true);
    const size = dv.getUint32(at + 20, true);
    const nameLen = dv.getUint16(at + 28, true), extra = dv.getUint16(at + 30, true), comment = dv.getUint16(at + 32, true);
    const local = dv.getUint32(at + 42, true);
    if (dec.decode(bytes.subarray(at + 46, at + 46 + nameLen)) === name) {
      const start = local + 30 + dv.getUint16(local + 26, true) + dv.getUint16(local + 28, true);
      return inflate(bytes.subarray(start, start + size), method);
    }
    at += 46 + nameLen + extra + comment;
  }
  return null;
}

async function fromSnapshot(): Promise<MotionBlur> {
  const res = await fetch(api.url(SNAPSHOT_ROUTE), { cache: 'no-store' });
  if (!res.ok) throw new Error(t('The project snapshot could not be read ({status})', { status: res.status }));
  const scene = await zipEntry(new Uint8Array(await res.arrayBuffer()), 'scene.json');
  if (!scene) return { ...MOTION_DEFAULTS };
  return blurOf(obj(obj(JSON.parse(new TextDecoder().decode(scene))).render).motion_blur);
}

class MotionStore {
  value: MotionBlur = { ...MOTION_DEFAULTS };
  error = '';
  loaded = false;
  private readonly fns = new Set<() => void>();
  private active = false;
  private wired = false;
  private timer = 0;
  private seq = 0;
  private content = -1;
  private pending: MotionBlur | null = null;

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }
  private changed(): void { for (const fn of this.fns) fn(); }

  setActive(on: boolean): void {
    this.active = on;
    if (!this.wired) {
      this.wired = true;
      for (const type of [...CHANGE_EVENTS, 'ui.dispatched']) events.on(type, () => { if (this.active) this.schedule(type === 'hello' || type === 'resync' ? 0 : 200); });
    }
    if (on) this.schedule(0);
  }

  schedule(delay: number): void {
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.read(), delay);
  }

  async read(): Promise<void> {
    const seq = ++this.seq;
    try {
      const s = resultOf(await api.dispatch<unknown>('scene.summary', {}, { timeoutMs: 15000 }));
      const render = obj(s.render);
      const content = typeof s.content_revision === 'number' ? s.content_revision : -2;
      let next: MotionBlur | null = null;
      if ('motion_blur' in render) next = blurOf(render.motion_blur);
      else if (content !== this.content || content === -2) next = await fromSnapshot();
      if (seq !== this.seq) return;
      this.content = content;
      if (next) this.value = this.pending ?? next;
      this.error = '';
      this.loaded = true;
    } catch (err) {
      if (seq !== this.seq) return;
      this.error = errorText(err);
    }
    this.changed();
  }

  async set(patch: Partial<MotionBlur>): Promise<boolean> {
    const before = this.value;
    const next = { ...this.value, ...patch };
    this.value = next;
    this.pending = next;
    this.changed();
    try {
      await api.dispatch('render.set_settings', { values: { motion_blur: next } }, { timeoutMs: 20000 });
      events.emit({ type: 'document.changed', source: 'render' });
      return true;
    } catch (err) {
      this.value = before;
      this.error = errorText(err);
      this.changed();
      return false;
    } finally {
      if (this.pending === next) this.pending = null;
      this.content = -1;
      this.schedule(60);
    }
  }
}

export const motion = new MotionStore();

const POSITIONS: ReadonlyArray<readonly [ShutterPosition, string]> = [
  ['centred', 'Centred on the frame'], ['opening', 'Opens at the frame'], ['closing', 'Closes at the frame'],
];

export interface MotionSection { el: HTMLElement; focus: () => void; setActive: (on: boolean) => void }

export function mountMotion(host: HTMLElement): MotionSection {
  const sec = section('Motion blur', 'fsh-render-motion');
  const on = new Check('Blur what moves while the shutter is open', (v) => void motion.set({ enabled: v }));
  const shutter = new NumberField({ label: 'Shutter open', min: 0, max: 1, step: 0.05, digits: 3, unit: '', commit: (v) => void motion.set({ shutter: v }) });
  const angle = new NumberField({ label: 'Shutter angle', min: 0, max: 360, step: 15, digits: 1, unit: '°', commit: (v) => void motion.set({ shutter: Math.round((v / 360) * 1000) / 1000 }) });
  const pair = el('<div class="fsh-movie-pair"></div>');
  pair.append(shutter.el, angle.el);
  const where = new Segmented<ShutterPosition>('Shutter position', POSITIONS, (v) => void motion.set({ position: v }));
  const line = el('<p class="fsh-render-line fsh-tabular" data-no-i18n></p>');
  const note = el('<p class="fsh-render-line fsh-movie-note" data-no-i18n></p>');
  sec.append(on.el, pair, where.el, line, note);
  const place = (): void => { host.appendChild(sec); };
  queueMicrotask(place);

  const paint = (): void => {
    const v = motion.value;
    const can = store.has('render.set_settings') && motion.loaded;
    on.set(v.enabled);
    on.disable(!can);
    shutter.set(v.shutter);
    angle.set(v.shutter * 360);
    where.set(v.position);
    shutter.disable(!can || !v.enabled);
    angle.disable(!can || !v.enabled);
    where.disable(!can || !v.enabled);
    setAttr(sec, 'data-off', v.enabled ? null : 'true');
    const fps = timeline.value?.fps ?? 0;
    let text = '';
    if (motion.error) text = motion.error;
    else if (!v.enabled) text = t('Off: every frame is a sharp instant.');
    else if (v.shutter <= 0) text = t('A closed shutter blurs nothing.');
    else if (fps > 0) {
      const ms = (v.shutter / fps) * 1000;
      text = t('At {fps} fps the shutter stays open {ms} ms of each frame ({fraction} of a frame, a {angle} degree shutter).', {
        fps: Number(fps.toFixed(3)), ms: ms.toFixed(1), fraction: Number(v.shutter.toFixed(3)), angle: Number((v.shutter * 360).toFixed(1)),
      });
    } else text = t('{fraction} of a frame, a {angle} degree shutter.', { fraction: Number(v.shutter.toFixed(3)), angle: Number((v.shutter * 360).toFixed(1)) });
    setText(line, text);
    setAttr(line, 'data-error', motion.error ? 'true' : null);
    setText(note, v.enabled ? t('Only parts and cameras that move in the animation blur. The GPU engine does not render motion blur yet: moving frames render on the CPU.') : '');
    if (wantFocus && can) { wantFocus = false; on.input.focus(); }
  };
  let wantFocus = false;
  paint();
  motion.onChange(paint);
  store.onChange(paint);
  timeline.onChange(paint);
  let using = false;
  return {
    el: sec,
    focus: () => {
      sec.scrollIntoView({ block: 'nearest' });
      if (on.input.disabled) wantFocus = true;
      else on.input.focus();
    },
    setActive: (active: boolean) => {
      motion.setActive(active);
      if (active !== using) { using = active; timeline.use(active); }
    },
  };
}
