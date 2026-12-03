import { api } from '../../shell/api';
import { events } from '../../shell/events';
import { t } from '../../i18n';

export type GpuAnswer = 'renders' | 'refuses' | 'unknown';

export interface FeatureRow {
  feature: string;
  cpu: boolean;
  gpu: GpuAnswer;
  refusal: string | null;
  used: boolean | null;
}

export interface DeviceInfo { id: string; kind: 'cpu' | 'gpu' | ''; name: string }

export const FEATURES_COMMAND = 'transport.features';
const DEVICES = 'render.devices';

const LABELS: ReadonlyArray<readonly [string, string]> = [
  ['spectral', 'Spectral rendering'],
  ['nested_media', 'Nested transparent solids'],
  ['volume', 'Absorbing or cloudy media'],
  ['subsurface', 'Subsurface scattering'],
  ['caustics', 'Caustics'],
  ['cutaways', 'Cutaways'],
  ['rounded_edges', 'Rounded edges'],
  ['fibres', 'Fibres'],
  ['motion_blur', 'Motion blur'],
];

export const FEATURE_ORDER: readonly string[] = LABELS.map(([k]) => k);

export function featureLabel(code: string): string {
  const hit = LABELS.find(([k]) => k === code);
  return hit ? t(hit[1]) : code.replace(/_/g, ' ');
}

const CHANGE_EVENTS = ['scene.changed', 'document.changed', 'history.changed', 'hello', 'resync', 'ui.workspace.loaded', 'ui.workspace.closed'];
const READS = /^(transport\.features|scene\.(summary|meshes|mesh_data)|render\.(status|devices|passes|frame|output_|queue_list|interaction|develop|viewport|region)|view\.|camera\.(get|lens_kinds)|material\.(get|types|node_kinds|program|preview_maps|labels)|file\.(snapshot|save|export_|recover_list)|history\.(barrier|begin_group|end_group)|app\.|library\.(list|get|thumbnail|recent)|import\.(probe|status)|denoise\.|image\.(display_transforms|ocio_info)|selection\.)/;

const obj = (v: unknown): Record<string, unknown> => (v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {});
const body = (v: unknown): Record<string, unknown> => { const o = obj(v); return 'result' in o ? obj(o.result) : o; };

function parseRow(v: unknown): FeatureRow | null {
  const o = obj(v);
  if (typeof o.feature !== 'string') return null;
  const gpu: GpuAnswer = o.gpu === 'renders' || o.gpu === 'refuses' ? o.gpu : 'unknown';
  const refusal = typeof o.gpu_refusal === 'string' ? o.gpu_refusal : typeof o.refusal === 'string' ? o.refusal : null;
  return { feature: o.feature, cpu: o.cpu === true, gpu, refusal, used: typeof o.used === 'boolean' ? o.used : null };
}

class FeatureStore {
  rows = new Map<string, FeatureRow>();
  refusals: string[] = [];
  device: DeviceInfo = { id: '', kind: '', name: '' };
  available = false;
  loaded = false;
  error = '';
  private readonly fns = new Set<() => void>();
  private users = 0;
  private timer = 0;
  private seq = 0;
  private wired = false;
  private key = '';

  onChange(fn: () => void): () => void {
    this.fns.add(fn);
    return () => { this.fns.delete(fn); };
  }

  use(): () => void {
    this.users++;
    this.wire();
    if (this.users === 1) this.schedule(0);
    let done = false;
    return () => { if (!done) { done = true; this.users = Math.max(0, this.users - 1); } };
  }

  refused(code: string): boolean {
    if (this.refusals.includes(code)) return true;
    const r = this.rows.get(code);
    return !!r && r.used === true && r.gpu === 'refuses';
  }

  refusedList(): string[] {
    const out = FEATURE_ORDER.filter((c) => this.refused(c));
    for (const c of this.refusals) if (!out.includes(c)) out.push(c);
    return out;
  }

  spectralOn(): boolean | null {
    const r = this.rows.get('spectral');
    return r ? r.used : null;
  }

  setSpectral(on: boolean): void {
    const r = this.rows.get('spectral');
    if (r) r.used = on;
    const has = this.refusals.includes('spectral');
    if (on && !has && (r?.gpu ?? 'refuses') === 'refuses') this.refusals = [...this.refusals, 'spectral'];
    if (!on && has) this.refusals = this.refusals.filter((c) => c !== 'spectral');
    this.key = '';
    this.emit();
  }

  schedule(delay = 250): void {
    if (this.users <= 0) return;
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => void this.reload(), delay);
  }

  private wire(): void {
    if (this.wired) return;
    this.wired = true;
    for (const type of CHANGE_EVENTS) events.on(type, () => this.schedule(type === 'hello' || type === 'resync' ? 0 : 250));
    events.on('ui.dispatched', (e) => {
      const name = typeof e.name === 'string' ? e.name : '';
      if (name && !READS.test(name)) this.schedule(name === 'render.set_device' ? 0 : 200);
    });
  }

  private async reload(): Promise<void> {
    const seq = ++this.seq;
    try {
      const [raw, dev] = await Promise.all([
        api.dispatch<unknown>(FEATURES_COMMAND, {}, { timeoutMs: 15000 }),
        api.dispatch<unknown>(DEVICES, {}, { timeoutMs: 15000 }).catch(() => null),
      ]);
      if (seq !== this.seq) return;
      const o = body(raw);
      const rows = new Map<string, FeatureRow>();
      for (const item of Array.isArray(o.features) ? o.features : []) {
        const r = parseRow(item);
        if (r) rows.set(r.feature, r);
      }
      this.rows = rows;
      this.refusals = Array.isArray(o.gpu_refusals) ? o.gpu_refusals.filter((x): x is string => typeof x === 'string') : [];
      if (dev) {
        const d = body(dev);
        const id = typeof d.current === 'string' ? d.current : typeof d.active === 'string' ? d.active : '';
        const list = Array.isArray(d.devices) ? d.devices.map(obj) : [];
        const hit = list.find((x) => x.id === id);
        const kind = hit?.kind === 'gpu' || id.startsWith('gpu') ? 'gpu' : id ? 'cpu' : '';
        this.device = { id, kind, name: typeof hit?.name === 'string' ? hit.name : id };
      }
      this.available = true;
      this.error = '';
    } catch (err) {
      if (seq !== this.seq) return;
      const status = obj(err).status;
      this.available = !(status === 400 || status === 404);
      this.error = err instanceof Error ? err.message : String(err);
    }
    this.loaded = true;
    const key = JSON.stringify([[...this.rows.values()], this.refusals, this.device, this.available, this.error]);
    if (key === this.key) return;
    this.key = key;
    this.emit();
  }

  private emit(): void { for (const fn of this.fns) fn(); }
}

export const features = new FeatureStore();

export function useWhileVisible(node: HTMLElement): () => void {
  let release: (() => void) | null = null;
  const io = new IntersectionObserver((entries) => {
    const seen = entries.some((e) => e.isIntersecting);
    if (seen && !release) release = features.use();
    else if (!seen && release) { release(); release = null; }
  });
  io.observe(node);
  return () => { io.disconnect(); release?.(); release = null; };
}

export function cpuOnlyText(codes: readonly string[]): string {
  return t('Renders on the CPU, because the GPU engine does not draw these yet: {features}.', { features: codes.map(featureLabel).join(', ') });
}
