const s = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const FARM_ICONS = {
  farm: s('<path d="M4.5 4.5h15v5h-15zM4.5 14.5h15v5h-15z"/><path d="M7.5 7h.01M7.5 17h.01M11 7h5M11 17h5"/><path d="M12 9.5v5"/>'),
  worker: s('<path d="M4.5 5.5h15v10h-15z"/><path d="M9 19.5h6M12 15.5v4"/>'),
  key: s('<circle cx="8.5" cy="12" r="3.5"/><path d="M12 12h7.5M16.5 12v3M19.5 12v2.5"/>'),
  batch: s('<path d="M5 6.5h10M5 11.5h10M5 16.5h6"/><path d="m15 15 2.5 2.5L21 13"/>'),
} as const;

export type FarmIcon = keyof typeof FARM_ICONS;

export function farmIcon(name: FarmIcon, size = 16): string {
  return `<span class="fsh-icon" style="width:${size}px;height:${size}px" aria-hidden="true">${FARM_ICONS[name]}</span>`;
}
