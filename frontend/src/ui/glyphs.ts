import { icon, type IconName } from '../shell/icons';

const s = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

export const GLYPHS = {
  part: s('<path d="M12 3.5 19.5 7.7v8.6L12 20.5l-7.5-4.2V7.7z"/><path d="m4.5 7.7 7.5 4.2 7.5-4.2M12 11.9v8.6"/>'),
  group: s('<path d="M3.5 7.5A1.5 1.5 0 0 1 5 6h4l1.8 2H19a1.5 1.5 0 0 1 1.5 1.5v8A1.5 1.5 0 0 1 19 19H5a1.5 1.5 0 0 1-1.5-1.5z"/>'),
  cutaway: s('<path d="M12 3.5 19.5 7.7v8.6L12 20.5l-7.5-4.2V7.7z"/><path stroke-dasharray="2 2.4" d="M4 13.5 20 9.5"/>'),
  shading: s('<circle cx="12" cy="12" r="8"/><path fill="currentColor" stroke="none" opacity=".4" d="M12 4a8 8 0 0 1 0 16 4.5 8 0 0 0 0-16z"/>'),
  frame: s('<path d="M4 9V5.5A1.5 1.5 0 0 1 5.5 4H9M15 4h3.5A1.5 1.5 0 0 1 20 5.5V9M20 15v3.5a1.5 1.5 0 0 1-1.5 1.5H15M9 20H5.5A1.5 1.5 0 0 1 4 18.5V15"/><circle cx="12" cy="12" r="3"/>'),
  screenshot: s('<path d="M4 8.5A1.5 1.5 0 0 1 5.5 7h2.3l1.4-2h5.6l1.4 2h2.3A1.5 1.5 0 0 1 20 8.5v9a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 17.5z"/><path d="M12 10v6M9 13l3 3 3-3"/>'),
  star: s('<path d="m12 4 2.4 5 5.3.7-3.9 3.7 1 5.3L12 16.2 7.2 18.7l1-5.3-3.9-3.7 5.3-.7z"/>'),
  move: s('<path d="M12 3.5v17M3.5 12h17"/><path d="m9.5 6 2.5-2.5L14.5 6M9.5 18l2.5 2.5 2.5-2.5M6 9.5 3.5 12 6 14.5M18 9.5l2.5 2.5-2.5 2.5"/>'),
  rotate: s('<path d="M19 12a7 7 0 1 1-2.05-4.95"/><path d="M17.5 3.8v3.6h-3.6"/>'),
  scale: s('<rect x="4" y="11" width="9" height="9" rx="1"/><path d="M11 13 20 4M14.5 4H20v5.5"/>'),
  universal: s('<circle cx="12" cy="12" r="6.5"/><path d="M12 2.8v4.4M12 16.8v4.4M2.8 12h4.4M16.8 12h4.4"/><circle cx="12" cy="12" r="1.4"/>'),
  world: s('<circle cx="12" cy="12" r="8"/><path d="M4 12h16M12 4c2.4 2.2 3.5 4.9 3.5 8s-1.1 5.8-3.5 8c-2.4-2.2-3.5-4.9-3.5-8S9.6 6.2 12 4z"/>'),
  local: s('<path d="M12 3.5 19.5 7.7v8.6L12 20.5l-7.5-4.2V7.7z"/><path d="M12 11.9 4.5 7.7M12 11.9l7.5-4.2M12 11.9v8.6"/>'),
  chip: s('<rect x="6.5" y="6.5" width="11" height="11" rx="1.5"/><rect x="9.5" y="9.5" width="5" height="5" rx=".5"/><path d="M9.5 3.5v3M14.5 3.5v3M9.5 17.5v3M14.5 17.5v3M3.5 9.5h3M3.5 14.5h3M17.5 9.5h3M17.5 14.5h3"/>'),  guides: s('<rect x="3.5" y="5" width="17" height="14" rx="1.5"/><path d="M9.2 5v14M14.8 5v14M3.5 9.7h17M3.5 14.3h17" opacity=".7"/>'),
} as const;

export type GlyphName = keyof typeof GLYPHS;

export function glyph(name: GlyphName | IconName, size = 16): string {
  if (name in GLYPHS) return `<span class="fsh-icon" style="width:${size}px;height:${size}px" aria-hidden="true">${GLYPHS[name as GlyphName]}</span>`;
  return icon(name as IconName, size);
}

export function setGlyph(host: HTMLElement, name: GlyphName | IconName, size = 16): void {
  if (host.dataset.glyph === name) return;
  host.dataset.glyph = name;
  host.innerHTML = glyph(name, size);
}
