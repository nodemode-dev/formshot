import { setClass } from '../../shell/dom';
import { sections } from './store';

const PAGE = 'fsh-ws-page';
const SECTION = 'fsh-ws-section';
const HANDLE = '.fsh-ws-section-title, .fsh-img-sec-head';
const NOT_HANDLE = 'input, select, textarea, a[href], .fsh-img-sec-reset, .fsh-icon-btn';
const THRESHOLD_PX = 4;
const EDGE_PX = 28;
const SCROLL_STEP_PX = 14;

interface Drag {
  pointerId: number;
  startY: number;
  startScroll: number;
  sec: HTMLElement;
  host: HTMLElement;
  started: boolean;
  list: HTMLElement[];
  mids: number[];
  index: number;
  space: number;
  top: number;
  height: number;
  edgeTop: number;
  edgeBottom: number;
  target: number;
}

export class SectionOrder {
  private readonly rank = new WeakMap<HTMLElement, number>();
  private readonly counts = new WeakMap<HTMLElement, number>();
  private readonly watched = new WeakSet<HTMLElement>();
  private readonly mo = new MutationObserver((records) => this.mutated(records));
  private drag: Drag | null = null;
  private readonly onMove = (e: PointerEvent): void => this.move(e);
  private readonly onUp = (e: PointerEvent): void => this.up(e, false);
  private readonly onCancel = (e: PointerEvent): void => this.up(e, true);
  private readonly onKey = (e: KeyboardEvent): void => {
    if (e.key !== 'Escape' || !this.drag?.started) return;
    e.preventDefault();
    e.stopPropagation();
    this.finish(false);
  };

  constructor(private readonly slot: HTMLElement) {
    this.mo.observe(slot, { childList: true });
    for (const host of this.hosts()) this.watch(host);
    slot.addEventListener('pointerdown', (e) => this.down(e));
    sections.onChange(() => { for (const host of this.hosts()) for (const g of this.groups(host)) this.arrange(g); });
  }

  reset(): void { sections.set({ pages: {} }); }

  hasCustomOrder(): boolean { return Object.keys(sections.value.pages).length > 0; }

  private hosts(): HTMLElement[] {
    return Array.from(this.slot.children).filter((c): c is HTMLElement => c instanceof HTMLElement && c.classList.contains(PAGE));
  }

  private secs(group: HTMLElement): HTMLElement[] {
    return Array.from(group.children).filter((c): c is HTMLElement => c instanceof HTMLElement && c.classList.contains(SECTION));
  }

  private groups(host: HTMLElement): HTMLElement[] {
    const out = new Set<HTMLElement>();
    for (const s of Array.from(host.querySelectorAll<HTMLElement>(`.${SECTION}`))) {
      const parent = s.parentElement;
      if (parent && !parent.closest(`.${SECTION}`)) out.add(parent);
    }
    return [...out];
  }

  private groupKey(group: HTMLElement): string {
    const page = group.closest<HTMLElement>(`.${PAGE}`)?.dataset.page ?? '';
    return group.classList.contains(PAGE) ? page : `${page}/${group.classList[0] ?? 'group'}`;
  }

  private watch(host: HTMLElement): void {
    if (this.watched.has(host)) return;
    this.watched.add(host);
    this.mo.observe(host, { childList: true, subtree: true });
    this.settle(host);
  }

  private settle(host: HTMLElement): void {
    for (const g of this.groups(host)) {
      setClass(g, 'fsh-wsp-sortable', this.secs(g).length > 1);
      if (this.stamp(g) && this.drag?.host !== g) this.arrange(g);
    }
  }

  private mutated(records: MutationRecord[]): void {
    const touched = new Set<HTMLElement>();
    for (const r of records) {
      if (r.target === this.slot) {
        for (const n of Array.from(r.addedNodes)) if (n instanceof HTMLElement && n.classList.contains(PAGE)) this.watch(n);
        continue;
      }
      for (const n of Array.from(r.addedNodes)) {
        if (!(n instanceof HTMLElement) || !(n.classList.contains(SECTION) || n.querySelector(`.${SECTION}`))) continue;
        const host = n.closest<HTMLElement>(`.${PAGE}`);
        if (host && host.parentElement === this.slot) touched.add(host);
      }
    }
    for (const host of touched) this.settle(host);
  }

  private stamp(host: HTMLElement): boolean {
    let n = this.counts.get(host) ?? 0;
    let added = false;
    for (const s of this.secs(host)) {
      if (this.rank.has(s)) continue;
      this.rank.set(s, n);
      s.dataset.orderKey = s.dataset.section ? `s:${s.dataset.section}` : `n${n}`;
      n += 1;
      added = true;
    }
    this.counts.set(host, n);
    return added;
  }

  private wanted(host: HTMLElement): HTMLElement[] {
    const natural = this.secs(host).sort((a, b) => (this.rank.get(a) ?? 0) - (this.rank.get(b) ?? 0));
    const stored = sections.value.pages[this.groupKey(host)];
    if (!stored?.length) return natural;
    const at = new Map(stored.map((k, i) => [k, i]));
    const known = natural.filter((s) => at.has(s.dataset.orderKey ?? '')).sort((a, b) => (at.get(a.dataset.orderKey ?? '') ?? 0) - (at.get(b.dataset.orderKey ?? '') ?? 0));
    return natural.map((s) => (at.has(s.dataset.orderKey ?? '') ? known.shift() ?? s : s));
  }

  private arrange(host: HTMLElement): void {
    const want = this.wanted(host);
    const cur = this.secs(host);
    if (want.every((s, i) => cur[i] === s)) return;
    const focused = document.activeElement;
    for (let i = 0; i < want.length; i += 1) {
      if (cur[i] === want[i]) continue;
      host.insertBefore(want[i], cur[i]);
      cur.splice(cur.indexOf(want[i]), 1);
      cur.splice(i, 0, want[i]);
    }
    if (focused instanceof HTMLElement && focused !== document.activeElement && focused.isConnected) focused.focus({ preventScroll: true });
  }

