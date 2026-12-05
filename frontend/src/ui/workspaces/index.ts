import './workspaces.css';
import type { ModuleContext } from '../../shell/app-shell';
import { confirmDialog } from '../../shell/dialog';
import { setAttr } from '../../shell/dom';
import {
  onRegistryChange, registerCommand, registerCommands, registerMenu,
  type CommandSpec, type Disposer, type MenuEntry,
} from '../../shell/registry';
import { askName } from './dialogs';
import { gateCommand, keyAllowed, watchKeys } from './keys';
import { BUILTINS, anyPanelOpen, applyLayout, capture, panelsOf } from './layouts';
import { SectionOrder } from './sections';
import { syncWithService, workspaces, type Layout, type UserWorkspace, type WorkspaceState } from './store';

const MENU_ORDER = 45;
const FULL_ATTR = 'data-fsh-full';
const MAX_USER = 40;
const GROUP = 'Workspace';

type Patch = Partial<Omit<WorkspaceState, 'rev'>>;

export async function mount(ctx: ModuleContext): Promise<void> {
  const { t, shell, slots, toast } = ctx;
  watchKeys();
  await syncWithService(ctx.api);
  const order = new SectionOrder(slots.inspectorPage);
  const state = (): WorkspaceState => workspaces.value;
  const save = (patch: Patch): void => {
    const { rev: _rev, ...rest } = state();
    workspaces.set({ ...rest, ...patch });
  };
  let applying = false;
  const quietly = (fn: () => void): void => {
    applying = true;
    try { fn(); } finally { applying = false; }
  };
  const fullAttr = (on: boolean): void => setAttr(document.documentElement, FULL_ATTR, on ? 'on' : null);
  const userOf = (id: string | null | undefined): UserWorkspace | undefined => state().user.find((w) => w.id === id);
  const activeUser = (): UserWorkspace | undefined => {
    const a = state().active;
    return a?.startsWith('user:') ? userOf(a.slice(5)) : undefined;
  };

  const use = (active: string, layout: Layout): void => {
    quietly(() => { fullAttr(false); applyLayout(shell, slots, layout); });
    save({ active, full: null });
  };

  const toggleFull = (): void => {
    const snap = state().full;
    if (snap) {
      quietly(() => { fullAttr(false); applyLayout(shell, slots, snap); });
      save({ full: null });
      return;
    }
    const was = panelsOf(shell);
    quietly(() => { applyLayout(shell, slots, { library: false, inspector: false, timeline: false, dock: false }); fullAttr(true); });
    save({ full: was });
  };

  const leftFull = (): void => {
    if (applying || !state().full || !anyPanelOpen(shell)) return;
    fullAttr(false);
    save({ full: null });
  };

  const saveCurrent = async (): Promise<void> => {
    const name = await askName('Save Current as Workspace', t('Workspace {n}', { n: state().user.length + 1 }), 'Save');
    if (!name) return;
    const layout = capture(shell, slots);
    const same = state().user.find((w) => w.name.toLowerCase() === name.toLowerCase());
    if (same) {
      const ok = await confirmDialog('Save Current as Workspace', t('A workspace named {name} exists. Replace it?', { name: same.name }), { ok: 'Replace' });
      if (!ok) return;
      save({ user: state().user.map((w) => (w.id === same.id ? { ...w, layout } : w)), active: `user:${same.id}` });
      return;
    }
    if (state().user.length >= MAX_USER) { toast(t('You can keep up to {n} workspaces. Delete one first.', { n: MAX_USER }), 'error'); return; }
    const id = `${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`;
    save({ user: [...state().user, { id, name, layout }], active: `user:${id}` });
  };

  const targetOf = (args?: Record<string, unknown>): UserWorkspace | undefined => (typeof args?.id === 'string' ? userOf(args.id) : activeUser());

  const rename = async (args?: Record<string, unknown>): Promise<void> => {
    const w = targetOf(args);
    if (!w) return;
    const name = await askName('Rename Workspace', w.name, 'Rename');
    if (!name || name === w.name) return;
    save({ user: state().user.map((x) => (x.id === w.id ? { ...x, name } : x)) });
  };

  const remove = async (args?: Record<string, unknown>): Promise<void> => {
    const w = targetOf(args);
    if (!w) return;
    const ok = await confirmDialog('Delete Workspace', t('Delete the workspace {name}? This cannot be undone.', { name: w.name }), { ok: 'Delete', danger: true });
    if (!ok) return;
    const active = state().active === `user:${w.id}` ? null : state().active;
    save({ user: state().user.filter((x) => x.id !== w.id), active });
  };

  const hasUser = (): boolean => state().user.length > 0;
  registerCommands([
    ...BUILTINS.map((b): CommandSpec => ({
      id: `workspaces.builtin.${b.id}`, label: b.name, group: GROUP, enabled: keyAllowed,
      description: 'Arrange the panels for this kind of work.',
      checked: () => state().active === `builtin:${b.id}`, run: () => use(`builtin:${b.id}`, b.layout),
    })),
    { id: 'workspaces.save', label: 'Save Current as Workspace...', group: GROUP, run: () => saveCurrent() },
    {
      id: 'workspaces.update', label: () => { const w = activeUser(); return w ? t('Update {name}', { name: w.name }) : 'Update Workspace'; }, group: GROUP,
      description: 'Store the current panels in the chosen workspace of your own.',
      enabled: () => activeUser() !== undefined,
      run: () => { const w = activeUser(); if (w) save({ user: state().user.map((x) => (x.id === w.id ? { ...x, layout: capture(shell, slots) } : x)) }); },
    },
    { id: 'workspaces.rename', label: 'Rename Workspace', group: GROUP, palette: false, enabled: hasUser, run: (a) => rename(a) },
    { id: 'workspaces.delete', label: 'Delete Workspace', group: GROUP, palette: false, enabled: hasUser, run: (a) => remove(a) },
    {
      id: 'workspaces.fullView', label: 'Full View', group: 'View', keys: ['Tab'], enabled: keyAllowed,
      description: 'Hide every panel; choose again to bring back exactly what was shown.',
      checked: () => state().full !== null, run: toggleFull,
    },
    {
      id: 'workspaces.resetSections', label: 'Reset Section Order', group: GROUP,
      description: 'Put the inspector sections back in their first order on every page.',
      enabled: () => order.hasCustomOrder(), run: () => order.reset(),
    },
  ]);
  gateCommand('view.toggleInspector');
  gateCommand('view.toggleLibrary');

  const userCommands = new Map<string, Disposer>();
  let menuOff: Disposer | null = null;
  let menuSig = '';
  const syncUser = (): void => {
    const user = state().user;
    for (const [id, off] of userCommands) if (!user.some((w) => w.id === id)) { off(); userCommands.delete(id); }
    for (const w of user) {
      if (userCommands.has(w.id)) continue;
      userCommands.set(w.id, registerCommand({
        id: `workspaces.user.${w.id}`, label: () => userOf(w.id)?.name ?? '', group: GROUP, enabled: keyAllowed,
        checked: () => state().active === `user:${w.id}`,
        run: () => { const cur = userOf(w.id); if (cur) use(`user:${cur.id}`, cur.layout); },
      }));
    }
    const sig = user.map((w) => `${w.id}\u0000${w.name}`).join('\u0001');
    if (menuOff && sig === menuSig) return;
    menuSig = sig;
    menuOff?.();
    const list = (cmd: string): MenuEntry[] => user.map((w) => ({ command: cmd, label: w.name, args: { id: w.id } }));
    menuOff = registerMenu({
      id: 'workspace', label: 'Workspace', order: MENU_ORDER,
      items: [
        ...BUILTINS.map((b): MenuEntry => ({ command: `workspaces.builtin.${b.id}` })),
        ...user.map((w): MenuEntry => ({ command: `workspaces.user.${w.id}`, section: 1 })),
        { command: 'workspaces.save', section: 2 },
        { command: 'workspaces.update', section: 2 },
        user.length ? { label: 'Rename Workspace', section: 2, items: list('workspaces.rename') } : { command: 'workspaces.rename', section: 2 },
        user.length ? { label: 'Delete Workspace', section: 2, items: list('workspaces.delete') } : { command: 'workspaces.delete', section: 2 },
        { command: 'workspaces.fullView', section: 3 },
        { command: 'workspaces.resetSections', section: 3 },
      ],
    });
  };
  workspaces.onChange(syncUser);
  syncUser();

  if (state().full) fullAttr(true);
  shell.onLayout(leftFull);
  onRegistryChange('state', leftFull);
  ctx.onReady(leftFull);
}
