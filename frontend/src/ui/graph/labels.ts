const NAMES: Readonly<Record<string, string>> = {
  op: 'Operation',
  gradient: 'Shape',
  wave: 'Shape',
  texture: 'Image',
  colour_space: 'Colour space',
  flip_y: 'Flip green',
  f1: 'Nearest point',
  f2: 'Second nearest',
  edge: 'Cell edge',
  acescg: 'ACEScg',
  srgb: 'sRGB',
  uv: 'UV',
};

export function words(name: string): string {
  const own = NAMES[name];
  if (own) return own;
  const s = name.replace(/_/g, ' ').replace(/([a-z])(\d)/gi, '$1 $2');
  return s.charAt(0).toUpperCase() + s.slice(1);
}

export const TYPE_WORDS: Readonly<Record<string, string>> = {
  float: 'number',
  colour: 'colour',
  vector: 'vector',
  normal: 'normal',
};
