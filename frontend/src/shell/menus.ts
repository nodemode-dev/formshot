import { commandForCombo, getCommand, registerCommand, registerMenu, type CommandSpec, type MenuEntry } from './registry';
import { el, inTauri, textFieldFocused } from './dom';
import { Dialog, confirmDialog } from './dialog';
import { toast } from './toast';
import { settleUnsaved } from './unsaved';
import { THEMES, currentTheme, setTheme } from './themes';
import { zoomIn, zoomOut, zoomReset } from './ui-scale';
import { APP_NAME } from './brand';
import { isMacDesktop } from './native-menu';
import type { PendingInfo } from './menu';
import { t } from '../i18n';
import { VERSION } from '../version';

const LATER = 'Not built yet: this arrives in a later FormShot version.';

const PENDING: Record<string, PendingInfo> = {
  'app.home': { label: 'Home', reason: LATER },
  'file.new': { label: 'New Project', keys: 'Mod+N', reason: LATER },
  'file.open': { label: 'Open...', keys: 'Mod+O', reason: LATER },
  'file.recent': { label: 'Open Recent...', reason: LATER },
  'file.save': { label: 'Save', keys: 'Mod+S', reason: LATER },
  'file.saveAs': { label: 'Save As...', keys: 'Shift+Mod+S', reason: LATER },
  'file.import': { label: 'Import Model...', keys: 'Mod+I', reason: LATER },
  'file.importCad': { label: 'Import CAD (STEP, IGES)...', reason: LATER },
  'file.exportScene': { label: 'Export Scene...', reason: LATER },
  'workspace.close': { label: 'Close Project', reason: LATER },
  'edit.undo': { label: 'Undo', keys: 'Mod+Z', reason: LATER },
  'edit.redo': { label: 'Redo', keys: 'Shift+Mod+Z', reason: LATER },
  'edit.duplicate': { label: 'Duplicate', keys: 'Mod+D', reason: LATER },
  'edit.delete': { label: 'Delete', keys: 'Delete', reason: LATER },
  'edit.palette': { label: 'Command Palette', keys: 'Mod+K', reason: LATER },
  'app.shortcuts': { label: 'Keyboard Shortcuts', reason: LATER },
  'app.settings': { label: 'Settings...', keys: 'Mod+,', reason: LATER },
  'view.dock': { label: 'Agent Dock', reason: LATER },
  'view.frame': { label: 'Frame Selection', keys: 'F', reason: LATER },
  'view.resetCamera': { label: 'Reset Camera', reason: LATER },
  'view.mode.render': { label: 'Rendered', reason: LATER },
  'view.mode.material': { label: 'Material Preview', reason: LATER },
  'view.mode.solid': { label: 'Solid', reason: LATER },
  'view.mode.wireframe': { label: 'Wireframe', reason: LATER },
  'scene.addLight.area': { label: 'Area Light', reason: LATER },
  'scene.addLight.point': { label: 'Point Light', reason: LATER },
  'scene.addLight.spot': { label: 'Spot Light', reason: LATER },
  'scene.addLight.sun': { label: 'Sun', reason: LATER },
  'scene.addCamera': { label: 'Add Camera', reason: LATER },
  'scene.environment': { label: 'Environment...', reason: LATER },
  'scene.studioPresets': { label: 'Studio Presets...', reason: LATER },
  'scene.group': { label: 'Group Selection', keys: 'Mod+G', reason: LATER },
  'scene.snapshot': { label: 'Save Snapshot', reason: LATER },
  'render.start': { label: 'Render', reason: LATER },
  'render.stop': { label: 'Stop Render', reason: LATER },
  'render.region': { label: 'Render Region', reason: LATER },
  'render.saveImage': { label: 'Save Image...', reason: LATER },
  'render.turntable': { label: 'Turntable...', reason: LATER },
  'render.queue': { label: 'Render Queue...', reason: LATER },
  'view.terminal': { label: 'Terminal', keys: 'Mod+J', reason: LATER },
  'view.newTerminal': { label: 'New Terminal', reason: LATER },
  'agent.claude': { label: 'Claude Code', keys: 'Shift+Mod+J', reason: LATER },
  'agent.chat': { label: 'Chat with Claude', keys: 'Alt+Mod+J', reason: LATER },
  'agent.connect': { label: 'Connect an Agent...', reason: LATER },
};

export const pendingInfo = (id: string): PendingInfo | undefined => PENDING[id];

