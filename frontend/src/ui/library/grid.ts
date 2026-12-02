import { el, setAttr, setClass, setStyleVar, setText, setTitle } from '../../shell/dom';
import { frameLater } from '../context';
import type { Preset } from './data';
import { ThumbLoader } from './thumbs';

const GAP = 8;
const PAD = 12;
const NAME_H = 22;
const OVERSCAN_ROWS = 2;
const STAR = '<svg viewBox="0 0 24 24" width="12" height="12" fill="currentColor" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round" aria-hidden="true"><path d="M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8L12 16.9l-5.2 2.7 1-5.8-4.3-4.1 5.9-.9z"/></svg>';

export interface GridHooks {
  thumb(item: Preset, px: number): string | null;
  badge(item: Preset): string;
  activate(item: Preset): void;
  menu(item: Preset, x: number, y: number, keyboard: boolean): void;
  press(item: Preset, e: PointerEvent): void;
  activeChanged(item: Preset | null): void;
  scrolled(top: number): void;
}

interface Tile {
  node: HTMLElement;
  img: HTMLImageElement;
  badge: HTMLElement;
  name: HTMLElement;
  index: number;
  id: string;
  url: string | null;
  pending: (() => void) | null;
  visible: boolean;
  x: number;
  y: number;
}

let serial = 0;

export class VirtualGrid {
  readonly root: HTMLElement;
  private readonly space: HTMLElement;
  private readonly tiles: Tile[] = [];
  private readonly byNode = new WeakMap<Element, Tile>();
  private readonly loader = new ThumbLoader();
  private readonly io: IntersectionObserver;
  private readonly uid = ++serial;
  private items: readonly Preset[] = [];
  private tileW = 96;
  private cols = 1;
  private rowH = 96 + NAME_H + GAP;
  private left = PAD;
  private width = 0;
  private height = 0;
  private activeIndex = -1;
  private readonly schedule: () => void;

  constructor(private readonly hooks: GridHooks, label: string) {
    this.root = el(`<div class="fsh-lib-grid" role="listbox" tabindex="0" aria-label="${label}" data-no-i18n><div class="fsh-lib-space"></div></div>`);
    this.space = this.root.firstElementChild as HTMLElement;
    this.schedule = frameLater(() => this.render());
    this.io = new IntersectionObserver((entries) => {
      for (const e of entries) {
        const tile = this.byNode.get(e.target);
        if (!tile) continue;
        tile.visible = e.isIntersecting;
        if (tile.visible) this.load(tile);
        else this.cancel(tile);
      }
    }, { root: this.root, rootMargin: '48px 0px' });
    this.root.addEventListener('scroll', () => { this.schedule(); this.hooks.scrolled(this.root.scrollTop); }, { passive: true });
    new ResizeObserver(() => this.layout()).observe(this.root);
    this.root.addEventListener('keydown', (e) => this.key(e));
    this.root.addEventListener('pointerdown', (e) => {
      const tile = this.tileAt(e.target);
      if (!tile) return;
      this.setActive(tile.index, false);
      this.root.focus({ preventScroll: true });
      if (e.button === 0) this.hooks.press(this.items[tile.index], e);
    });
    this.root.addEventListener('dblclick', (e) => {
      const tile = this.tileAt(e.target);
      if (tile) this.hooks.activate(this.items[tile.index]);
    });
    this.root.addEventListener('contextmenu', (e) => {
      const tile = this.tileAt(e.target);
      if (!tile) return;
      e.preventDefault();
      this.setActive(tile.index, false);
      this.hooks.menu(this.items[tile.index], e.clientX, e.clientY, false);
    });
  }

  get active(): Preset | null { return this.items[this.activeIndex] ?? null; }
  get count(): number { return this.items.length; }

  setTileSize(px: number): void {
    if (px === this.tileW) return;
    const anchor = this.firstVisible();
    this.tileW = px;
    this.layout(true);
    if (anchor >= 0) this.root.scrollTop = Math.floor(anchor / this.cols) * this.rowH;
    this.render(true);
  }

  setItems(items: readonly Preset[], activeId = ''): void {
    const prev = this.active?.id ?? '';
    this.items = items;
    const want = activeId || prev;
    const i = want ? items.findIndex((p) => p.id === want) : -1;
    this.activeIndex = i;
    this.layout(true);
    this.render(true);
    this.hooks.activeChanged(this.active);
  }

  refreshItem(id: string): void {
    for (const tile of this.tiles) if (tile.id === id && tile.index >= 0) this.paint(tile, true);
  }

