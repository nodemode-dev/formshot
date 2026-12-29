/** The controls of a preset: what its recipe lets a person change, and the recipe with their changes in it. No DOM of the app is touched here but the maker's own panel. */

export interface Knob { name: string; label: string; value: number; min: number; max: number; step: number }

export interface Changes {
  knobs: Record<string, number>;
  colours: Record<string, string>;
  hue: number;
  vivid: number;
  light: number;
  depth: number;
  across: number | null;
  seed: number;
}

export const unchanged = (): Changes => ({ knobs: {}, colours: {}, hue: 0, vivid: 0, light: 0, depth: 1, across: null, seed: 0 });

const NUMBER = /^([A-Za-z_]\w*)([ \t]*=[ \t]*)(-?\d+(?:\.\d+)?)([ \t]*#[ \t]*)(.+)$/gm;
const RANGE = /\s*\((-?\d+(?:\.\d+)?) to (-?\d+(?:\.\d+)?)\)\s*$/;
const COLOUR = /(["'])(#[0-9a-fA-F]{6})\1/g;
const SEED = /\bseed\s*=\s*(\d+)\b/g;
const DEPTH = /(\bmaterial\(\s*(?:[a-z_]+\s*=\s*[^(),]+,\s*)*relief\s*=\s*)([^(),\n]+)(?=[,)\n])/;
const ACROSS = /(\btile_size\s*=\s*)(\d+(?:\.\d+)?)(?=\s*[,)])/;
const SWATCHES = 16;

const tidy = (n: number): string => String(Number(n.toFixed(4)));
const written = (n: number, whole: boolean): string => { const s = tidy(n); return whole || s.includes('.') ? s : `${s}.0`; };

export function knobsOf(recipe: string): Knob[] {
  const out: Knob[] = [];
  for (const [, name, , raw, , note] of recipe.matchAll(NUMBER)) {
    const value = Number(raw), range = RANGE.exec(note), whole = !raw.includes('.');
    const [min, max] = range ? [Number(range[1]), Number(range[2])] : whole ? [1, Math.max(4, value * 2)] : value >= 0 && value <= 1 ? [0, 1] : [Math.min(0, value * 2), Math.max(0, value * 2)];
    const label = note.replace(RANGE, '').trim();
    out.push({ name, label: label.charAt(0).toUpperCase() + label.slice(1), value, min, max, step: whole ? 1 : max - min > 2 ? 0.05 : max - min < 0.3 ? 0.005 : 0.01 });
  }
  return out;
}

/** The colours a recipe names, the ones it uses most first. */
export function coloursOf(recipe: string): string[] {
  const seen = new Map<string, number>();
  for (const m of recipe.matchAll(COLOUR)) seen.set(m[2].toLowerCase(), (seen.get(m[2].toLowerCase()) ?? 0) + 1);
  return [...seen].sort((a, b) => b[1] - a[1]).map(([c]) => c).slice(0, SWATCHES);
}

export const acrossOf = (recipe: string): number | null => { const m = ACROSS.exec(recipe); return m ? Number(m[2]) : null; };
export const hasDepth = (recipe: string): boolean => DEPTH.test(recipe);
export const hasSeeds = (recipe: string): boolean => recipe.search(SEED) >= 0;

function shifted(hex: string, c: Changes): string {
  if (!c.hue && !c.vivid && !c.light) return hex;
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
  const top = Math.max(r, g, b), low = Math.min(r, g, b), d = top - low;
  const mid = (top + low) / 2;
  const sat = d ? d / (1 - Math.abs(2 * mid - 1)) : 0;
  const turn = !d ? 0 : top === r ? ((g - b) / d + 6) % 6 : top === g ? (b - r) / d + 2 : (r - g) / d + 4;
  const h = (((turn * 60 + c.hue) % 360) + 360) % 360;
  const s = Math.max(0, Math.min(1, c.vivid < 0 ? sat * (1 + c.vivid) : sat + (Math.min(1, sat * 2) - sat) * c.vivid));
  const l = c.light < 0 ? mid * (1 + c.light * 0.7) : mid + (1 - mid) * c.light * 0.6;
  const a = s * Math.min(l, 1 - l);
  const at = (n: number): string => {
    const k = (n + h / 30) % 12;
    return Math.round((l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1))) * 255).toString(16).padStart(2, '0');
  };
  return `#${at(0)}${at(8)}${at(4)}`;
}

/** A colour as the preset shows it now. */
export const colourNow = (hex: string, c: Changes): string => c.colours[hex] ?? shifted(hex, c);

export function applied(recipe: string, c: Changes): string {
  let out = recipe.replace(NUMBER, (all, name: string, is: string, raw: string, gap: string, note: string) =>
    (name in c.knobs && c.knobs[name] !== Number(raw) ? `${name}${is}${written(c.knobs[name], !raw.includes('.'))}${gap}${note}` : all));
  out = out.replace(COLOUR, (all, quote: string, hex: string) => { const now = colourNow(hex.toLowerCase(), c); return now === hex.toLowerCase() ? all : `${quote}${now}${quote}`; });
  if (c.seed) out = out.replace(SEED, (_all, n: string) => `seed=${Number(n) + c.seed}`);
  if (c.depth !== 1) out = out.replace(DEPTH, (_all, head: string, is: string) => `${head}(${is.trim()}) * ${written(c.depth, false)}`);
  if (c.across !== null) out = out.replace(ACROSS, (_all, head: string) => `${head}${tidy(c.across!)}`);
  return out;
}

