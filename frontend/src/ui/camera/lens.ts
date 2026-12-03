import { el, q, setAttr, setDisabled, setHidden, setStyleVar, setText } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { CameraEdits } from './edits';
import { glyph } from './glyphs';
import type { Section } from './list';
import {
  CMD, CROP_LABEL, DEFAULTS, focalFromFov, fovFromFocal, MAPPING_LABEL, num, PROJECTION_LABEL, str, uses, type Values,
} from './model';
import { iconButton, numberControl, numberRow, selectRow, type Control } from './rows';
import type { CameraStore } from './store';

const LENS_BY_KEY = 'formshot.camera.lensBy';
type LensBy = 'focal' | 'fov';

function storedLensBy(): LensBy {
  try { return localStorage.getItem(LENS_BY_KEY) === 'fov' ? 'fov' : 'focal'; } catch { return 'focal'; }
}

function saveLensBy(v: LensBy): void {
  try { localStorage.setItem(LENS_BY_KEY, v); } catch { return; }
}

const SLOT_FIELDS = ['focal_length_mm', 'sensor_width_mm', 'shift_x', 'shift_y', 'ortho_height', 'fisheye_mapping', 'fisheye_fov_deg', 'fisheye_crop'] as const;

const fmt = (v: number): string => (Math.round(v * 10) / 10).toString();

