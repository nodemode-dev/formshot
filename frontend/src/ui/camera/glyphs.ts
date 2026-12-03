const ATTRS = 'viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"';

const PATHS = {
  copy: '<rect x="8.5" y="8.5" width="11" height="11" rx="2"/><path d="M15.5 8.5V6.5a2 2 0 0 0-2-2h-7a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h2"/>',
  pencil: '<path d="M4.5 19.5l1-4 10-10a2.1 2.1 0 0 1 3 3l-10 10z"/><path d="M13.5 7.5l3 3"/>',
  pick: '<circle cx="12" cy="12" r="6.5"/><circle cx="12" cy="12" r="1.5"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3"/>',
  target: '<circle cx="12" cy="12" r="7.5"/><circle cx="12" cy="12" r="3.5"/>',
  active: '<circle cx="12" cy="12" r="7.5"/><circle cx="12" cy="12" r="3.5" fill="currentColor" stroke="none"/>',
  inactive: '<circle cx="12" cy="12" r="7.5"/>',
  swap: '<path d="M7 8.5h11l-3-3"/><path d="M17 15.5H6l3 3"/>',
} as const;

export type CamGlyph = keyof typeof PATHS;

export function glyph(name: CamGlyph, size = 16): string {
  return `<svg class="fsh-cam-glyph" ${ATTRS} width="${size}" height="${size}">${PATHS[name]}</svg>`;
}

export function setGlyph(host: HTMLElement, name: CamGlyph, size = 16): void {
  if (host.dataset.glyph === name) return;
  host.dataset.glyph = name;
  host.innerHTML = glyph(name, size);
}
