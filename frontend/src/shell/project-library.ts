import { api, ApiError } from './api';
import { registerCommands, type Disposer } from './registry';
import { signedUrl } from './signed-url';

export interface ProjectSummary {
  id: string;
  title: string;
  mesh: string;
  parts: number | null;
  materials: number | null;
  template: string;
  bytes: number;
  modified: string;
  recent: string;
  saved: boolean;
  thumb: boolean;
  meshStored: boolean;
}
export interface CreatedProject extends ProjectSummary { sample: string; demo?: string }
export interface TrashedProject { entry: string; id: string; title: string; parts: number | null; deletedAt: number; thumb: boolean }
export interface TemplateSummary { id: string; name: string; category: string; tags: string[]; description: string; sample: string; source?: string; demo?: string; credit?: string; thumb?: boolean }
export interface LibrarySettings { pinned: string[]; recentHidden: string[] }
export interface LibraryState { counts: { projects: number; templates: number; trash: number; folder: string }; settings: LibrarySettings }
export interface ProjectInfo { title?: string; mesh?: string; template?: string; parts?: number; materials?: number }

const at = (id: string): string => `/api/projects/${encodeURIComponent(id)}`;
const inTrash = (entry: string): string => `/api/projects/trash/${encodeURIComponent(entry)}`;

async function raw<T>(path: string, body: Blob | ArrayBuffer | Uint8Array, type: string): Promise<T> {
  let res: Response;
  try {
    res = await fetch(api.url(path), { method: 'PUT', headers: { 'content-type': type }, body: body as BodyInit });
  } catch {
    throw new ApiError('The FormShot service is not reachable', 0, 'unreachable');
  }
  const text = await res.text();
  let parsed: unknown = undefined;
  if (text) { try { parsed = JSON.parse(text); } catch { parsed = text; } }
  if (!res.ok) {
    const b = (parsed && typeof parsed === 'object' ? parsed : {}) as { detail?: unknown };
    throw new ApiError(typeof b.detail === 'string' ? b.detail : `${path} failed (${res.status})`, res.status, '');
  }
  return parsed as T;
}

const typeOf = (body: Blob | ArrayBuffer | Uint8Array, fallback: string): string => (body instanceof Blob && body.type ? body.type : fallback);

export const library = {
  templates: () => api.get<{ categories: string[]; templates: TemplateSummary[]; default: string }>('/api/project-templates'),
  projects: () => api.get<{ projects: ProjectSummary[]; folder: string }>('/api/projects?detail=1'),
  project: (id: string) => api.get<ProjectSummary>(at(id)),
  trash: () => api.get<{ projects: TrashedProject[] }>('/api/projects/trash'),
  state: () => api.get<LibraryState>('/api/project-library'),
  setSettings: (patch: Partial<LibrarySettings>) => api.post<LibrarySettings>('/api/project-library/settings', patch),
  create: (body: { title?: string; template?: string; mesh?: string }) => api.post<CreatedProject>('/api/projects', body),
  remove: (id: string) => api.del<{ entry: string }>(at(id)),
  duplicate: (id: string) => api.post<ProjectSummary>(`${at(id)}/duplicate`, {}),
  opened: (id: string) => api.post<ProjectSummary>(`${at(id)}/opened`, {}),
  putInfo: (id: string, info: ProjectInfo) => api.put<ProjectSummary>(`${at(id)}/info`, info),
  putThumb: (id: string, image: Blob | ArrayBuffer | Uint8Array) => raw<{ ok: boolean }>(`${at(id)}/thumb`, image, typeOf(image, 'image/webp')),
  putFile: (id: string, data: Blob | ArrayBuffer | Uint8Array) => raw<ProjectSummary>(`${at(id)}/file`, data, 'application/octet-stream'),
  putMesh: (id: string, file: Blob, name: string) => raw<{ ok: boolean; bytes: number }>(`${at(id)}/mesh?file=${encodeURIComponent(name)}`, file, 'application/octet-stream'),
  fileUrl: (id: string): string => api.url(`${at(id)}/file`),
  meshUrl: (id: string): string => api.url(`${at(id)}/mesh`),
  thumbUrl: (id: string, version: string): string => signedUrl(api.url(`${at(id)}/thumb?v=${encodeURIComponent(version)}`)),
  demoThumbUrl: (demo: string): string => signedUrl(api.url(`/api/project-templates/demo/${encodeURIComponent(demo)}/thumb`)),
  restore: (entry: string) => api.post<ProjectSummary>(`${inTrash(entry)}/restore`, {}),
  purge: (entry: string) => api.del<{ ok: boolean }>(inTrash(entry)),
  emptyTrash: () => api.del<{ ok: boolean; removed: number }>('/api/projects/trash'),
};

export function projectPath(folder: string, id: string): string {
  if (!folder) return id;
  const sep = folder.includes('\\') && !folder.includes('/') ? '\\' : '/';
  return `${folder.replace(/[\\/]+$/, '')}${sep}${id}${sep}project.fshot`;
}

type Bytes = Blob | ArrayBuffer | Uint8Array;
const isBytes = (v: unknown): v is Bytes => v instanceof Blob || v instanceof ArrayBuffer || v instanceof Uint8Array;
const str = (v: unknown): string => (typeof v === 'string' ? v : '');

function need(args: Record<string, unknown> | undefined): string {
  const id = str(args?.project) || str(args?.id);
  if (!id) throw new Error('A project id is required');
  return id;
}

export function registerLibraryCommands(changed: () => void): Disposer {
  const after = <T>(p: Promise<T>): Promise<T> => p.then((v) => { changed(); return v; });
  return registerCommands([
    { id: 'library.projects', label: 'List projects', palette: false, run: () => library.projects() },
    {
      id: 'library.create', label: 'Create a project', palette: false,
      run: (a) => after(library.create({ title: str(a?.title) || undefined, template: str(a?.template) || undefined, mesh: str(a?.mesh) || undefined })),
    },
    { id: 'library.saveInfo', label: 'Save project details', palette: false, run: (a) => after(library.putInfo(need(a), (a?.info ?? a ?? {}) as ProjectInfo)) },
    {
      id: 'library.saveThumb', label: 'Save project preview', palette: false,
      run: (a) => { if (!isBytes(a?.image)) throw new Error('An image is required'); return after(library.putThumb(need(a), a.image)); },
    },
    {
      id: 'library.saveFile', label: 'Save project file', palette: false,
      run: (a) => { if (!isBytes(a?.data)) throw new Error('Project bytes are required'); return after(library.putFile(need(a), a.data)); },
    },
    {
      id: 'library.storeMesh', label: 'Store source model', palette: false,
      run: (a) => { if (!(a?.file instanceof Blob)) throw new Error('A model file is required'); return library.putMesh(need(a), a.file, str(a.name) || (a.file instanceof File ? a.file.name : 'model')); },
    },
    { id: 'library.urls', label: 'Project file locations', palette: false, run: (a) => { const id = need(a); return { file: library.fileUrl(id), mesh: library.meshUrl(id), thumb: library.thumbUrl(id, String(Date.now())) }; } },
  ]);
}
