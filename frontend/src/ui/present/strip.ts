import { el, patchList, q, setAttr, setHidden, setPressed, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { blockingRules, ruleSentence, type Choice, type ConfigOption, type ConfigState } from '../configurator/model';
import type { ShotView } from '../shots/model';
import { glyph, setGlyph } from './glyphs';

export const STRIP_COMMANDS = {
  previous: 'present.previous',
  next: 'present.next',
  shot: 'present.shot',
  choose: 'present.choose',
  fullscreen: 'present.fullscreen',
  exit: 'present.exit',
  play: 'timeline.play',
} as const;

export interface StripView {
  shots: readonly ShotView[];
  current: string | null;
  config: ConfigState;
  canPlay: boolean;
  playing: boolean;
  fullscreen: boolean;
}

export class Strip {
  readonly root: HTMLElement;
  private readonly shotGroup: HTMLElement;
  private readonly shotChips: HTMLElement;
  private readonly options: HTMLElement;
  private readonly playBtn: HTMLElement;
  private readonly playGlyph: HTMLElement;
  private readonly fullBtn: HTMLElement;
  private readonly fullGlyph: HTMLElement;

  constructor(host: HTMLElement) {
    const C = STRIP_COMMANDS;
    this.root = el(`<div class="fsh-present-strip" role="toolbar" aria-label="Presentation">
  <div class="fsh-present-group is-shots" role="group" aria-label="Shots">
    <button class="fsh-present-btn" type="button" data-cmd="${C.previous}" title="Previous Shot" aria-label="Previous Shot">${glyph('previous')}</button>
    <span class="fsh-present-chips" data-no-i18n></span>
    <button class="fsh-present-btn" type="button" data-cmd="${C.next}" title="Next Shot" aria-label="Next Shot">${glyph('next')}</button>
  </div>
  <div class="fsh-present-group is-options" data-no-i18n></div>
  <div class="fsh-present-group is-tools">
    <button class="fsh-present-btn is-play" type="button" data-cmd="${C.play}" aria-pressed="false">${glyph('play')}</button>
    <button class="fsh-present-btn is-full" type="button" data-cmd="${C.fullscreen}" aria-pressed="false">${glyph('fullscreen')}</button>
    <button class="fsh-present-btn" type="button" data-cmd="${C.exit}" title="Leave Presentation (Esc)" aria-label="Leave Presentation">${glyph('exit')}</button>
  </div>
</div>`);
    host.appendChild(this.root);
    this.shotGroup = q(this.root, '.is-shots');
    this.shotChips = q(this.shotGroup, '.fsh-present-chips');
    this.options = q(this.root, '.is-options');
    this.playBtn = q(this.root, '.is-play');
    this.playGlyph = q(this.playBtn, '.fsh-present-glyph');
    this.fullBtn = q(this.root, '.is-full');
    this.fullGlyph = q(this.fullBtn, '.fsh-present-glyph');
  }

  paint(v: StripView): void {
    setHidden(this.shotGroup, v.shots.length === 0);
    const shot = (node: HTMLElement, s: ShotView): void => paintChip(node, s.name, s.id === v.current, s.summary);
    patchList(this.shotChips, v.shots, {
      key: (s) => s.id,
      create: (s) => { const n = chip(STRIP_COMMANDS.shot, { id: s.id }); shot(n, s); return n; },
      update: shot,
    });
    const options = v.config.options.filter((o) => o.choices.length > 0);
    setHidden(this.options, options.length === 0);
    patchList(this.options, options, {
      key: (o) => o.id,
      create: (o) => {
        const n = el(`<span class="fsh-present-option" role="group"><span class="fsh-present-option-name"></span><span class="fsh-present-chips"></span></span>`);
        paintOption(n, o, v.config);
        return n;
      },
      update: (node, o) => paintOption(node, o, v.config),
    });
    setHidden(this.playBtn, !v.canPlay && !v.playing);
    setPressed(this.playBtn, v.playing);
    setGlyph(this.playGlyph, v.playing ? 'pause' : 'play');
    const playLabel = v.playing ? t('Pause') : t('Play');
    setTitle(this.playBtn, playLabel);
    setAttr(this.playBtn, 'aria-label', playLabel);
    setPressed(this.fullBtn, v.fullscreen);
    setGlyph(this.fullGlyph, v.fullscreen ? 'windowed' : 'fullscreen');
    const fullLabel = v.fullscreen ? t('Leave Full Screen (F11)') : t('Full Screen (F11)');
    setTitle(this.fullBtn, fullLabel);
    setAttr(this.fullBtn, 'aria-label', fullLabel);
  }
}

function chip(command: string, args: Record<string, string>): HTMLElement {
  const b = el(`<button class="fsh-present-chip" type="button" aria-pressed="false"></button>`);
  b.dataset.cmd = command;
  b.dataset.cmdArgs = JSON.stringify(args);
  return b;
}

function paintChip(node: HTMLElement, name: string, on: boolean, title: string): void {
  setText(node, name);
  setPressed(node, on);
  setTitle(node, title);
}

function paintOption(node: HTMLElement, o: ConfigOption, state: ConfigState): void {
  setAttr(node, 'aria-label', o.name);
  setText(q(node, '.fsh-present-option-name'), o.name);
  const current = o.current ?? o.default ?? o.choices[0]?.id ?? null;
  const why = (c: Choice): string => {
    if (c.allowed) return c.name;
    const rules = blockingRules(state, o.id, c.id).map((r) => ruleSentence(state, r));
    return rules.length ? t('Choosing {name} moves other options to keep the rules: {rules}', { name: c.name, rules: rules.join('; ') }) : c.name;
  };
  const paint = (n: HTMLElement, c: Choice): void => paintChip(n, c.name || c.id, c.id === current, why(c));
  patchList(q(node, '.fsh-present-chips'), o.choices, {
    key: (c) => c.id,
    create: (c) => { const n = chip(STRIP_COMMANDS.choose, { option: o.id, choice: c.id }); paint(n, c); return n; },
    update: paint,
  });
}