const c = (command: string, section = 0, label?: string): MenuEntry => (label ? { command, section, label } : { command, section });

export function registerMenus(): void {
  const exit: MenuEntry[] = inTauri() && !isMacDesktop() ? [c('file.exit', 5)] : [];
  registerMenu({ id: 'file', label: 'File', items: [
    c('file.new'), c('file.open'), c('file.recent'),
    c('file.save', 1), c('file.saveAs', 1),
    c('file.import', 2), c('file.importCad', 2), c('file.exportScene', 2),
    c('app.home', 4), c('workspace.close', 4, 'Close Project'),
    ...exit,
  ] });
  registerMenu({ id: 'edit', label: 'Edit', items: [
    c('edit.undo'), c('edit.redo'),
    c('edit.cut', 1), c('edit.copy', 1), c('edit.paste', 1), c('edit.selectAll', 1),
    c('edit.duplicate', 2), c('edit.delete', 2),
    c('edit.palette', 3), c('app.shortcuts', 3), c('app.settings', 3),
  ] });
  registerMenu({ id: 'view', label: 'View', items: [
    c('view.toggleLibrary'), c('view.toggleInspector'), c('view.dock'),
    c('view.frame', 1), c('view.resetCamera', 1),
    { label: 'Viewport Mode', section: 2, items: [c('view.mode.render'), c('view.mode.material'), c('view.mode.solid'), c('view.mode.wireframe')] },
    c('view.zoomIn', 4), c('view.zoomOut', 4), c('view.zoomReset', 4),
  ] });
  registerMenu({ id: 'scene', label: 'Scene', items: [
    { label: 'Add Light', items: [c('scene.addLight.area'), c('scene.addLight.point'), c('scene.addLight.spot'), c('scene.addLight.sun')] },
    c('scene.addCamera'),
    c('scene.environment', 1), c('scene.studioPresets', 1),
    c('scene.group', 2), c('scene.snapshot', 2),
  ] });
  registerMenu({ id: 'render', label: 'Render', items: [
    c('render.start'), c('render.stop'),
    c('render.region', 1), c('render.saveImage', 1),
    c('render.turntable', 2), c('render.queue', 2),
  ] });
  registerMenu({ id: 'window', label: 'Window', items: [
    { label: 'Theme', items: THEMES.map(([id]) => c(`window.theme.${id}`)) },
  ] });
  registerMenu({ id: 'agent', label: 'Agent', items: [
    c('view.terminal'), c('view.newTerminal'), c('agent.claude'), c('agent.chat'),
    c('agent.connect', 1),
  ] });
  registerMenu({ id: 'help', label: 'Help', items: [
    c('app.shortcuts'),
    ...(inTauri() ? [c('help.checkUpdates', 1)] : []),
    c('help.about', 2),
  ] });
}

export function registerMenuCommands(openContext: (id: string, x: number, y: number, extra: Record<string, unknown> | undefined, keyboard: boolean) => boolean): void {
  registerCommand({
    id: 'menu.context', label: 'Context Menu', palette: false,
    run: (args) => {
      const a = args ?? {};
      const id = typeof a.id === 'string' ? a.id : '';
      const keyboard = typeof a.x !== 'number' || typeof a.y !== 'number';
      const x = typeof a.x === 'number' ? a.x : window.innerWidth / 2, y = typeof a.y === 'number' ? a.y : window.innerHeight / 2;
      const extra = a.args && typeof a.args === 'object' ? a.args as Record<string, unknown> : undefined;
      return openContext(id.startsWith('context.') ? id : `context.${id}`, x, y, extra, keyboard);
    },
  });
  if (inTauri() && !isMacDesktop()) registerCommand({
    id: 'file.exit', label: 'Exit', group: 'File', keys: ['Mod+Q'],
    run: () => { void import('@tauri-apps/api/window').then((m) => m.getCurrentWindow().close()).catch(() => undefined); },
  });
  for (const [id, label] of THEMES) registerCommand({ id: `window.theme.${id}`, label, group: 'Theme', checked: () => currentTheme() === id, run: () => setTheme(id) });
  registerCommand({ id: 'view.zoomIn', label: 'Zoom In', group: 'View', keys: ['Mod+=', 'Shift+Mod+='], description: 'Makes the whole interface larger.', run: () => { void zoomIn(); } });
  registerCommand({ id: 'view.zoomOut', label: 'Zoom Out', group: 'View', keys: ['Mod+-'], description: 'Makes the whole interface smaller.', run: () => { void zoomOut(); } });
  registerCommand({ id: 'view.zoomReset', label: 'Actual Size', group: 'View', keys: ['Mod+0'], description: 'Puts the interface back to its normal size.', run: () => { void zoomReset(); } });
  registerCommand({ id: 'help.about', label: `About ${APP_NAME}`, group: 'Help', run: about });
  if (inTauri()) registerCommand({ id: 'help.checkUpdates', label: 'Check for Updates...', group: 'Help', run: checkUpdates });
}