  scrollTo(top: number): void { this.root.scrollTop = top; this.render(); }

  focus(): void { this.root.focus({ preventScroll: true }); }

  rectOf(id: string): DOMRect | null {
    const tile = this.tiles.find((x) => x.id === id && x.index >= 0 && !x.node.hidden);
    return tile ? tile.node.getBoundingClientRect() : null;
  }

  private firstVisible(): number {
    return Math.floor(this.root.scrollTop / this.rowH) * this.cols;
  }

  private layout(force = false): void {
    const w = this.root.clientWidth;
    const h = this.root.clientHeight;
    if (!force && w === this.width && h === this.height) return;
    this.width = w;
    this.height = h;
    const inner = Math.max(this.tileW, w - PAD * 2);
    this.cols = Math.max(1, Math.floor((inner + GAP) / (this.tileW + GAP)));
    this.rowH = this.tileW + NAME_H + GAP;
    const used = this.cols * this.tileW + (this.cols - 1) * GAP;
    this.left = Math.max(PAD, Math.floor((w - used) / 2));
    const rows = Math.ceil(this.items.length / this.cols);
    setStyleVar(this.root, '--fsh-lib-tile', `${this.tileW}px`);
    setStyleVar(this.space, '--fsh-lib-space-h', `${rows ? rows * this.rowH - GAP + PAD * 2 : 0}px`);
    this.render(true);
  }

  private poolSize(): number {
    const rows = Math.ceil(this.height / this.rowH) + 1 + OVERSCAN_ROWS * 2;
    return rows * this.cols;
  }

  private ensurePool(n: number): void {
    while (this.tiles.length < n) {
      const node = el(`<div class="fsh-lib-tile" role="option" id="fsh-lib-${this.uid}-${this.tiles.length}" aria-selected="false" hidden>
<div class="fsh-lib-thumb"><img class="fsh-lib-img" alt="" draggable="false"><span class="fsh-lib-badge"></span><span class="fsh-lib-fav">${STAR}</span></div>
<div class="fsh-lib-name"></div></div>`);
      const tile: Tile = {
        node,
        img: node.querySelector('img') as HTMLImageElement,
        badge: node.querySelector('.fsh-lib-badge') as HTMLElement,
        name: node.querySelector('.fsh-lib-name') as HTMLElement,
        index: -1, id: '', url: null, pending: null, visible: false, x: -1, y: -1,
      };
      tile.img.addEventListener('load', () => { if (tile.img.getAttribute('src')) setClass(tile.img, 'is-loaded', true); });
      this.byNode.set(node, tile);
      this.tiles.push(tile);
      this.space.appendChild(node);
      this.io.observe(node);
    }
  }

  private render(rebind = false): void {
    const n = this.items.length;
    const first = Math.max(0, Math.floor((this.root.scrollTop - PAD) / this.rowH) - OVERSCAN_ROWS) * this.cols;
    const pool = this.poolSize();
    this.ensurePool(pool);
    const size = this.tiles.length;
    const last = Math.min(n, first + Math.min(pool, size));
    const used = new Set<Tile>();
    for (let i = first; i < last; i++) {
      const tile = this.tiles[i % size];
      used.add(tile);
      const changed = tile.index !== i || tile.id !== this.items[i].id;
      tile.index = i;
      this.place(tile, i);
      if (changed || rebind) this.paint(tile, changed);
      if (tile.node.hidden) tile.node.hidden = false;
    }
    for (const tile of this.tiles) {
      if (used.has(tile)) continue;
      if (!tile.node.hidden) tile.node.hidden = true;
      tile.index = -1;
      this.cancel(tile);
    }
    const act = this.tiles.find((x) => x.index === this.activeIndex && this.activeIndex >= 0);
    setAttr(this.root, 'aria-activedescendant', act ? act.node.id : null);
  }

  private place(tile: Tile, i: number): void {
    const x = this.left + (i % this.cols) * (this.tileW + GAP);
    const y = PAD + Math.floor(i / this.cols) * this.rowH;
    if (x === tile.x && y === tile.y) return;
    tile.x = x;
    tile.y = y;
    tile.node.style.transform = `translate3d(${x}px, ${y}px, 0)`;
  }

