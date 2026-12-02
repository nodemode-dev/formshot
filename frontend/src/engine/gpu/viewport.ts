import { events } from '../../shell/events';
import { t } from '../../i18n';
import type { ViewportEngineProvider, registerViewportEngine } from '../viewport-engine';
import { GpuEngine, GPU_KIND } from './engine';
import { probe, type ProbeResult } from './probe';

const PRIORITY = 10;

let last: GpuEngine | null = null;
let probed: ProbeResult | null = null;

export const provider: ViewportEngineProvider = {
  kind: GPU_KIND,
  get label(): string {
    return last?.label ?? 'WebGPU in the window';
  },
  priority: PRIORITY,
  async available(): Promise<boolean> {
    probed = await probe();
    if (probed.ok) return true;
    console.info(`WebGPU viewport not used: ${probed.reason}`);
    events.emit({ type: 'ui.gpuview.fallback', reason: probed.reason });
    throw new Error(probed.reason);
  },
  create(): GpuEngine {
    if (!probed?.ok || !probed.engine) throw new Error(probed?.reason || t('WebGPU in the window is not available'));
    last = new GpuEngine(probed.engine, probed.adapter);
    return last;
  },
};

export function register(add: typeof registerViewportEngine): void {
  add(provider);
}

export function fallbackReason(): string {
  return last?.fallbackReason || probed?.reason || '';
}
