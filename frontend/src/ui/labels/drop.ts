import { inTauri } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { claimNativeDrop } from '../import/drop';
import type { Point, ViewportSession } from '../viewport-input';
import { wantLabel } from './focus';
import { isImagePath, uploadImage, type PickedImage } from './image';
import { baseName, placeFromHit, type Vec3 } from './model';

const PICK = 'view.pick';
const ADD = 'material.label_add';
const BOUNDS = 'view.bounds';
const SELECT = 'selection.set';
const BARRIER = 'history.barrier';
const MAX_WIDTH = 0.1;
const MIN_WIDTH = 0.005;

type Item = { file: File } | { path: string };

function vec3(v: unknown): Vec3 | null {
  return Array.isArray(v) && v.length === 3 && v.every((x) => typeof x === 'number' && Number.isFinite(x)) ? [v[0], v[1], v[2]] : null;
}

function inFrame(s: ViewportSession, x: number, y: number): Point | null {
  const target = s.target;
  if (!target.isConnected || (typeof target.checkVisibility === 'function' && !target.checkVisibility())) return null;
  const r = s.frame();
  const p = { x: x - r.left, y: y - r.top };
  return r.width > 0 && r.height > 0 && p.x >= 0 && p.y >= 0 && p.x <= r.width && p.y <= r.height ? p : null;
}

async function widthFor(ws: Workspace, node: string): Promise<number> {
  if (!ws.canRun(BOUNDS)) return MAX_WIDTH;
  try {
    const b = await ws.client.dispatch<{ radius?: unknown }>(BOUNDS, { nodes: [Number(node)] });
    const r = typeof b?.radius === 'number' && Number.isFinite(b.radius) ? b.radius : 0;
    if (r <= 0) return MAX_WIDTH;
    return Math.min(MAX_WIDTH, Math.max(MIN_WIDTH, Math.round(r * 0.5 * 1000) / 1000));
  } catch {
    return MAX_WIDTH;
  }
}

async function addAt(ws: Workspace, s: ViewportSession, at: Point, items: Item[]): Promise<void> {
  const client = ws.client;
  for (const name of [PICK, ADD]) if (!ws.canRun(name)) { client.message(ws.why(name), 'error'); return; }
  const r = s.frame();
  const hit = await client.dispatch<Record<string, unknown>>(PICK, { x: at.x, y: at.y, width: r.width, height: r.height }).catch(() => null);
  const node = hit && (typeof hit.node === 'string' || typeof hit.node === 'number') ? String(hit.node) : null;
  const point = vec3(hit?.point), normal = vec3(hit?.normal);
  if (node === null || !point || !normal) { client.message(t('Drop the image onto a part to print it there as a label.'), 'error'); return; }
  const raw = client.summary?.nodes.find((n) => String(n.id) === node)?.raw;
  const material = raw && (typeof raw.material === 'string' || typeof raw.material === 'number') ? String(raw.material) : '';
  if (!material) { client.message(t('That part has no material to carry a label. Give it a material first.'), 'error'); return; }
  const placement = Array.isArray(raw?.world) ? placeFromHit(raw.world as number[], point, normal) : null;
  if (!placement) { client.message(t('The picked part could not be read.'), 'error'); return; }
  const width = await widthFor(ws, node);
  let last: { id: number; fixAspect: boolean } | null = null;
  for (const item of items) {
    let picked: PickedImage;
    try {
      picked = 'file' in item ? await uploadImage(item.file) : { path: item.path, size: null };
    } catch (err) {
      client.message(err instanceof Error ? err.message : String(err), 'error');
      continue;
    }
    const ratio = picked.size ? picked.size[1] / picked.size[0] : 1;
    const size: [number, number] = [width, +(width * ratio).toFixed(6)];
    const reply = await ws.run(ADD, { key: material, path: picked.path, label: { name: baseName(picked.path) || t('Label'), size, ...placement } });
    const created = (reply as { created?: unknown[] } | undefined)?.created;
    const id = Array.isArray(created) ? Number(created[0]) : NaN;
    if (ws.canRun(BARRIER)) await client.dispatch(BARRIER, {}).catch(() => undefined);
    if (Number.isFinite(id) && id > 0) last = { id, fixAspect: !picked.size };
  }
  if (!last) return;
  if (ws.canRun(SELECT)) await client.dispatch(SELECT, { ids: [node], mode: 'replace', level: 'part' }).catch(() => undefined);
  wantLabel({ material, id: last.id, fixAspect: last.fixAspect });
  client.scheduleRefresh(0);
  client.message(t('Label added where the image was dropped.'));
}

export function attachImageDrop(s: ViewportSession): void {
  const ws = s.camera.ws;
  window.addEventListener('drop', (e) => {
    if (inTauri() || e.defaultPrevented || !e.dataTransfer) return;
    const files = Array.from(e.dataTransfer.files);
    if (!files.length || !files.every((f) => isImagePath(f.name))) return;
    const at = inFrame(s, e.clientX, e.clientY);
    if (!at) return;
    e.preventDefault();
    void addAt(ws, s, at, files.map((file) => ({ file })));
  }, true);
  claimNativeDrop((paths, x, y) => {
    if (!paths.every(isImagePath)) return false;
    const at = inFrame(s, x, y);
    if (!at) return false;
    void addAt(ws, s, at, paths.map((path) => ({ path })));
    return true;
  });
}
