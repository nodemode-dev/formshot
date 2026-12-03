import { el, q, setAttr, setClass, setDisabled, setStyleVar, setText, setTitle, textFieldFocused } from '../../shell/dom';
import { refreshState } from '../../shell/registry';
import { t } from '../../i18n';
import { NumberField } from '../number-field';
import type { Workspace } from '../context';
import { Curves } from './curves';
import { TimelineEdits } from './edits';
import { glyph } from './glyphs';
import { Keying } from './keying';
import { Lanes } from './lanes';
import { CMD, frameOf, hasAnimation, lastFrame, seconds } from './model';
import { Player } from './player';
import { Rigs } from './rigs';
import { TimelineStore } from './store';
import { TrackView } from './view';

const OPEN_KEY = 'formshot.timeline.open';
const HEAD_PX = 34;
const BODY_PX = 190;

export class Timeline {
  readonly store: TimelineStore;
  readonly player: Player;
  readonly edits: TimelineEdits;
  readonly root: HTMLElement;
  readonly view: TrackView;
  readonly lanes: Lanes;
  readonly keying: Keying;
  readonly rigs: Rigs;
  open: boolean;
  private slot: HTMLElement | null = null;
  private readonly fps: NumberField;
  private readonly from: NumberField;
  private readonly to: NumberField;
  private readonly openFns = new Set<() => void>();

  constructor(readonly ws: Workspace) {
    this.store = new TimelineStore(ws);
    this.player = new Player(ws, this.store);
    this.edits = new TimelineEdits(ws);
    let stored: string | null = null;
    try { stored = localStorage.getItem(OPEN_KEY); } catch { stored = null; }
    this.open = stored === 'open';
    this.root = el(`<div class="fsh-tl" tabindex="-1">
<div class="fsh-tl-head" role="toolbar" aria-label="Timeline">
  <button class="fsh-ws-tool fsh-tl-fold" type="button" aria-expanded="false" title="Show or hide the timeline" aria-label="Show or hide the timeline">${glyph('chevron')}</button>
  <span class="fsh-tl-title">Timeline</span>
  <div class="fsh-tl-stack">
    <div class="fsh-tl-transport">
      <button class="fsh-ws-tool" type="button" data-act="start" title="Jump to start" aria-label="Jump to start">${glyph('toStart')}</button>
      <button class="fsh-ws-tool" type="button" data-act="back" title="Previous frame" aria-label="Previous frame">${glyph('stepBack')}</button>
      <button class="fsh-ws-tool fsh-tl-play" type="button" data-act="play" title="Play" aria-label="Play" aria-pressed="false">${glyph('play')}${glyph('pause')}</button>
      <button class="fsh-ws-tool" type="button" data-act="forward" title="Next frame" aria-label="Next frame">${glyph('stepForward')}</button>
      <button class="fsh-ws-tool" type="button" data-act="end" title="Jump to end" aria-label="Jump to end">${glyph('toEnd')}</button>
      <button class="fsh-ws-tool" type="button" data-act="loop" title="Loop playback" aria-label="Loop playback" aria-pressed="true">${glyph('loop')}</button>
    </div>
    <button class="fsh-btn fsh-tl-animate" type="button" data-act="animate">${glyph('key', 14)}<span>Animate</span></button>
  </div>
  <div class="fsh-tl-readout" role="status"><span class="fsh-tl-readout-label">Frame</span><span class="fsh-tl-frame fsh-tabular" data-no-i18n></span><span class="fsh-tl-time fsh-tabular" data-no-i18n></span></div>
  <div class="fsh-tl-fields"></div>
  <span class="fsh-tl-gap"></span>
  <div class="fsh-tl-menus"></div>
</div>
<div class="fsh-tl-body"></div>
</div>`);
    this.fps = new NumberField({ label: 'Rate', unit: 'fps', min: 1, max: 240, step: 1, onInput: (v) => this.setRange('fps', v, false), onCommit: (v) => this.setRange('fps', v, true) });
    this.from = new NumberField({ label: 'Begins', unit: 's', step: 0.01, onInput: (v) => this.setRange('start', v, false), onCommit: (v) => this.setRange('start', v, true) });
    this.to = new NumberField({ label: 'Ends', unit: 's', step: 0.01, onInput: (v) => this.setRange('end', v, false), onCommit: (v) => this.setRange('end', v, true) });
    const fields = q(this.root, '.fsh-tl-fields');
    for (const f of [this.fps, this.from, this.to]) fields.appendChild(f.root);
    this.view = new TrackView(this);
    this.lanes = new Lanes(this);
    new Curves(this);
    this.keying = new Keying(this);
    this.rigs = new Rigs(this);
    this.listen();
    this.store.onChange(() => this.paint());
    this.player.onChange(() => this.paint());
    ws.client.onState(() => this.paint());
    ws.client.onCatalogue(() => this.paint());
  }

