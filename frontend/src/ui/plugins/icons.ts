const s = (body: string): string => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${body}</svg>`;

const PLUGIN_ICONS = {
  plugin: s('<path d="M5 8h3.2a2 2 0 1 1 3.6 0H15v3.2a2 2 0 1 1 0 3.6V19h-3.2a2 2 0 1 0-3.6 0H5z"/>'),
  restart: s('<path d="M19 12a7 7 0 1 1-2.05-4.95"/><path d="M19.5 4.5v4h-4"/>'),
  log: s('<path d="M6 4.5h9l3 3v12H6z"/><path d="M9 10.5h6M9 13.5h6M9 16.5h4"/>'),
  panel: s('<path d="M4.5 5.5h15v13h-15z"/><path d="M4.5 9h15"/><path d="M8 12.5h3M8 15.5h8"/><circle cx="14.5" cy="12.5" r="1"/>'),
  zip: s('<path d="M6 3.5h8.5l3.5 3.5v13.5H6z"/><path d="M11 3.5v2M11 7.5v2M11 11.5v2"/><path d="M10 15.5h2v3h-2z"/>'),
  template: s('<path d="M5 5h6v6H5zM13 5h6v6h-6zM5 13h6v6H5z" stroke-dasharray="2 2"/><path d="M16 14v5M13.5 16.5h5"/>'),
  example: s('<path d="M12 4.5 19.5 8 12 11.5 4.5 8z"/><path d="m4.5 12 7.5 3.5 7.5-3.5"/><path d="m4.5 16 7.5 3.5 7.5-3.5"/>'),
  code: s('<path d="m9 8-4 4 4 4M15 8l4 4-4 4"/>'),
} as const;

export type PluginIcon = keyof typeof PLUGIN_ICONS;

export function pluginIcon(name: PluginIcon, size = 16): string {
  return `<span class="fsh-icon" style="width:${size}px;height:${size}px" aria-hidden="true">${PLUGIN_ICONS[name]}</span>`;
}
