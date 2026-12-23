import '../lighting/lighting.css';
import './character.css';
import { el, escapeHtml, patchList, q, setAttr, setDisabled, setHidden, setStyleVar, setText } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { colourRow, numberRow, selectRow, toggleRow, type Control } from '../lighting/rows';
import type { MaterialStore } from '../material/store';
import {
  buttons, cancelPick, errorText, fillSelect, heading, hexToLinear, isObj, linearToHex, nodeLabel, note, partsOf, pickInViewport,
  worldToLocal, type Vec3,
} from './common';

export const LOOK_CMD = { skin: 'material.skin_from_pigment', eye: 'material.eye_from_look', makeup: 'material.makeup' } as const;

type Tab = 'skin' | 'eye' | 'makeup';
const TABS: ReadonlyArray<readonly [Tab, string]> = [['skin', 'Skin'], ['eye', 'Eye'], ['makeup', 'Makeup']];
const SIZES: ReadonlyArray<readonly [string, string]> = [['512', '512 px'], ['1024', '1024 px'], ['2048', '2048 px']];
const AXES: ReadonlyArray<readonly [string, string]> = [['0,0,1', '+Z'], ['0,0,-1', '-Z'], ['1,0,0', '+X'], ['-1,0,0', '-X'], ['0,1,0', '+Y'], ['0,-1,0', '-Y']];
const KINDS: ReadonlyArray<readonly [string, string]> = [
  ['foundation', 'Foundation'], ['concealer', 'Concealer'], ['blush', 'Blush'], ['contour', 'Contour'], ['highlight', 'Highlight'],
  ['bronzer', 'Bronzer'], ['eyeshadow', 'Eyeshadow'], ['eyeliner', 'Eyeliner'], ['brow_tint', 'Brow tint'], ['lipstick', 'Lipstick'],
  ['lip_gloss', 'Lip gloss'],
];
const KIND_COLOUR: Record<string, string> = {
  foundation: '#d9b49a', concealer: '#e8c6ac', blush: '#d9766f', contour: '#8a5d48', highlight: '#f4e3cf', bronzer: '#b07a52',
  eyeshadow: '#6e5a7e', eyeliner: '#1c1614', brow_tint: '#4a3326', lipstick: '#a8323c', lip_gloss: '#d98a8a',
};
const POINTS: ReadonlyArray<readonly [string, string, boolean]> = [
  ['eye_left', 'Left eye', true], ['eye_right', 'Right eye', true], ['nose_tip', 'Nose tip', false], ['mouth', 'Mouth', false],
  ['mouth_corner', 'Mouth corner', false], ['chin', 'Chin', false],
];

interface Pigment { melanin: number; eumelanin: number; epidermis_um: number; hemoglobin: number; oxygenation: number }
const PIGMENT: Pigment = { melanin: 0.06, eumelanin: 0.7, epidermis_um: 90, hemoglobin: 0.025, oxygenation: 0.75 };

interface Layer { id: number; kind: string; colour: string; opacity: number }

export interface LookHost { current(): string | null }
export interface LookSection { update(): void; dispose(): void }

function vec(v: unknown): number[] | null {
  return Array.isArray(v) && v.length >= 3 && v.every((x) => typeof x === 'number' && Number.isFinite(x)) ? v.map(Number) : null;
}

