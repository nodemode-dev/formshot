import { el, setHidden } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { ENV_CMD, type EnvStore } from './env-store';
import type { Section } from './lights';
import { numberRow, toggleRow } from './rows';

const DEFAULT_DOME = { radius: 20, height: 1.7, ground: true };

export function mountDome(host: HTMLElement, ws: Workspace, edits: Edits, store: EnvStore): Section {
  const intro = el(`<p class="fsh-ws-hint">${t('A finite dome projects the environment onto a sphere and a floor around the product, so the ground in the picture meets the ground the product stands on.')}</p>`);
  host.appendChild(intro);
  const body = el('<div class="fsh-lit-fields"></div>');

  const send = (field: string, v: unknown, live: boolean): void => {
    const d = store.dome ?? DEFAULT_DOME;
    const next = { ...d, [field]: v };
    next.height = Math.min(next.height, next.radius);
    edits.hold(`dome:${field}`, next[field as keyof typeof next]);
    const args = { values: { dome: next } };
    if (live) edits.live(`dome:${field}`, ENV_CMD.set, args);
    else void edits.commit(`dome:${field}`, ENV_CMD.set, args);
  };

  const on = toggleRow(host, 'Finite dome', (v) => {
    edits.hold('dome:on', v);
    void edits.once(ENV_CMD.set, { values: { dome: v ? DEFAULT_DOME : null } });
  });
  host.appendChild(body);
  const radius = numberRow(body, { label: 'Dome radius', min: 0.01, max: 100000, step: 0.1, unit: 'm', onLive: (v) => send('radius', v, true), onCommit: (v) => send('radius', v, false) });
  const height = numberRow(body, { label: 'Projection height', min: 0, max: 100000, step: 0.05, unit: 'm', onLive: (v) => send('height', v, true), onCommit: (v) => send('height', v, false) });
  const ground = toggleRow(body, 'Flat ground', (v) => send('ground', v, false));

  const update = (): void => {
    const enabled = edits.shown('dome:on', store.dome !== null);
    const d = store.dome ?? (enabled ? DEFAULT_DOME : null);
    on.set(enabled);
    setHidden(body, !enabled);
    const ok = ws.canRun(ENV_CMD.set);
    const why = ws.why(ENV_CMD.set);
    on.enable(ok, why);
    radius.enable(ok, why);
    height.enable(ok, why);
    ground.enable(ok, why);
    if (!d) return;
    radius.set(edits.shown('dome:radius', d.radius));
    height.set(edits.shown('dome:height', d.height));
    ground.set(edits.shown('dome:ground', d.ground));
  };

  update();
  const off = store.onChange(update);
  return { update, dispose: off };
}
