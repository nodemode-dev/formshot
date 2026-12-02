import { events } from '../../shell/events';
import { t } from '../../i18n';

export type Preset = 'draft' | 'medium' | 'high' | 'ultra';
export interface Custom { chord: number; angle: number }
export type Quality = Preset | Custom;

export const PRESETS: readonly Preset[] = ['draft', 'medium', 'high', 'ultra'];
export const PRESET_VALUES: Readonly<Record<Preset, Custom>> = {
  draft: { chord: 0.002, angle: 30 },
  medium: { chord: 0.0005, angle: 20 },
  high: { chord: 0.00015, angle: 12 },
  ultra: { chord: 0.00005, angle: 6 },
};
export const PRESET_LABELS: Readonly<Record<Preset, string>> = { draft: 'Draft', medium: 'Medium', high: 'High', ultra: 'Ultra' };

export const CHORD_MIN_PERCENT = 0.001;
export const CHORD_MAX_PERCENT = 10;
export const ANGLE_MIN = 1;
export const ANGLE_MAX = 90;

const KEY = 'formshot.cad.quality';
export const DEFAULT_QUALITY: Quality = 'medium';
export const QUALITY_EVENT = 'ui.cad.quality';

export const isPreset = (v: unknown): v is Preset => typeof v === 'string' && (PRESETS as readonly string[]).includes(v);

export function validCustom(v: unknown): Custom | null {
  if (!v || typeof v !== 'object') return null;
  const o = v as Record<string, unknown>;
  const chord = Number(o.chord), angle = Number(o.angle);
  if (!Number.isFinite(chord) || !Number.isFinite(angle)) return null;
  if (chord <= 0 || chord > CHORD_MAX_PERCENT / 100 || angle < ANGLE_MIN || angle > ANGLE_MAX) return null;
  return { chord, angle };
}

export function parseQuality(v: unknown): Quality | null {
  if (isPreset(v)) return v;
  if (typeof v === 'string') {
    const [c, a] = v.split(',');
    return validCustom({ chord: c, angle: a });
  }
  return validCustom(v);
}

export function defaultQuality(): Quality {
  try {
    return parseQuality(JSON.parse(localStorage.getItem(KEY) ?? 'null')) ?? DEFAULT_QUALITY;
  } catch {
    return DEFAULT_QUALITY;
  }
}

export function setDefaultQuality(q: Quality): void {
  try { localStorage.setItem(KEY, JSON.stringify(q)); } catch { return; }
  events.emit({ type: QUALITY_EVENT, quality: q });
}

export const valuesOf = (q: Quality): Custom => (isPreset(q) ? PRESET_VALUES[q] : q);

const fmt = (v: number, digits = 4): string => new Intl.NumberFormat(undefined, { maximumSignificantDigits: digits }).format(v);

export const chordPercent = (chord: number): number => Number((chord * 100).toPrecision(4));

export function valuesText(q: Quality): string {
  const v = valuesOf(q);
  return t('Chord {chord}% of the model size, angle {angle} degrees', { chord: fmt(chordPercent(v.chord)), angle: fmt(v.angle, 3) });
}

export function qualityName(q: Quality): string {
  if (isPreset(q)) return t(PRESET_LABELS[q]);
  return t('Custom ({chord}%, {angle} degrees)', { chord: fmt(chordPercent(q.chord)), angle: fmt(q.angle, 3) });
}

export const toEngine = (q: Quality): string | Custom => (isPreset(q) ? q : { chord: q.chord, angle: q.angle });
