import { registerCommands, registerMenu } from '../../shell/registry';
import { toast } from '../../shell/toast';
import type { Workspace } from '../context';
import { CLIP_CMD, ClipWindow } from './clips';
import { errorText } from './common';
import { addToonHead, TOON_CMD, ToonWindow } from './toon';

export const CHARACTER_COMMANDS = {
  toonHead: 'scene.addToonHead',
  toon: 'scene.toon',
  clip: 'anim.clipWindow',
} as const;

export function mountCharacter(ws: Workspace): void {
  let toon: ToonWindow | null = null;
  let clip: ClipWindow | null = null;
  const host = ws.ctx.slots.overlayRoot;
  ws.client.onSummary(() => { if (clip?.open) clip.update(); if (toon?.open) toon.update(); });
  ws.client.onCatalogue(() => { if (clip?.open) clip.update(); if (toon?.open) toon.update(); });
  registerCommands([
    {
      id: CHARACTER_COMMANDS.toonHead, label: 'Add Toon Head', group: 'Scene',
      description: 'Add a stylised head with flat toon colours, a painted mouth and eyes, as one group.',
      enabled: () => ws.canRun(TOON_CMD.head),
      run: () => { void addToonHead(ws).catch((err) => toast(errorText(err), 'error')); },
    },
    {
      id: CHARACTER_COMMANDS.toon, label: 'Toon...', group: 'Scene',
      description: 'Add a toon head and draw, refresh or clear ink outlines as the camera sees the parts.',
      checked: () => toon?.open === true,
      run: (args) => {
        if (toon?.open && args?.open !== true) { toon.close(); return; }
        if (!toon) toon = new ToonWindow(host, ws);
        toon.show();
      },
    },
    {
      id: CHARACTER_COMMANDS.clip, label: 'Character Clip...', group: 'Animation',
      description: 'Read an F3CLIP skeletal clip, bind its joints to parts and play it from a start time, cycles times, in place or travelling.',
      enabled: () => ws.canRun(CLIP_CMD.info),
      checked: () => clip?.open === true,
      run: (args) => {
        if (clip?.open && args?.open !== true) { clip.close(); return; }
        if (!clip) clip = new ClipWindow(host, ws);
        clip.show();
      },
    },
  ]);
  registerMenu({ id: 'scene', items: [
    { command: CHARACTER_COMMANDS.toonHead, section: 4 },
    { command: CHARACTER_COMMANDS.toon, section: 4 },
    { command: CHARACTER_COMMANDS.clip, section: 4 },
  ] });
}
