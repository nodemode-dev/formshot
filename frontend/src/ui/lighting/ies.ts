import { el, pendingClass, setHidden, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { chooseFile, forget } from './files';
import { glyph } from './glyphs';
import { LIGHT_CMD, type LightHost, type Section } from './lights';
import { deg, fileName, isObj, rad } from './model';
import { action, fileRow, numberRow, selectRow } from './rows';

interface Profile { path: string; lumens: number | null }

const known = new Map<string, string>();

export function mountIes(host: HTMLElement, ws: Workspace, edits: Edits, page: LightHost): Section {
  const note = el(`<p class="fsh-lit-none">${t('IES profiles shape point and spot lights only.')}</p>`);
  const body = el('<div class="fsh-lit-fields"></div>');
  host.append(note, body);
  const file = fileRow(body, 'IES file','Load IES file...', 'Remove the profile', glyph('file'), icon('close', 16));
  const meta = el('<p class="fsh-ws-hint fsh-lit-meta fsh-tabular" data-no-i18n></p>');
  body.appendChild(meta);
  const profiles = new Map<string, Profile>();
  let asked = '';
  let busy = false;

  const set = (field: string, args: Record<string, unknown>, live: boolean, shown: unknown): void => {
    const l = page.current();
    if (!l) return;
    edits.hold(`${l.key}:ies.${field}`, shown);
    const full = { id: l.id, ...args };
    if (live) edits.live(`ies:${l.key}:${field}`, LIGHT_CMD.setIes, full);
    else void edits.commit(`ies:${l.key}:${field}`, LIGHT_CMD.setIes, full);
  };
  const multiplier = numberRow(body, { label: 'Multiplier', min: 0, max: 1e6, step: 0.01, onLive: (v) => set('multiplier', { multiplier: v }, true, v), onCommit: (v) => set('multiplier', { multiplier: v }, false, v) });
  const rotation = numberRow(body, { label: 'Profile rotation', min: -180, max: 180, step: 1, unit: '°', onLive: (v) => set('rotation', { rotation: rad(v) }, true, rad(v)), onCommit: (v) => set('rotation', { rotation: rad(v) }, false, rad(v)) });
  const intensity = selectRow(body, 'Strength from', [['power', 'The light power'], ['file', 'The file (candela)']], (v) => set('intensity', { intensity: v }, false, v));

  const readProfiles = async (): Promise<void> => {
    if (!ws.canRun(LIGHT_CMD.iesInfo)) return;
    const out = await ws.client.dispatch<Record<string, unknown>>(LIGHT_CMD.iesInfo, {}).catch(() => null);
    const list = isObj(out) && Array.isArray(out.profiles) ? out.profiles : [];
    profiles.clear();
    for (const p of list) {
      if (!isObj(p)) continue;
      const table = isObj(p.table) ? p.table : {};
      profiles.set(String(p.texture), { path: String(p.path ?? ''), lumens: typeof table.lumens === 'number' ? table.lumens : null });
    }
    update();
  };

  const load = async (): Promise<void> => {
    const l = page.current();
    if (!l || busy) return;
    let chosen = null;
    try {
      chosen = await chooseFile('ies', (on) => { busy = on; update(); });
    } catch (err) {
      toast(err instanceof Error ? err.message : String(err), 'error');
      return;
    }
    if (!chosen) return;
    const done = pendingClass(file.root);
    busy = true;
    update();
    try {
      const reply = await edits.once(LIGHT_CMD.loadIes, { id: l.id, path: chosen.path });
      if (isObj(reply) && typeof reply.path === 'string') known.set(reply.path, chosen.name);
      if (reply === undefined) forget(chosen);
    } finally {
      busy = false;
      done();
      asked = '';
      update();
    }
  };

  const clear = (): void => {
    const l = page.current();
    if (l) void edits.once(LIGHT_CMD.setIes, { id: l.id, clear: true });
  };

  file.load.addEventListener('click', () => { void load(); });
  file.clear.addEventListener('click', clear);

  function update(): void {
    const l = page.current();
    const fits = !!l && (l.shape === 'point' || l.shape === 'spot');
    setHidden(note, !l || fits);
    setHidden(body, !fits);
    if (!l || !fits) return;
    const ies = l.ies;
    const keys = l.ies?.texture ?? '';
    if (keys && keys !== asked && !profiles.has(keys)) { asked = keys; void readProfiles(); }
    const p = ies ? profiles.get(ies.texture) : undefined;
    const name = !ies ? t('No profile') : p ? known.get(p.path) ?? fileName(p.path) : t('Embedded IES profile');
    setText(file.name, name);
    setTitle(file.name, p?.path ?? '');
    setText(meta, ies && p?.lumens != null ? t('{n} lm in the file', { n: Math.round(p.lumens) }) : '');
    setHidden(meta, !ies);
    const h = <T>(field: string, v: T): T => edits.shown(`${l.key}:ies.${field}`, v);
    multiplier.set(h('multiplier', ies?.multiplier ?? 1));
    rotation.set(+deg(h('rotation', ies?.rotation ?? 0)).toFixed(3));
    intensity.set(h('intensity', ies?.intensity ?? 'power'));
    const locked = l.locked ? t('This light is locked') : '';
    const canLoad = ws.canRun(LIGHT_CMD.loadIes) && !l.locked && !busy;
    action(file.load, 'Load IES file...', canLoad, locked || ws.why(LIGHT_CMD.loadIes) || (busy ? t('Loading the profile') : ''));
    action(file.clear, 'Remove the profile', !!ies && ws.canRun(LIGHT_CMD.setIes) && !l.locked, !ies ? t('The light has no profile') : locked || ws.why(LIGHT_CMD.setIes));
    const ok = !!ies && ws.canRun(LIGHT_CMD.setIes) && !l.locked;
    const why = !ies ? t('Load a profile first') : locked || ws.why(LIGHT_CMD.setIes);
    multiplier.enable(ok, why);
    rotation.enable(ok, why);
    intensity.enable(ok, why);
  }

  update();
  return { update, dispose: () => undefined };
}