export function mountLens(host: HTMLElement, ws: Workspace, store: CameraStore, edits: CameraEdits): Section {
  const range = (field: string): [number, number] => store.kinds.ranges[field] ?? [0, 1];
  const values = (): Values => store.doc?.values ?? DEFAULTS;
  const projection = (): string => str(values(), 'projection');
  const aspect = (): number => store.doc?.aspect ?? 16 / 9;
  let lensBy = storedLensBy();

  const sendNumber = (target: string, field: string, live: boolean, v: number): void => {
    const patch = { [field]: v };
    if (live) edits.live(target, patch);
    else void edits.commit(target, patch);
  };

  const projectionRow = selectRow('Camera projection', (v) => { void edits.set({ projection: v }); });
  host.appendChild(projectionRow.root);
  const coverage = el('<p class="fsh-cam-coverage fsh-tabular" role="status"></p>');
  host.appendChild(coverage);

  const slot = el('<div class="fsh-cam-slot"></div>');
  host.appendChild(slot);

  const clampFocal = (f: number): number => {
    const [lo, hi] = range('focal_length_mm');
    return Math.min(hi, Math.max(lo, f));
  };
  const focal = numberControl({
    label: 'Focal length', min: 1, max: 5000, step: 0.5, unit: 'mm',
    onLive: (v) => sendNumber('focal', 'focal_length_mm', true, v), onCommit: (v) => sendNumber('focal', 'focal_length_mm', false, v),
  });
  const fromFov = (v: number, vertical: boolean): number => {
    const sensor = num(values(), 'sensor_width_mm');
    return +clampFocal(focalFromFov(vertical ? sensor / aspect() : sensor, v)).toFixed(3);
  };
  const hfov = numberControl({
    label: 'Field of view', min: 1, max: 170, step: 0.5, unit: '°',
    onLive: (v) => sendNumber('focal', 'focal_length_mm', true, fromFov(v, false)), onCommit: (v) => sendNumber('focal', 'focal_length_mm', false, fromFov(v, false)),
  });
  const vfov = numberControl({
    label: 'Vertical field of view', min: 1, max: 170, step: 0.5, unit: '°',
    onLive: (v) => sendNumber('focal', 'focal_length_mm', true, fromFov(v, true)), onCommit: (v) => sendNumber('focal', 'focal_length_mm', false, fromFov(v, true)),
  });
  const swap = iconButton('fsh-cam-swap', 'Show the field of view', glyph('swap'));
  const focalRow = el('<div class="fsh-cam-row is-number has-extra"><div class="fsh-cam-ctl"></div><span class="fsh-cam-extra"></span></div>');
  const focalCtl = q(focalRow, '.fsh-cam-ctl');
  focalCtl.append(focal.field.root, hfov.field.root, vfov.field.root);
  q(focalRow, '.fsh-cam-extra').appendChild(swap);
  swap.addEventListener('click', () => {
    lensBy = lensBy === 'focal' ? 'fov' : 'focal';
    saveLensBy(lensBy);
    update();
  });

  const sensor = numberRow({
    label: 'Sensor width', min: 1, max: 200, step: 0.1, unit: 'mm',
    onLive: (v) => sendNumber('sensor', 'sensor_width_mm', true, v), onCommit: (v) => sendNumber('sensor', 'sensor_width_mm', false, v),
  });
  const shiftX = numberRow({
    label: 'Shift across', min: -2, max: 2, step: 0.01,
    onLive: (v) => sendNumber('shift_x', 'shift_x', true, v), onCommit: (v) => sendNumber('shift_x', 'shift_x', false, v),
  });
  const shiftY = numberRow({
    label: 'Shift up', min: -2, max: 2, step: 0.01,
    onLive: (v) => sendNumber('shift_y', 'shift_y', true, v), onCommit: (v) => sendNumber('shift_y', 'shift_y', false, v),
  });
  const ortho = numberRow({
    label: 'View height', min: 0.01, max: 10000, step: 0.01, unit: 'm',
    onLive: (v) => sendNumber('ortho', 'ortho_height', true, v), onCommit: (v) => sendNumber('ortho', 'ortho_height', false, v),
  });
  const mapping = selectRow('Fisheye mapping', (v) => { void edits.set({ fisheye_mapping: v }); });
  const fisheyeFov = numberRow({
    label: 'Image circle angle', min: 1, max: 360, step: 1, unit: '°',
    onLive: (v) => sendNumber('fisheye_fov', 'fisheye_fov_deg', true, v), onCommit: (v) => sendNumber('fisheye_fov', 'fisheye_fov_deg', false, v),
  });
  const crop = selectRow('Fisheye crop', (v) => { void edits.set({ fisheye_crop: v }); });

  const slotRows: Record<(typeof SLOT_FIELDS)[number], HTMLElement> = {
    focal_length_mm: focalRow, sensor_width_mm: sensor.root, shift_x: shiftX.root, shift_y: shiftY.root, ortho_height: ortho.root,
    fisheye_mapping: mapping.root, fisheye_fov_deg: fisheyeFov.root, fisheye_crop: crop.root,
  };
  for (const f of SLOT_FIELDS) { setAttr(slotRows[f], 'data-field', f); slot.appendChild(slotRows[f]); }

  const controls: Control<number>[] = [focal.control, hfov.control, vfov.control, sensor, shiftX, shiftY, ortho, fisheyeFov];

  const coverageText = (v: Values): string => {
    const p = projection();
    if (!store.doc) return '';
    if (p === 'orthographic') {
      const h = num(v, 'ortho_height');
      return t('Shows {w} by {h} m', { w: fmt(h * aspect()), h: fmt(h) });
    }
    let cov = store.doc.coverage;
    if (p === 'perspective' || p === 'shifted_perspective') {
      const s = num(v, 'sensor_width_mm'), f = num(v, 'focal_length_mm');
      cov = [fovFromFocal(s, f), fovFromFocal(s / aspect(), f)];
    }
    return cov ? t('Covers {h} by {v} degrees', { h: fmt(cov[0]), v: fmt(cov[1]) }) : '';
  };

  const update = (): void => {
    const v = values();
    const p = projection();
    const kinds = store.kinds;
    projectionRow.setOptions(kinds.projections.map((x) => [x.id, PROJECTION_LABEL[x.id] ?? x.id] as const));
    projectionRow.set(p);
    mapping.setOptions(kinds.mappings.map((x) => [x, MAPPING_LABEL[x] ?? x] as const));
    mapping.set(str(v, 'fisheye_mapping'));
    crop.setOptions(kinds.crops.map((x) => [x, CROP_LABEL[x] ?? x] as const));
    crop.set(str(v, 'fisheye_crop'));

    const most = Math.max(1, ...kinds.projections.map((x) => SLOT_FIELDS.filter((f) => x.settings.includes(f)).length));
    setStyleVar(slot, '--fsh-cam-slot-rows', String(most));
    for (const f of SLOT_FIELDS) setHidden(slotRows[f], !uses(kinds, p, f));

    const f = num(v, 'focal_length_mm'), s = num(v, 'sensor_width_mm');
    focal.control.set(f);
    hfov.control.set(+fovFromFocal(s, f).toFixed(1));
    vfov.control.set(+fovFromFocal(s / aspect(), f).toFixed(1));
    const vertical = p === 'cylindrical';
    setHidden(focal.field.root, lensBy !== 'focal');
    setHidden(hfov.field.root, lensBy !== 'fov' || vertical);
    setHidden(vfov.field.root, lensBy !== 'fov' || !vertical);
    const swapLabel = lensBy === 'focal' ? t('Show the field of view') : t('Show the focal length');
    setAttr(swap, 'aria-label', swapLabel);
    setAttr(swap, 'title', swapLabel);
    setAttr(swap, 'aria-pressed', lensBy === 'fov' ? 'true' : 'false');
    sensor.set(s);
    shiftX.set(num(v, 'shift_x'));
    shiftY.set(num(v, 'shift_y'));
    ortho.set(num(v, 'ortho_height'));
    fisheyeFov.set(num(v, 'fisheye_fov_deg'));

    const can = ws.canRun(CMD.set) && store.doc !== null;
    const why = ws.canRun(CMD.set) ? (store.doc ? '' : t('Waiting for the camera settings')) : ws.why(CMD.set);
    for (const c of controls) c.setDisabled(!can, why);
    projectionRow.setDisabled(!can, why);
    mapping.setDisabled(!can, why);
    crop.setDisabled(!can, why);
    setDisabled(swap, !can);
    setText(coverage, coverageText(v));
  };

  update();
  const offs = [store.onChange(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return { update, dispose: () => { for (const off of offs) off(); } };
}
