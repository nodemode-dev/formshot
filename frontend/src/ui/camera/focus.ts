import { el, q, setAttr, setClass, setDisabled, setHidden, setPressed, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { CameraEdits } from './edits';
import { glyph, setGlyph } from './glyphs';
import type { Section } from './list';
import { bool, CMD, DEFAULTS, num, projectionOf, SHAPE_LABEL, str, uses, type Values } from './model';
import type { FocusPicker } from './pick';
import { iconButton, numberRow, selectRow, toggleRow } from './rows';
import type { CameraStore } from './store';

export function mountFocus(host: HTMLElement, ws: Workspace, store: CameraStore, edits: CameraEdits, picker: FocusPicker): Section {
  const values = (): Values => store.doc?.values ?? DEFAULTS;
  const range = (field: string, lo: number, hi: number): [number, number] => store.kinds.ranges[field] ?? [lo, hi];
  const send = (target: string, field: string) => ({
    onLive: (v: number) => edits.live(target, { [field]: v }),
    onCommit: (v: number) => { void edits.commit(target, { [field]: v }); },
  });

  const note = el('<p class="fsh-cam-note" role="status"></p>');
  const dof = toggleRow('Depth of field', (on) => { void edits.set({ depth_of_field: on }); });
  const [fLo, fHi] = range('f_number', 0.5, 128);
  const fNumber = numberRow({ label: 'f-number', min: fLo, max: Math.min(fHi, 64), step: 0.1, ...send('f_number', 'f_number') });

  const follow = iconButton('fsh-cam-follow', 'Focus follows the target', glyph('target'));
  const focus = numberRow({ label: 'Focus distance', min: 0.001, max: 10000, step: 0.01, unit: 'm', ...send('focus', 'focus_distance') }, follow);
  follow.addEventListener('click', () => {
    const v = values();
    const following = num(v, 'focus_distance') <= 0;
    void edits.set({ focus_distance: following ? +(store.doc?.focusInForce ?? 1).toFixed(4) : 0 });
  });

  const keep = toggleRow('Keep focus while the camera moves', (on) => { void edits.set({ keep_focus: on }); });

  const pickRow = el(`<div class="fsh-cam-row is-action"><button type="button" class="fsh-btn is-sm fsh-cam-pick" data-cam-pick aria-pressed="false">${glyph('pick')}<span class="fsh-cam-pick-text"></span></button></div>`);
  const pickBtn = q<HTMLButtonElement>(pickRow, '.fsh-cam-pick');
  const pickText = q(pickRow, '.fsh-cam-pick-text');
  pickBtn.addEventListener('click', () => picker.toggle());

  const shape = selectRow('Aperture shape', (v) => { void edits.set({ aperture_shape: v }); });
  const bladed = el('<div class="fsh-cam-blades"></div>');
  const [bLo, bHi] = range('aperture_blades', 3, 16);
  const blades = numberRow({ label: 'Blades', min: bLo, max: bHi, step: 1, integer: true, ...send('blades', 'aperture_blades') });
  const [rLo, rHi] = range('aperture_rotation_deg', -360, 360);
  const rotation = numberRow({ label: 'Blade rotation', min: rLo, max: rHi, step: 1, unit: '°', ...send('rotation', 'aperture_rotation_deg') });
  bladed.append(blades.root, rotation.root);
  const [sLo, sHi] = range('anamorphic_squeeze', 0.25, 4);
  const squeeze = numberRow({ label: 'Anamorphic squeeze', min: sLo, max: sHi, step: 0.01, ...send('squeeze', 'anamorphic_squeeze') });

  host.append(dof.root, note, fNumber.root, focus.root, keep.root, pickRow, shape.root, bladed, squeeze.root);

  const update = (): void => {
    const v = values();
    const p = str(v, 'projection');
    const kinds = store.kinds;
    const lens = projectionOf(kinds, p).lens;
    const on = bool(v, 'depth_of_field');
    dof.set(on);
    fNumber.set(num(v, 'f_number'));
    const stored = num(v, 'focus_distance');
    const following = stored <= 0;
    focus.set(following ? (store.doc?.focusInForce ?? 0) : stored);
    keep.set(bool(v, 'keep_focus'));
    shape.setOptions(kinds.shapes.map((x) => [x, SHAPE_LABEL[x] ?? x] as const));
    shape.set(str(v, 'aperture_shape'));
    blades.set(num(v, 'aperture_blades'));
    rotation.set(num(v, 'aperture_rotation_deg'));
    squeeze.set(num(v, 'anamorphic_squeeze'));

    const isBladed = str(v, 'aperture_shape') === 'bladed';
    setClass(bladed, 'is-shown', isBladed);
    setHidden(blades.root, !isBladed);
    setHidden(rotation.root, !isBladed);

    setGlyph(follow, following ? 'target' : 'inactive');
    setPressed(follow, following);
    const followLabel = following ? t('Focus follows the target') : t('Focus on the target');
    setAttr(follow, 'aria-label', followLabel);
    setTitle(follow, followLabel);

    const ready = ws.canRun(CMD.set) && store.doc !== null;
    const why = ws.canRun(CMD.set) ? (store.doc ? '' : t('Waiting for the camera settings')) : ws.why(CMD.set);
    const noLens = t('This projection has no lens, so depth of field does not apply.');
    const lensWhy = why || (lens ? '' : noLens);
    const field = (f: string): boolean => ready && uses(kinds, p, f);
    dof.setDisabled(!field('depth_of_field'), lensWhy);
    fNumber.setDisabled(!field('f_number'), lensWhy);
    focus.setDisabled(!field('focus_distance'), lensWhy);
    setDisabled(follow, !field('focus_distance'));
    keep.setDisabled(!field('keep_focus'), lensWhy);
    shape.setDisabled(!field('aperture_shape'), lensWhy);
    blades.setDisabled(!field('aperture_blades'), lensWhy);
    rotation.setDisabled(!field('aperture_rotation_deg'), lensWhy);
    squeeze.setDisabled(!field('anamorphic_squeeze'), lensWhy);

    const text = !store.doc ? '' : !lens ? noLens : on ? '' : t('Depth of field is off. These settings apply once it is on.');
    setText(note, text);
    setClass(note, 'is-empty', text === '');

    const canPick = picker.available() && store.doc !== null;
    setDisabled(pickBtn, !canPick || picker.busy);
    setPressed(pickBtn, picker.armed);
    setText(pickText, picker.busy ? t('Focusing') : picker.armed ? t('Click a part in the viewport') : t('Pick focus in the viewport'));
    setTitle(pickBtn, canPick ? t('Focus on the part under the next click in the viewport') : (picker.available() ? t('Waiting for the camera settings') : ws.why(CMD.pickFocus)));
  };

  update();
  const offs = [store.onChange(update), picker.onChange(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return { update, dispose: () => { for (const off of offs) off(); } };
}
