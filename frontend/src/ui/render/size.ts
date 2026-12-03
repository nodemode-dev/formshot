import { el, q, setDisabled, setText } from '../../shell/dom';
import { t } from '../../i18n';
import { NumberField, section } from './fields';
import { store } from './store';

const SIZES: ReadonlyArray<readonly [number, number]> = [
  [1920, 1080], [3840, 2160], [1080, 1080], [2048, 2048], [1080, 1350], [1080, 1920], [1280, 720],
];

const megapixels = (w: number, h: number): string => new Intl.NumberFormat(undefined, { maximumFractionDigits: 1 }).format((w * h) / 1e6);

export function mountSize(host: HTMLElement): () => void {
  const sec = section('Size and samples', 'fsh-render-size');
  const grid = el('<div class="fsh-render-grid"></div>');
  const width = new NumberField({ label: 'Width', min: 1, max: 16384, step: 1, integer: true, unit: 'px', commit: (v) => void store.set({ width: v }) });
  const height = new NumberField({ label: 'Height', min: 1, max: 16384, step: 1, integer: true, unit: 'px', commit: (v) => void store.set({ height: v }) });
  const samples = new NumberField({ label: 'Samples', min: 1, max: 1048576, step: 16, integer: true, commit: (v) => void store.set({ samples: v }) });
  grid.append(width.el, height.el, samples.el);
  const presetRow = el(`<div class="fsh-render-row"><label class="fsh-render-label" for="fsh-render-sizes">Common sizes</label><select id="fsh-render-sizes" class="fsh-input fsh-render-select"><option value="">Choose a size</option></select></div>`);
  const select = q<HTMLSelectElement>(presetRow, 'select');
  for (const [w, h] of SIZES) {
    const o = document.createElement('option');
    o.value = `${w}x${h}`;
    o.textContent = `${w} × ${h}`;
    o.setAttribute('data-no-i18n', '');
    select.appendChild(o);
  }
  select.addEventListener('change', () => {
    const m = /^(\d+)x(\d+)$/.exec(select.value);
    select.value = '';
    if (m) void store.set({ width: Number(m[1]), height: Number(m[2]) });
  });
  const swap = el<HTMLButtonElement>('<button type="button" class="fsh-btn is-sm fsh-render-swap">Swap width and height</button>');
  swap.addEventListener('click', () => void store.set({ width: store.values.height, height: store.values.width }));
  presetRow.appendChild(swap);
  grid.appendChild(presetRow);
  const line = el('<p class="fsh-render-line fsh-tabular" data-no-i18n></p>');
  sec.append(grid, line);
  host.appendChild(sec);

  const paint = (): void => {
    const v = store.values;
    width.set(v.width);
    height.set(v.height);
    samples.set(v.samples);
    const off = !store.has('render.set_settings');
    width.disable(off); height.disable(off); samples.disable(off);
    setDisabled(select, off);
    setDisabled(swap, off);
    setText(line, t('{width} by {height} pixels, {mp} megapixels, {samples} samples per pixel', { width: v.width, height: v.height, mp: megapixels(v.width, v.height), samples: v.samples }));
  };
  paint();
  return store.onChange(paint);
}
