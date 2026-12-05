const svg = (body: string, size: number): string => `<span class="fsh-icon" style="width:${size}px;height:${size}px" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">${body}</svg></span>`;

const BODIES = {
  keyboard: '<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6.5 10h.01M10 10h.01M13.5 10h.01M17 10h.01M7.5 14h9"/>',
  findKeys: '<rect x="2.5" y="5" width="13" height="9" rx="1.6"/><path d="M5.5 8.5h.01M8.5 8.5h.01M11.5 8.5h.01M6.5 11.5h5"/><circle cx="17" cy="16" r="3.2"/><path d="m19.4 18.4 2.1 2.1"/>',
} as const;

export type GlyphName = keyof typeof BODIES;

export function glyph(name: GlyphName, size = 16): string { return svg(BODIES[name], size); }
