import { t } from '../i18n';
import type { EngineState } from '../engine/client';
import type { ViewportStatus } from '../engine/viewport-engine';
import type { RasterView } from './raster-view';
import { MODE_LABEL, type ViewMode } from './view-state';

export interface HudInput {
  client: EngineState;
  clientReason: string;
  mode: ViewMode;
  status: ViewportStatus;
  engineLabel: string;
  engineNote: string;
  raster: RasterView | null;
  paused: boolean;
}

export interface HudOutput { key: string; label: string; meta: string; noteTitle: string; noteText: string }

export function hudTitle(i: HudInput, h: HudOutput): string {
  const lines = [h.meta];
  if (i.mode === 'rendered' && i.engineNote) lines.push(t('Not drawing in the window because: {reason}', { reason: t(i.engineNote) }));
  return lines.filter(Boolean).join('\n');
}

const pct = (v: number): string => `${Math.floor(v * 100)}`;

export function hud(i: HudInput): HudOutput {
  const s = i.status;
  if (i.client === 'offline' || s.state === 'offline') {
    return { key: 'off', label: t('Service not reachable'), meta: '', noteTitle: t('The FormShot service is not reachable'), noteText: i.clientReason || s.message };
  }
  if (i.client === 'unavailable' || s.state === 'unavailable') {
    return { key: 'off', label: t('Engine not available'), meta: '', noteTitle: t('The engine is not available'), noteText: s.state === 'unavailable' ? s.message : i.clientReason };
  }
  if (i.mode !== 'rendered') return rasterHud(i);
  const meta = [...new Set([s.device, s.backend].filter(Boolean)), t(i.engineLabel)].filter(Boolean).join(' · ');
  const out = (key: string, label: string, noteTitle = '', noteText = ''): HudOutput => ({ key, label, meta, noteTitle, noteText });
  if (i.paused || s.state === 'paused') return out('paused', s.samples > 0 ? t('Paused · {n} samples', { n: s.samples }) : t('Paused'));
  if (s.state === 'error') return out('error', t('Render stopped'), t('The render stopped'), s.message);
  if (s.state === 'starting' || i.client === 'connecting') return out('busy', t('Starting'));
  if (s.state === 'idle' || s.state === 'suspended') return out('idle', t('Stopped'));
  const scale = s.resolutionScale !== null && s.resolutionScale < 0.995 ? pct(s.resolutionScale) : null;
  const conv = s.converged !== null && s.converged > 0 ? pct(s.converged) : null;
  if (s.regime === 'moving') return out('moving', scale ? t('Moving · {scale}% resolution', { scale }) : t('Moving'));
  if (s.state === 'settled' || s.regime === 'settled') {
    return out('settled', conv ? t('Settled · {n} samples · {p}% converged', { n: s.samples, p: conv }) : t('Settled · {n} samples', { n: s.samples }));
  }
  const vars = { n: s.samples, total: s.target, scale: scale ?? '', p: conv ?? '' };
  if (s.target <= 0) return out('busy', t('Refining · {n} samples', vars));
  if (scale && conv) return out('busy', t('Refining · {n} of {total} · {scale}% resolution · {p}% converged', vars));
  if (scale) return out('busy', t('Refining · {n} of {total} · {scale}% resolution', vars));
  if (conv) return out('busy', t('Refining · {n} of {total} · {p}% converged', vars));
  return out('busy', t('Refining · {n} of {total}', vars));
}

function rasterHud(i: HudInput): HudOutput {
  const r = i.raster;
  const mode = t(MODE_LABEL[i.mode]);
  if (!r) return { key: 'idle', label: mode, meta: '', noteTitle: '', noteText: '' };
  const gl = r.renderer;
  const parts = ['WebGL2'];
  if (gl.samples > 1) parts.push(t('{n}x MSAA', { n: gl.samples }));
  if (r.state === 'unsupported') return { key: 'error', label: mode, meta: '', noteTitle: t('WebGL2 is not available in this window'), noteText: r.message };
  if (r.state === 'missing') return { key: 'off', label: mode, meta: '', noteTitle: t('The engine has no command {name} yet', { name: 'scene.meshes' }), noteText: '' };
  if (r.state === 'error') return { key: 'error', label: mode, meta: parts.join(' · '), noteTitle: t('The raster scene could not load'), noteText: r.message };
  if (r.state === 'loading' && r.pendingMeshes > 0) return { key: 'busy', label: t('{mode} · loading {n} meshes', { mode, n: r.pendingMeshes }), meta: parts.join(' · '), noteTitle: '', noteText: '' };
  parts.push(t('{n} triangles', { n: Math.round(gl.triangles).toLocaleString() }));
  return { key: 'settled', label: mode, meta: parts.join(' · '), noteTitle: '', noteText: '' };
}
