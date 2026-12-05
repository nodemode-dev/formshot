import './labels.css';
import { el, escapeHtml, patchList, q, setAttr, setChecked, setClass, setDisabled, setHidden, setHtml, setPressed, setStyleVar, setText, setTitle, setValue } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { coalesce, type Workspace } from '../context';
import { NumberField } from '../number-field';
import { invalidateOverlays } from '../overlay';
import { labelDragging, onLabelFocus, setLabelFocus, takeWant } from './focus';
import { imageSource, noSourceReason, pickImage, type ImageSource } from './image';
import { baseName, fileName, parseLabels, type LabelView } from './model';
import { PlaceMode } from './place';

export interface LabelsSection {
  show(material: string | null): void;
}

const LIST = 'material.labels';
const ADD = 'material.label_add';
const SET = 'material.label_set';
const REMOVE = 'material.label_remove';
const MOVE = 'material.label_move';
const BARRIER = 'history.barrier';

const SVG = 'viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"';
const GRIP = `<svg ${SVG} width="14" height="14"><circle cx="9" cy="6" r="1"/><circle cx="15" cy="6" r="1"/><circle cx="9" cy="12" r="1"/><circle cx="15" cy="12" r="1"/><circle cx="9" cy="18" r="1"/><circle cx="15" cy="18" r="1"/></svg>`;
const TARGET = `<svg ${SVG} width="16" height="16"><circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="2"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/></svg>`;

type Patch = Record<string, unknown>;

const T = (english: string): string => escapeHtml(t(english));

interface Fields {
  root: HTMLElement;
  name: HTMLInputElement;
  file: HTMLElement;
  choose: HTMLButtonElement;
  width: NumberField;
  height: NumberField;
  link: HTMLButtonElement;
  rotation: NumberField;
  depth: NumberField;
  opacity: NumberField;
  twoSided: HTMLInputElement;
  roughOn: HTMLInputElement;
  rough: NumberField;
  metalOn: HTMLInputElement;
  metal: NumberField;
  place: HTMLButtonElement;
}

