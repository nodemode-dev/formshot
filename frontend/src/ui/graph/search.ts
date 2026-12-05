import { t } from '../../i18n';
import { groupOf, words } from './labels';
import { converts, type Catalogue, type KindSpec, type SocketType } from './model';

export interface AddEntry {
  id: string;
  kind: string;
  preset: Record<string, unknown>;
  label: string;
  group: string;
  hint: string;
  deep: boolean;
}

export interface WireEnd { dir: 'in' | 'out'; ty: SocketType }

const OPERATIONS = ['op', 'gradient', 'wave', 'profile', 'feature', 'metric'] as const;

export function addEntries(cat: Catalogue): AddEntry[] {
  const out: AddEntry[] = [];
  for (const k of cat.kinds) {
    const kindLabel = t(k.label);
    const group = t(groupOf(k));
    out.push({ id: k.id, kind: k.id, preset: {}, label: kindLabel, group, hint: group, deep: false });
    for (const s of k.settings) {
      if (s.kind !== 'enum' || !(OPERATIONS as readonly string[]).includes(s.name)) continue;
      for (const v of s.values) {
        out.push({ id: `${k.id}:${s.name}=${v}`, kind: k.id, preset: { [s.name]: v }, label: t(words(v)), group, hint: kindLabel, deep: true });
      }
    }
    if (k.id === 'constant') {
      out.push({ id: 'constant:value=colour', kind: k.id, preset: { value: [0.5, 0.5, 0.5] }, label: t('Colour'), group, hint: kindLabel, deep: true });
    }
  }
  return out;
}

export function searchEntries(all: AddEntry[], query: string): AddEntry[] {
  const terms = query.trim().toLowerCase().split(/\s+/).filter(Boolean);
  if (!terms.length) return all.filter((e) => !e.deep);
  const scored: Array<[number, number, AddEntry]> = [];
  all.forEach((e, i) => {
    const label = e.label.toLowerCase();
    const text = `${label} ${e.hint.toLowerCase()} ${e.kind.replace(/_/g, ' ')}`;
    if (!terms.every((w) => text.includes(w))) return;
    const first = terms[0];
    const score = label === first ? 0 : label.startsWith(first) ? 1 : label.includes(first) ? 2 : 3;
    scored.push([score, i, e]);
  });
  return scored.sort((a, b) => a[0] - b[0] || a[1] - b[1]).map((s) => s[2]);
}

function outputsOf(k: KindSpec, preset: Record<string, unknown>): Array<{ name: string; ty: SocketType }> {
  if (k.id === 'constant') return [{ name: 'value', ty: Array.isArray(preset.value) ? 'colour' : 'float' }];
  return k.outputs;
}

export function socketFor(cat: Catalogue, e: AddEntry, wire: WireEnd): string | null {
  const k = cat.byId.get(e.kind);
  if (!k) return null;
  const pick = (list: Array<{ name: string; ty: SocketType }>, fits: (ty: SocketType) => boolean): string | null =>
    list.find((s) => s.ty === wire.ty)?.name ?? list.find((s) => fits(s.ty))?.name ?? null;
  return wire.dir === 'out'
    ? pick(k.inputs, (ty) => converts(wire.ty, ty))
    : pick(outputsOf(k, e.preset), (ty) => converts(ty, wire.ty));
}

export function wireEntries(cat: Catalogue, all: AddEntry[], wire: WireEnd): AddEntry[] {
  const out: AddEntry[] = [];
  for (const e of all) {
    if (e.kind === 'constant') {
      if (wire.dir === 'in' && e.deep === (wire.ty === 'colour') && socketFor(cat, e, wire) !== null) out.push({ ...e, deep: false });
      continue;
    }
    if (socketFor(cat, e, wire) !== null) out.push(e);
  }
  return out;
}

export function ioFor(cat: Catalogue, kind: string, preset: Record<string, unknown>, from: SocketType, to: SocketType): [string, string] | null {
  const k = cat.byId.get(kind);
  if (!k) return null;
  const inp = k.inputs.find((s) => s.ty === from)?.name ?? k.inputs.find((s) => converts(from, s.ty))?.name;
  const outs = outputsOf(k, preset);
  const out = outs.find((s) => s.ty === to)?.name ?? outs.find((s) => converts(s.ty, to))?.name;
  return inp && out ? [inp, out] : null;
}
