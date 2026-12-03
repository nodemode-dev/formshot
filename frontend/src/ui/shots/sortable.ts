import { setAttr, setClass } from '../../shell/dom';

export interface SortOptions {
  item: string;
  handle?: string;
  axis: 'x' | 'y';
  type: string;
  onMove: (key: string, index: number) => void;
}

export function moveIndex(keys: readonly string[], key: string, target: string, after: boolean): number {
  const from = keys.indexOf(key);
  let to = keys.indexOf(target) + (after ? 1 : 0);
  if (from >= 0 && from < to) to -= 1;
  return Math.max(0, to);
}

export function sortable(list: HTMLElement, o: SortOptions): () => void {
  let dragging: HTMLElement | null = null;
  let mark: HTMLElement | null = null;
  const items = (): HTMLElement[] => Array.from(list.querySelectorAll<HTMLElement>(`:scope > ${o.item}`));
  const clearMark = (): void => {
    if (!mark) return;
    setClass(mark, 'is-drop-before', false);
    setClass(mark, 'is-drop-after', false);
    mark = null;
  };
  const hit = (e: DragEvent): { node: HTMLElement; after: boolean } | null => {
    const node = (e.target as HTMLElement | null)?.closest<HTMLElement>(o.item);
    if (!node || node.parentElement !== list) return null;
    const r = node.getBoundingClientRect();
    const after = o.axis === 'y' ? e.clientY > r.top + r.height / 2 : e.clientX > r.left + r.width / 2;
    return { node, after };
  };

  const down = (e: PointerEvent): void => {
    const node = (e.target as HTMLElement).closest<HTMLElement>(o.item);
    if (!node || node.parentElement !== list || node.dataset.editing === 'true') return;
    if (o.handle && !(e.target as HTMLElement).closest(o.handle)) return;
    setAttr(node, 'draggable', 'true');
  };
  const start = (e: DragEvent): void => {
    const node = (e.target as HTMLElement).closest<HTMLElement>(o.item);
    if (!node || node.parentElement !== list || !node.dataset.key) return;
    dragging = node;
    setClass(node, 'is-dragging', true);
    if (e.dataTransfer) {
      e.dataTransfer.effectAllowed = 'move';
      e.dataTransfer.setData(o.type, node.dataset.key);
      e.dataTransfer.setData('text/plain', node.dataset.key);
    }
  };
  const over = (e: DragEvent): void => {
    if (!dragging) return;
    const h = hit(e);
    e.preventDefault();
    if (e.dataTransfer) e.dataTransfer.dropEffect = 'move';
    if (!h || h.node === dragging) { clearMark(); return; }
    if (mark !== h.node) clearMark();
    mark = h.node;
    setClass(h.node, 'is-drop-before', !h.after);
    setClass(h.node, 'is-drop-after', h.after);
  };
  const drop = (e: DragEvent): void => {
    if (!dragging) return;
    e.preventDefault();
    const h = hit(e);
    const key = dragging.dataset.key ?? '';
    finish();
    if (!h || !h.node.dataset.key || h.node.dataset.key === key) return;
    const keys = items().map((n) => n.dataset.key ?? '');
    const index = moveIndex(keys, key, h.node.dataset.key, h.after);
    if (index !== keys.indexOf(key)) o.onMove(key, index);
  };
  const finish = (): void => {
    clearMark();
    if (dragging) { setClass(dragging, 'is-dragging', false); setAttr(dragging, 'draggable', null); }
    dragging = null;
  };
  const leave = (e: DragEvent): void => { if (!list.contains(e.relatedTarget as Node | null)) clearMark(); };
  const up = (e: PointerEvent): void => {
    const node = (e.target as HTMLElement).closest<HTMLElement>(o.item);
    if (node && !dragging) setAttr(node, 'draggable', null);
  };

  list.addEventListener('pointerdown', down);
  list.addEventListener('pointerup', up);
  list.addEventListener('dragstart', start);
  list.addEventListener('dragover', over);
  list.addEventListener('dragleave', leave);
  list.addEventListener('drop', drop);
  list.addEventListener('dragend', finish);
  return () => {
    list.removeEventListener('pointerdown', down);
    list.removeEventListener('pointerup', up);
    list.removeEventListener('dragstart', start);
    list.removeEventListener('dragover', over);
    list.removeEventListener('dragleave', leave);
    list.removeEventListener('drop', drop);
    list.removeEventListener('dragend', finish);
  };
}
