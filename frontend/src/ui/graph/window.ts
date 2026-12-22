import { el, q, setText } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';

export interface Box { x: number; y: number; w: number; h: number }

const STORE = 'formshot.graph.window';
const MIN_W = 520;
const MIN_H = 360;
const EDGES = ['n', 's', 'e', 'w', 'ne', 'nw', 'se', 'sw'] as const;

function stored(key: string): Box | null {
  try {
    const v = JSON.parse(sessionStorage.getItem(key) ?? 'null') as Partial<Box> | null;
    if (v && [v.x, v.y, v.w, v.h].every((n) => typeof n === 'number' && Number.isFinite(n))) return v as Box;
  } catch { return null; }
  return null;
}

export class EditorWindow {
  readonly root: HTMLElement;
  readonly body: HTMLElement;
  readonly tools: HTMLElement;
  readonly status: HTMLElement;
  private readonly title: HTMLElement;
  private box: Box;
  private before: Element | null = null;
  onClose: (() => void) | null = null;

  constructor(host: HTMLElement, private readonly store = STORE, titleId = 'fsh-graph-title', first?: () => Box) {
    this.root = el(`<section class="fsh-graph-win" role="dialog" aria-modal="false" aria-labelledby="${titleId}" hidden>
<header class="fsh-graph-head">
<span class="fsh-graph-grip" aria-hidden="true"></span>
<h2 class="fsh-graph-title" id="${titleId}"></h2>
<div class="fsh-graph-tools"></div>
<button type="button" class="fsh-icon-btn fsh-graph-close" aria-label="${t('Close')}" title="${t('Close')} (Esc)">${icon('close', 16)}</button>
</header>
<div class="fsh-graph-body"></div>
<footer class="fsh-graph-status" aria-live="polite"></footer>
${EDGES.map((e) => `<span class="fsh-graph-edge is-${e}" data-edge="${e}" aria-hidden="true"></span>`).join('')}
</section>`);
    this.title = q(this.root, '.fsh-graph-title');
    this.body = q(this.root, '.fsh-graph-body');
    this.tools = q(this.root, '.fsh-graph-tools');
    this.status = q(this.root, '.fsh-graph-status');
    this.box = this.clamp(stored(this.store) ?? (first ?? this.initial)());
    this.place();
    host.appendChild(this.root);
    q(this.root, '.fsh-graph-close').addEventListener('click', () => this.close());
    this.listen();
    window.addEventListener('resize', () => { if (!this.root.hidden) { this.box = this.fit(this.clamp(this.box)); this.place(); } });
  }

  get open(): boolean { return !this.root.hidden; }
  get rect(): Box { return { ...this.box }; }

  setTitle(text: string): void { setText(this.title, text); }

  show(): void {
    if (!this.root.hidden) return;
    this.before = document.activeElement;
    this.box = this.fit(this.clamp(this.box));
    this.place();
    this.root.hidden = false;
  }

  close(): void {
    if (this.root.hidden) return;
    this.root.hidden = true;
    this.onClose?.();
    if (this.before instanceof HTMLElement && this.before.isConnected) this.before.focus();
  }

  private initial(): Box {
    const w = Math.max(MIN_W, Math.round(window.innerWidth * 0.72));
    const h = Math.max(MIN_H, Math.round(window.innerHeight * 0.7));
    return { x: Math.round((window.innerWidth - w) / 2), y: Math.round((window.innerHeight - h) / 2), w, h };
  }

  private clamp(b: Box): Box {
    const vw = window.innerWidth, vh = window.innerHeight;
    const w = Math.min(Math.max(MIN_W, b.w), Math.max(MIN_W, vw));
    const h = Math.min(Math.max(MIN_H, b.h), Math.max(MIN_H, vh));
    const x = Math.min(Math.max(b.x, 40 - w), vw - 40);
    const y = Math.min(Math.max(b.y, 0), vh - 36);
    return { x: Math.round(x), y: Math.round(y), w: Math.round(w), h: Math.round(h) };
  }

  private fit(b: Box): Box {
    const h = Math.max(MIN_H, Math.min(b.h, window.innerHeight - b.y));
    return { ...b, h, y: Math.max(0, Math.min(b.y, window.innerHeight - h)) };
  }

  private place(): void {
    const s = this.root.style;
    const tr = `translate(${this.box.x}px, ${this.box.y}px)`;
    if (s.transform !== tr) s.transform = tr;
    if (s.width !== `${this.box.w}px`) s.width = `${this.box.w}px`;
    if (s.height !== `${this.box.h}px`) s.height = `${this.box.h}px`;
  }

  private save(): void {
    try { sessionStorage.setItem(this.store, JSON.stringify(this.box)); } catch { return; }
  }

  private listen(): void {
    const head = q(this.root, '.fsh-graph-head');
    let mode: string | null = null;
    let start = { x: 0, y: 0 };
    let from: Box = this.box;
    let pointer = -1;
    const down = (e: PointerEvent, m: string, target: HTMLElement): void => {
      if (e.button !== 0) return;
      mode = m;
      pointer = e.pointerId;
      start = { x: e.clientX, y: e.clientY };
      from = { ...this.box };
      target.setPointerCapture(e.pointerId);
      e.preventDefault();
    };
    head.addEventListener('pointerdown', (e) => {
      if ((e.target as HTMLElement).closest('button, input, select')) return;
      down(e, 'move', head);
    });
    for (const edge of this.root.querySelectorAll<HTMLElement>('.fsh-graph-edge')) {
      edge.addEventListener('pointerdown', (e) => down(e, edge.dataset.edge ?? 'se', edge));
    }
    const move = (e: PointerEvent): void => {
      if (e.pointerId !== pointer || !mode) return;
      const dx = e.clientX - start.x, dy = e.clientY - start.y;
      const b = { ...from };
      if (mode === 'move') { b.x += dx; b.y += dy; }
      else {
        if (mode.includes('e')) b.w = Math.max(MIN_W, from.w + dx);
        if (mode.includes('s')) b.h = Math.max(MIN_H, from.h + dy);
        if (mode.includes('w')) { b.w = Math.max(MIN_W, from.w - dx); b.x = from.x + from.w - b.w; }
        if (mode.includes('n')) { b.h = Math.max(MIN_H, from.h - dy); b.y = from.y + from.h - b.h; }
      }
      this.box = this.clamp(b);
      this.place();
    };
    const up = (e: PointerEvent): void => {
      if (e.pointerId !== pointer) return;
      pointer = -1;
      mode = null;
      this.save();
    };
    this.root.addEventListener('pointermove', move);
    this.root.addEventListener('pointerup', up);
    this.root.addEventListener('pointercancel', up);
    head.addEventListener('dblclick', (e) => {
      if ((e.target as HTMLElement).closest('button')) return;
      const vw = window.innerWidth, vh = window.innerHeight;
      const full = this.box.w >= vw - 16 && this.box.h >= vh - 16;
      this.box = this.clamp(full ? this.initial() : { x: 8, y: 8, w: vw - 16, h: vh - 16 });
      this.place();
      this.save();
    });
  }
}
