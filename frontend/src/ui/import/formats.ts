export const MODEL_EXTS = ['glb', 'gltf', 'obj', 'stl', 'ply', '3mf', 'fbx', 'usd', 'usda', 'usdc', 'usdz', '3dm', 'ifc', 'abc', 'step', 'stp', 'iges', 'igs'] as const;
export const CAD_EXTS: readonly string[] = ['step', 'stp', 'iges', 'igs'];
export const SIBLING_EXTS: readonly string[] = ['bin', 'mtl', 'png', 'jpg', 'jpeg', 'webp', 'ktx2', 'tga', 'bmp', 'tif', 'tiff', 'exr', 'hdr', 'dds', 'gif'];
export const FORMAT_LABELS: readonly string[] = ['GLB', 'glTF', 'OBJ', 'STL', 'PLY', '3MF', 'FBX', 'USD', 'USDZ', '3DM', 'IFC', 'STEP', 'IGES'];

export const extOf = (name: string): string => (/\.([a-z0-9]+)$/i.exec(name)?.[1] ?? '').toLowerCase();
export const baseName = (p: string): string => p.split(/[\\/]/).pop() ?? p;
export const stemOf = (name: string): string => baseName(name).replace(/\.[^.]+$/, '');
export const isModel = (name: string): boolean => (MODEL_EXTS as readonly string[]).includes(extOf(name));
export const isCad = (name: string): boolean => CAD_EXTS.includes(extOf(name));
export const isSibling = (name: string): boolean => SIBLING_EXTS.includes(extOf(name));
export const acceptList = (): string => [...MODEL_EXTS, ...SIBLING_EXTS].map((x) => `.${x}`).join(',');

export function formatName(name: string): string {
  const ext = extOf(name);
  if (ext === 'glb') return 'GLB';
  if (ext === 'gltf') return 'glTF';
  if (ext === 'stp' || ext === 'step') return 'STEP';
  if (ext === 'igs' || ext === 'iges') return 'IGES';
  return ext.toUpperCase();
}

export function bytesText(n: number): string {
  if (!Number.isFinite(n) || n <= 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  let v = n, i = 0;
  while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
  return `${v >= 100 || i === 0 ? Math.round(v) : v.toFixed(1)} ${units[i]}`;
}