export const MAKER = `<div class="pt-make" data-part="make" hidden>
<div class="pt-knobs" data-part="knobs"></div>
<div class="pt-colours" data-part="colourline"><span class="pt-sub">Colours</span><span class="pt-swatches" data-part="swatches"></span></div>
<div class="pt-knobs"><label class="pt-knob"><span>Hue</span><input type="range" min="-180" max="180" step="1" data-all="hue"><output></output></label>
<label class="pt-knob"><span>Colour strength</span><input type="range" min="-1" max="1" step="0.01" data-all="vivid"><output></output></label>
<label class="pt-knob"><span>Lighter or darker</span><input type="range" min="-1" max="1" step="0.01" data-all="light"><output></output></label>
<label class="pt-knob" data-part="depthline"><span>Depth</span><input type="range" min="0" max="2.5" step="0.05" data-all="depth"><output></output></label>
<label class="pt-knob" data-part="acrossline"><span>Width in metres</span><input type="number" class="pt-field" min="0.001" max="100" step="any" data-all="across"><output></output></label></div>
<div class="pt-row"><button type="button" class="pt-btn" data-do="shuffle">Shuffle the pattern</button><button type="button" class="pt-btn" data-do="reset">Undo all changes</button></div></div>`;

/** The panel. `changed` runs when a control is let go, not at every step of a drag. */
export class Maker {
  private base = '';
  private original = '';
  private c: Changes = unchanged();
  private readonly knobs: HTMLElement;
  private readonly swatches: HTMLElement;

  constructor(private readonly box: HTMLElement, private readonly changed: () => void) {
    this.knobs = box.querySelector<HTMLElement>('[data-part="knobs"]')!;
    this.swatches = box.querySelector<HTMLElement>('[data-part="swatches"]')!;
    for (const field of box.querySelectorAll<HTMLInputElement>('[data-all]')) {
      const key = field.dataset.all as 'hue' | 'vivid' | 'light' | 'depth' | 'across';
      field.addEventListener('input', () => {
        const value = field.valueAsNumber;
        if (key === 'across') this.c.across = value > 0 ? value : null; else this.c[key] = value;
        this.readouts();
        if (key !== 'depth' && key !== 'across') this.paint();
      });
      field.addEventListener('change', this.changed);
    }
    box.querySelector('[data-do="shuffle"]')!.addEventListener('click', () => { this.c.seed = 101 * (1 + Math.floor(Math.random() * 97)); this.changed(); });
    box.querySelector('[data-do="reset"]')!.addEventListener('click', () => { this.show(this.original); this.changed(); });
  }

  get recipe(): string { return applied(this.base, this.c); }

  /** `original` is what Undo goes back to when the text itself was edited. */
  show(recipe: string, original = recipe): void {
    this.base = recipe;
    this.original = original;
    this.c = unchanged();
    const wanted = knobsOf(recipe).map((k) => this.knob(k));
    this.knobs.replaceChildren(...wanted);
    this.knobs.hidden = !wanted.length;
    const colours = coloursOf(recipe);
    this.swatches.replaceChildren(...colours.map((hex) => this.swatch(hex)));
    this.box.querySelector<HTMLElement>('[data-part="colourline"]')!.hidden = !colours.length;
    this.box.querySelector<HTMLElement>('[data-part="depthline"]')!.hidden = !hasDepth(recipe);
    const across = acrossOf(recipe);
    this.box.querySelector<HTMLElement>('[data-part="acrossline"]')!.hidden = across === null;
    for (const field of this.box.querySelectorAll<HTMLInputElement>('[data-all]')) {
      const key = field.dataset.all!;
      field.value = key === 'depth' ? '1' : key === 'across' ? String(across ?? '') : '0';
      if (['hue', 'vivid', 'light'].includes(key)) field.closest<HTMLElement>('.pt-knob')!.hidden = !colours.length;
    }
    this.box.querySelector<HTMLElement>('[data-do="shuffle"]')!.hidden = !hasSeeds(recipe);
    this.readouts();
    this.box.hidden = !recipe;
  }

  private knob(k: Knob): HTMLElement {
    const line = document.createElement('label');
    line.className = 'pt-knob';
    const name = document.createElement('span');
    name.textContent = k.label;
    name.title = k.label;
    name.setAttribute('translate', 'no');
    name.setAttribute('data-no-i18n', '');
    const field = document.createElement('input');
    Object.assign(field, { type: 'range', min: String(k.min), max: String(k.max), step: String(k.step), value: String(k.value) });
    const shown = document.createElement('output');
    shown.textContent = tidy(k.value);
    field.addEventListener('input', () => { this.c.knobs[k.name] = field.valueAsNumber; shown.textContent = tidy(field.valueAsNumber); });
    field.addEventListener('change', this.changed);
    line.append(name, field, shown);
    return line;
  }

  private swatch(hex: string): HTMLElement {
    const field = document.createElement('input');
    Object.assign(field, { type: 'color', className: 'pt-swatch', value: hex, title: hex });
    field.setAttribute('aria-label', hex);
    field.dataset.hex = hex;
    field.addEventListener('input', () => { this.c.colours[hex] = field.value; });
    field.addEventListener('change', this.changed);
    return field;
  }

  private paint(): void {
    for (const field of this.swatches.querySelectorAll<HTMLInputElement>('.pt-swatch')) field.value = colourNow(field.dataset.hex!, this.c);
  }

  private readouts(): void {
    const said: Record<string, string> = { hue: `${this.c.hue}°`, vivid: `${Math.round(this.c.vivid * 100)}%`, light: `${Math.round(this.c.light * 100)}%`, depth: `${Math.round(this.c.depth * 100)}%`, across: 'm' };
    for (const field of this.box.querySelectorAll<HTMLInputElement>('[data-all]')) {
      const out = field.nextElementSibling!;
      if (out.textContent !== said[field.dataset.all!]) out.textContent = said[field.dataset.all!];
    }
  }
}
