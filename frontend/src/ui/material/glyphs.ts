const ATTRS = 'viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"';

const PATHS = {
  copy: '<rect x="8.5" y="8.5" width="11" height="11" rx="2"/><path d="M15.5 8.5V6.5a2 2 0 0 0-2-2h-7a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h2"/>',
  pencil: '<path d="M4.5 19.5l1-4 10-10a2.1 2.1 0 0 1 3 3l-10 10z"/><path d="M13.5 7.5l3 3"/>',
  assign: '<circle cx="9" cy="9" r="4.5"/><path d="M12.5 13.5l7 7"/><path d="M14.5 20.5h5v-5"/>',
  graph: '<rect x="3.5" y="4.5" width="6" height="5" rx="1.2"/><rect x="14.5" y="14.5" width="6" height="5" rx="1.2"/><path d="M9.5 7h3a2 2 0 0 1 2 2v8"/>',
  texture: '<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M4 12h16M12 4v16"/><path d="M4 4l8 8"/>',
  unlink: '<path d="M9.5 14.5l5-5"/><path d="M7 11l-1.5 1.5a3.5 3.5 0 0 0 5 5L12 16"/><path d="M17 13l1.5-1.5a3.5 3.5 0 0 0-5-5L12 8"/><path d="M4 4l16 16"/>',
  bookmark: '<path d="M7 4.5h10a1 1 0 0 1 1 1v14l-6-3.5-6 3.5v-14a1 1 0 0 1 1-1z"/>',
} as const;

export type MatGlyph = keyof typeof PATHS;

export function glyph(name: MatGlyph, size = 16): string {
  return `<span class="fsh-icon" style="width:${size}px;height:${size}px"><svg ${ATTRS} width="${size}" height="${size}">${PATHS[name]}</svg></span>`;
}