  private paint(tile: Tile, changed: boolean): void {
    const item = this.items[tile.index];
    tile.id = item.id;
    setText(tile.name, item.name);
    setTitle(tile.node, item.name);
    setText(tile.badge, this.hooks.badge(item));
    setClass(tile.node, 'is-favorite', item.favorite);
    setClass(tile.node, 'is-user', item.user);
    setAttr(tile.node, 'aria-selected', tile.index === this.activeIndex ? 'true' : 'false');
    setAttr(tile.node, 'aria-posinset', String(tile.index + 1));
    setAttr(tile.node, 'aria-setsize', String(this.items.length));
    setAttr(tile.node, 'aria-label', item.name);
    const px = Math.round(this.tileW * Math.min(window.devicePixelRatio || 1, 2));
    const url = this.hooks.thumb(item, px);
    if (url === tile.url && (!changed || tile.img.getAttribute('src') === url || tile.pending)) return;
    this.cancel(tile);
    tile.url = url;
    if (url && this.loader.isLoaded(url)) {
      setClass(tile.img, 'is-instant', true);
      tile.img.src = url;
      setClass(tile.img, 'is-loaded', true);
      return;
    }
    setClass(tile.img, 'is-loaded', false);
    setClass(tile.img, 'is-instant', false);
    if (tile.img.hasAttribute('src')) tile.img.removeAttribute('src');
    if (url && tile.visible) this.load(tile);
  }

  private load(tile: Tile): void {
    const url = tile.url;
    if (!url || tile.pending || tile.img.getAttribute('src') === url) return;
    tile.pending = this.loader.request(url, (ok) => {
      tile.pending = null;
      if (!ok || tile.url !== url) return;
      setClass(tile.img, 'is-instant', false);
      tile.img.src = url;
    });
  }

  private cancel(tile: Tile): void {
    if (!tile.pending) return;
    const stop = tile.pending;
    tile.pending = null;
    stop();
  }

  private tileAt(target: EventTarget | null): Tile | null {
    const node = target instanceof Element ? target.closest('.fsh-lib-tile') : null;
    const tile = node ? this.byNode.get(node) : undefined;
    return tile && tile.index >= 0 && tile.index < this.items.length ? tile : null;
  }

  setActive(index: number, reveal = true): void {
    const next = this.items.length ? Math.max(0, Math.min(this.items.length - 1, index)) : -1;
    if (next === this.activeIndex) { if (reveal) this.reveal(next); return; }
    this.activeIndex = next;
    for (const tile of this.tiles) if (tile.index >= 0) setAttr(tile.node, 'aria-selected', tile.index === next ? 'true' : 'false');
    if (reveal) this.reveal(next);
    this.render();
    this.hooks.activeChanged(this.active);
  }

  private reveal(i: number): void {
    if (i < 0) return;
    const top = PAD + Math.floor(i / this.cols) * this.rowH;
    const bottom = top + this.rowH - GAP;
    const st = this.root.scrollTop, vh = this.root.clientHeight;
    if (top < st + PAD) this.root.scrollTop = Math.max(0, top - PAD);
    else if (bottom > st + vh - PAD) this.root.scrollTop = bottom - vh + PAD;
  }

  private key(e: KeyboardEvent): void {
    if (e.target !== this.root || !this.items.length) return;
    const i = this.activeIndex < 0 ? 0 : this.activeIndex;
    const page = Math.max(1, Math.floor(this.root.clientHeight / this.rowH)) * this.cols;
    let next: number | null = null;
    switch (e.key) {
      case 'ArrowRight': next = this.activeIndex < 0 ? 0 : Math.min(i + 1, this.items.length - 1); break;
      case 'ArrowLeft': next = Math.max(0, i - 1); break;
      case 'ArrowDown': next = this.activeIndex < 0 ? 0 : i + this.cols < this.items.length ? i + this.cols : i; break;
      case 'ArrowUp': next = i - this.cols >= 0 ? i - this.cols : i; break;
      case 'PageDown': next = i + page; break;
      case 'PageUp': next = i - page; break;
      case 'Home': next = 0; break;
      case 'End': next = this.items.length - 1; break;
      case 'Enter': {
        const item = this.active;
        if (item) this.hooks.activate(item);
        break;
      }
      case 'ContextMenu': {
        const item = this.active;
        if (item) this.keyboardMenu(item);
        break;
      }
      case 'F10':
        if (!e.shiftKey) return;
        if (this.active) this.keyboardMenu(this.active);
        break;
      default: return;
    }
    e.preventDefault();
    e.stopPropagation();
    if (next !== null) this.setActive(next);
  }

  private keyboardMenu(item: Preset): void {
    this.reveal(this.activeIndex);
    this.render();
    const r = this.rectOf(item.id);
    this.hooks.menu(item, r ? r.left + r.width / 2 : 0, r ? r.top + r.height / 2 : 0, true);
  }
}
