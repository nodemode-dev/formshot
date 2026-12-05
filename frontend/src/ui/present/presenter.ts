import type { ModuleContext } from '../../shell/app-shell';
import { canRun, run, workspaceState } from '../../shell/commands';
import { setAttr, setStyleVar } from '../../shell/dom';
import {
  commandChecked, commandEnabled, commandForCombo, comboOf, getCommand, onRegistryChange, refreshState, runCommand,
} from '../../shell/registry';
import { t } from '../../i18n';
import { parseState, type ConfigState } from '../configurator/model';
import type { ShotView } from '../shots/model';
import { FullScreen } from './fullscreen';
import { CMD, readBefore, readContent, readNow, readTime, REQUIRED, sameIds, type Before } from './session';
import { STRIP_COMMANDS, type Strip } from './strip';

export const TOGGLE = 'view.presentation';
const ATTR = 'data-fsh-present';
const ASPECT_VAR = '--fsh-present-aspect';
const IDLE_MS = 2000;
const SETTLE_FRAMES = 3;
const VIEW_MODE = 'view.mode';
const OWN: ReadonlySet<string> = new Set([TOGGLE, ...Object.values(STRIP_COMMANDS)]);

type Phase = 'off' | 'entering' | 'on' | 'leaving';

export class Presenter {
  phase: Phase = 'off';
  readonly full = new FullScreen();
  private before: Before | null = null;
  private mode = 'rendered';
  private fullBefore = false;
  private shots: ShotView[] = [];
  private config: ConfigState = parseState({});
  private current: string | null = null;
  private wantShot: string | null = null;
  private canPlay = false;
  private chain: Promise<void> = Promise.resolve();
  private idleTimer = 0;
  private settle = 0;

  constructor(private readonly ctx: ModuleContext, private readonly strip: Strip) {
    this.full.onChange(() => { this.paint(); refreshState(); });
    onRegistryChange('state', () => { if (this.live) this.paint(); });
  }

  get live(): boolean { return this.phase === 'on'; }

  canStart(): boolean {
    return this.phase === 'off' && workspaceState().hasDocument && this.ctx.slots.home.hidden && REQUIRED.every(canRun);
  }

  async enter(): Promise<void> {
    if (!this.canStart()) return;
    this.phase = 'entering';
    refreshState();
    try {
      const [before, content] = await Promise.all([readBefore(), readContent()]);
      if (await run(CMD.begin, { label: 'Presentation' }) === undefined) throw new Error(t('The presentation could not start'));
      if (before.selection.length) await run(CMD.clear, {});
      this.before = before;
      this.shots = content.shots;
      this.config = content.config;
      this.current = this.shots.find((s) => s.matches)?.id ?? null;
      this.wantShot = this.current;
      this.mode = String(getCommand(VIEW_MODE)?.run() ?? 'rendered');
      this.fullBefore = this.full.on;
      const play = getCommand(STRIP_COMMANDS.play);
      this.canPlay = play !== undefined && commandEnabled(play);
      window.cancelAnimationFrame(this.settle);
      setStyleVar(document.documentElement, ASPECT_VAR, String(before.aspect));
      this.paint();
      if (this.mode !== 'rendered') runCommand(VIEW_MODE, { mode: 'rendered' });
      const focused = document.activeElement;
      if (focused instanceof HTMLElement) focused.blur();
      setAttr(this.ctx.slots.app, ATTR, 'on');
      this.phase = 'on';
      this.listen(true);
      this.wake();
    } catch (err) {
      this.phase = 'off';
      this.ctx.toast(err instanceof Error ? err.message : String(err), 'error');
    }
    refreshState();
  }

  async exit(): Promise<void> {
    if (this.phase !== 'on') return;
    this.phase = 'leaving';
    this.listen(false);
    window.clearTimeout(this.idleTimer);
    setAttr(this.ctx.slots.app, ATTR, 'closing');
    const play = getCommand(STRIP_COMMANDS.play);
    if (play && commandChecked(play) === true) runCommand(STRIP_COMMANDS.play);
    refreshState();
    await this.chain.catch(() => undefined);
    const before = this.before;
    try {
      if (before) await this.restore(before);
    } catch (err) {
      this.ctx.toast(err instanceof Error ? err.message : String(err), 'error');
    }
    if (this.full.on && !this.fullBefore) void this.full.set(false).catch(() => undefined);
    if (this.mode !== 'rendered') runCommand(VIEW_MODE, { mode: this.mode });
    const app = this.ctx.slots.app;
    setAttr(app, ATTR, 'leaving');
    this.phase = 'off';
    this.before = null;
    let frames = SETTLE_FRAMES;
    const step = (): void => {
      if (--frames > 0) { this.settle = window.requestAnimationFrame(step); return; }
      if (app.getAttribute(ATTR) === 'leaving') setAttr(app, ATTR, null);
    };
    this.settle = window.requestAnimationFrame(step);
    refreshState();
  }

