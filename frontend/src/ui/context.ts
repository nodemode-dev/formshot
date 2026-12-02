import type { ModuleContext } from '../shell/app-shell';
import type { EngineClient } from '../engine/client';
import type { RenderLoop } from '../engine/render';

export interface Workspace {
  readonly ctx: ModuleContext;
  readonly client: EngineClient;
  readonly render: RenderLoop;
  run(name: string, args?: Record<string, unknown>): Promise<unknown>;
  canRun(name: string): boolean;
  why(name: string): string;
}

export function frameLater(fn: () => void): () => void {
  let queued = false;
  return () => {
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => { queued = false; fn(); });
  };
}

export function coalesce<T>(send: (value: T) => Promise<unknown>): (value: T) => void {
  let latest: { value: T } | null = null;
  let inflight = false;
  const flush = frameLater(() => {
    if (inflight || !latest) return;
    const { value } = latest;
    latest = null;
    inflight = true;
    void send(value).finally(() => {
      inflight = false;
      if (latest) flush();
    });
  });
  return (value: T) => { latest = { value }; flush(); };
}
