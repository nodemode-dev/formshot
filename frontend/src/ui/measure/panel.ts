import { el, patchList, q, setAttr, setChecked, setClass, setDisabled, setHidden, setText, setTitle, setValue } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { measureIcon } from './icons';
import type { MeasureItem, MeasureList } from './model';

export interface PanelHooks {
  rename(id: string, name: string): void;
  show(id: string, visible: boolean): void;
  remove(id: string): void;
  clear(): void;
  precision(digits: number): void;
  highlight(id: string | null): void;
  close(): void;
  ownAxes(on: boolean): void;
}

const KIND_LABEL: Record<MeasureItem['kind'], string> = { distance: 'Distance', size: 'Size Box', angle: 'Angle' };
const DIGITS = [0, 1, 2, 3, 4];

export class MeasurePanel {
  readonly root: HTMLElement;
  private readonly list: HTMLElement;
  private readonly empty: HTMLElement;
  private readonly count: HTMLElement;
  private readonly digits: HTMLSelectElement;
  private readonly own: HTMLInputElement;
  private readonly clearBtn: HTMLButtonElement;
  private renaming: string | null = null;

  constructor(host: HTMLElement, private readonly hooks: PanelHooks) {
    this.root = el(`<section class="fsh-ms-panel" aria-label="Measurements" hidden>
  <header class="fsh-ms-head">
    <span class="fsh-ms-title">Measurements</span>
    <span class="fsh-ms-count fsh-tabular" data-no-i18n></span>
    <button class="fsh-ws-tool fsh-ms-close" type="button" title="Close Measurements" aria-label="Close Measurements">${icon('close', 14)}</button>
  </header>
  <div class="fsh-ms-listbox">
    <div class="fsh-ms-list" role="list"></div>
    <p class="fsh-ms-empty">No measurements yet. Choose a tool and click points on the model.</p>
  </div>
  <footer class="fsh-ms-foot">
    <label class="fsh-ms-field">Decimals <select class="fsh-ms-digits">${DIGITS.map((d) => `<option value="${d}" data-no-i18n>${d}</option>`).join('')}</select></label>
    <label class="fsh-ms-check" title="New size boxes follow the first part's own axes instead of the world axes"><input type="checkbox" class="fsh-ms-own"> Own axes</label>
    <button class="fsh-ms-clear" type="button">Remove All</button>
  </footer>
</section>`);
    host.appendChild(this.root);
    this.list = q(this.root, '.fsh-ms-list');
    this.empty = q(this.root, '.fsh-ms-empty');
    this.count = q(this.root, '.fsh-ms-count');
    this.digits = q<HTMLSelectElement>(this.root, '.fsh-ms-digits');
    this.own = q<HTMLInputElement>(this.root, '.fsh-ms-own');
    this.clearBtn = q<HTMLButtonElement>(this.root, '.fsh-ms-clear');
    q(this.root, '.fsh-ms-close').addEventListener('click', () => hooks.close());
    this.digits.addEventListener('change', () => hooks.precision(Number(this.digits.value)));
    this.own.addEventListener('change', () => hooks.ownAxes(this.own.checked));
    this.clearBtn.addEventListener('click', () => hooks.clear());
    this.list.addEventListener('pointerleave', () => hooks.highlight(null));
  }

  get open(): boolean { return !this.root.hidden; }

  setOpen(open: boolean): void { setHidden(this.root, !open); }

  update(data: MeasureList | null, editable: boolean): void {
    const items = data?.items ?? [];
    setText(this.count, items.length ? String(items.length) : '');
    setHidden(this.empty, items.length > 0);
    setDisabled(this.digits, !editable || !data);
    setDisabled(this.clearBtn, !editable || items.length === 0);
    if (data) setValue(this.digits, String(Math.min(4, data.precision)));
    patchList(this.list, items, {
      key: (it) => it.id,
      create: (it) => { const node = this.row(it); this.paintRow(node, it, editable); return node; },
      update: (node, it) => this.paintRow(node, it, editable),
    });
  }

  setOwnAxes(on: boolean): void { setChecked(this.own, on); }

  private row(it: MeasureItem): HTMLElement {
    const node = el(`<div class="fsh-ms-row" role="listitem">
  <span class="fsh-ms-kind"></span>
  <span class="fsh-ms-name" data-no-i18n></span>
  <input class="fsh-ms-rename" type="text" aria-label="Measurement name" hidden>
  <span class="fsh-ms-value fsh-tabular" data-no-i18n></span>
  <button class="fsh-ws-tool fsh-ms-eye" type="button"></button>
  <button class="fsh-ws-tool fsh-ms-remove" type="button" title="Remove Measurement" aria-label="Remove Measurement">${icon('trash', 14)}</button>
</div>`);
    const id = it.id;
    const name = q(node, '.fsh-ms-name');
    const input = q<HTMLInputElement>(node, '.fsh-ms-rename');
    const finish = (commit: boolean): void => {
      if (this.renaming !== id) return;
      this.renaming = null;
      const next = input.value.trim();
      setHidden(input, true);
      setHidden(name, false);
      if (commit && next && next !== name.textContent) this.hooks.rename(id, next);
    };
    name.addEventListener('dblclick', () => {
      if (node.classList.contains('is-locked')) return;
      this.renaming = id;
      input.value = name.textContent ?? '';
      setHidden(name, true);
      setHidden(input, false);
      input.focus();
      input.select();
    });
    input.addEventListener('keydown', (e) => {
      e.stopPropagation();
      if (e.key === 'Enter') finish(true);
      else if (e.key === 'Escape') finish(false);
    });
    input.addEventListener('blur', () => finish(true));
    q(node, '.fsh-ms-eye').addEventListener('click', () => this.hooks.show(id, node.classList.contains('is-hidden')));
    q(node, '.fsh-ms-remove').addEventListener('click', () => this.hooks.remove(id));
    node.addEventListener('pointerenter', () => this.hooks.highlight(id));
    return node;
  }

  private paintRow(node: HTMLElement, it: MeasureItem, editable: boolean): void {
    const kind = q(node, '.fsh-ms-kind');
    if (kind.dataset.kind !== it.kind) {
      kind.dataset.kind = it.kind;
      kind.innerHTML = measureIcon(it.kind, 14);
    }
    setTitle(kind, t(KIND_LABEL[it.kind]));
    if (this.renaming !== it.id) setText(q(node, '.fsh-ms-name'), it.name);
    const broken = !it.ok;
    setText(q(node, '.fsh-ms-value'), broken ? t('Part removed') : it.text);
    setClass(node, 'is-broken', broken);
    setClass(node, 'is-hidden', !it.visible);
    setClass(node, 'is-locked', !editable);
    setTitle(node, broken && it.missing.length ? t('Missing nodes: {ids}', { ids: it.missing.join(', ') }) : '');
    const eye = q<HTMLButtonElement>(node, '.fsh-ms-eye');
    const eyeName = it.visible ? 'eye' : 'eyeOff';
    if (eye.dataset.icon !== eyeName) { eye.dataset.icon = eyeName; eye.innerHTML = icon(eyeName, 14); }
    const eyeLabel = it.visible ? t('Hide Measurement') : t('Show Measurement');
    setTitle(eye, eyeLabel);
    setAttr(eye, 'aria-label', eyeLabel);
    setDisabled(eye, !editable);
    setDisabled(q<HTMLButtonElement>(node, '.fsh-ms-remove'), !editable);
  }
}