import type { Workspace } from '../context';
import type { RasterView } from '../raster-view';
import { descendants, scopeNodes, type Scope } from './data';

const PICK = 'view.pick';

export interface DropHit {
  inside: boolean;
  node: string | null;
  name: string;
}

export interface DropTarget {
  over(clientX: number, clientY: number, scope: Scope): DropHit;
  settle(clientX: number, clientY: number): Promise<DropHit>;
  clear(): void;
}

export interface ViewportDropHost {
  frame(): DOMRect;
  size(): { width: number; height: number };
  raster(): RasterView | null;
  dpr(): number;
}

let current: DropTarget | null = null;

export function dropTarget(): DropTarget | null { return current; }

export function attachPresetDrop(ws: Workspace, host: ViewportDropHost): void {
  let lastKey = '';
  let lit = false;
  let asyncHit: { x: number; y: number; node: string | null } | null = null;
  let asking = false;
  let want: { x: number; y: number } | null = null;

  const local = (cx: number, cy: number): { x: number; y: number; inside: boolean } => {
    const r = host.frame();
    const s = host.size();
    const x = cx - r.left, y = cy - r.top;
    return { x, y, inside: x >= 0 && y >= 0 && x <= s.width && y <= s.height && s.width > 0 };
  };
  const nameOf = (node: string | null): string => {
    if (node === null) return '';
    return ws.client.summary?.nodes.find((n) => String(n.id) === node)?.name ?? node;
  };
  const partOf = (node: string | null): string | null => {
    if (node === null) return null;
    const n = ws.client.summary?.nodes.find((x) => String(x.id) === node);
    return n && n.kind !== 'part' && n.kind !== 'group' ? null : node;
  };
  const rasterPick = (x: number, y: number): string | null | undefined => {
    const r = host.raster();
    if (!r || !r.usable) return undefined;
    const k = host.dpr();
    return r.renderer.pick(x * k, y * k);
  };
  const ask = (): void => {
    if (asking || !want || !ws.canRun(PICK)) return;
    const at = want;
    want = null;
    asking = true;
    const s = host.size();
    ws.client.dispatch<Record<string, unknown>>(PICK, { x: at.x, y: at.y, width: s.width, height: s.height }).then((reply) => {
      const n = reply && typeof reply === 'object' ? reply.node : null;
      asyncHit = { x: at.x, y: at.y, node: typeof n === 'string' || typeof n === 'number' ? String(n) : null };
    }, () => { asyncHit = { x: at.x, y: at.y, node: null }; }).finally(() => { asking = false; ask(); });
  };
  const highlight = (node: string | null, scope: Scope): void => {
    const r = host.raster();
    if (!r) return;
    const key = node === null ? '' : `${node}|${scope}`;
    if (key === lastKey) return;
    lastKey = key;
    if (node === null) {
      if (lit) { lit = false; r.select(); }
      return;
    }
    const summary = ws.client.summary;
    const set = descendants(summary, scopeNodes(summary, [node], scope));
    lit = true;
    r.renderer.setSelected(set);
  };

  const pickAt = (x: number, y: number): string | null => {
    const fast = rasterPick(x, y);
    if (fast !== undefined) return partOf(fast);
    want = { x, y };
    ask();
    return asyncHit ? partOf(asyncHit.node) : null;
  };

  current = {
    over(cx, cy, scope) {
      const p = local(cx, cy);
      if (!p.inside) { highlight(null, scope); return { inside: false, node: null, name: '' }; }
      const node = pickAt(p.x, p.y);
      highlight(node, scope);
      return { inside: true, node, name: nameOf(node) };
    },
    async settle(cx, cy) {
      const p = local(cx, cy);
      if (!p.inside) return { inside: false, node: null, name: '' };
      const fast = rasterPick(p.x, p.y);
      if (fast !== undefined) return { inside: true, node: partOf(fast), name: nameOf(partOf(fast)) };
      if (!ws.canRun(PICK)) return { inside: true, node: null, name: '' };
      try {
        const s = host.size();
        const reply = await ws.client.dispatch<Record<string, unknown>>(PICK, { x: p.x, y: p.y, width: s.width, height: s.height });
        const n = reply && typeof reply === 'object' ? reply.node : null;
        const node = partOf(typeof n === 'string' || typeof n === 'number' ? String(n) : null);
        return { inside: true, node, name: nameOf(node) };
      } catch {
        return { inside: true, node: null, name: '' };
      }
    },
    clear() {
      asyncHit = null;
      want = null;
      highlight(null, 'part');
    },
  };
}
