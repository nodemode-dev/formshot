import { el, setHidden } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { LIGHT_CMD, SHAPE_NAMES, type LightHost, type Section } from './lights';
import { colourValue, deg, FULL_SPREAD, rad, SHAPES, shapeValue, type LightView, type ShapeKind } from './model';
import { colourRow, numberRow, selectRow, textRow, toggleRow, type Control } from './rows';

type Flag = 'camera' | 'diffuse' | 'specular' | 'shadows' | 'two_sided';

export function mountLightEditor(host: HTMLElement, ws: Workspace, edits: Edits, page: LightHost): Section {
  const none = el(`<p class="fsh-lit-none">${t('Pick a light in the list or the scene to edit it.')}</p>`);
  const body = el('<div class="fsh-lit-fields"></div>');
  host.append(none, body);

  const set = (field: string, values: Record<string, unknown>, live: boolean, shown?: unknown): void => {
    const l = page.current();
    if (!l) return;
    const target = `light:${l.key}:${field}`;
    if (shown !== undefined) edits.hold(`${l.key}:${field}`, shown);
    if (live) edits.live(target, LIGHT_CMD.set, { id: l.id, values });
    else void edits.commit(target, LIGHT_CMD.set, { id: l.id, values });
  };
  const shapeField = (field: string, v: number, live: boolean): void => {
    const l = page.current();
    if (l) set(field, { shape: { kind: l.shape, [field]: v } }, live, v);
  };
  const num = (label: string, o: { min?: number; max?: number; step: number; unit?: string }, send: (v: number, live: boolean) => void): Control<number> =>
    numberRow(body, { label, ...o, onLive: (v) => send(v, true), onCommit: (v) => send(v, false) });

  const name = textRow(body, 'Name', (v) => { const l = page.current(); if (l) void edits.once(LIGHT_CMD.rename, { id: l.id, name: v }); });
  const type = selectRow(body, 'Light type', SHAPES.map((k) => [k, SHAPE_NAMES[k]] as const), (v) => {
    const l = page.current();
    if (!l) return;
    const values: Record<string, unknown> = { shape: shapeValue(v as ShapeKind, l) };
    if (v === 'sun' && l.unit !== 'lux') { values.unit = 'lux'; values.power = 3; }
    if (v !== 'sun' && l.shape === 'sun') { values.unit = 'lumen'; values.power = 1000; }
    set('shape', values, false);
  });
  const width = num('Width', { min: 0.001, max: 1000, step: 0.01, unit: 'm' }, (v, live) => shapeField('width', v, live));
  const height = num('Height', { min: 0.001, max: 1000, step: 0.01, unit: 'm' }, (v, live) => shapeField('height', v, live));
  const radius = num('Radius', { min: 0, max: 1000, step: 0.005, unit: 'm' }, (v, live) => {
    const l = page.current();
    shapeField('radius', l?.shape === 'area_disc' ? Math.max(0.001, v) : v, live);
  });
  const cone = num('Cone angle', { min: 1, max: 179, step: 1, unit: '°' }, (v, live) => shapeField('cone_angle', rad(v), live));
  const blend = num('Cone softness', { min: 0, max: 1, step: 0.01 }, (v, live) => shapeField('blend', v, live));
  const angular = num('Angular diameter', { min: 0, max: 28.6, step: 0.05, unit: '°' }, (v, live) => shapeField('angular_diameter', rad(v), live));
  const power = num('Light power', { min: 0, max: 1e7, step: 10 }, (v, live) => set('power', { power: v }, live, v));
  const unit = selectRow(body, 'Power unit', [['lumen', 'Lumen (lm)'], ['candela', 'Candela (cd)'], ['nit', 'Nit (cd/m²)'], ['lux', 'Lux (lx)']], (v) => set('unit', { unit: v }, false, v));
  const mode = selectRow(body, 'Colour from', [['kelvin', 'Temperature'], ['rgb', 'Colour picker']], (v) => {
    const l = page.current();
    if (l) set('mode', { colour: colourValue({ mode: v as 'kelvin' | 'rgb', kelvin: l.colour.kelvin, hex: l.colour.hex }) }, false, v);
  });
  const kelvin = num('Temperature', { min: 1000, max: 40000, step: 50, unit: 'K' }, (v, live) => set('kelvin', { colour: { mode: 'kelvin', kelvin: v } }, live, v));
  const colour = colourRow(body, 'Light colour', (hex) => set('hex', { colour: colourValue({ mode: 'rgb', hex }) }, true, hex), (hex) => set('hex', { colour: colourValue({ mode: 'rgb', hex }) }, false, hex));
  const spread = num('Spread angle', { min: 0, max: FULL_SPREAD, step: 1, unit: '°' }, (v, live) => set('spread', { spread: v }, live, v));
  const soft = num('Edge softness', { min: 0, max: 1, step: 0.01 }, (v, live) => set('edge_softness', { edge_softness: v }, live, v));
  const flag = (label: string, field: Flag): Control<boolean> => toggleRow(body, label, (on) => set(field, { [field]: on }, false, on));
  const camera = flag('Visible to the camera', 'camera');
  const diffuse = flag('Diffuse lighting', 'diffuse');
  const specular = flag('Shows in reflections', 'specular');
  const shadows = flag('Casts shadows', 'shadows');
  const twoSided = flag('Two-sided', 'two_sided');

  const numbers = [width, height, radius, cone, blend, angular, power, kelvin, spread, soft];
  const others: Control<never>[] = [type, unit, mode, colour, camera, diffuse, specular, shadows, twoSided, name] as Control<never>[];

  const update = (): void => {
    const l: LightView | null = page.current();
    setHidden(none, l !== null);
    setHidden(body, l === null);
    if (!l) return;
    const h = <T>(field: string, v: T): T => edits.shown(`${l.key}:${field}`, v);
    const shape = l.shape;
    const area = shape === 'area_rect' || shape === 'area_disc';
    const colourMode = h('mode', l.colour.mode);
    name.set(l.name);
    type.set(shape);
    width.show(shape === 'area_rect'); width.set(h('width', l.width));
    height.show(shape === 'area_rect'); height.set(h('height', l.height));
    radius.show(shape === 'area_disc' || shape === 'point' || shape === 'spot'); radius.set(h('radius', l.radius));
    cone.show(shape === 'spot'); cone.set(+deg(h('cone_angle', l.coneAngle)).toFixed(3));
    blend.show(shape === 'spot'); blend.set(h('blend', l.blend));
    angular.show(shape === 'sun'); angular.set(+deg(h('angular_diameter', l.angularDiameter)).toFixed(3));
    power.set(h('power', l.power));
    unit.set(h('unit', l.unit));
    mode.set(colourMode);
    kelvin.show(colourMode === 'kelvin'); kelvin.set(h('kelvin', l.colour.kelvin));
    colour.show(colourMode === 'rgb'); colour.set(h('hex', l.colour.hex));
    spread.show(area); spread.set(h('spread', l.spread));
    soft.show(area); soft.set(h('edge_softness', l.edgeSoftness));
    twoSided.show(area);
    camera.set(h('camera', l.camera)); diffuse.set(h('diffuse', l.diffuse)); specular.set(h('specular', l.specular));
    shadows.set(h('shadows', l.shadows)); twoSided.set(h('two_sided', l.twoSided));
    const ok = ws.canRun(LIGHT_CMD.set) && !l.locked;
    const why = l.locked ? t('This light is locked') : ws.why(LIGHT_CMD.set);
    for (const c of numbers) c.enable(ok, why);
    for (const c of others) c.enable(ok, why);
    name.enable(ws.canRun(LIGHT_CMD.rename) && !l.locked, l.locked ? t('This light is locked') : ws.why(LIGHT_CMD.rename));
  };

  update();
  return { update, dispose: () => undefined };
}
