import { el, escapeHtml, patchList, q, setAttr, setHidden, setStyleVar, setText } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { rootZoom } from '../../shell/ui-scale';
import { viewHeight, viewWidth } from '../menu-fit';
import { t } from '../../i18n';
import { TYPE_LABEL, parseDetail, type Preset, type PresetDetail } from './data';

const WIDTH = 300;
const MARGIN = 8;

type Format = (v: unknown) => string | null;

const num = (digits: number, unit = ''): Format => (v) => typeof v === 'number' && Number.isFinite(v) ? `${v.toFixed(digits)}${unit}` : null;
const flag: Format = (v) => typeof v === 'boolean' ? (v ? t('Yes') : t('No')) : null;

const VALUES: ReadonlyArray<readonly [string, string, Format]> = [
  ['base_metalness', 'Metalness', num(2)],
  ['specular_roughness', 'Roughness', num(2)],
  ['specular_ior', 'Index of refraction', num(3)],
  ['specular_roughness_anisotropy', 'Anisotropy', num(2)],
  ['transmission_weight', 'Transmission', num(2)],
  ['transmission_depth', 'Transmission depth', num(3, ' m')],
  ['transmission_dispersion_abbe_number', 'Abbe number', num(1)],
  ['subsurface_weight', 'Subsurface', num(2)],
  ['coat_weight', 'Coat', num(2)],
  ['coat_roughness', 'Coat roughness', num(2)],
  ['fuzz_weight', 'Fuzz', num(2)],
  ['thin_film_thickness', 'Thin film thickness', num(3, ' µm')],
  ['emission_luminance', 'Emission', num(0, ' cd/m²')],
  ['geometry_opacity', 'Opacity', num(2)],
  ['geometry_thin_walled', 'Thin walled', flag],
];

const SOURCE_KIND: Readonly<Record<string, string>> = { measured: 'Measured', published: 'Published', authored: 'Authored' };

export function displayColor(acescg: unknown): string | null {
  if (!Array.isArray(acescg) || acescg.length < 3) return null;
  const c = acescg.slice(0, 3).map(Number);
  if (!c.every(Number.isFinite)) return null;
  const m = [[1.70505, -0.62179, -0.08326], [-0.13026, 1.1408, -0.01055], [-0.024, -0.12897, 1.15297]];
  const enc = (x: number): number => {
    const v = Math.max(0, Math.min(1, x));
    return Math.round((v <= 0.0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - 0.055) * 255);
  };
  const rgb = m.map((r) => enc(r[0] * c[0] + r[1] * c[1] + r[2] * c[2]));
  return `#${rgb.map((v) => v.toString(16).padStart(2, '0')).join('')}`;
}

interface Row { key: string; label: string; value: string }

export class DetailsPopover {
  private readonly root: HTMLElement;
  private readonly swatch: HTMLElement;
  private readonly name: HTMLElement;
  private readonly meta: HTMLElement;
  private readonly values: HTMLElement;
  private readonly tags: HTMLElement;
  private readonly kind: HTMLElement;
  private readonly reference: HTMLElement;
  private readonly notes: HTMLElement;
  private readonly status: HTMLElement;
  private seq = 0;
  private before: Element | null = null;

