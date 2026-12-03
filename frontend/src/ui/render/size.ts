import { el, escapeHtml, q, setAttr, setDisabled, setText, setTitle } from '../../shell/dom';
import { icon, setIcon } from '../../shell/icons';
import { t } from '../../i18n';
import { NumberField, section } from './fields';
import { output } from './output';
import { store } from './store';

const SIZES: ReadonlyArray<readonly [number, number]> = [
  [1920, 1080], [3840, 2160], [2048, 2048], [3000, 2250], [1080, 1080], [1080, 1350], [1080, 1920],
];

const LOCK_KEY = 'formshot.render.aspectLock';

const megapixels = (w: number, h: number): string => new Intl.NumberFormat(undefined, { maximumFractionDigits: 1 }).format((w * h) / 1e6);

function readLock(): boolean {
  try { return localStorage.getItem(LOCK_KEY) === '1'; } catch { return false; }
}

export interface SizeSection { focus: () => void; dispose: () => void }

export function mountSize(host: HTMLElement): SizeSection {
  const sec = section('Output size and samples', 'fsh-render-size');
  let locked = readLock();
  let ratio = store.values.width / Math.max(1, store.values.height);
  const clampSide = (v: number): number => Math.min(16384, Math.max(1, Math.round(v)));
  const width = new NumberField({
    label: 'Width', min: 1, max: 16384, step: 1, integer: true, unit: 'px',
    commit: (v) => void store.set(locked ? { width: v, height: clampSide(v / ratio) } : { width: v }),
  });
  const height = new NumberField({
    label: 'Height', min: 1, max: 16384, step: 1, integer: true, unit: 'px',
    commit: (v) => void store.set(locked ? { height: v, width: clampSide(v * ratio) } : { height: v }),
  });
  const samples = new NumberField({ label: 'Samples', min: 1, max: 1048576, step: 16, integer: true, commit: (v) => void store.set({ samples: v }) });
  const lock = el<HTMLButtonElement>(`<button type="button" class="fsh-icon-btn fsh-render-lock">${icon('unlock', 16)}</button>`);
  lock.addEventListener('click', () => {
    locked = !locked;
    ratio = store.values.width / Math.max(1, store.values.height);
    try { localStorage.setItem(LOCK_KEY, locked ? '1' : '0'); } catch { return; } finally { paint(); }
  });
  const sizeRow = el('<div class="fsh-render-sizes"></div>');
  sizeRow.append(width.el, lock, height.el, samples.el);

  const presets = el('<div class="fsh-render-presets" role="group" aria-label="Common sizes"></div>');
  for (const [w, h] of SIZES) {
    const b = el<HTMLButtonElement>(`<button type="button" class="fsh-btn is-sm fsh-render-preset fsh-tabular" data-no-i18n data-size="${w}x${h}">${escapeHtml(`${w} × ${h}`)}</button>`);
    b.addEventListener('click', () => { ratio = w / h; void store.set({ width: w, height: h }); });
    presets.appendChild(b);
  }
  const swap = el<HTMLButtonElement>('<button type="button" class="fsh-btn is-sm is-ghost fsh-render-swap">Swap width and height</button>');
  swap.addEventListener('click', () => { ratio = store.values.height / Math.max(1, store.values.width); void store.set({ width: store.values.height, height: store.values.width }); });
  presets.appendChild(swap);

  const camRow = el(`<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-render-camera">Camera</label><select id="fsh-render-camera" class="fsh-input fsh-render-select"><option value="active">The active camera</option><option value="all">Every camera, one render each</option></select></div>`);
  const cam = q<HTMLSelectElement>(camRow, 'select');
  cam.addEventListener('change', () => output.set({ camera: cam.value }));
  const line = el('<p class="fsh-render-line fsh-tabular" data-no-i18n></p>');
  sec.append(sizeRow, presets, camRow, line);
  host.appendChild(sec);

  let camKey = '';
  const paint = (): void => {
    const v = store.values;
    width.set(v.width);
    height.set(v.height);
    samples.set(v.samples);
    if (!locked) ratio = v.width / Math.max(1, v.height);
    setIcon(lock, locked ? 'lock' : 'unlock');
    setAttr(lock, 'aria-pressed', locked ? 'true' : 'false');
    const lockText = locked ? t('Unlock the aspect ratio') : t('Lock the aspect ratio');
    setTitle(lock, lockText);
    setAttr(lock, 'aria-label', lockText);
    const off = !store.has('render.set_settings');
    width.disable(off); height.disable(off); samples.disable(off);
    setDisabled(lock, off);
    setDisabled(swap, off);
    for (const b of presets.querySelectorAll<HTMLButtonElement>('.fsh-render-preset')) {
      setDisabled(b, off);
      setAttr(b, 'aria-pressed', b.dataset.size === `${v.width}x${v.height}` ? 'true' : 'false');
    }
    const key = store.cameras.map((c) => `${c.index}:${c.name}`).join('|');
    if (key !== camKey) {
      camKey = key;
      for (const o of [...cam.options]) if (o.value !== 'active' && o.value !== 'all') o.remove();
      for (const c of store.cameras) {
        const o = document.createElement('option');
        o.value = String(c.index);
        o.textContent = c.name;
        o.setAttribute('data-no-i18n', '');
        cam.appendChild(o);
      }
    }
    const want = [...cam.options].some((o) => o.value === output.value.camera) ? output.value.camera : 'active';
    if (cam.value !== want) cam.value = want;
    setText(line, t('{width} by {height} pixels, {mp} megapixels, {samples} samples per pixel', { width: v.width, height: v.height, mp: megapixels(v.width, v.height), samples: v.samples }));
  };
  paint();
  const offStore = store.onChange(paint);
  const offOut = output.onChange(paint);
  return {
    focus: () => { sec.scrollIntoView({ block: 'start' }); width.input.focus(); width.input.select(); },
    dispose: () => { offStore(); offOut(); },
  };
}
