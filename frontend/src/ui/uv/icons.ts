const PATHS = {
  unwrap: '<path d="M4 7.5 12 4l8 3.5-8 3.5z"/><path d="M4 7.5V16l8 4 8-4V7.5"/><path d="M12 11v9" stroke-dasharray="2 2"/>',
  relax: '<path d="M3 15c3-6 6 6 9 0s6 6 9 0"/><path d="M3 9c3-3 6 3 9 0s6 3 9 0" opacity=".55"/>',
  pack: '<rect x="3.5" y="3.5" width="17" height="17" rx="1.5"/><rect x="6" y="6" width="6" height="7"/><rect x="13.5" y="6" width="4.5" height="4.5"/><rect x="13.5" y="12" width="4.5" height="6"/><rect x="6" y="14.5" width="6" height="3.5"/>',
  symmetry: '<path d="M12 3v18" stroke-dasharray="2 2"/><path d="M9.5 6 4 17h5.5z"/><path d="M14.5 6 20 17h-5.5z"/>',
  seam: '<circle cx="6.5" cy="17.5" r="2.5"/><circle cx="17.5" cy="17.5" r="2.5"/><path d="m8.3 15.7 9-11.2M15.7 15.7l-9-11.2"/>',
  stretch: '<rect x="3.5" y="3.5" width="17" height="17" rx="1.5"/><path fill="currentColor" stroke="none" opacity=".25" d="M3.5 3.5h8.5v8.5H3.5z"/><path fill="currentColor" stroke="none" opacity=".6" d="M12 12h8.5v8.5H12z"/>',
  checker: '<rect x="3.5" y="3.5" width="17" height="17" rx="1.5"/><path fill="currentColor" stroke="none" opacity=".45" d="M3.5 3.5H12V12H3.5zM12 12h8.5v8.5H12z"/>',
  copy: '<rect x="8" y="8" width="12" height="12" rx="1.5"/><path d="M16 8V5.5A1.5 1.5 0 0 0 14.5 4h-9A1.5 1.5 0 0 0 4 5.5v9A1.5 1.5 0 0 0 5.5 16H8"/>',
} as const;

export type UvIcon = keyof typeof PATHS;

export function uvIcon(name: UvIcon, size = 16): string {
  return `<svg viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${PATHS[name]}</svg>`;
}