  private down(e: PointerEvent): void {
    if (e.button !== 0 || this.drag || !(e.target instanceof Element)) return;
    const handle = e.target.closest<HTMLElement>(HANDLE);
    if (!handle || e.target.closest(NOT_HANDLE)) return;
    let sec = handle.closest<HTMLElement>(`.${SECTION}`);
    while (sec?.parentElement?.closest(`.${SECTION}`)) sec = sec.parentElement.closest<HTMLElement>(`.${SECTION}`);
    const host = sec?.parentElement;
    if (!sec || !host || !host.closest(`.${PAGE}`) || !this.slot.contains(host) || this.secs(host).length < 2) return;
    this.drag = {
      pointerId: e.pointerId, startY: e.clientY, startScroll: this.slot.scrollTop, sec, host, started: false,
      list: [], mids: [], index: 0, space: 0, top: 0, height: 0, edgeTop: 0, edgeBottom: 0, target: 0,
    };
    window.addEventListener('pointermove', this.onMove, true);
    window.addEventListener('pointerup', this.onUp, true);
    window.addEventListener('pointercancel', this.onCancel, true);
    window.addEventListener('keydown', this.onKey, true);
  }

  private begin(d: Drag): void {
    d.started = true;
    d.list = this.secs(d.host).filter((s) => !s.hidden && s.offsetParent !== null);
    d.index = d.list.indexOf(d.sec);
    const scroll = this.slot.scrollTop;
    const rects = d.list.map((s) => s.getBoundingClientRect());
    d.mids = rects.map((r) => r.top + scroll + r.height / 2);
    const r = rects[d.index];
    d.top = r.top + scroll;
    d.height = r.height;
    const next = rects[d.index + 1], prev = rects[d.index - 1];
    d.space = Math.round(next ? next.top - r.top : prev ? r.bottom - prev.bottom : r.height);
    const box = this.slot.getBoundingClientRect();
    d.edgeTop = box.top + EDGE_PX;
    d.edgeBottom = box.bottom - EDGE_PX;
    d.target = d.index;
    capturePointer(d.sec, d.pointerId, true);
    setClass(d.sec, 'is-dragging', true);
    setClass(d.host, 'is-reordering', true);
  }

  private move(e: PointerEvent): void {
    const d = this.drag;
    if (!d || e.pointerId !== d.pointerId) return;
    if (!d.started) {
      if (Math.abs(e.clientY - d.startY) < THRESHOLD_PX) return;
      this.begin(d);
    }
    e.preventDefault();
    if (e.clientY < d.edgeTop) this.slot.scrollTop -= SCROLL_STEP_PX;
    else if (e.clientY > d.edgeBottom) this.slot.scrollTop += SCROLL_STEP_PX;
    const dy = Math.round(e.clientY - d.startY + (this.slot.scrollTop - d.startScroll));
    const top = d.top + dy, bottom = top + d.height;
    let target = 0;
    for (let j = 0; j < d.list.length; j += 1) {
      if (j < d.index ? d.mids[j] < top : j > d.index && d.mids[j] < bottom) target += 1;
    }
    d.target = target;
    d.sec.style.transform = `translateY(${dy}px)`;
    for (let j = 0; j < d.list.length; j += 1) {
      if (j === d.index) continue;
      const shift = j > d.index && j <= target ? -d.space : j < d.index && j >= target ? d.space : 0;
      const value = shift ? `translateY(${shift}px)` : '';
      if (d.list[j].style.transform !== value) d.list[j].style.transform = value;
    }
  }

  private up(e: PointerEvent, cancel: boolean): void {
    const d = this.drag;
    if (!d || e.pointerId !== d.pointerId) return;
    if (d.started) {
      window.addEventListener('click', swallow, true);
      window.setTimeout(() => window.removeEventListener('click', swallow, true), 0);
    }
    this.finish(!cancel);
  }

  private finish(commit: boolean): void {
    const d = this.drag;
    if (!d) return;
    this.drag = null;
    window.removeEventListener('pointermove', this.onMove, true);
    window.removeEventListener('pointerup', this.onUp, true);
    window.removeEventListener('pointercancel', this.onCancel, true);
    window.removeEventListener('keydown', this.onKey, true);
    if (!d.started) return;
    for (const s of d.list) if (s.style.transform) s.style.transform = '';
    setClass(d.sec, 'is-dragging', false);
    setClass(d.host, 'is-reordering', false);
    capturePointer(d.sec, d.pointerId, false);
    if (!commit || d.target === d.index) return;
    const others = d.list.filter((s) => s !== d.sec);
    const focused = document.activeElement;
    if (d.target < others.length) d.host.insertBefore(d.sec, others[d.target]);
    else others[others.length - 1].after(d.sec);
    if (focused instanceof HTMLElement && focused !== document.activeElement && focused.isConnected) focused.focus({ preventScroll: true });
    const keys = this.secs(d.host).map((s) => s.dataset.orderKey ?? '').filter(Boolean);
    sections.set({ pages: { ...sections.value.pages, [this.groupKey(d.host)]: keys } });
  }
}

function capturePointer(node: HTMLElement, id: number, on: boolean): void {
  try {
    if (on) node.setPointerCapture(id);
    else if (node.hasPointerCapture(id)) node.releasePointerCapture(id);
  } catch {
    return;
  }
}

function swallow(e: MouseEvent): void {
  e.preventDefault();
  e.stopPropagation();
  window.removeEventListener('click', swallow, true);
}
