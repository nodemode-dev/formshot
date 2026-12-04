const s = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const GLYPHS = {
  grip: s('<circle cx="9" cy="7" r="1.1" fill="currentColor" stroke="none"/><circle cx="15" cy="7" r="1.1" fill="currentColor" stroke="none"/><circle cx="9" cy="12" r="1.1" fill="currentColor" stroke="none"/><circle cx="15" cy="12" r="1.1" fill="currentColor" stroke="none"/><circle cx="9" cy="17" r="1.1" fill="currentColor" stroke="none"/><circle cx="15" cy="17" r="1.1" fill="currentColor" stroke="none"/>'),
  apply: s('<rect x="3.5" y="5.5" width="17" height="13" rx="2"/><path d="m10 9.5 4.5 2.5-4.5 2.5z" fill="currentColor"/>'),
  current: s('<circle cx="12" cy="12" r="7.5"/><path d="m8.6 12.2 2.3 2.3 4.6-4.8"/>'),
  duplicate: s('<rect x="8.5" y="8.5" width="11" height="11" rx="1.6"/><path d="M15.5 8.5V6a1.5 1.5 0 0 0-1.5-1.5H6A1.5 1.5 0 0 0 4.5 6v8A1.5 1.5 0 0 0 6 15.5h2.5"/>'),
  recapture: s('<path d="M4 8.5A1.5 1.5 0 0 1 5.5 7h2.3l1.4-2h5.6l1.4 2h2.3A1.5 1.5 0 0 1 20 8.5v9a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 17.5z"/><path d="M15 12.5a3 3 0 1 1-.9-2.1"/><path d="M14.6 8.8v1.8h-1.8"/>'),
  rename: s('<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>'),
  capture: s('<path d="M12 3.8c2.8 3.4 5 6.2 5 9a5 5 0 0 1-10 0c0-2.8 2.2-5.6 5-9z"/><path d="M19 15.5v5M16.5 18h5"/>'),
  models: s('<path d="M12 3.5 19.5 7.5 12 11.5 4.5 7.5z"/><path d="m4.5 12 7.5 4 7.5-4"/><path d="m4.5 16.5 7.5 4 7.5-4"/>'),
  include: s('<path d="M4 6.5h9M4 12h9M4 17.5h9"/><path d="m15.5 6.8 1.6 1.6 3.2-3.4M15.5 17.8l1.6 1.6 3.2-3.4"/>'),
} as const;

export type GlyphName = keyof typeof GLYPHS;

export function glyph(name: GlyphName, size = 16): string {
  return `<span class="fsh-icon" style="width:${size}px;height:${size}px" aria-hidden="true">${GLYPHS[name]}</span>`;
}
