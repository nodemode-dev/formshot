import { el, setAttr, setClass, setStyleVar } from '../../shell/dom';
import { NumberField } from '../number-field';
import type { Workspace } from '../context';
import type { ImageEdits } from './edits';
import { atDefaults, toEngine, toShown, type FieldSpec, type SectionSpec, type StyleField } from './model';
import { collapsible, type Section } from './section';
import { CMD, type ImageStore } from './store';

interface Row {
  spec: FieldSpec;
  node: HTMLElement;
  field: NumberField;
}

export function mountGrade(host: HTMLElement, ws: Workspace, store: ImageStore, edits: ImageEdits, spec: SectionSpec): () => void {
  const rows: Row[] = [];
  const reset = (): void => {
    const values: Partial<Record<StyleField, number>> = {};
    for (const f of spec.fields) values[f.field] = toEngine(f, f.def);
    store.patch(values);
    void edits.once(values);
  };
  const sec: Section = collapsible(host, spec.id, spec.title, reset);

  const frac = (f: FieldSpec, shown: number): number => Math.min(1, Math.max(0, (shown - f.min) / (f.max - f.min)));
  const paintFill = (node: HTMLElement, f: FieldSpec, shown: number): void => {
    const a = frac(f, f.def), b = frac(f, shown);
    setStyleVar(node, '--fsh-img-from', Math.min(a, b).toFixed(4));
    setStyleVar(node, '--fsh-img-span', Math.abs(b - a).toFixed(4));
  };

  for (const f of spec.fields) {
    let node: HTMLElement | null = null;
    const send = (shown: number): Record<string, unknown> => {
      const v = toEngine(f, shown);
      if (node) paintFill(node, f, shown);
      store.patch({ [f.field]: v });
      return { [f.field]: v };
    };
    const field = new NumberField({
      label: f.label, min: f.min, max: f.max, step: f.step, unit: f.unit,
      onInput: (v) => edits.live(f.field, send(v)),
      onCommit: (v) => { void edits.commit(f.field, send(v)); },
    });
    node = el(`<div class="fsh-ws-row is-number fsh-img-row" data-field="${f.field}"></div>`);
    node.appendChild(field.root);
    sec.body.appendChild(node);
    rows.push({ spec: f, node, field });
  }

  const update = (): void => {
    const enabled = store.ready();
    const why = enabled ? '' : ws.why(CMD.set);
    for (const r of rows) {
      const v = store.style.values[r.spec.field];
      r.field.set(toShown(r.spec, v));
      paintFill(r.node, r.spec, toShown(r.spec, v));
      r.field.setDisabled(!enabled, why);
      const changed = Math.abs(v - toEngine(r.spec, r.spec.def)) > 1e-6;
      setClass(r.node, 'is-changed', changed);
      setAttr(r.node, 'aria-busy', store.loaded ? null : 'true');
    }
    sec.setModified(!atDefaults(store.style, spec.fields), why);
  };

  update();
  const offs = [store.onChange(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return () => { for (const off of offs) off(); };
}
