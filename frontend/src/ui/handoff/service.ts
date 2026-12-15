import { api } from '../../shell/api';

export type AppChoice = 'ask' | 'allowed' | 'blocked';
export type Answer = 'deny' | 'once' | 'always';
export type OpenMode = 'add' | 'new';

export type SyncState = 'off' | 'watching' | 'waiting' | 'writing' | 'syncing' | 'paused' | 'missing' | 'absent' | 'blocked' | 'error';

export interface SyncLink {
  file: string;
  path: string;
  item: string | null;
  app: string | null;
  app_name: string;
  title: string;
  on: boolean;
  state: SyncState;
  reason: 'group' | 'import' | 'render' | null;
  error: string | null;
  updated: number | null;
}

export interface Offer {
  id: string;
  key: string;
  source: 'gof' | 'formsurface' | 'file';
  model?: string | null;
  sync?: SyncLink | null;
  path: string;
  item: string | null;
  file: string;
  app: string | null;
  app_name: string;
  title: string;
  format: string;
  target: string;
  triangles?: number;
  maps?: number;
  mesh?: boolean;
  changed: number;
  arrived: number;
  error?: string;
}

export interface Source { id: string; label: string; apps: string[]; folder: string; found: boolean }

export interface OffersReply {
  offers: Offer[];
  apps: Record<string, AppChoice>;
  names: Record<string, string>;
  sources: Source[];
  portal?: Record<string, boolean>;
}

export interface MapInfo { file: string; map: string; source: string; role: string; colour_space: string; texture_set: string; udim: number | null }

export interface Inspection {
  path: string;
  kind: 'model' | 'map_folder' | 'gof_folder';
  app: string | null;
  app_name: string | null;
  writer: string | null;
  title: string;
  model: string | null;
  format: string | null;
  design_unit: string | null;
  materials_only: boolean;
  template: string | null;
  texture_sets: string[];
  maps: MapInfo[];
  roles: string[];
  warnings: string[];
  contents?: { meshes: number; triangles: number; nodes: number; materials: string[]; textures: number; unit: string | null; warnings: string[]; error?: string };
}

export interface OpenResult { title?: string; app_name?: string; created?: unknown[]; sync?: { on: boolean; error?: string } }

export const service = {
  offers: () => api.get<OffersReply>('/api/handoff/offers'),
  answer: (id: string, answer: Answer, mode: OpenMode) => api.post<{ ok: boolean; result?: OpenResult }>(`/api/handoff/offers/${encodeURIComponent(id)}`, { answer, as: mode }, { timeoutMs: 600_000 }),
  apps: () => api.get<{ apps: Record<string, AppChoice>; names: Record<string, string> }>('/api/handoff/apps'),
  setApp: (app: string, choice: AppChoice) => api.post<{ apps: Record<string, AppChoice> }>('/api/handoff/apps', { app, choice }),
  available: () => api.get<{ items: Offer[]; sources: Source[]; links: SyncLink[] }>('/api/handoff/available'),
  inspect: (path: string, item: string | null) => api.post<Inspection>('/api/handoff/inspect', item ? { path, item } : { path }, { timeoutMs: 120_000 }),
  open: (path: string, item: string | null, mode: OpenMode, sync = false) => api.post<OpenResult>('/api/handoff/open', { path, ...(item ? { item } : {}), as: mode, ...(sync ? { sync } : {}) }, { timeoutMs: 600_000 }),
  setSync: (path: string, item: string | null, on: boolean) => api.post<{ link: SyncLink; links: SyncLink[] }>('/api/handoff/sync', item ? { path, item, on } : { path, on }, { timeoutMs: 120_000 }),
};
