import type { Vec3 } from './types';

export type Regime = 'moving' | 'refining' | 'settled';

export interface ViewportCamera {
  position: Vec3;
  target: Vec3;
  up: Vec3;
  focalLengthMm: number;
  sensorWidthMm: number;
  orthoHeight: number | null;
}

export interface ViewportStatus {
  kind: string;
  state: 'idle' | 'starting' | 'converging' | 'settled' | 'paused' | 'suspended' | 'unavailable' | 'offline' | 'error';
  regime: Regime | null;
  samples: number;
  target: number;
  device: string;
  backend: string;
  resolutionScale: number | null;
  converged: number | null;
  note?: string;
  message: string;
}

export interface ViewportEngine {
  readonly kind: string;
  readonly label?: string;
  readonly fallbackReason?: string;
  start(canvas?: HTMLCanvasElement): void | Promise<void>;
  stop(): void;
  setCamera(camera: ViewportCamera): void;
  status(): ViewportStatus;
  onStatus?(fn: () => void): () => void;
  setInteraction?(active: boolean): void;
  suspend?(on: boolean): void;
}

export interface ViewportEngineProvider {
  readonly kind: string;
  readonly label: string;
  readonly priority: number;
  available(): boolean | Promise<boolean>;
  create(): ViewportEngine;
}

export interface ViewportEngineModule {
  register?(add: typeof registerViewportEngine): void;
  provider?: ViewportEngineProvider;
}

const providers = new Map<string, ViewportEngineProvider>();
const changeFns = new Set<() => void>();
let optionalLoad: Promise<void> | null = null;

export function registerViewportEngine(provider: ViewportEngineProvider): () => void {
  providers.set(provider.kind, provider);
  for (const fn of changeFns) fn();
  return () => {
    if (providers.get(provider.kind) !== provider) return;
    providers.delete(provider.kind);
    for (const fn of changeFns) fn();
  };
}

export function viewportEngines(): ViewportEngineProvider[] {
  return [...providers.values()].sort((a, b) => b.priority - a.priority);
}

export function onViewportEngines(fn: () => void): () => void {
  changeFns.add(fn);
  return () => { changeFns.delete(fn); };
}

export function loadOptionalEngines(): Promise<void> {
  if (optionalLoad) return optionalLoad;
  const found = import.meta.glob<ViewportEngineModule>('./gpu/viewport.ts');
  optionalLoad = Promise.all(Object.values(found).map(async (load) => {
    try {
      const mod = await load();
      if (typeof mod.register === 'function') mod.register(registerViewportEngine);
      else if (mod.provider) registerViewportEngine(mod.provider);
    } catch (err) {
      console.warn('an optional viewport engine did not load', err);
    }
  })).then(() => undefined);
  return optionalLoad;
}

export function drawingKind(engine: ViewportEngine, streamed: string): string {
  return engine.fallbackReason ? streamed : engine.kind;
}

export async function chooseViewportEngine(fallback: string): Promise<{ provider: ViewportEngineProvider | null; reasons: string[] }> {
  await loadOptionalEngines();
  const reasons: string[] = [];
  for (const p of viewportEngines()) {
    if (p.kind === fallback) continue;
    try {
      if (await p.available()) return { provider: p, reasons };
      reasons.push(`${p.label} is not available here.`);
    } catch (err) {
      reasons.push(err instanceof Error ? err.message : String(err));
    }
  }
  return { provider: providers.get(fallback) ?? null, reasons };
}