export function mountLook(host: HTMLElement, ws: Workspace, store: MaterialStore, page: LookHost): LookSection {
  const root = el(`<div class="fsh-chr">
<div class="fsh-chr-tabs" role="tablist">${TABS.map(([k, l]) => `<button type="button" class="fsh-chr-tab" role="tab" data-tab="${k}">${escapeHtml(t(l))}</button>`).join('')}</div>
<div class="fsh-chr-pane" data-pane="skin" role="tabpanel"></div>
<div class="fsh-chr-pane" data-pane="eye" role="tabpanel" hidden></div>
<div class="fsh-chr-pane" data-pane="makeup" role="tabpanel" hidden></div>
</div>`);
  host.appendChild(root);
  let tab: Tab = 'skin';
  let chosenFor: string | null = null;
  const pane = (k: Tab): HTMLElement => q(root, `[data-pane="${k}"]`);
  const paintTabs = (): void => {
    for (const [k] of TABS) {
      const b = q(root, `[data-tab="${k}"]`);
      setAttr(b, 'aria-selected', k === tab ? 'true' : 'false');
      setAttr(b, 'tabindex', k === tab ? '0' : '-1');
      setHidden(pane(k), k !== tab);
    }
  };
  q(root, '.fsh-chr-tabs').addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLElement>('[data-tab]');
    if (!b) return;
    tab = b.dataset.tab as Tab;
    paintTabs();
    update();
  });
  q(root, '.fsh-chr-tabs').addEventListener('keydown', (e) => {
    if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return;
    const i = TABS.findIndex(([k]) => k === tab);
    tab = TABS[(i + (e.key === 'ArrowRight' ? 1 : TABS.length - 1)) % TABS.length][0];
    paintTabs();
    q<HTMLElement>(root, `[data-tab="${tab}"]`).focus();
    e.preventDefault();
  });

  const skin = mountSkin(pane('skin'), ws, page);
  const eye = mountEye(pane('eye'), ws, store, page);
  const makeup = mountMakeup(pane('makeup'), ws, page);

  const update = (): void => {
    const key = page.current();
    const row = store.row(key);
    if (key !== chosenFor) {
      chosenFor = key;
      const type = row?.typeId ?? '';
      tab = type.startsWith('eye_') ? 'eye' : tab === 'eye' ? 'skin' : tab;
      paintTabs();
    }
    skin.update();
    eye.update();
    makeup.update();
  };
  paintTabs();
  update();
  return { update, dispose: () => { cancelPick(); skin.dispose(); eye.dispose(); makeup.dispose(); } };
}

function mountSkin(host: HTMLElement, ws: Workspace, page: LookHost): LookSection {
  const p: Pigment = { ...PIGMENT };
  let keepType = false;
  let seq = 0;
  const intro = el(`<p class="fsh-ws-hint">${escapeHtml(t('Skin from a pigment state: melanin and blood set the colour and the scattering, form3d\'s spectral model works out the rest.'))}</p>`);
  host.appendChild(intro);
  const fields = el('<div class="fsh-lit-fields"></div>');
  host.appendChild(fields);
  const preview = el(`<div class="fsh-chr-preview"><span class="fsh-chr-swatch" aria-hidden="true"></span><span class="fsh-chr-preview-text fsh-tabular" data-no-i18n></span></div>`);
  const dry = (): void => { void run(true); };
  const rows: Array<[keyof Pigment, Control<number>]> = [
    ['melanin', numberRow(fields, { label: 'Melanin', min: 0, max: 0.5, step: 0.005, onCommit: (v) => { p.melanin = v; dry(); } })],
    ['eumelanin', numberRow(fields, { label: 'Eumelanin share', min: 0, max: 1, step: 0.01, onCommit: (v) => { p.eumelanin = v; dry(); } })],
    ['epidermis_um', numberRow(fields, { label: 'Epidermis', min: 35, max: 160, step: 1, unit: 'µm', onCommit: (v) => { p.epidermis_um = v; dry(); } })],
    ['hemoglobin', numberRow(fields, { label: 'Blood volume', min: 0.001, max: 0.1, step: 0.001, onCommit: (v) => { p.hemoglobin = v; dry(); } })],
    ['oxygenation', numberRow(fields, { label: 'Oxygenation', min: 0, max: 1, step: 0.01, onCommit: (v) => { p.oxygenation = v; dry(); } })],
  ];
  const keep = toggleRow(fields, 'Keep the material type', (v) => { keepType = v; });
  host.appendChild(preview);
  const say = note(host);
  const act = buttons(host, [['reset', 'Defaults'], ['apply', 'Apply skin', true]]);
  const paint = (): void => { for (const [k, c] of rows) c.set(p[k]); keep.set(keepType); };

  async function run(dryRun: boolean): Promise<void> {
    const key = page.current();
    if (key === null) return;
    const mine = ++seq;
    if (!dryRun) setDisabled(act.apply, true);
    try {
      const out = await ws.client.dispatch(LOOK_CMD.skin, { key: Number(key), pigment: { ...p }, keep_type: keepType, dry_run: dryRun });
      if (mine !== seq) return;
      const s = isObj(out) && isObj(out.skin) ? out.skin : null;
      const base = vec(s?.base_color_linear_srgb);
      const radius = typeof s?.subsurface_radius_mm === 'number' ? s.subsurface_radius_mm : null;
      if (base) setStyleVar(q(preview, '.fsh-chr-swatch'), '--fsh-chr-swatch', linearToHex(base));
      setText(q(preview, '.fsh-chr-preview-text'), base ? `${linearToHex(base).toUpperCase()}${radius !== null ? ` · ${t('scatter {mm} mm', { mm: radius.toFixed(2) })}` : ''}` : '');
      say(dryRun ? '' : t('Skin written to the material'));
    } catch (err) {
      if (mine === seq) say(errorText(err), true);
    } finally {
      if (!dryRun) setDisabled(act.apply, false);
    }
  }

  act.reset.addEventListener('click', () => { Object.assign(p, PIGMENT); paint(); dry(); });
  act.apply.addEventListener('click', () => { void run(false); });
  let shownFor: string | null = null;
  const update = (): void => {
    const key = page.current();
    const ok = key !== null && ws.canRun(LOOK_CMD.skin);
    setDisabled(act.apply, !ok);
    setAttr(act.apply, 'title', ok ? null : key === null ? t('Pick a material first') : ws.why(LOOK_CMD.skin));
    for (const [, c] of rows) c.enable(ok);
    keep.enable(ok);
    if (ok && key !== shownFor) { shownFor = key; dry(); }
  };
  paint();
  return { update, dispose: () => undefined };
}