  get body(): HTMLElement { return q(this.root, '.fsh-tl-body'); }
  get menus(): HTMLElement { return q(this.root, '.fsh-tl-menus'); }

  onOpen(fn: () => void): void { this.openFns.add(fn); }

  mount(host: HTMLElement): void {
    host.classList.add('fsh-tl-host');
    host.appendChild(this.root);
    this.slot = host.parentElement;
    this.reserve();
    this.paint();
    this.store.schedule(0);
  }

  setOpen(open: boolean): void {
    if (open === this.open) return;
    this.open = open;
    try { localStorage.setItem(OPEN_KEY, open ? 'open' : 'closed'); } catch { /* storage may be off */ }
    this.reserve();
    this.paint();
    for (const fn of this.openFns) fn();
    refreshState();
  }

  focus(): void { this.root.focus({ preventScroll: true }); }

  private reserve(): void {
    const h = HEAD_PX + (this.open ? BODY_PX : 0);
    if (this.slot) setStyleVar(this.slot, '--fsh-tl-reserved', `${h}px`);
    setAttr(this.root, 'data-open', this.open ? 'true' : 'false');
  }

  private setRange(field: 'fps' | 'start' | 'end', value: number, commit: boolean): void {
    const args = { [field]: value };
    if (commit) void this.edits.commit('range', CMD.set, args);
    else this.edits.live('range', CMD.set, args);
  }

  paint(): void {
    const s = this.store.status;
    const can = this.ws.canRun(CMD.status);
    const has = hasAnimation(s);
    const why = can ? '' : this.ws.why(CMD.status);
    setClass(this.root, 'is-empty', !has);
    setClass(this.root, 'is-off', !can);
    setTitle(q(this.root, '.fsh-tl-head'), why);
    const fold = q<HTMLButtonElement>(this.root, '.fsh-tl-fold');
    setAttr(fold, 'aria-expanded', this.open ? 'true' : 'false');
    const playBtn = q<HTMLButtonElement>(this.root, '.fsh-tl-play');
    const label = this.player.playing ? t('Pause') : t('Play');
    setTitle(playBtn, label);
    setAttr(playBtn, 'aria-label', label);
    setAttr(playBtn, 'aria-pressed', this.player.playing ? 'true' : 'false');
    setAttr(q(this.root, '[data-act="loop"]'), 'aria-pressed', this.player.loop ? 'true' : 'false');
    for (const b of this.root.querySelectorAll<HTMLButtonElement>('.fsh-tl-transport button')) setDisabled(b, !can || !has);
    setDisabled(q<HTMLButtonElement>(this.root, '.fsh-tl-animate'), !can);
    const time = this.player.displayTime();
    setText(q(this.root, '.fsh-tl-frame'), `${frameOf(s, time)} / ${lastFrame(s)}`);
    setText(q(this.root, '.fsh-tl-time'), seconds(time));
    this.fps.set(s.fps);
    this.from.set(s.start);
    this.to.set(s.end);
    const canSet = can && this.ws.canRun(CMD.set);
    for (const f of [this.fps, this.from, this.to]) f.setDisabled(!canSet, canSet ? '' : this.ws.why(CMD.set));
  }

  private listen(): void {
    q(this.root, '.fsh-tl-fold').addEventListener('click', () => this.setOpen(!this.open));
    q(this.root, '.fsh-tl-head').addEventListener('click', (e) => {
      const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-act]');
      if (!b || b.disabled) return;
      switch (b.dataset.act) {
        case 'start': this.player.toStart(); break;
        case 'back': this.player.step(-1); break;
        case 'play': this.player.toggle(); break;
        case 'forward': this.player.step(1); break;
        case 'end': this.player.toEnd(); break;
        case 'loop': this.player.setLoop(!this.player.loop); break;
        case 'animate':
          this.setOpen(true);
          requestAnimationFrame(() => this.keying.toggle());
          break;
      }
    });
    this.root.addEventListener('keydown', (e) => {
      if (e.defaultPrevented || textFieldFocused() || e.ctrlKey || e.metaKey || e.altKey) return;
      const has = hasAnimation(this.store.status);
      let handled = true;
      if (e.key === ' ' && has) this.player.toggle();
      else if (e.key === 'ArrowLeft' && has) this.player.step(e.shiftKey ? -10 : -1);
      else if (e.key === 'ArrowRight' && has) this.player.step(e.shiftKey ? 10 : 1);
      else if (e.key === 'Home' && has) this.player.toStart();
      else if (e.key === 'End' && has) this.player.toEnd();
      else if ((e.key === 'Delete' || e.key === 'Backspace') && this.lanes.selected.size) void this.lanes.deleteSelected();
      else if (e.key === 'Escape' && this.lanes.selected.size) { this.lanes.selected.clear(); this.lanes.paintNow(); }
      else handled = false;
      if (!handled) return;
      e.preventDefault();
      e.stopPropagation();
    });
  }
}
