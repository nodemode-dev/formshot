import { t } from '../../i18n';

export const TEMPLATE_CMD = {
  list: 'template.list',
  get: 'template.get',
  save: 'template.save',
  remove: 'template.remove',
  preview: 'template.preview',
  apply: 'template.apply',
  capture: 'template.capture',
  presets: 'library.list',
  summary: 'scene.summary',
} as const;

export type Field = 'material' | 'part' | 'metadata';
export const FIELDS: readonly Field[] = ['material', 'part', 'metadata'];

export interface TemplateInfo {
  id: string;
  name: string;
  description: string;
  source: 'builtin' | 'user';
  rules: number;
  valid: boolean;
  error: string;
  missing: string[];
}

export interface TemplateRule {
  field: Field;
  key: string;
  pattern: string;
  preset: string;
  presetName: string;
  material: Record<string, unknown> | null;
  materialName: string;
  error: string;
}

export interface Template { id: string; name: string; description: string; source: 'builtin' | 'user'; rules: TemplateRule[] }

export interface PreviewPart { id: string; name: string; source: string; current: string; rule: number | null; target: string; changes: boolean }
export interface Preview { total: number; matched: number; changes: number; parts: PreviewPart[] }

export interface PresetInfo { id: string; name: string; category: string }

type Obj = Record<string, unknown>;
export const obj = (v: unknown): Obj => (v && typeof v === 'object' && !Array.isArray(v) ? v as Obj : {});
export const str = (v: unknown): string => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : '');
const num = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : 0);

export function parseList(raw: unknown): TemplateInfo[] {
  const list = obj(raw).templates;
  return (Array.isArray(list) ? list : []).map((x) => {
    const o = obj(x);
    return {
      id: str(o.id), name: str(o.name) || str(o.id), description: str(o.description), source: o.source === 'user' ? 'user' : 'builtin',
      rules: num(o.rules), valid: o.valid !== false, error: str(o.error), missing: Array.isArray(o.missing_presets) ? o.missing_presets.map(str) : [],
    };
  });
}

export function parseRule(raw: unknown): TemplateRule {
  const o = obj(raw);
  const field: Field = o.field === 'part' ? 'part' : o.field === 'metadata' ? 'metadata' : 'material';
  const material = o.material && typeof o.material === 'object' ? o.material as Record<string, unknown> : null;
  return {
    field, key: str(o.key), pattern: str(o.pattern), preset: str(o.preset), presetName: str(o.preset_name),
    material, materialName: str(o.material_name) || str(material?.name), error: str(o.error),
  };
}

export function parseTemplate(raw: unknown): Template {
  const o = obj(raw);
  return {
    id: str(o.id), name: str(o.name), description: str(o.description), source: o.source === 'user' ? 'user' : 'builtin',
    rules: (Array.isArray(o.rules) ? o.rules : []).map(parseRule),
  };
}

export function parsePreview(raw: unknown): Preview {
  const o = obj(raw);
  const parts = (Array.isArray(o.parts) ? o.parts : []).map((x) => {
    const p = obj(x);
    const target = obj(p.target);
    return {
      id: str(p.id), name: str(p.name), source: str(p.source_material), current: str(obj(p.material).name),
      rule: typeof p.rule === 'number' ? p.rule : null, target: str(target.name), changes: p.changes === true,
    };
  });
  return { total: num(o.total), matched: num(o.matched), changes: num(o.changes), parts };
}

export function parsePresets(raw: unknown): PresetInfo[] {
  const list = obj(raw).presets;
  return (Array.isArray(list) ? list : []).map((x) => { const p = obj(x); return { id: str(p.id), name: str(p.name) || str(p.id), category: str(p.category) }; }).filter((p) => p.id);
}

export function fieldLabel(field: Field, key: string): string {
  if (field === 'part') return t('Part name');
  if (field === 'metadata') return key ? t('Part data {key}', { key }) : t('Part data');
  return t('Material name');
}

export function targetLabel(r: TemplateRule): string {
  if (r.preset) return r.presetName || r.preset;
  return r.materialName ? t('{name} (kept in the template)', { name: r.materialName }) : t('A material kept in the template');
}

export function ruleText(r: TemplateRule): string {
  return t('{field} matches {pattern}', { field: fieldLabel(r.field, r.key), pattern: r.pattern });
}

export function ruleArgs(r: TemplateRule): Record<string, unknown> {
  const out: Record<string, unknown> = { field: r.field, pattern: r.pattern };
  if (r.field === 'metadata') out.key = r.key;
  if (r.preset) out.preset = r.preset;
  else if (r.material) out.material = r.material;
  return out;
}

export function errorText(err: unknown): string { return err instanceof Error ? err.message : String(err); }