export function mountLabels(host: HTMLElement, ws: Workspace): LabelsSection {
  const root = el(`<section class="fsh-ws-section fsh-lbl" aria-label="Labels">
<header class="fsh-lbl-head">
  <h3 class="fsh-ws-section-title">${T('Labels')}</h3>
  <button class="fsh-btn is-sm fsh-lbl-add" type="button">${icon('plus', 14)}<span>${T('Add from Image')}</span></button>
</header>
<div class="fsh-lbl-listbox">
  <div class="fsh-lbl-list" role="listbox" aria-label="${T('Labels')}"></div>
  <p class="fsh-lbl-empty">${T('No labels yet. Add an image, then place it on the part.')}</p>
  <span class="fsh-lbl-drop" aria-hidden="true"></span>
</div>
<p class="fsh-lbl-note" role="status"></p>
</section>`);
  host.appendChild(root);
  const list = q(root, '.fsh-lbl-list');
  const empty = q(root, '.fsh-lbl-empty');
  const drop = q(root, '.fsh-lbl-drop');
  const note = q(root, '.fsh-lbl-note');
  const addBtn = q<HTMLButtonElement>(root, '.fsh-lbl-add');
  const placeMode = new PlaceMode(ws);
  const shown = (): boolean => root.isConnected && (typeof root.checkVisibility !== 'function' || root.checkVisibility());

  let material: string | null = null;
  let labels: LabelView[] = [];
  let selected: number | null = null;
  let source: ImageSource = 'none';
  let linked = true;
  let ratio: number | null = null;
  let fetchSeq = 0;
  let noteText = '';
  let noteError = false;
  let aspectFix: number | null = null;
  let dragging: { id: number; from: number; to: number } | null = null;

  void imageSource().then((s) => { source = s; paint(); });

  const say = (text: string, error = false): void => { noteText = text; noteError = error; paintNote(); };

  const current = (): LabelView | null => labels.find((l) => l.id === selected) ?? null;

  const barrier = (): void => { if (ws.canRun(BARRIER)) void ws.client.dispatch(BARRIER, {}).catch(() => undefined); };

  const send = async (patch: Patch, id = selected): Promise<void> => {
    if (material === null || id === null) return;
    const l = labels.find((x) => x.id === id);
    if (l) Object.assign(l, localPatch(patch));
    await ws.run(SET, { key: material, id, label: patch });
  };

  const live = coalesce<Patch>((p) => send(p));
  const commit = (p: Patch): void => { void send(p).then(barrier); };

  const fields = buildFields();
  root.appendChild(fields.root);

  function localPatch(p: Patch): Partial<LabelView> {
    const out: Partial<LabelView> = {};
    if (Array.isArray(p.size)) out.size = p.size as [number, number];
    if (typeof p.rotation === 'number') out.rotation = p.rotation;
    if (typeof p.depth === 'number') out.depth = p.depth;
    if (typeof p.opacity === 'number') out.opacity = p.opacity;
    if (typeof p.name === 'string') out.name = p.name;
    if (typeof p.visible === 'boolean') out.visible = p.visible;
    if (typeof p.two_sided === 'boolean') out.twoSided = p.two_sided;
    if ('roughness' in p) out.roughness = typeof p.roughness === 'number' ? p.roughness : null;
    if ('metalness' in p) out.metalness = typeof p.metalness === 'number' ? p.metalness : null;
    return out;
  }

  function sizeFrom(width: number | null, height: number | null): [number, number] | null {
    const l = current();
    if (!l) return null;
    let w = width ?? l.size[0], h = height ?? l.size[1];
    const r = linked ? (ratio ?? l.size[1] / l.size[0]) : null;
    if (r && width !== null) h = w * r;
    else if (r && height !== null) w = h / r;
    return [Math.max(1e-4, w), Math.max(1e-4, h)];
  }

  function buildFields(): Fields {
    const box = el(`<div class="fsh-lbl-fields">
<label class="fsh-ws-row"><span class="fsh-ws-row-label">${T('Name')}</span><input class="fsh-input fsh-lbl-name-input" type="text" spellcheck="false" data-no-i18n></label>
<div class="fsh-ws-row"><span class="fsh-ws-row-label">${T('Image')}</span><span class="fsh-lbl-image"><span class="fsh-lbl-file" data-no-i18n></span><button class="fsh-btn is-sm fsh-lbl-choose" type="button">${T('Choose')}</button></span></div>
<div class="fsh-lbl-size"><div class="fsh-lbl-size-fields"></div><button class="fsh-icon-btn fsh-lbl-link" type="button" aria-pressed="true" title="${T('Keep the image proportions')}" aria-label="${T('Keep the image proportions')}">${icon('link', 14)}</button></div>
<div class="fsh-lbl-nums"></div>
<label class="fsh-lbl-check"><input type="checkbox" class="fsh-lbl-two"><span>${T('Print on both sides')}</span></label>
<div class="fsh-lbl-override fsh-lbl-rough"><label class="fsh-lbl-check"><input type="checkbox"><span>${T('Own roughness')}</span></label></div>
<div class="fsh-lbl-override fsh-lbl-metal"><label class="fsh-lbl-check"><input type="checkbox"><span>${T('Own metalness')}</span></label></div>
<button class="fsh-btn fsh-lbl-place" type="button" aria-pressed="false">${TARGET}<span>${T('Place on Surface')}</span></button>
</div>`);
    const mm = 1000;
    const num = (label: string, opts: { min: number; max: number; step: number; unit?: string }, toDoc: (v: number) => Patch): NumberField =>
      new NumberField({ label, ...opts, onInput: (v) => live(toDoc(v)), onCommit: (v) => commit(toDoc(v)) });
    const width = num('Width', { min: 0.1, max: 10000, step: 0.5, unit: 'mm' }, (v) => ({ size: sizeFrom(v / mm, null) }));
    const height = num('Height', { min: 0.1, max: 10000, step: 0.5, unit: 'mm' }, (v) => ({ size: sizeFrom(null, v / mm) }));
    const rotation = num('Rotation', { min: -180, max: 180, step: 1, unit: 'deg' }, (v) => ({ rotation: (v * Math.PI) / 180 }));
    const depth = num('Depth', { min: 0.01, max: 1000, step: 0.1, unit: 'mm' }, (v) => ({ depth: v / mm }));
    const opacity = num('Opacity', { min: 0, max: 1, step: 0.01 }, (v) => ({ opacity: v }));
    const rough = num('Roughness', { min: 0, max: 1, step: 0.01 }, (v) => ({ roughness: v }));
    const metal = num('Metalness', { min: 0, max: 1, step: 0.01 }, (v) => ({ metalness: v }));
    q(box, '.fsh-lbl-size-fields').append(width.root, height.root);
    q(box, '.fsh-lbl-nums').append(rotation.root, depth.root, opacity.root);
    q(box, '.fsh-lbl-rough').appendChild(rough.root);
    q(box, '.fsh-lbl-metal').appendChild(metal.root);
    const f: Fields = {
      root: box,
      name: q<HTMLInputElement>(box, '.fsh-lbl-name-input'),
      file: q(box, '.fsh-lbl-file'),
      choose: q<HTMLButtonElement>(box, '.fsh-lbl-choose'),
      width, height, rotation, depth, opacity, rough, metal,
      link: q<HTMLButtonElement>(box, '.fsh-lbl-link'),
      twoSided: q<HTMLInputElement>(box, '.fsh-lbl-two'),
      roughOn: q<HTMLInputElement>(box, '.fsh-lbl-rough input'),
      metalOn: q<HTMLInputElement>(box, '.fsh-lbl-metal input'),
      place: q<HTMLButtonElement>(box, '.fsh-lbl-place'),
    };
    f.name.addEventListener('change', () => commit({ name: f.name.value.trim() || t('Label') }));
    f.name.addEventListener('keydown', (e) => { if (e.key === 'Enter') f.name.blur(); e.stopPropagation(); });
    f.choose.addEventListener('click', () => { void chooseImage(); });
    f.link.addEventListener('click', () => {
      linked = !linked;
      const l = current();
      if (linked && l && !l.imageSize) ratio = l.size[1] / l.size[0];
      paint();
    });
    f.twoSided.addEventListener('change', () => commit({ two_sided: f.twoSided.checked }));
    f.roughOn.addEventListener('change', () => commit({ roughness: f.roughOn.checked ? (current()?.roughness ?? 0.5) : null }));
    f.metalOn.addEventListener('change', () => commit({ metalness: f.metalOn.checked ? (current()?.metalness ?? 1) : null }));
    f.place.addEventListener('click', () => { void place(); });
    return f;
  }

  async function chooseImage(): Promise<void> {
    const l = current();
    if (!material || !l) return;
    try {
      const picked = await pickImage();
      if (!picked) return;
      const r = picked.size ? picked.size[1] / picked.size[0] : null;
      const label: Patch = {};
      if (linked && r) label.size = [l.size[0], l.size[0] * r];
      if (!r) aspectFix = l.id;
      await ws.run(SET, { key: material, id: l.id, path: picked.path, label });
      barrier();
    } catch (err) {
      say(err instanceof Error ? err.message : String(err), true);
    }
  }

  async function addLabel(): Promise<void> {
    if (!material) return;
    const key = material;
    try {
      const picked = await pickImage();
      if (!picked) return;
      const r = picked.size ? picked.size[1] / picked.size[0] : 1;
      const reply = await ws.run(ADD, { key, path: picked.path, label: { name: baseName(picked.path) || t('Label'), size: [0.1, 0.1 * r] } });
      const created = (reply as { created?: unknown[] } | undefined)?.created;
      const id = Array.isArray(created) ? Number(created[0]) : NaN;
      if (Number.isFinite(id) && id > 0) {
        selected = id;
        if (!picked.size) aspectFix = id;
        say(t('Label added. Use Place on Surface to put it on the part.'));
      }
      barrier();
      await refresh();
    } catch (err) {
      say(err instanceof Error ? err.message : String(err), true);
    }
  }

  async function place(): Promise<void> {
    if (placeMode.armed) { placeMode.cancel(); return; }
    const l = current();
    if (!material || !l) return;
    const key = material, id = l.id;
    say(t('Click the part where the label goes. Escape cancels.'));
    setPressed(fields.place, true);
    const result = await placeMode.start(key);
    setPressed(fields.place, false);
    if (!result) { say(''); return; }
    if (!result.placement) { say(result.message, true); return; }
    if (material !== key) return;
    await ws.run(SET, { key, id, label: { ...result.placement } });
    barrier();
    say(t('Label placed.'));
  }

  addBtn.addEventListener('click', () => { void addLabel(); });

  function rowFor(l: LabelView): HTMLElement {
    const row = el(`<div class="fsh-lbl-row" role="option" aria-selected="false" tabindex="-1">
<span class="fsh-lbl-grip" title="${T('Drag to reorder')}">${GRIP}</span>
<button class="fsh-icon-btn fsh-lbl-eye" type="button" aria-pressed="true"></button>
<span class="fsh-lbl-name" data-no-i18n></span>
<span class="fsh-lbl-row-file" data-no-i18n></span>
<button class="fsh-icon-btn fsh-lbl-del" type="button" title="${T('Remove Label')}" aria-label="${T('Remove Label')}">${icon('trash', 14)}</button>
</div>`);
    const id = l.id;
    row.addEventListener('click', (e) => {
      if ((e.target as Element).closest('button, .fsh-lbl-grip')) return;
      select(id);
    });
    q(row, '.fsh-lbl-eye').addEventListener('click', () => {
      const cur = labels.find((x) => x.id === id);
      if (cur) void send({ visible: !cur.visible }, id).then(barrier);
    });
    q(row, '.fsh-lbl-del').addEventListener('click', () => {
      if (!material) return;
      void ws.run(REMOVE, { key: material, id }).then(barrier);
    });
    grip(row, id);
    return row;
  }

  function grip(row: HTMLElement, id: number): void {
    const handle = q(row, '.fsh-lbl-grip');
    let pointer = -1, startY = 0, rowH = 1;
    handle.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 || !material || !ws.canRun(MOVE)) return;
      const from = labels.findIndex((l) => l.id === id);
      if (from < 0) return;
      e.preventDefault();
      pointer = e.pointerId;
      startY = e.clientY;
      rowH = row.getBoundingClientRect().height || 1;
      handle.setPointerCapture(e.pointerId);
      dragging = { id, from, to: from };
      setClass(row, 'is-dragging', true);
    });
    handle.addEventListener('pointermove', (e) => {
      if (e.pointerId !== pointer || !dragging) return;
      const dy = e.clientY - startY;
      dragging.to = Math.max(0, Math.min(labels.length - 1, dragging.from + Math.round(dy / rowH)));
      setStyleVar(row, '--fsh-lbl-dy', `${dy}px`);
      paintDrop();
    });
    const end = (e: PointerEvent): void => {
      if (e.pointerId !== pointer) return;
      pointer = -1;
      const d = dragging;
      dragging = null;
      setClass(row, 'is-dragging', false);
      setStyleVar(row, '--fsh-lbl-dy', '0px');
      paintDrop();
      if (d && d.to !== d.from && material && e.type === 'pointerup') {
        const moved = labels.splice(d.from, 1)[0];
        labels.splice(d.to, 0, moved);
        paint();
        void ws.run(MOVE, { key: material, id, index: d.to }).then(barrier);
      }
    };
    handle.addEventListener('pointerup', end);
    handle.addEventListener('pointercancel', end);
  }

  function paintDrop(): void {
    const on = dragging !== null && dragging.to !== dragging.from;
    setClass(drop, 'is-shown', on);
    if (on && dragging) {
      const slot = dragging.to > dragging.from ? dragging.to + 1 : dragging.to;
      setStyleVar(drop, '--fsh-lbl-slot', String(slot));
    }
  }

  function select(id: number | null): void {
    if (selected === id) return;
    selected = id;
    const l = current();
    ratio = l?.imageSize ? l.imageSize[1] / l.imageSize[0] : (l ? l.size[1] / l.size[0] : null);
    if (placeMode.armed) placeMode.cancel();
    paint();
  }

  function paintNote(): void {
    let text = noteText, error = noteError;
    if (!text) {
      if (material === null) text = t('Choose a material to edit its labels.');
      else if (!ws.canRun(LIST)) { text = ws.why(LIST); error = true; }
    }
    setText(note, text);
    setClass(note, 'is-error', error);
  }

  function paint(): void {
    const can = (n: string): boolean => material !== null && ws.canRun(n);
    patchList(list, labels, {
      key: (l) => String(l.id),
      create: rowFor,
      update: () => undefined,
    });
    for (const row of Array.from(list.children) as HTMLElement[]) {
      const l = labels.find((x) => String(x.id) === row.dataset.key);
      if (!l) continue;
      setText(q(row, '.fsh-lbl-name'), l.name || t('Label'));
      setText(q(row, '.fsh-lbl-row-file'), l.path ? fileName(l.path) : t('No image'));
      setClass(row, 'is-hidden', !l.visible);
      setClass(row, 'has-no-image', !l.texture);
      setAttr(row, 'aria-selected', l.id === selected ? 'true' : 'false');
      const eye = q(row, '.fsh-lbl-eye');
      const eyeIcon = l.visible ? 'eye' : 'eyeOff';
      setHtml(eye, icon(eyeIcon, 14), eyeIcon);
      setPressed(eye, l.visible);
      const eyeText = l.visible ? t('Hide Label') : t('Show Label');
      setTitle(eye, eyeText);
      setAttr(eye, 'aria-label', eyeText);
      setDisabled(eye as HTMLButtonElement, !can(SET));
      setDisabled(q<HTMLButtonElement>(row, '.fsh-lbl-del'), !can(REMOVE));
    }
    setHidden(empty, labels.length > 0);
    const addReason = material === null ? t('Choose a material to edit its labels.') : !ws.canRun(ADD) ? ws.why(ADD) : source === 'none' ? noSourceReason() : '';
    setDisabled(addBtn, addReason !== '');
    setTitle(addBtn, addReason || t('Add a label from an image file'));

    const l = current();
    const f = fields;
    setClass(f.root, 'is-empty', l === null);
    setAttr(f.root, 'aria-hidden', l === null ? 'true' : null);
    const editable = l !== null && can(SET);
    setLabelFocus(l && material !== null ? { material, label: l, editable, shown } : null);
    const why = l === null ? '' : can(SET) ? '' : ws.why(SET);
    for (const n of [f.width, f.height, f.rotation, f.depth, f.opacity]) n.setDisabled(!editable, why);
    for (const input of [f.name, f.twoSided, f.roughOn, f.metalOn]) setDisabled(input, !editable);
    setDisabled(f.link, !editable);
    const chooseReason = !editable ? why : source === 'none' ? noSourceReason() : '';
    setDisabled(f.choose, chooseReason !== '');
    setTitle(f.choose, chooseReason || t('Choose the label image'));
    const placeReason = !editable ? why : !placeMode.available() ? t('Placing needs the viewport and the engine commands view.pick and scene.meshes.') : !l?.texture ? t('Choose an image first') : '';
    setDisabled(f.place, placeReason !== '' && !placeMode.armed);
    setTitle(f.place, placeReason || t('Click a point on the part to put the label there'));
    setPressed(f.link, linked);
    if (!l) { paintNote(); return; }
    setValue(f.name, l.name);
    setText(f.file, l.path ? fileName(l.path) : t('No image'));
    setTitle(f.file, l.path ?? '');
    f.width.set(+(l.size[0] * 1000).toFixed(3));
    f.height.set(+(l.size[1] * 1000).toFixed(3));
    f.rotation.set(+((l.rotation * 180) / Math.PI).toFixed(2));
    f.depth.set(+(l.depth * 1000).toFixed(3));
    f.opacity.set(l.opacity);
    setChecked(f.twoSided, l.twoSided);
    setChecked(f.roughOn, l.roughness !== null);
    setChecked(f.metalOn, l.metalness !== null);
    f.rough.set(l.roughness ?? 0.5);
    f.metal.set(l.metalness ?? 1);
    f.rough.setDisabled(!editable || l.roughness === null, why);
    f.metal.setDisabled(!editable || l.metalness === null, why);
    paintNote();
  }

  async function refresh(): Promise<void> {
    const key = material;
    const seq = ++fetchSeq;
    if (key === null || !ws.canRun(LIST)) {
      labels = [];
      paint();
      return;
    }
    let next: LabelView[];
    try {
      next = parseLabels(await ws.client.dispatch(LIST, { key }));
    } catch (err) {
      if (seq === fetchSeq) say(err instanceof Error ? err.message : String(err), true);
      return;
    }
    if (seq !== fetchSeq || key !== material || dragging || labelDragging()) return;
    labels = next;
    const wanted = takeWant(key, (id) => labels.some((l) => l.id === id));
    if (wanted) {
      select(wanted.id);
      if (wanted.fixAspect) aspectFix = wanted.id;
    }
    if (selected === null || !labels.some((l) => l.id === selected)) select(labels[0]?.id ?? null);
    const l = current();
    if (l?.imageSize) ratio = l.imageSize[1] / l.imageSize[0];
    if (aspectFix !== null) {
      const fix = labels.find((x) => x.id === aspectFix);
      if (fix?.imageSize) {
        aspectFix = null;
        const r = fix.imageSize[1] / fix.imageSize[0];
        if (linked && Math.abs(fix.size[1] - fix.size[0] * r) > 1e-6) void send({ size: [fix.size[0], fix.size[0] * r] }, fix.id).then(barrier);
      } else if (fix && !fix.texture) aspectFix = null;
    }
    paint();
  }

  let refreshQueued = false;
  const queueRefresh = (): void => {
    if (refreshQueued) return;
    refreshQueued = true;
    requestAnimationFrame(() => { refreshQueued = false; void refresh(); });
  };

  ws.client.onSummary(queueRefresh);
  ws.client.onCatalogue(() => { paint(); queueRefresh(); });
  ws.client.onState(paint);
  onLabelFocus((e) => { if (e === 'live') paint(); else queueRefresh(); });
  new IntersectionObserver(() => invalidateOverlays()).observe(root);
  paint();

  return {
    show(next: string | null): void {
      const key = next === null || next === '' ? null : String(next);
      if (key === material) { queueRefresh(); return; }
      if (placeMode.armed) placeMode.cancel();
      material = key;
      labels = [];
      selected = null;
      noteText = '';
      aspectFix = null;
      paint();
      void refresh();
    },
  };
}
