const s = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const GLYPHS = {
  toStart: s('<path d="M6 6v12"/><path fill="currentColor" d="M18 6.5v11L9.5 12z"/>'),
  toEnd: s('<path d="M18 6v12"/><path fill="currentColor" d="M6 6.5v11l8.5-5.5z"/>'),
  stepBack: s('<path d="M15.5 6.5 9.5 12l6 5.5"/><path d="M7 7v10"/>'),
  stepForward: s('<path d="m8.5 6.5 6 5.5-6 5.5"/><path d="M17 7v10"/>'),
  play: s('<path fill="currentColor" d="M8 5.5v13l10.5-6.5z"/>'),
  pause: s('<path stroke-width="2.6" d="M8.5 6v12M15.5 6v12"/>'),
  loop: s('<path d="M17 8.5H8a3.5 3.5 0 0 0 0 7h1"/><path d="m15 6 2.5 2.5L15 11"/><path d="M7 15.5h9a3.5 3.5 0 0 0 0-7h-1"/>'),
  key: s('<path d="M12 4.5 19.5 12 12 19.5 4.5 12z"/><path fill="currentColor" stroke="none" d="M12 8.5 15.5 12 12 15.5 8.5 12z"/>'),
  rig: s('<ellipse cx="12" cy="15" rx="7.5" ry="3"/><path d="M12 4.5v7"/><path d="m16.5 9 2.5 1-1 2.5"/>'),
  curve: s('<path d="M3.5 18c4 0 5-12 8.5-12s4.5 12 8.5 12"/>'),
  more: s('<circle cx="6" cy="12" r="1.2" fill="currentColor"/><circle cx="12" cy="12" r="1.2" fill="currentColor"/><circle cx="18" cy="12" r="1.2" fill="currentColor"/>'),
  chevron: s('<path d="m6 15 6-6 6 6"/>'),
  remove: s('<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>'),
  point: s('<circle cx="12" cy="12" r="3"/><path d="M12 3.5v4M12 16.5v4M3.5 12h4M16.5 12h4"/>'),
  close: s('<path d="M6 6l12 12M18 6 6 18"/>'),
} as const;

export type GlyphName = keyof typeof GLYPHS;

export function glyph(name: GlyphName, size = 16): string {
  return `<span class="fsh-icon fsh-tl-glyph" style="width:${size}px;height:${size}px" aria-hidden="true">${GLYPHS[name]}</span>`;
}
