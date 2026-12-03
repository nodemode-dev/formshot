import { el, setHidden } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { ENV_CMD } from './env-store';
import type { Section } from './lights';
import { deg, isObj, rad } from './model';
import { numberRow, selectRow, type Control } from './rows';

type SkyField = 'sun_elevation' | 'sun_azimuth' | 'turbidity' | 'ground_albedo' | 'sun_intensity' | 'sun_size';

const DEFAULTS: Record<SkyField, number> = { sun_elevation: 0.6, sun_azimuth: 0.8, turbidity: 2.5, ground_albedo: 0.3, sun_intensity: 1, sun_size: 0.0093 };
const ANGLES: ReadonlySet<SkyField> = new Set(['sun_elevation', 'sun_azimuth', 'sun_size']);

export function mountSky(host: HTMLElement, ws: Workspace, edits: Edits): Section {
  const note = el(`<p class="fsh-lit-none">${t('Choose Sky as the background to set the sun and the atmosphere.')}</p>`);
  const body = el('<div class="fsh-lit-fields"></div>');
  host.append(note, body);

  const sky = (): Record<string, unknown> | null => {
    const env = ws.client.summary?.environment;
    return env?.source === 'sky' ? (isObj(env.sky) ? env.sky : {}) : null;
  };
  const send = (field: string, v: unknown, live: boolean): void => {
    edits.hold(`sky:${field}`, v);
    const args = { values: { source: { kind: 'sky', sky: { [field]: v } } } };
    if (live) edits.live(`sky:${field}`, ENV_CMD.set, args);
    else void edits.commit(`sky:${field}`, ENV_CMD.set, args);
  };

  const model = selectRow(body, 'Sky model', [['simple', 'Simple sky'], ['hosek_wilkie', 'Physical sky']], (v) => send('model', v, false));
  const rows = new Map<SkyField, Control<number>>();
  const add = (field: SkyField, label: string, o: { min: number; max: number; step: number; unit?: string }): void => {
    const toEngine = (v: number): number => (ANGLES.has(field) ? rad(v) : v);
    rows.set(field, numberRow(body, { label, ...o, onLive: (v) => send(field, toEngine(v), true), onCommit: (v) => send(field, toEngine(v), false) }));
  };
  add('sun_elevation', 'Sun elevation', { min: -90, max: 90, step: 0.5, unit: '°' });
  add('sun_azimuth', 'Sun azimuth', { min: -180, max: 180, step: 1, unit: '°' });
  add('turbidity', 'Turbidity', { min: 1, max: 10, step: 0.05 });
  add('ground_albedo', 'Ground albedo', { min: 0, max: 1, step: 0.01 });
  add('sun_intensity', 'Sun strength', { min: 0, max: 10, step: 0.01 });
  add('sun_size', 'Sun size', { min: 0, max: 28.6, step: 0.01, unit: '°' });
  const hint = el(`<p class="fsh-ws-hint">${t('The physical sky is in real daylight units: lower the exposure on the Image page by about 9 stops.')}</p>`);
  body.appendChild(hint);

  const update = (): void => {
    const s = sky();
    setHidden(note, s !== null);
    setHidden(body, s === null);
    if (!s) return;
    const m = edits.shown('sky:model', s.model === 'hosek_wilkie' ? 'hosek_wilkie' : 'simple');
    model.set(m);
    setHidden(hint, m !== 'hosek_wilkie');
    for (const [field, row] of rows) {
      const raw = typeof s[field] === 'number' ? s[field] as number : DEFAULTS[field];
      const v = edits.shown(`sky:${field}`, raw);
      row.set(ANGLES.has(field) ? +deg(v).toFixed(2) : v);
    }
    const ok = ws.canRun(ENV_CMD.set);
    const why = ws.why(ENV_CMD.set);
    model.enable(ok, why);
    for (const row of rows.values()) row.enable(ok, why);
  };

  update();
  const offs = [ws.client.onSummary(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return { update, dispose: () => { for (const off of offs) off(); } };
}
