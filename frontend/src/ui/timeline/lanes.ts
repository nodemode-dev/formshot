import { el, patchList, q, setAttr, setClass, setStyleVar, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { glyph } from './glyphs';
import { CMD, fieldText, INTERP_LABEL, INTERPS, objectName, seconds, snapTime, trackSignature, type Interp, type KeyInfo, type TrackInfo } from './model';
import type { Timeline } from './panel';
import { Popover } from './popover';
import { fraction, timeAt } from './view';

const DRAG_SLOP_PX = 3;
const HOLD_MS = 1500;

const keyId = (track: string, key: string): string => `${track}\n${key}`;

interface Drag { pointer: number; x0: number; track: string; key: string; node: HTMLElement; area: HTMLElement; moved: boolean; time: number }

export class Lanes {
  readonly selected = new Set<string>();
  private readonly held = new Map<string, { time: number; until: number }>();
  private readonly menu: Popover;
  private menuFor: { track: string; key: string } | null = null;
  private drag: Drag | null = null;
  private readonly laneFns = new Set<(lane: HTMLElement, track: TrackInfo, changed: boolean) => void>();

  constructor(private readonly tl: Timeline) {
    this.menu = new Popover('fsh-tl-menu', 'Key', 'menu');
    this.menu.root.innerHTML = `<p class="fsh-tl-menu-title">Interpolation to the next key</p>
${INTERPS.map((i) => `<button type="button" role="menuitemradio" class="fsh-tl-menu-item" data-interp="${i}" aria-checked="false"><span class="fsh-tl-shape" data-interp="${i}"></span><span>${INTERP_LABEL[i]}</span></button>`).join('')}
<div class="fsh-tl-menu-sep" role="separator"></div>
<button type="button" role="menuitem" class="fsh-tl-menu-item" data-act="seek"><span class="fsh-tl-shape is-blank"></span><span>Go to this key</span></button>
<button type="button" role="menuitem" class="fsh-tl-menu-item" data-act="delete"><span class="fsh-tl-shape is-blank"></span><span class="fsh-tl-menu-delete">Delete the selected keys</span></button>`;
    this.menu.root.addEventListener('click', (e) => this.menuClick(e));
    this.listen();
    tl.store.onChange((what) => { if (what === 'status') this.sync(); });
    tl.player.onChange(() => this.paintNow());
    tl.ws.client.onSummary(() => this.sync());
    this.sync();
  }

  onLane(fn: (lane: HTMLElement, track: TrackInfo, changed: boolean) => void): void { this.laneFns.add(fn); }

  track(id: string): TrackInfo | undefined { return this.tl.store.status.tracks.find((x) => x.id === id); }

  sync(): void {
    const s = this.tl.store.status;
    const live = new Set<string>();
    for (const tr of s.tracks) for (const k of tr.keys) live.add(keyId(tr.id, k.id));
    for (const k of [...this.selected]) if (!live.has(k)) this.selected.delete(k);
    patchList(this.tl.view.lanes, s.tracks, {
      key: (tr) => tr.id,
      create: (tr) => this.createLane(tr),
      update: (node, tr) => this.updateLane(node, tr),
    });
    this.paintNow();
  }

  private createLane(tr: TrackInfo): HTMLElement {
    const node = el(`<div class="fsh-tl-row fsh-tl-lane">
<div class="fsh-tl-lanehead">
  <span class="fsh-tl-lane-name"><span class="fsh-tl-lane-obj" data-no-i18n></span><span class="fsh-tl-lane-field"></span></span>
  <span class="fsh-tl-lane-tools"><button type="button" class="fsh-tl-mini" data-act="curve" aria-pressed="false" title="Show the curve" aria-label="Show the curve">${glyph('curve', 14)}</button><button type="button" class="fsh-tl-mini" data-act="remove-track" title="Remove this track" aria-label="Remove this track">${glyph('remove', 14)}</button></span>
</div>
<div class="fsh-tl-track"><canvas class="fsh-tl-curve" aria-hidden="true" hidden></canvas><div class="fsh-tl-keys"></div></div>
</div>`);
    node.dataset.track = tr.id;
    this.updateLane(node, tr);
    return node;
  }

  private updateLane(node: HTMLElement, tr: TrackInfo): void {
    const summary = this.tl.ws.client.summary;
    const s = this.tl.store.status;
    const obj = objectName(tr.target, summary);
    const field = t(fieldText(tr.target));
    const sig = `${trackSignature(tr)}|${obj}|${field}|${s.start}|${s.end}|${s.fps}`;
    const changed = node.dataset.sig !== sig;
    if (changed) {
      node.dataset.sig = sig;
      setText(q(node, '.fsh-tl-lane-obj'), obj);
      setText(q(node, '.fsh-tl-lane-field'), field);
      setTitle(q(node, '.fsh-tl-lane-name'), tr.valid ? `${obj}: ${field}` : t('{name}: its object is gone, so this track does nothing', { name: `${obj}: ${field}` }));
      setClass(node, 'is-invalid', !tr.valid);
      patchList(q(node, '.fsh-tl-keys'), tr.keys, {
        key: (k) => k.id,
        create: (k) => this.createKey(tr, k),
        update: (n, k) => this.updateKey(n, tr, k),
      });
    }
    for (const fn of this.laneFns) fn(node, tr, changed);
  }

  private createKey(tr: TrackInfo, k: KeyInfo): HTMLElement {
    const n = el('<div class="fsh-tl-key" role="button" tabindex="-1"></div>');
    n.dataset.track = tr.id;
    this.updateKey(n, tr, k);
    return n;
  }

  private updateKey(n: HTMLElement, tr: TrackInfo, k: KeyInfo): void {
    const id = keyId(tr.id, k.id);
    const h = this.held.get(id);
    let time = k.time;
    if (h) {
      if (Math.abs(h.time - k.time) < 1e-4 || performance.now() > h.until) this.held.delete(id);
      else time = h.time;
    }
    if (this.drag && this.drag.track === tr.id && this.drag.key === k.id) time = this.drag.time;
    setStyleVar(n, '--f', String(fraction(this.tl.store.status, time)));
    setAttr(n, 'data-interp', k.interpolation);
    const label = t('Key at {time}, {how}', { time: seconds(k.time), how: t(INTERP_LABEL[k.interpolation]) });
    setAttr(n, 'aria-label', label);
    setTitle(n, label);
  }

  paintNow(): void {
    const s = this.tl.store.status;
    const now = this.tl.player.displayTime();
    const half = 0.5 / s.fps;
    for (const n of this.tl.view.lanes.querySelectorAll<HTMLElement>('.fsh-tl-key')) {
      const tr = n.dataset.track ?? '';
      const kid = n.dataset.key ?? '';
      const key = this.track(tr)?.keys.find((k) => k.id === kid);
      setClass(n, 'is-now', key !== undefined && Math.abs(key.time - now) <= half);
      setClass(n, 'is-sel', this.selected.has(keyId(tr, kid)));
    }
  }

  private selectOnly(track: string, key: string): void {
    this.selected.clear();
    this.selected.add(keyId(track, key));
    this.paintNow();
  }

  selectedKeys(): { track: string; key: string }[] {
    return [...this.selected].map((k) => { const [track, key] = k.split('\n'); return { track, key }; });
  }

  async deleteSelected(): Promise<void> {
    const keys = this.selectedKeys();
    if (!keys.length || !this.tl.ws.canRun(CMD.removeKey)) return;
    this.selected.clear();
    await this.tl.edits.group(keys.map(({ track, key }) => [CMD.removeKey, { track, key }] as const));
  }

  private async setInterp(how: Interp): Promise<void> {
    const keys = this.selectedKeys();
    if (!keys.length) return;
    await this.tl.edits.group(keys.map(({ track, key }) => [CMD.setKey, { track, key, interpolation: how }] as const));
  }

  private openMenu(track: string, key: string, at: { x: number; y: number }, anchor: HTMLElement): void {
    if (!this.selected.has(keyId(track, key))) this.selectOnly(track, key);
    this.menuFor = { track, key };
    const k = this.track(track)?.keys.find((x) => x.id === key);
    for (const b of this.menu.root.querySelectorAll<HTMLElement>('[data-interp]')) {
      if (b.tagName === 'BUTTON') setAttr(b, 'aria-checked', b.dataset.interp === k?.interpolation ? 'true' : 'false');
    }
    const many = this.selected.size > 1;
    setText(q(this.menu.root, '.fsh-tl-menu-delete'), many ? t('Delete the {n} selected keys', { n: this.selected.size }) : t('Delete this key'));
    this.menu.open(anchor, at);
  }

  private menuClick(e: MouseEvent): void {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button');
    if (!b) return;
    const target = this.menuFor;
    this.menu.close();
    if (b.dataset.interp) { void this.setInterp(b.dataset.interp as Interp); return; }
    if (b.dataset.act === 'delete') { void this.deleteSelected(); return; }
    if (b.dataset.act === 'seek' && target) {
      const k = this.track(target.track)?.keys.find((x) => x.id === target.key);
      if (k) this.tl.player.scrub(k.time);
    }
  }

  private listen(): void {
    const lanes = this.tl.view.lanes;
    lanes.addEventListener('pointerdown', (e) => {
      if (e.button !== 0) return;
      const keyNode = (e.target as HTMLElement).closest<HTMLElement>('.fsh-tl-key');
      if (!keyNode) {
        if ((e.target as HTMLElement).closest('.fsh-tl-track') && !e.shiftKey && !e.ctrlKey && !e.metaKey) { this.selected.clear(); this.paintNow(); }
        return;
      }
      const track = keyNode.dataset.track ?? '';
      const key = keyNode.dataset.key ?? '';
      const id = keyId(track, key);
      this.tl.focus();
      e.preventDefault();
      if (e.shiftKey || e.ctrlKey || e.metaKey) {
        if (this.selected.has(id)) this.selected.delete(id);
        else this.selected.add(id);
        this.paintNow();
        return;
      }
      if (!this.selected.has(id)) this.selectOnly(track, key);
      const k = this.track(track)?.keys.find((x) => x.id === key);
      if (!k || !this.tl.ws.canRun(CMD.moveKey)) return;
      keyNode.setPointerCapture(e.pointerId);
      this.drag = { pointer: e.pointerId, x0: e.clientX, track, key, node: keyNode, area: keyNode.closest<HTMLElement>('.fsh-tl-track') as HTMLElement, moved: false, time: k.time };
    });
    lanes.addEventListener('pointermove', (e) => {
      const d = this.drag;
      if (!d || e.pointerId !== d.pointer) return;
      if (!d.moved && Math.abs(e.clientX - d.x0) < DRAG_SLOP_PX) return;
      if (!d.moved) { d.moved = true; setClass(d.node, 'is-drag', true); this.selectOnly(d.track, d.key); }
      const s = this.tl.store.status;
      let time = timeAt(s, d.area, e.clientX);
      time = e.altKey ? Math.min(s.end, Math.max(s.start, time)) : snapTime(s, time);
      if (Math.abs(time - d.time) < 1e-6) return;
      d.time = time;
      setStyleVar(d.node, '--f', String(fraction(s, time)));
      setTitle(d.node, seconds(time));
      this.tl.edits.live(`move:${d.track}:${d.key}`, CMD.moveKey, { track: d.track, key: d.key, time });
    });
    const end = (e: PointerEvent): void => {
      const d = this.drag;
      if (!d || e.pointerId !== d.pointer) return;
      this.drag = null;
      setClass(d.node, 'is-drag', false);
      if (!d.moved) return;
      this.held.set(keyId(d.track, d.key), { time: d.time, until: performance.now() + HOLD_MS });
      void this.tl.edits.commit(`move:${d.track}:${d.key}`, CMD.moveKey, e.type === 'pointerup' ? { track: d.track, key: d.key, time: d.time } : null)
        .then(() => this.tl.store.schedule(0));
    };
    lanes.addEventListener('pointerup', end);
    lanes.addEventListener('pointercancel', end);
    lanes.addEventListener('dblclick', (e) => {
      const keyNode = (e.target as HTMLElement).closest<HTMLElement>('.fsh-tl-key');
      const k = keyNode ? this.track(keyNode.dataset.track ?? '')?.keys.find((x) => x.id === keyNode.dataset.key) : undefined;
      if (k) this.tl.player.scrub(k.time);
    });
    lanes.addEventListener('contextmenu', (e) => {
      const keyNode = (e.target as HTMLElement).closest<HTMLElement>('.fsh-tl-key');
      if (!keyNode) return;
      e.preventDefault();
      this.openMenu(keyNode.dataset.track ?? '', keyNode.dataset.key ?? '', { x: e.clientX, y: e.clientY }, keyNode);
    });
    lanes.addEventListener('keydown', (e) => {
      const keyNode = (e.target as HTMLElement).closest<HTMLElement>('.fsh-tl-key');
      if (!keyNode || (e.key !== 'Enter' && e.key !== 'ContextMenu')) return;
      e.preventDefault();
      const r = keyNode.getBoundingClientRect();
      this.openMenu(keyNode.dataset.track ?? '', keyNode.dataset.key ?? '', { x: r.left, y: r.top }, keyNode);
    });
    lanes.addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act="remove-track"]');
      const lane = b?.closest<HTMLElement>('.fsh-tl-lane');
      if (!b || !lane?.dataset.track || !this.tl.ws.canRun(CMD.removeTrack)) return;
      void this.tl.edits.once(CMD.removeTrack, { track: lane.dataset.track });
    });
  }
}
