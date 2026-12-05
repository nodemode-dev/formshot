const svg = (body: string, size: number): string =>
  `<svg class="fsh-con-glyph" width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const GLYPHS = {
  prompt: '<path d="M8 6l6 6-6 6"/>',
  console: '<rect x="3" y="4.5" width="18" height="15" rx="2"/><path d="M7 10l3 2.5L7 15M12.5 15H17"/>',
  clear: '<path d="M5 7h14M10 7V5h4v2M7 7l1 12h8l1-12"/>',
  close: '<path d="M6 6l12 12M18 6L6 18"/>',
  ok: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  failed: '<path d="M7 7l10 10M17 7L7 17"/>',
} as const;

export type GlyphName = keyof typeof GLYPHS;

export function glyph(name: GlyphName, size = 14): string {
  return svg(GLYPHS[name], size);
}