export function registerTextEditCommands(): void {
  const exec = (action: 'cut' | 'copy' | 'selectAll'): void => { document.execCommand(action); };
  const paste = (): void => {
    if (document.execCommand('paste')) return;
    void navigator.clipboard?.readText().then((text) => { if (text && textFieldFocused()) document.execCommand('insertText', false, text); }).catch(() => undefined);
  };
  const selected = (): boolean => textFieldFocused() || !(document.getSelection()?.isCollapsed ?? true);
  const specs: CommandSpec[] = [
    { id: 'edit.cut', label: 'Cut', keys: ['Mod+X'], group: 'Edit', palette: false, enabled: textFieldFocused, run: () => exec('cut') },
    { id: 'edit.copy', label: 'Copy', keys: ['Mod+C'], group: 'Edit', palette: false, enabled: selected, run: () => exec('copy') },
    { id: 'edit.paste', label: 'Paste', keys: ['Mod+V'], group: 'Edit', palette: false, enabled: textFieldFocused, run: paste },
    { id: 'edit.selectAll', label: 'Select All', keys: ['Mod+A'], group: 'Edit', palette: false, enabled: textFieldFocused, run: () => exec('selectAll') },
  ];
  for (const s of specs) {
    if (getCommand(s.id)) continue;
    registerCommand({ ...s, keys: (s.keys ?? []).filter((k) => !commandForCombo(k)) });
  }
}

function about(): void {
  const d = new Dialog(`About ${APP_NAME}`);
  d.body.appendChild(el(`<div class="fsh-about">
<p class="fsh-about-name" translate="no"></p>
<p></p>
<p class="fsh-about-legal"></p>
<div class="fsh-about-credits" data-no-i18n>
<p>Human Base Meshes by Blender Studio, CC0 1.0. Authors: Julien Kaspar, Dan Ulrich, Paul Kotelevets, Tonatiuh de San Julián.</p>
<p>Ellie from Sprite Fright, (c) Blender Foundation / Blender Studio, CC-BY; converted to glTF and given a bodysuit by NodeAgentc, Inc. Licence: https://creativecommons.org/licenses/by/4.0/</p>
<p>Poses: Ellie Pose Library v2.0.0 by Blender Studio (https://studio.blender.org/projects/sprite-fright/ellie/), copyright Blender Foundation, CC-BY (the source names no version; licence: https://creativecommons.org/licenses/by/4.0/); retargeted onto our bodies by NodeAgentc, Inc.</p>
<p>Momentum Human Rig, Copyright (c) Meta Platforms, Inc. and affiliates, Apache-2.0. MPFB2 by the MakeHuman community, CC0 1.0.</p>
</div>
</div>`));
  const ps = d.body.querySelectorAll('p');
  ps[0].textContent = `${APP_NAME} ${VERSION}`;
  ps[1].textContent = t('A physically based product renderer of the Form family.');
  ps[2].textContent = t('Copyright 2026 NodeAgentc, Inc. Licensed under the Apache License 2.0.');
  d.action('Close', () => d.close(), 'primary');
  d.open();
}

interface UpdateReport { status: 'unconfigured' | 'available' | 'current' | 'failed'; version?: string | null; message: string; notes?: string | null }

async function checkUpdates(): Promise<void> {
  try {
    const { invoke } = await import('@tauri-apps/api/core');
    const report = await invoke<UpdateReport>('check_for_update');
    if (report.status !== 'available') { toast(report.message, report.status === 'failed' ? 'error' : 'info'); return; }
    const yes = await confirmDialog('Update available', t('Version {version} is available. Install it and restart FormShot?', { version: report.version ?? '' }), { ok: 'Install and Restart', cancel: 'Later' });
    if (!yes || !await settleUnsaved()) return;
    await invoke('install_update');
  } catch (err) {
    toast(err instanceof Error ? err.message : String(err), 'error');
  }
}
