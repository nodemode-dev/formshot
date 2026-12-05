import { invalidateOverlays } from '../overlay';
import type { LabelView } from './model';

export interface LabelFocus {
  material: string;
  label: LabelView;
  editable: boolean;
  shown(): boolean;
}

export interface LabelWant { material: string; id: number; fixAspect: boolean }

type Event = 'live' | 'end' | 'want';

let focus: LabelFocus | null = null;
let busy = 0;
let want: LabelWant | null = null;
const fns = new Set<(e: Event) => void>();

export function labelFocus(): LabelFocus | null {
  return focus && focus.shown() ? focus : null;
}

export function setLabelFocus(next: LabelFocus | null): void {
  const same = focus === next || (focus !== null && next !== null && focus.material === next.material && focus.label === next.label && focus.editable === next.editable);
  focus = next;
  if (!same) invalidateOverlays();
}

export function onLabelFocus(fn: (e: Event) => void): () => void {
  fns.add(fn);
  return () => { fns.delete(fn); };
}

export function labelDragging(): boolean { return busy > 0; }

export function labelDrag(on: boolean): void {
  busy = Math.max(0, busy + (on ? 1 : -1));
  if (!on && busy === 0) for (const fn of fns) fn('end');
}

export function labelLive(): void {
  invalidateOverlays();
  for (const fn of fns) fn('live');
}

export function wantLabel(w: LabelWant): void {
  want = w;
  for (const fn of fns) fn('want');
}

export function takeWant(material: string | null, has: (id: number) => boolean): LabelWant | null {
  if (!want || want.material !== material || !has(want.id)) return null;
  const w = want;
  want = null;
  return w;
}
