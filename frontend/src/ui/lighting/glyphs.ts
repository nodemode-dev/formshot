const ATTRS = 'viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"';

const PATHS = {
  area_rect: '<rect x="5" y="7" width="14" height="10" rx="1.2"/><path d="M8 20h8M12 17v3" opacity=".6"/>',
  area_disc: '<ellipse cx="12" cy="11" rx="7.5" ry="5"/><path d="M12 16v4M8.5 20h7" opacity=".6"/>',
  point: '<circle cx="12" cy="12" r="3"/><path d="M12 3.5v2.5M12 18v2.5M3.5 12H6M18 12h2.5M6 6l1.8 1.8M16.2 16.2 18 18M6 18l1.8-1.8M16.2 7.8 18 6"/>',
  spot: '<path d="M9 4h6l-1 4h-4z"/><path d="m10 8-5 11.5M14 8l5 11.5" opacity=".7"/><path d="M5 19.5c4.5 1.4 9.5 1.4 14 0"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2.8v2.4M12 18.8v2.4M2.8 12h2.4M18.8 12h2.4M5.5 5.5l1.7 1.7M16.8 16.8l1.7 1.7M5.5 18.5l1.7-1.7M16.8 7.2l1.7-1.7"/>',
  pin: '<path d="M3.5 15a8.5 8.5 0 0 1 17 0"/><path d="M3 15h18" opacity=".6"/><rect x="9.5" y="6.5" width="5" height="3.2" rx=".6"/>',
  pinDisc: '<path d="M3.5 15a8.5 8.5 0 0 1 17 0"/><path d="M3 15h18" opacity=".6"/><circle cx="12" cy="8.2" r="2.2"/>',
  aim: '<circle cx="12" cy="12" r="6.5"/><circle cx="12" cy="12" r="1.6"/><path d="M12 2.8v3M12 18.2v3M2.8 12h3M18.2 12h3"/>',
  file: '<path d="M6.5 3.5h7l4 4v13h-11z"/><path d="M13.5 3.5v4h4"/><path d="M12 11v6M9.5 13.5 12 11l2.5 2.5"/>',
  unlink: '<path d="M9.5 14.5l5-5"/><path d="M7 11l-1.5 1.5a3.5 3.5 0 0 0 5 5L12 16"/><path d="M17 13l1.5-1.5a3.5 3.5 0 0 0-5-5L12 8"/><path d="M4 4l16 16"/>',
  selection: '<path d="M5 5h3M5 5v3M19 5h-3M19 5v3M5 19h3M5 19v-3M19 19h-3M19 19v-3"/><path d="M12 9v6M9 12h6"/>',
  pick: '<path d="M4.5 6.5h9M4.5 12h7M4.5 17.5h5"/><path d="m14 15 2 2 4-4.5"/>',
  capture: '<path d="M4 8.5A1.5 1.5 0 0 1 5.5 7h2.3l1.4-2h5.6l1.4 2h2.3A1.5 1.5 0 0 1 20 8.5v9a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 17.5z"/><circle cx="12" cy="13" r="3.2"/>',
  preset: '<rect x="4" y="5" width="16" height="12" rx="1.5"/><path d="M8 20h8"/><circle cx="12" cy="11" r="2.4"/><path d="M7.5 8.2l1.3 1M16.5 8.2l-1.3 1"/>',
  dome: '<path d="M3.5 17a8.5 8.5 0 0 1 17 0"/><path d="M3 17h18"/><path d="M12 8.5v8.5M7 11.5l5 5.5 5-5.5" opacity=".6"/>',
  flag: '<rect x="6" y="3.5" width="12" height="12.5" rx="0.8" fill="currentColor" fill-opacity=".3"/><path d="M12 16v4.5M8.5 20.5h7"/>',
  softbox: '<path d="M4 6.5h16v10H4z"/><path d="M7 6.5 9 4h6l2 2.5" opacity=".6"/><path d="M8 9.5v4M12 9.5v4M16 9.5v4" opacity=".45"/>',
} as const;

export type LitGlyph = keyof typeof PATHS;

export function glyph(name: LitGlyph, size = 16): string {
  return `<span class="fsh-icon" style="width:${size}px;height:${size}px"><svg ${ATTRS} width="${size}" height="${size}">${PATHS[name]}</svg></span>`;
}

export function setLitGlyph(host: HTMLElement, name: LitGlyph, size = 16): void {
  if (host.dataset.glyph === name) return;
  host.dataset.glyph = name;
  host.innerHTML = glyph(name, size);
}
