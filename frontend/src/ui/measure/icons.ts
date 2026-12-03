const s = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const MEASURE_ICONS = {
  distance: s('<path d="M4.5 16.5 16.5 4.5l3 3-12 12z"/><path d="m8 13 1.6 1.6M10.5 10.5l2.2 2.2M13 8l1.6 1.6"/>'),
  angle: s('<path d="M4.5 19.5h15M4.5 19.5 15 5"/><path d="M10.5 19.5a6 6 0 0 0-2.4-4.6"/>'),
  size: s('<path d="M5 9.5h9.5V19H5z"/><path d="m5 9.5 4-4h9.5L14.5 9.5M18.5 5.5V15l-4 4"/>'),
  list: s('<path d="M9 7h11M9 12h11M9 17h11"/><path d="M4.5 7h.5M4.5 12h.5M4.5 17h.5" stroke-width="2.2"/>'),
} as const;

export type MeasureIcon = keyof typeof MEASURE_ICONS;

export function measureIcon(name: MeasureIcon, size = 16): string {
  return `<span class="fsh-icon" style="width:${size}px;height:${size}px" aria-hidden="true">${MEASURE_ICONS[name]}</span>`;
}