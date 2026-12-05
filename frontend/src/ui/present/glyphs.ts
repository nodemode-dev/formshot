const s = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const GLYPHS = {
  previous: s('<path d="m14.5 6.5-5.5 5.5 5.5 5.5"/>'),
  next: s('<path d="m9.5 6.5 5.5 5.5-5.5 5.5"/>'),
  play: s('<path d="M8 5.8v12.4l10-6.2z" fill="currentColor"/>'),
  pause: s('<path d="M8.5 6v12M15.5 6v12" stroke-width="2.4"/>'),
  fullscreen: s('<path d="M4.5 9V4.5H9M15 4.5h4.5V9M19.5 15v4.5H15M9 19.5H4.5V15"/>'),
  windowed: s('<path d="M9 4.5V9H4.5M19.5 9H15V4.5M15 19.5V15h4.5M4.5 15H9v4.5"/>'),
  exit: s('<path d="m6.5 6.5 11 11M17.5 6.5l-11 11"/>'),
} as const;

export type GlyphName = keyof typeof GLYPHS;

export function glyph(name: GlyphName, size = 16): string {
  return `<span class="fsh-icon fsh-present-glyph" style="width:${size}px;height:${size}px" aria-hidden="true">${GLYPHS[name]}</span>`;
}

export function setGlyph(host: HTMLElement, name: GlyphName): void {
  if (host.dataset.glyph === name) return;
  host.dataset.glyph = name;
  const tpl = document.createElement('template');
  tpl.innerHTML = GLYPHS[name];
  host.replaceChildren(tpl.content);
}
