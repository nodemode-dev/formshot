import { el, escapeHtml, pendingClass, setHidden, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { ENV_CMD, type EnvStore, type PictureRole } from './env-store';
import { chooseFile, forget } from './files';
import { glyph } from './glyphs';
import type { Section } from './lights';
import { deg, fileName, isObj, rad, type PictureView } from './model';
import { action, fileRow, numberRow, selectRow, toggleRow, type Control } from './rows';

const HINTS: Record<PictureRole, string> = {
  backplate: 'A picture placed in the frame behind the product. The camera sees it; it does not light the scene.',
  background: 'A panorama the camera sees around the product instead of the environment. It does not light the scene.',
};

const known = new Map<string, string>();

export function mountPicture(host: HTMLElement, ws: Workspace, edits: Edits, store: EnvStore, role: PictureRole): Section {
  host.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t(HINTS[role]))}</p>`));
  const file = fileRow(host, 'Picture', 'Load picture...', 'Remove the picture', glyph('file'), icon('close', 16));
  const body = el('<div class="fsh-lit-fields"></div>');
  host.appendChild(body);
  let busy = false;

  const send = (field: keyof PictureView, value: unknown, live: boolean): void => {
    edits.hold(`${role}:${field}`, value);
    const args = { role, values: { [field]: value } };
    store.patchMirror(role, { [field]: value } as Partial<PictureView>);
    if (live) edits.live(`${role}:${field}`, ENV_CMD.setImage, args);
    else void edits.commit(`${role}:${field}`, ENV_CMD.setImage, args);
  };

  const controls: Control<never>[] = [];
  const fit = role === 'backplate' ? selectRow(body, 'Placement', [['fill', 'Fill the frame'], ['fit', 'Fit inside the frame'], ['stretch', 'Stretch to the frame']], (v) => send('fit', v, false)) : null;
  const rotation = role === 'background' ? numberRow(body, { label: 'Rotation', min: -180, max: 180, step: 1, unit: '°', onLive: (v) => send('rotation', rad(v), true), onCommit: (v) => send('rotation', rad(v), false) }) : null;
  const intensity = numberRow(body, { label: 'Picture brightness', min: 0, max: 100, step: 0.01, onLive: (v) => send('intensity', v, true), onCommit: (v) => send('intensity', v, false) });
  const reflections = role === 'background' ? toggleRow(body, 'In mirror reflections',(on) => send('reflections', on, false)) : null;
  const shown = toggleRow(body, 'Show the picture', (on) => send('enabled', on, false));
  for (const c of [fit, rotation, intensity, reflections, shown]) if (c) controls.push(c as Control<never>);

  const load = async (): Promise<void> => {
    if (busy) return;
    let chosen = null;
    try {
      chosen = await chooseFile('image', (on) => { busy = on; update(); });
    } catch (err) {
      toast(err instanceof Error ? err.message : String(err), 'error');
      return;
    }
    if (!chosen) return;
    const done = pendingClass(file.root);
    busy = true;
    update();
    try {
      const reply = await edits.once(ENV_CMD.loadImage, { role, path: chosen.path });
      if (reply === undefined) { forget(chosen); return; }
      const member = isObj(reply) && typeof reply.path === 'string' ? reply.path : chosen.path;
      known.set(member, chosen.name);
      const prev = store.pictures[role];
      store.remember(role, { texture: '', name: member, fit: prev?.fit ?? 'fill', intensity: prev?.intensity ?? 1, enabled: true, rotation: prev?.rotation ?? 0, reflections: prev?.reflections ?? false });
    } finally {
      busy = false;
      done();
      update();
    }
  };

  const clear = async (): Promise<void> => {
    const out = await edits.once(ENV_CMD.setImage, { role, clear: true });
    if (out !== undefined) store.remember(role, null);
  };

  file.load.addEventListener('click', () => { void load(); });
  file.clear.addEventListener('click', () => { void clear(); });

  function update(): void {
    const p = store.pictures[role];
    const name = !p ? t('No picture') : known.get(p.name) ?? (p.name ? fileName(p.name) : t('Embedded picture'));
    setText(file.name, name);
    setTitle(file.name, p?.name ?? '');
    setHidden(body, !p);
    action(file.load, 'Load picture...', ws.canRun(ENV_CMD.loadImage) && !busy, busy ? t('Loading the picture') : ws.why(ENV_CMD.loadImage));
    action(file.clear, 'Remove the picture', !!p && ws.canRun(ENV_CMD.setImage), !p ? t('No picture is set') : ws.why(ENV_CMD.setImage));
    if (!p) return;
    const h = <T>(field: string, v: T): T => edits.shown(`${role}:${field}`, v);
    fit?.set(h('fit', p.fit));
    rotation?.set(+deg(h('rotation', p.rotation)).toFixed(2));
    intensity.set(h('intensity', p.intensity));
    reflections?.set(h('reflections', p.reflections));
    shown.set(h('enabled', p.enabled));
    const ok = ws.canRun(ENV_CMD.setImage);
    for (const c of controls) c.enable(ok, ws.why(ENV_CMD.setImage));
  }

  update();
  const off = store.onChange(update);
  return { update, dispose: off };
}