  toggle(): Promise<void> {
    if (this.phase === 'on') return this.exit();
    return this.phase === 'off' ? this.enter() : Promise.resolve();
  }

  step(delta: number): void {
    if (!this.live || this.shots.length === 0) return;
    const n = this.shots.length;
    const at = this.shots.findIndex((s) => s.id === this.current);
    const next = at < 0 ? (delta > 0 ? 0 : n - 1) : (at + delta + n) % n;
    this.shot(this.shots[next].id);
  }

  shot(id: string): void {
    if (!this.live || !this.shots.some((s) => s.id === id)) return;
    this.wake();
    this.current = id;
    this.wantShot = id;
    this.paint();
    this.enqueue(async () => {
      if (this.wantShot !== id) return;
      await run(CMD.apply, { id });
    });
  }

  choose(option: string, choice: string): void {
    if (!this.live) return;
    const o = this.config.options.find((x) => x.id === option);
    if (!o || !o.choices.some((c) => c.id === choice)) return;
    this.wake();
    this.config = { ...this.config, options: this.config.options.map((x) => (x.id === option ? { ...x, current: choice } : x)) };
    this.paint();
    this.enqueue(async () => { await run(CMD.choose, { option, choice }); });
  }

  setFull(on: boolean): void {
    if (!this.live) return;
    this.wake();
    this.full.set(on).catch((err: unknown) => {
      this.ctx.toast(t('Full screen is not available: {reason}', { reason: err instanceof Error ? err.message : String(err) }), 'error');
    });
  }

  private async restore(before: Before): Promise<void> {
    const [now, time] = await Promise.all([readNow(), before.animated ? readTime() : Promise.resolve(null)]);
    const steps: Promise<unknown>[] = [];
    if (!sameIds(now.selection, before.selection)) {
      steps.push(before.selection.length ? run(CMD.select, { ids: before.selection, mode: 'replace' }) : run(CMD.clear, {}));
    }
    if (time?.animated && time.time !== before.time) steps.push(run(CMD.seek, { time: before.time }));
    for (let depth = now.depth; depth > before.depth; depth--) {
      if (await run(CMD.abandon, {}) === undefined) break;
    }
    await Promise.all(steps);
  }

  private enqueue(job: () => Promise<void>): void {
    this.chain = this.chain.then(job).then(() => this.reload()).catch((err: unknown) => console.error('presentation step failed', err));
  }

  private async reload(): Promise<void> {
    if (this.phase !== 'on') return;
    const content = await readContent();
    if (this.phase !== 'on') return;
    this.shots = content.shots;
    this.config = content.config;
    if (this.current !== null && !this.shots.some((s) => s.id === this.current)) this.current = null;
    this.paint();
  }

  private paint(): void {
    const play = getCommand(STRIP_COMMANDS.play);
    this.strip.paint({
      shots: this.shots,
      current: this.current,
      config: this.config,
      canPlay: this.canPlay,
      playing: play !== undefined && commandChecked(play) === true,
      fullscreen: this.full.on,
    });
  }

  private readonly onPointer = (): void => this.wake();

  private readonly onKey = (e: KeyboardEvent): void => {
    const cmd = commandForCombo(comboOf(e));
    if (!cmd || OWN.has(cmd.id)) return;
    e.preventDefault();
    e.stopPropagation();
  };

  private listen(on: boolean): void {
    const fn = on ? window.addEventListener.bind(window) : window.removeEventListener.bind(window);
    fn('pointermove', this.onPointer, { passive: true });
    fn('pointerdown', this.onPointer, { passive: true });
    fn('wheel', this.onPointer, { passive: true });
    fn('keydown', this.onKey, true);
  }

  wake(): void {
    if (!this.live) return;
    const app = this.ctx.slots.app;
    if (app.getAttribute(ATTR) !== 'on') setAttr(app, ATTR, 'on');
    window.clearTimeout(this.idleTimer);
    this.idleTimer = window.setTimeout(() => this.sleep(), IDLE_MS);
  }

  private sleep(): void {
    if (!this.live) return;
    if (this.strip.root.matches(':hover')) { this.wake(); return; }
    setAttr(this.ctx.slots.app, ATTR, 'idle');
  }
}
