import { el, escapeHtml, q, setAttr, setDisabled, setHidden, setTitle, setValue } from '../shell/dom';
import { t } from '../i18n';
import type { SummarySection } from '../engine/types';
import { coalesce, type Workspace } from './context';
import { NumberField } from './number-field';

export type ControlKind = 'number' | 'int' | 'select' | 'color';
export type ParamValue = number | string;

export interface ParamSpec {
  label: string;
  command: string;
  field: string;
  kind: ControlKind;
  min?: number;
  max?: number;
  step?: number;
  unit?: string;
  options?: ReadonlyArray<readonly [string, string]>;
  fallback: ParamValue;
  showWhen?: { field: string; equals: string };
}

export interface ParamTable {
  source: SummarySection;
  rows: readonly ParamSpec[];
}

interface Row {
  spec: ParamSpec;
  node: HTMLElement;
  number?: NumberField;
  select?: HTMLSelectElement;
  color?: HTMLInputElement;
  send: (v: ParamValue) => void;
}

const HEX = /^#[0-9a-f]{6}$/i;

export function mountParams(host: HTMLElement, ws: Workspace, table: ParamTable): () => void {
  const local = new Map<string, ParamValue>();
  const list = el('<div class="fsh-ws-params"></div>');
  host.appendChild(list);

  const current = (spec: ParamSpec): ParamValue => {
    const v = ws.client.summary?.[table.source]?.[spec.field];
    if (spec.kind === 'color' && typeof v === 'string' && HEX.test(v)) return v.toLowerCase();
    if ((spec.kind === 'number' || spec.kind === 'int') && typeof v === 'number' && Number.isFinite(v)) return v;
    if (spec.kind === 'select' && typeof v === 'string') return v;
    return local.get(spec.field) ?? spec.fallback;
  };

  const rows: Row[] = table.rows.map((spec) => {
    const send = coalesce<ParamValue>((v) => ws.run(spec.command, { [spec.field]: v }));
    const commit = (v: ParamValue): void => { local.set(spec.field, v); send(v); update(); };
    if (spec.kind === 'number' || spec.kind === 'int') {
      const number = new NumberField({
        label: spec.label, min: spec.min, max: spec.max, step: spec.step ?? 1, integer: spec.kind === 'int', unit: spec.unit,
        onInput: (v) => { local.set(spec.field, v); send(v); },
        onCommit: commit,
      });
      const node = el('<div class="fsh-ws-row is-number"></div>');
      node.appendChild(number.root);
      list.appendChild(node);
      return { spec, node, number, send };
    }
    if (spec.kind === 'select') {
      const opts = (spec.options ?? []).map(([v, label]) => `<option value="${escapeHtml(v)}">${escapeHtml(t(label))}</option>`).join('');
      const node = el(`<label class="fsh-ws-row"><span class="fsh-ws-row-label">${escapeHtml(t(spec.label))}</span><select class="fsh-input fsh-ws-select">${opts}</select></label>`);
      const select = q<HTMLSelectElement>(node, 'select');
      select.addEventListener('change', () => commit(select.value));
      list.appendChild(node);
      return { spec, node, select, send };
    }
    const node = el(`<label class="fsh-ws-row"><span class="fsh-ws-row-label">${escapeHtml(t(spec.label))}</span><input class="fsh-ws-color" type="color"></label>`);
    const color = q<HTMLInputElement>(node, 'input');
    color.addEventListener('input', () => { local.set(spec.field, color.value); send(color.value); });
    color.addEventListener('change', () => commit(color.value));
    list.appendChild(node);
    return { spec, node, color, send };
  });

  function update(): void {
    for (const r of rows) {
      const v = current(r.spec);
      const enabled = ws.canRun(r.spec.command);
      const why = enabled ? '' : ws.why(r.spec.command);
      if (r.number) { r.number.set(Number(v)); r.number.setDisabled(!enabled, why); }
      if (r.select) { setValue(r.select, String(v)); setDisabled(r.select, !enabled); setTitle(r.select, why); }
      if (r.color) { if (document.activeElement !== r.color) setValue(r.color, String(v)); setDisabled(r.color, !enabled); setTitle(r.color, why); }
      const gate = r.spec.showWhen;
      if (gate) {
        const other = table.rows.find((s) => s.field === gate.field);
        setHidden(r.node, (other ? String(current(other)) : '') !== gate.equals);
      }
      setAttr(r.node, 'data-field', r.spec.field);
    }
  }

  update();
  const offs = [ws.client.onSummary(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return () => { for (const off of offs) off(); };
}
