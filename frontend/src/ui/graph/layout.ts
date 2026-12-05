import type { Point } from './links';
import { OUTPUT_NODE, type Graph } from './model';

export interface Size { w: number; h: number }

const GAP_X = 72;
const GAP_Y = 28;

export function unarranged(g: Graph): boolean {
  if (g.nodes.size < 2) return false;
  const [first, ...rest] = [...g.nodes.values()];
  return rest.every((n) => n.position[0] === first.position[0] && n.position[1] === first.position[1]);
}

export function layout(g: Graph, size: (id: number) => Size, out: { x: number; y: number; h: number }, inputOrder: string[]): Map<number, Point> {
  const down = new Map<number, number[]>();
  for (const id of g.nodes.keys()) down.set(id, []);
  for (const l of g.links) if (l.to[0] !== OUTPUT_NODE && g.nodes.has(l.from[0]) && g.nodes.has(l.to[0])) down.get(l.from[0])?.push(l.to[0]);
  const depth = new Map<number, number>();
  const visiting = new Set<number>();
  const depthOf = (id: number): number => {
    const known = depth.get(id);
    if (known !== undefined) return known;
    if (visiting.has(id)) return 0;
    visiting.add(id);
    let d = 0;
    for (const m of down.get(id) ?? []) d = Math.max(d, depthOf(m) + 1);
    visiting.delete(id);
    depth.set(id, d);
    return d;
  };
  const columns: number[][] = [];
  for (const id of [...g.nodes.keys()].sort((a, b) => a - b)) {
    const d = depthOf(id);
    (columns[d] ??= []).push(id);
  }
  const outRank = new Map<number, number>();
  for (const [input, r] of g.outputs) {
    const rank = inputOrder.indexOf(input);
    outRank.set(r[0], Math.min(outRank.get(r[0]) ?? Infinity, rank < 0 ? inputOrder.length : rank));
  }
  const linked = new Set<number>();
  for (const l of g.links) { linked.add(l.from[0]); linked.add(l.to[0]); }
  for (const r of g.outputs.values()) linked.add(r[0]);
  const centre = new Map<number, number>();
  const placed = new Map<number, Point>();
  const width = Math.max(...[...g.nodes.keys()].map((id) => size(id).w), 0);
  const midY = out.y + out.h / 2;
  columns.forEach((ids, c) => {
    const key = (id: number): number => {
      if (c === 0) return linked.has(id) ? (outRank.get(id) ?? inputOrder.length + 1) : inputOrder.length + 2;
      const ys = (down.get(id) ?? []).map((m) => centre.get(m)).filter((y): y is number => y !== undefined);
      return ys.length ? ys.reduce((a, b) => a + b, 0) / ys.length : Infinity;
    };
    const order = [...ids].sort((a, b) => key(a) - key(b) || a - b);
    const total = order.reduce((s, id) => s + size(id).h, 0) + GAP_Y * Math.max(0, order.length - 1);
    let y = midY - total / 2;
    const x = out.x - (c + 1) * (width + GAP_X);
    for (const id of order) {
      const h = size(id).h;
      placed.set(id, [Math.round(x), Math.round(y)]);
      centre.set(id, y + h / 2);
      y += h + GAP_Y;
    }
  });
  return placed;
}
