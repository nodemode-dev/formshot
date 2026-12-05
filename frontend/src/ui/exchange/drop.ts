import { t } from '../../i18n';
import { expandPaths } from '../import/desktop';
import { captionDrop, claimFileDrop, claimNativeDrop, type DropInfo } from '../import/drop';
import { isModel } from '../import/formats';
import type { LocalFile } from '../import/upload';
import { baseOf, dirOf } from './files';
import { extOf, isMapFile, isMaterialFile, type MaterialSource } from './material';

const ZIP_TYPES: readonly string[] = ['application/zip', 'application/x-zip-compressed', 'application/x-zip'];

export interface DropHooks {
  viewport: () => DOMRect;
  materials(sources: MaterialSource[]): void;
  models(paths: string[]): void;
}

const isProject = (name: string): boolean => extOf(name) === 'fshot';
const isFolder = (name: string): boolean => extOf(name) === '';

function caption(info: DropInfo): string | null {
  const label = t('Drop on a part to place it as a label');
  const zip = t('Drop to import the texture sets in it');
  const set = t('Drop to import the maps as a texture set');
  if (info.names) {
    const names = info.names.map(baseOf);
    if (!names.length || names.some((n) => isModel(n) || isProject(n))) return null;
    if (names.every(isMapFile)) return info.viewport ? label : set;
    if (names.some((n) => extOf(n) === 'mtlx')) return t('Drop to import the MaterialX materials');
    if (names.some((n) => extOf(n) === 'zip')) return zip;
    if (names.every(isFolder)) return t('Drop to import what the folders hold');
    return null;
  }
  const types = info.types;
  if (!types.length) return null;
  if (types.every((x) => x.startsWith('image/'))) return info.viewport ? label : set;
  if (types.some((x) => ZIP_TYPES.includes(x))) return zip;
  return null;
}

export function pathSources(paths: readonly string[]): MaterialSource[] {
  const out: MaterialSource[] = [];
  const images = new Map<string, string[]>();
  for (const p of paths) {
    const name = baseOf(p);
    if (isMapFile(name)) { const dir = dirOf(p); images.set(dir, [...(images.get(dir) ?? []), p]); continue; }
    if (['mtlx', 'zip'].includes(extOf(name)) || isFolder(name)) out.push({ kind: 'path', path: p, name });
  }
  for (const [dir, list] of images) {
    out.push(list.length === 1 ? { kind: 'path', path: list[0], name: baseOf(list[0]) } : { kind: 'path', path: dir, name: baseOf(dir) });
  }
  return out;
}

export function fileSources(items: readonly LocalFile[]): MaterialSource[] {
  const files = items.filter((i) => isMaterialFile(i.file.name));
  const docs = files.filter((i) => extOf(i.file.name) === 'mtlx');
  const zips = files.filter((i) => extOf(i.file.name) === 'zip');
  const rest = files.filter((i) => !['mtlx', 'zip'].includes(extOf(i.file.name)));
  const out: MaterialSource[] = [];
  for (const d of docs) out.push({ kind: 'browser', files: [d, ...rest], name: d.file.name, main: d.rel || d.file.name });
  for (const z of zips) out.push({ kind: 'browser', files: [z], name: z.file.name });
  if (docs.length || !rest.some((i) => isMapFile(i.file.name))) return out;
  const groups = new Map<string, LocalFile[]>();
  for (const i of rest) {
    const top = i.rel.includes('/') ? i.rel.split('/')[0] : '';
    groups.set(top, [...(groups.get(top) ?? []), i]);
  }
  for (const [top, list] of groups) {
    if (!list.some((i) => isMapFile(i.file.name))) continue;
    if (top || list.length === 1) { out.push({ kind: 'browser', files: list, name: top || list[0].file.name }); continue; }
    const folder = sharedStem(list.map((i) => i.file.name));
    out.push({ kind: 'browser', files: list.map((i) => ({ file: i.file, rel: `${folder}/${i.file.name}` })), name: folder });
  }
  return out;
}

function sharedStem(names: readonly string[]): string {
  let prefix = names[0] ?? '';
  for (const n of names) while (prefix && !n.startsWith(prefix)) prefix = prefix.slice(0, -1);
  const stem = prefix.replace(/\.[^.]*$/, '').replace(/[\s._-]+$/, '').replace(/[\\/:*?"<>|]+/g, '_');
  return stem || 'maps';
}

export function mountDrops(hooks: DropHooks): void {
  captionDrop(caption);

  const inViewport = (x: number, y: number): boolean => {
    const r = hooks.viewport();
    return x >= r.left && x <= r.right && y >= r.top && y <= r.bottom;
  };

  claimNativeDrop((paths, x, y) => {
    const names = paths.map(baseOf);
    if (!names.length || names.some((n) => isModel(n) || isProject(n))) return false;
    if (names.every(isMapFile)) {
      if (inViewport(x, y)) return false;
      hooks.materials(pathSources(paths));
      return true;
    }
    if (names.some((n) => ['mtlx', 'zip'].includes(extOf(n)))) { hooks.materials(pathSources(paths)); return true; }
    if (!names.every(isFolder)) return false;
    void expandPaths(paths).then((models) => {
      if (models.length) hooks.models(paths.slice());
      else hooks.materials(pathSources(paths));
    });
    return true;
  });

  claimFileDrop((items) => {
    if (!items.length || items.some((i) => isModel(i.file.name) || isProject(i.file.name))) return false;
    const sources = fileSources(items);
    if (!sources.length) return false;
    hooks.materials(sources);
    return true;
  });
}