function mountEye(host: HTMLElement, ws: Workspace, store: MaterialStore, page: LookHost): LookSection {
  const look = { hue: 0.2, bright: 0.55, blend: 0.45, dilation: 1, cornea: 0.162, vessels: 0.8, seed: 1 };
  const DEF = { ...look };
  let cornea = '';
  let part = '';
  let axis = '0,0,1';
  let size = '1024';
  host.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t('Bakes the sclera, iris and pupil into the eyeball material\'s colour map and makes the cornea a clear shell. Choose the eye part to give it the uvs the map needs.'))}</p>`));
  const fields = el('<div class="fsh-lit-fields"></div>');
  host.appendChild(fields);
  const corneaSel = selectRow(fields, 'Cornea material', [['', 'None']], (v) => { cornea = v; });
  const partSel = selectRow(fields, 'Eye part', [['', 'Keep its uvs']], (v) => { part = v; });
  const axisSel = selectRow(fields, 'Looks along', AXES, (v) => { axis = v; });
  heading(fields, 'Iris');
  const hue = numberRow(fields, { label: 'Iris colour', min: 0, max: 1, step: 0.01, onCommit: (v) => { look.hue = v; paintIris(); } });
  const bright = numberRow(fields, { label: 'Iris brightness', min: 0, max: 1, step: 0.01, onCommit: (v) => { look.bright = v; paintIris(); } });
  const blend = numberRow(fields, { label: 'Outer ring blend', min: 0, max: 1, step: 0.01, onCommit: (v) => { look.blend = v; } });
  const dilation = numberRow(fields, { label: 'Pupil size', min: 0.85, max: 1.2, step: 0.01, onCommit: (v) => { look.dilation = v; } });
  const corneaSize = numberRow(fields, { label: 'Cornea size', min: 0.145, max: 0.185, step: 0.001, onCommit: (v) => { look.cornea = v; } });
  const vessels = numberRow(fields, { label: 'Vessels', min: 0, max: 2, step: 0.05, onCommit: (v) => { look.vessels = v; } });
  const seed = numberRow(fields, { label: 'Pattern seed', min: 0, max: 9999, step: 1, integer: true, onCommit: (v) => { look.seed = v; } });
  const sizeSel = selectRow(fields, 'Map size', SIZES, (v) => { size = v; });
  const swatch = el('<div class="fsh-chr-preview"><span class="fsh-chr-swatch" aria-hidden="true"></span><span class="fsh-chr-preview-text" data-no-i18n></span></div>');
  fields.appendChild(swatch);
  const say = note(host);
  const act = buttons(host, [['reset', 'Defaults'], ['apply', 'Bake eye', true]]);
  const paintIris = (): void => {
    const keys = [[86, 110, 142], [106, 126, 96], [138, 108, 58], [96, 56, 30]];
    const x = Math.min(0.999, Math.max(0, look.hue)) * 3;
    const i = Math.floor(x);
    const k = x - i;
    const mid = [0, 1, 2].map((c) => keys[i][c] + (keys[i + 1][c] - keys[i][c]) * k);
    const v = 0.4 + 0.9 * look.bright;
    setStyleVar(q(swatch, '.fsh-chr-swatch'), '--fsh-chr-swatch', `rgb(${mid.map((c) => Math.min(255, Math.round(c * v))).join(',')})`);
    setText(q(swatch, '.fsh-chr-preview-text'), t('Iris colour'));
  };
  const paint = (): void => {
    hue.set(look.hue); bright.set(look.bright); blend.set(look.blend); dilation.set(look.dilation); corneaSize.set(look.cornea);
    vessels.set(look.vessels); seed.set(look.seed); axisSel.set(axis); sizeSel.set(size);
    paintIris();
  };
  act.reset.addEventListener('click', () => { Object.assign(look, DEF); paint(); });
  act.apply.addEventListener('click', () => {
    const key = page.current();
    if (key === null) return;
    const args: Record<string, unknown> = {
      eyeball: Number(key),
      size: Number(size),
      look: {
        iris: { primary: [look.hue, look.bright], blend: look.blend },
        pupil: { dilation: look.dilation },
        cornea: { size: look.cornea },
        sclera: { vascularity: look.vessels },
        seed: look.seed,
      },
    };
    if (cornea) args.cornea = Number(cornea);
    if (part) { args.eye_part = Number(part); args.forward = axis.split(',').map(Number); }
    setDisabled(act.apply, true);
    void ws.client.dispatch(LOOK_CMD.eye, args).then((out) => {
      const warn = isObj(out) && Array.isArray(out.warnings) ? out.warnings.map(String) : [];
      say(warn.length ? warn.join(' ') : t('Eye map baked'), warn.length > 0);
    }, (err) => say(errorText(err), true)).finally(() => setDisabled(act.apply, false));
  });
  const update = (): void => {
    const key = page.current();
    fillSelect(q<HTMLSelectElement>(corneaSel.root, 'select'), [['', t('None')], ...store.rows.filter((r) => r.key !== key).map((r) => [r.key, r.name] as const)]);
    const parts = partsOf(ws.client.summary);
    const using = parts.filter((n) => String(n.raw.material) === key);
    fillSelect(q<HTMLSelectElement>(partSel.root, 'select'), [['', t('Keep its uvs')], ...(using.length ? using : parts).map((n) => [String(n.id), nodeLabel(n)] as const)]);
    corneaSel.set(cornea);
    partSel.set(part);
    const ok = key !== null && ws.canRun(LOOK_CMD.eye);
    setDisabled(act.apply, !ok);
    setAttr(act.apply, 'title', ok ? null : key === null ? t('Pick a material first') : ws.why(LOOK_CMD.eye));
  };
  paint();
  return { update, dispose: () => undefined };
}

function mountMakeup(host: HTMLElement, ws: Workspace, page: LookHost): LookSection {
  let face = '';
  let size = '1024';
  let nextId = 1;
  const layers: Layer[] = [];
  const points = new Map<string, Vec3>();
  host.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t('Makeup layers baked over the face part\'s material. Pick the eyes, and the other points if you can, on the face in the viewport.'))}</p>`));
  const fields = el('<div class="fsh-lit-fields"></div>');
  host.appendChild(fields);
  const faceSel = selectRow(fields, 'Face part', [['', 'Choose a part']], (v) => { if (v !== face) { face = v; points.clear(); paintPoints(); } });
  heading(fields, 'Face chart');
  const pts = el('<div class="fsh-chr-points"></div>');
  fields.appendChild(pts);
  for (const [k, label, need] of POINTS) {
    pts.appendChild(el(`<div class="fsh-chr-point" data-point="${k}"><span class="fsh-chr-point-name">${escapeHtml(t(label))}${need ? ' *' : ''}</span><span class="fsh-chr-point-at fsh-tabular" data-no-i18n></span><button type="button" class="fsh-btn is-sm" data-pick="${k}">${escapeHtml(t('Pick'))}</button><button type="button" class="fsh-icon-btn" data-clear="${k}" aria-label="${escapeHtml(t('Clear'))}">${icon('close', 14)}</button></div>`));
  }
  heading(fields, 'Layers');
  const list = el('<div class="fsh-chr-layers" role="list"></div>');
  fields.appendChild(list);
  const empty = el(`<p class="fsh-lit-empty">${escapeHtml(t('No layers yet. Add one, bottom first.'))}</p>`);
  fields.appendChild(empty);
  const add = el(`<div class="fsh-chr-add"><select class="fsh-input fsh-ws-select" aria-label="${escapeHtml(t('Layer kind'))}">${KINDS.map(([v, l]) => `<option value="${v}">${escapeHtml(t(l))}</option>`).join('')}</select><button type="button" class="fsh-btn is-sm">${icon('plus', 14)}<span>${escapeHtml(t('Add layer'))}</span></button></div>`);
  fields.appendChild(add);
  const sizeSel = selectRow(fields, 'Map size', SIZES, (v) => { size = v; });
  sizeSel.set(size);
  const say = note(host);
  const act = buttons(host, [['apply', 'Bake makeup', true]]);
  let picking = '';

  const paintPoints = (): void => {
    for (const [k] of POINTS) {
      const row = q(pts, `[data-point="${k}"]`);
      const v = points.get(k);
      setText(q(row, '.fsh-chr-point-at'), v ? v.map((x) => x.toFixed(3)).join(', ') : picking === k ? t('Click the face...') : t('Not set'));
      setAttr(q(row, `[data-pick="${k}"]`), 'aria-pressed', picking === k ? 'true' : 'false');
      setDisabled(q<HTMLButtonElement>(row, `[data-clear="${k}"]`), !v);
      setDisabled(q<HTMLButtonElement>(row, `[data-pick="${k}"]`), !face);
    }
  };
  pts.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button');
    if (!b) return;
    if (b.dataset.clear) { points.delete(b.dataset.clear); paintPoints(); return; }
    const k = b.dataset.pick;
    if (!k) return;
    if (picking === k) { cancelPick(); return; }
    picking = k;
    paintPoints();
    say(t('Click the point on the face in the viewport; Esc cancels.'));
    void pickInViewport().then((hit) => {
      if (picking !== k) return;
      picking = '';
      const n = (ws.client.summary?.nodes ?? []).find((x) => String(x.id) === face);
      if (hit && hit.node === face && n) {
        const local = worldToLocal(n.raw.world, hit.world);
        if (local) { points.set(k, local); say(''); }
        else say(t('That part cannot be measured'), true);
      } else if (hit) say(t('That click landed on another part; pick on the face part.'), true);
      else say('');
      paintPoints();
    });
  });

  const paintRow = (row: HTMLElement, l: Layer): void => {
    const i = layers.indexOf(l);
    q<HTMLSelectElement>(row, 'select').value = l.kind;
    setDisabled(q<HTMLButtonElement>(row, '[data-move="up"]'), i <= 0);
    setDisabled(q<HTMLButtonElement>(row, '[data-move="down"]'), i >= layers.length - 1);
  };
  const paintLayers = (): void => {
    patchList(list, layers, {
      key: (l) => String(l.id),
      create: (l) => {
        const row = el(`<div class="fsh-chr-layer" role="listitem">
<select class="fsh-input fsh-ws-select" aria-label="${escapeHtml(t('Layer kind'))}">${KINDS.map(([v, lab]) => `<option value="${v}">${escapeHtml(t(lab))}</option>`).join('')}</select>
<span class="fsh-chr-layer-colour"></span>
<span class="fsh-chr-layer-amount"></span>
<button type="button" class="fsh-icon-btn" data-move="up" aria-label="${escapeHtml(t('Move up'))}">${icon('chevronUp', 14)}</button>
<button type="button" class="fsh-icon-btn" data-move="down" aria-label="${escapeHtml(t('Move down'))}">${icon('chevronDown', 14)}</button>
<button type="button" class="fsh-icon-btn" data-remove aria-label="${escapeHtml(t('Remove layer'))}">${icon('trash', 14)}</button>
</div>`);
        const colour = colourRow(q(row, '.fsh-chr-layer-colour'), 'Colour', () => undefined, (hex) => { l.colour = hex; });
        colour.set(l.colour);
        const amount = numberRow(q(row, '.fsh-chr-layer-amount'), { label: 'Opacity', min: 0, max: 1, step: 0.01, onCommit: (v) => { l.opacity = v; } });
        amount.set(l.opacity);
        q<HTMLSelectElement>(row, 'select').addEventListener('change', (e) => { l.kind = (e.target as HTMLSelectElement).value; });
        row.addEventListener('click', (e) => {
          const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-move], button[data-remove]');
          if (!b) return;
          const i = layers.indexOf(l);
          if (b.hasAttribute('data-remove')) layers.splice(i, 1);
          else {
            const j = b.dataset.move === 'up' ? i - 1 : i + 1;
            if (j < 0 || j >= layers.length) return;
            [layers[i], layers[j]] = [layers[j], layers[i]];
          }
          paintLayers();
        });
        paintRow(row, l);
        return row;
      },
      update: paintRow,
    });
    setHidden(empty, layers.length > 0);
    update();
  };
  q<HTMLButtonElement>(add, 'button').addEventListener('click', () => {
    const kind = q<HTMLSelectElement>(add, 'select').value;
    layers.push({ id: nextId++, kind, colour: KIND_COLOUR[kind] ?? '#c08070', opacity: kind === 'foundation' ? 0.5 : 0.6 });
    paintLayers();
  });
  act.apply.addEventListener('click', () => {
    const l = points.get('eye_left');
    const r = points.get('eye_right');
    if (!face || !l || !r) { say(t('Choose the face part and pick both eyes first.'), true); return; }
    const args: Record<string, unknown> = {
      part: Number(face),
      eye_left: l,
      eye_right: r,
      size: Number(size),
      layers: layers.map((x) => ({ kind: x.kind, color: hexToLinear(x.colour), opacity: x.opacity })),
    };
    const key = page.current();
    const faceNode = (ws.client.summary?.nodes ?? []).find((x) => String(x.id) === face);
    if (key !== null && String(faceNode?.raw.material) !== key) args.key = Number(key);
    for (const [k] of POINTS) { const v = points.get(k); if (v && !(k in args)) args[k] = v; }
    setDisabled(act.apply, true);
    void ws.client.dispatch(LOOK_CMD.makeup, args).then(() => say(t('Makeup baked into the material\'s maps')), (err) => say(errorText(err), true))
      .finally(() => update());
  });

  const update = (): void => {
    const key = page.current();
    const parts = partsOf(ws.client.summary).filter((n) => typeof n.raw.triangles !== 'number' || n.raw.triangles > 0);
    const using = parts.filter((n) => String(n.raw.material) === key);
    if (!face && using.length) face = String(using[0].id);
    if (face && !parts.some((n) => String(n.id) === face)) { face = ''; points.clear(); }
    fillSelect(q<HTMLSelectElement>(faceSel.root, 'select'), [['', t('Choose a part')], ...parts.map((n) => [String(n.id), nodeLabel(n)] as const)]);
    faceSel.set(face);
    const ok = ws.canRun(LOOK_CMD.makeup);
    const ready = ok && !!face && points.has('eye_left') && points.has('eye_right') && layers.length > 0;
    setDisabled(act.apply, !ready);
    setAttr(act.apply, 'title', ready ? null : !ok ? ws.why(LOOK_CMD.makeup) : t('Choose the face part, pick both eyes and add a layer'));
    paintPoints();
  };
  paintLayers();
  return { update, dispose: () => cancelPick() };
}
