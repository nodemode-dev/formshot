import { el, escapeHtml, patchList, q, setAttr, setClass, setDisabled, setHidden, setPressed, setText, setTitle } from '../../shell/dom';
import { icon, setIcon } from '../../shell/icons';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { AimMode } from './aim';
import type { Edits } from './edits';
import { ENV_CMD, type EnvStore } from './env-store';
import { glyph, setLitGlyph } from './glyphs';
import type { Section } from './lights';
import { colourValue, createdId, deg, rad, worldToLatLong, type PinView } from './model';
import { action, colourRow, numberRow, selectRow, textRow, toggleRow, type Control } from './rows';

const MAX_PINS = 32;

function latLong(p: PinView, rotation: number): { latitude: number; longitude: number } {
  return p.mode === 'world' ? worldToLatLong(p.vector, rotation) : { latitude: p.latitude, longitude: p.longitude };
}

export function mountPins(host: HTMLElement, ws: Workspace, edits: Edits, store: EnvStore): Section {
  const root = el(`<div class="fsh-lit-block">
<div class="fsh-lit-tools" role="toolbar">
<button type="button" class="fsh-btn is-sm fsh-lit-pin-add">${icon('plus', 14)}<span>${escapeHtml(t('Add pin'))}</span></button>
<span class="fsh-lit-gap"></span>
<button type="button" class="fsh-icon-btn fsh-lit-pin-aim" aria-pressed="false">${glyph('aim')}</button>
<button type="button" class="fsh-icon-btn fsh-lit-pin-remove">${icon('trash', 16)}</button>
</div>
<p class="fsh-ws-hint fsh-lit-aim-hint" hidden></p>
<div class="fsh-lit-list" role="listbox"></div>
<p class="fsh-lit-empty" hidden></p>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-lit-list');
  const empty = q(root, '.fsh-lit-empty');
  const hint = q(root, '.fsh-lit-aim-hint');
  const addBtn = q<HTMLButtonElement>(root, '.fsh-lit-pin-add');
  const aimBtn = q<HTMLButtonElement>(root, '.fsh-lit-pin-aim');
  const removeBtn = q<HTMLButtonElement>(root, '.fsh-lit-pin-remove');
  setAttr(list, 'aria-label', t('Pins'));
  setAttr(q(root, '.fsh-lit-tools'), 'aria-label', t('Pin actions'));
  setAttr(aimBtn, 'aria-label', t('Aim a pin at the product'));
  setAttr(removeBtn, 'aria-label', t('Delete pin'));
  setText(hint, t('Click the product in the viewport where the highlight should fall. Escape cancels.'));

  const none = el(`<p class="fsh-lit-none">${t('Pick a pin to edit it.')}</p>`);
  const body = el('<div class="fsh-lit-fields"></div>');
  root.append(none, body);

  let current: string | null = null;
  let awaiting: string | null = null;
  const aim = new AimMode(ws, () => update());

  const pin = (): PinView | null => store.pin(current);
  const set = (field: string, values: Record<string, unknown>, live: boolean, shown: unknown): void => {
    const p = pin();
    if (!p) return;
    edits.hold(`pin:${p.key}:${field}`, shown);
    const args = { id: p.id, values };
    if (live) edits.live(`pin:${p.key}:${field}`, ENV_CMD.setPin, args);
    else void edits.commit(`pin:${p.key}:${field}`, ENV_CMD.setPin, args);
  };
  const num = (label: string, o: { min?: number; max?: number; step: number; unit?: string }, send: (v: number, live: boolean) => void): Control<number> =>
    numberRow(body, { label, ...o, onLive: (v) => send(v, true), onCommit: (v) => send(v, false) });
  const direction = (lat: number, lon: number, live: boolean): void => {
    const p = pin();
    if (!p) return;
    const ll = latLong(p, store.rotation);
    const latitude = Number.isNaN(lat) ? ll.latitude : lat;
    const longitude = Number.isNaN(lon) ? ll.longitude : lon;
    edits.hold(`pin:${p.key}:lat`, latitude);
    edits.hold(`pin:${p.key}:lon`, longitude);
    const args = { id: p.id, values: { direction: { mode: 'lat_long', latitude, longitude } } };
    if (live) edits.live(`pin:${p.key}:direction`, ENV_CMD.setPin, args);
    else void edits.commit(`pin:${p.key}:direction`, ENV_CMD.setPin, args);
  };
  const shapeField = (field: string, v: number, live: boolean): void => {
    const p = pin();
    if (p) set(field, { shape: { kind: p.shape, [field]: v } }, live, v);
  };

  const name = textRow(body, 'Name', (v) => set('name', { name: v }, false, v));
  const enabled = toggleRow(body, 'Pin on', (on) => set('enabled', { enabled: on }, false, on));
  const lat = num('Latitude', { min: -90, max: 90, step: 0.5, unit: '°' }, (v, live) => direction(rad(v), NaN, live));
  const lon = num('Longitude', { min: -180, max: 180, step: 0.5, unit: '°' }, (v, live) => direction(NaN, rad(v), live));
  const shape = selectRow(body, 'Pin shape', [['rect', 'Rectangle'], ['disc', 'Disc']], (v) => {
    const p = pin();
    if (!p) return;
    const s = v === 'disc' ? { kind: 'disc', diameter: Math.max(p.width, p.height) } : { kind: 'rect', width: p.diameter, height: +(p.diameter * 0.7).toFixed(4) };
    set('shape', { shape: s }, false, v);
  });
  const width = num('Pin width', { min: 0.1, max: 179, step: 0.5, unit: '°' }, (v, live) => shapeField('width', rad(v), live));
  const height = num('Pin height', { min: 0.1, max: 179, step: 0.5, unit: '°' }, (v, live) => shapeField('height', rad(v), live));
  const diameter = num('Pin diameter', { min: 0.1, max: 179, step: 0.5, unit: '°' }, (v, live) => shapeField('diameter', rad(v), live));
  const roll = num('Roll', { min: -180, max: 180, step: 1, unit: '°' }, (v, live) => set('roll', { roll: rad(v) }, live, rad(v)));
  const softness = num('Softness', { min: 0, max: 1, step: 0.01 }, (v, live) => set('softness', { softness: v }, live, v));
  const intensity = num('Pin luminance',{ min: 0, max: 1e7, step: 10, unit: 'nt' }, (v, live) => set('intensity', { intensity: v }, live, v));
  const mode = selectRow(body, 'Colour from', [['kelvin', 'Temperature'], ['rgb', 'Colour picker']], (v) => {
    const p = pin();
    if (p) set('mode', { colour: colourValue({ mode: v as 'kelvin' | 'rgb', kelvin: p.colour.kelvin, hex: p.colour.hex }) }, false, v);
  });
  const kelvin = num('Temperature', { min: 1000, max: 40000, step: 50, unit: 'K' }, (v, live) => set('kelvin', { colour: { mode: 'kelvin', kelvin: v } }, live, v));
  const colour = colourRow(body, 'Light colour', (hex) => set('hex', { colour: colourValue({ mode: 'rgb', hex }) }, true, hex), (hex) => set('hex', { colour: colourValue({ mode: 'rgb', hex }) }, false, hex));
  const camera = toggleRow(body, 'Visible to the camera', (on) => set('camera', { camera: on }, false, on));
  const controls: Control<never>[] = [name, enabled, lat, lon, shape, width, height, diameter, roll, softness, intensity, mode, kelvin, colour, camera] as Control<never>[];

  const pick = (key: string | null): void => {
    if (key !== null && !store.pin(key)) { awaiting = key; return; }
    awaiting = null;
    if (key === current) return;
    current = key;
    update();
  };

  const add = async (values: Record<string, unknown> = {}): Promise<void> => {
    const n = store.pins.length + 1;
    const reply = await edits.once(ENV_CMD.addPin, { pin: { name: t('Pin {n}', { n }), ...values } });
    const id = createdId(reply);
    if (id) pick(id);
  };

  const remove = async (): Promise<void> => {
    const p = pin();
    if (!p) return;
    const at = store.pins.findIndex((x) => x.key === p.key);
    await edits.once(ENV_CMD.removePin, { id: p.id });
    const next = store.pins.filter((x) => x.key !== p.key)[Math.max(0, at - 1)];
    current = next?.key ?? null;
    update();
  };

  const aimAt = async (): Promise<void> => {
    if (aim.armed) { aim.cancel(); return; }
    const r = await aim.start();
    if (!r) return;
    if (!r.direction) { toast(r.message, 'error'); return; }
    const ll = worldToLatLong(r.direction, store.rotation);
    const p = pin();
    if (p) {
      edits.hold(`pin:${p.key}:lat`, ll.latitude);
      edits.hold(`pin:${p.key}:lon`, ll.longitude);
      await edits.commit(`pin:${p.key}:direction`, ENV_CMD.setPin, { id: p.id, values: { direction: { mode: 'lat_long', ...ll } } });
    } else await add({ direction: { mode: 'lat_long', ...ll } });
  };

  addBtn.addEventListener('click', () => { void add(); });
  aimBtn.addEventListener('click', () => { void aimAt(); });
  removeBtn.addEventListener('click', () => { void remove(); });

  const rowOf = (target: EventTarget | null): HTMLElement | null => (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-lit-item') ?? null;
  list.addEventListener('click', (e) => {
    const row = rowOf(e.target);
    const p = store.pin(row?.dataset.key ?? null);
    if (!row || !p) return;
    if ((e.target as HTMLElement).closest('.fsh-lit-item-eye')) {
      edits.hold(`pin:${p.key}:enabled`, !p.enabled);
      void edits.once(ENV_CMD.setPin, { id: p.id, values: { enabled: !p.enabled } });
      return;
    }
    row.focus();
    pick(p.key);
  });
  list.addEventListener('keydown', (e) => {
    const row = rowOf(e.target);
    if (!row || (e.key !== 'ArrowDown' && e.key !== 'ArrowUp')) return;
    const next = (e.key === 'ArrowDown' ? row.nextElementSibling : row.previousElementSibling) as HTMLElement | null;
    if (next) { next.focus(); pick(next.dataset.key ?? null); }
    e.preventDefault();
    e.stopPropagation();
  });

  const paintRow = (row: HTMLElement, p: PinView): void => {
    const on = edits.shown(`pin:${p.key}:enabled`, p.enabled);
    const ll = latLong(p, store.rotation);
    setAttr(row, 'aria-selected', p.key === current ? 'true' : 'false');
    setLitGlyph(q(row, '.fsh-lit-item-glyph'), p.shape === 'disc' ? 'pinDisc' : 'pin');
    setText(q(row, '.fsh-lit-item-name'), p.name);
    setText(q(row, '.fsh-lit-item-sub'), `${Math.round(p.intensity)} nt · ${Math.round(deg(ll.latitude))}°, ${Math.round(deg(ll.longitude))}°`);
    setClass(row, 'is-off', !on);
    const eye = q<HTMLButtonElement>(row, '.fsh-lit-item-eye');
    setIcon(eye, on ? 'eye' : 'eyeOff');
    const label = on ? t('Turn off') : t('Turn on');
    setAttr(eye, 'aria-label', label);
    setAttr(eye, 'aria-pressed', on ? 'false' : 'true');
    setDisabled(eye, !ws.canRun(ENV_CMD.setPin));
    setTitle(eye, ws.canRun(ENV_CMD.setPin) ? label : ws.why(ENV_CMD.setPin));
  };

  function update(): void {
    if (awaiting && store.pin(awaiting)) { current = awaiting; awaiting = null; }
    if (current !== null && !store.pin(current)) current = null;
    if (current === null && store.pins.length) current = store.pins[0].key;
    patchList(list, store.pins, {
      key: (p) => p.key,
      create: (p) => {
        const row = el(`<div class="fsh-lit-item" role="option" tabindex="-1">
<span class="fsh-lit-item-glyph"></span>
<span class="fsh-lit-item-text"><span class="fsh-lit-item-name" data-no-i18n></span><span class="fsh-lit-item-sub fsh-tabular" data-no-i18n></span></span>
<button type="button" class="fsh-icon-btn fsh-lit-item-eye"></button>
</div>`);
        paintRow(row, p);
        return row;
      },
      update: paintRow,
    });
    const ready = ws.client.state === 'ready' && ws.client.summary !== null;
    const msg = !ready ? '' : store.pins.length ? '' : t('No pins yet. A pin paints a soft studio light into the environment; add one or aim one at the product.');
    setText(empty, msg);
    setHidden(empty, msg === '');
    setHidden(hint, !aim.armed);
    setPressed(aimBtn, aim.armed);
    const full = store.pins.length >= MAX_PINS;
    action(addBtn, 'Add pin', ws.canRun(ENV_CMD.addPin) && !full, full ? t('An environment holds at most 32 pins') : ws.why(ENV_CMD.addPin));
    const canAim = aim.available() && ws.canRun(ENV_CMD.setPin) && ws.canRun(ENV_CMD.addPin);
    action(aimBtn, 'Aim a pin at the product', canAim || aim.armed, aim.available() ? ws.why(ENV_CMD.setPin) : t('The viewport is not ready'));
    const p = pin();
    action(removeBtn, 'Delete pin', !!p && ws.canRun(ENV_CMD.removePin), !p ? t('Pick a pin first') : ws.why(ENV_CMD.removePin));
    setHidden(none, p !== null || store.pins.length === 0);
    setHidden(body, p === null);
    if (!p) return;
    const h = <T>(field: string, v: T): T => edits.shown(`pin:${p.key}:${field}`, v);
    const ll = latLong(p, store.rotation);
    const pinShape = h('shape', p.shape);
    const colourMode = h('mode', p.colour.mode);
    name.set(p.name);
    enabled.set(h('enabled', p.enabled));
    lat.set(+deg(h('lat', ll.latitude)).toFixed(2));
    lon.set(+deg(h('lon', ll.longitude)).toFixed(2));
    shape.set(pinShape);
    width.show(pinShape === 'rect'); width.set(+deg(h('width', p.width)).toFixed(2));
    height.show(pinShape === 'rect'); height.set(+deg(h('height', p.height)).toFixed(2));
    diameter.show(pinShape === 'disc'); diameter.set(+deg(h('diameter', p.diameter)).toFixed(2));
    roll.set(+deg(h('roll', p.roll)).toFixed(2));
    softness.set(h('softness', p.softness));
    intensity.set(h('intensity', p.intensity));
    mode.set(colourMode);
    kelvin.show(colourMode === 'kelvin'); kelvin.set(h('kelvin', p.colour.kelvin));
    colour.show(colourMode === 'rgb'); colour.set(h('hex', p.colour.hex));
    camera.set(h('camera', p.camera));
    const ok = ws.canRun(ENV_CMD.setPin);
    for (const c of controls) c.enable(ok, ws.why(ENV_CMD.setPin));
  }

  update();
  const off = store.onChange(update);
  return { update, dispose: () => { aim.cancel(); off(); } };
}