  constructor(overlayRoot: HTMLElement) {
    this.root = el(`<div class="fsh-lib-pop" role="dialog" aria-label="${escapeHtml(t('Material details'))}" tabindex="-1" hidden>
<header class="fsh-lib-pop-head"><span class="fsh-lib-pop-swatch" aria-hidden="true"></span><span class="fsh-lib-pop-title"><span class="fsh-lib-pop-name" data-no-i18n></span><span class="fsh-lib-pop-meta" data-no-i18n></span></span><button type="button" class="fsh-icon-btn fsh-lib-pop-x" aria-label="${escapeHtml(t('Close'))}">${icon('close', 14)}</button></header>
<p class="fsh-lib-pop-status" data-no-i18n></p>
<dl class="fsh-lib-pop-values" data-no-i18n></dl>
<div class="fsh-lib-pop-tags" data-no-i18n></div>
<section class="fsh-lib-pop-source"><h4>${escapeHtml(t('Source'))}</h4><p class="fsh-lib-pop-kind" data-no-i18n></p><p class="fsh-lib-pop-ref fsh-selectable" data-no-i18n></p><p class="fsh-lib-pop-notes fsh-selectable" data-no-i18n></p></section>
</div>`);
    overlayRoot.appendChild(this.root);
    this.swatch = q(this.root, '.fsh-lib-pop-swatch');
    this.name = q(this.root, '.fsh-lib-pop-name');
    this.meta = q(this.root, '.fsh-lib-pop-meta');
    this.values = q(this.root, '.fsh-lib-pop-values');
    this.tags = q(this.root, '.fsh-lib-pop-tags');
    this.kind = q(this.root, '.fsh-lib-pop-kind');
    this.reference = q(this.root, '.fsh-lib-pop-ref');
    this.notes = q(this.root, '.fsh-lib-pop-notes');
    this.status = q(this.root, '.fsh-lib-pop-status');
    q(this.root, '.fsh-lib-pop-x').addEventListener('click', () => this.close());
    this.root.addEventListener('keydown', (e) => { if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); this.close(); } });
    document.addEventListener('pointerdown', (e) => { if (!this.root.hidden && !this.root.contains(e.target as Node)) this.close(); }, true);
    window.addEventListener('blur', () => this.close());
  }

  open(preset: Preset, anchor: DOMRect | null, detail: Promise<unknown>): void {
    const seq = ++this.seq;
    this.before = document.activeElement;
    setText(this.name, preset.name);
    setText(this.meta, `${t(preset.category)} · ${t(TYPE_LABEL[preset.type] ?? preset.type)}`);
    setStyleVar(this.swatch, '--fsh-lib-swatch', 'transparent');
    setText(this.status, t('Loading'));
    setHidden(this.status, false);
    this.fill(null);
    this.place(anchor);
    setHidden(this.root, false);
    this.root.focus({ preventScroll: true });
    detail.then((raw) => {
      if (seq !== this.seq) return;
      const d = parseDetail(raw);
      if (!d) throw new Error(t('The engine sent the preset in an unknown shape'));
      setHidden(this.status, true);
      this.fill(d);
    }).catch((err: unknown) => {
      if (seq !== this.seq) return;
      setText(this.status, err instanceof Error ? err.message : String(err));
    });
  }

  close(): void {
    if (this.root.hidden) return;
    this.seq++;
    setHidden(this.root, true);
    if (this.before instanceof HTMLElement && document.contains(this.before)) this.before.focus({ preventScroll: true });
  }

  private place(at: DOMRect | null): void {
    const z = rootZoom(), vw = viewWidth(), vh = viewHeight();
    const anchor = at ? new DOMRect(at.left / z, at.top / z, at.width / z, at.height / z) : null;
    let x = anchor ? anchor.right + MARGIN : (vw - WIDTH) / 2;
    if (x + WIDTH > vw - MARGIN) x = Math.max(MARGIN, (anchor ? anchor.left - WIDTH - MARGIN : vw - WIDTH - MARGIN));
    const y = Math.max(MARGIN, Math.min(anchor ? anchor.top : vh / 4, vh - 360));
    setStyleVar(this.root, '--fsh-lib-pop-x', `${Math.round(x)}px`);
    setStyleVar(this.root, '--fsh-lib-pop-y', `${Math.round(y)}px`);
  }

  private fill(d: PresetDetail | null): void {
    const color = d ? displayColor(d.params.base_color ?? d.params.transmission_color ?? d.params.emission_color) : null;
    setStyleVar(this.swatch, '--fsh-lib-swatch', color ?? 'transparent');
    const rows: Row[] = [];
    if (d && color) rows.push({ key: 'base_color', label: t('Base color'), value: color.toUpperCase() });
    for (const [key, label, format] of VALUES) {
      const value = d ? format(d.params[key]) : null;
      if (value !== null) rows.push({ key, label: t(label), value });
    }
    patchList(this.values, rows, {
      key: (r) => r.key,
      create: (r) => { const n = el(`<div class="fsh-lib-pop-row"><dt></dt><dd class="fsh-tabular"></dd></div>`); this.row(n, r); return n; },
      update: (n, r) => this.row(n, r),
    });
    patchList(this.tags, d?.tags ?? [], {
      key: (s) => s,
      create: (s) => { const n = el('<span class="fsh-lib-pop-tag"></span>'); n.textContent = s; return n; },
      update: () => undefined,
    });
    setHidden(this.tags, !d?.tags.length);
    const kind = d ? SOURCE_KIND[d.sourceKind] : undefined;
    setText(this.kind, kind ? t(kind) : d?.sourceKind ?? '');
    setText(this.reference, d?.reference ?? '');
    setText(this.notes, d?.notes ?? '');
    setAttr(this.reference, 'title', d?.urls.join('\n') || null);
    setHidden(q(this.root, '.fsh-lib-pop-source'), !d || (!d.reference && !d.sourceKind));
  }

  private row(n: HTMLElement, r: Row): void {
    setText(q(n, 'dt'), r.label);
    setText(q(n, 'dd'), r.value);
  }
}
