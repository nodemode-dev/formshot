import { el, q, setAttr, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { Check, NumberField, section } from './fields';
import { store, type PassClass } from './store';

const NAMES: Record<string, string> = {
  diffuse_direct: 'Diffuse direct',
  diffuse_indirect: 'Diffuse indirect',
  specular_direct: 'Specular direct',
  specular_indirect: 'Specular indirect',
  transmission: 'Transmitted light',
  emission: 'Emitted light',
  environment: 'Environment light',
  catcher_shadow: 'Catcher shadow',
  catcher_reflection: 'Catcher reflection',
  depth: 'Distance to camera',
  normal: 'Surface normal',
  position: 'World position',
  albedo: 'Albedo',
  roughness: 'Surface roughness',
  uv: 'Texture coordinates',
  object_id: 'Object ID',
  material_id: 'Material ID',
  alpha: 'Coverage (alpha)',
  sample_count: 'Sample count',
  shadow: 'Shadow amount',
  ambient_occlusion: 'Ambient occlusion',
  crypto_object: 'Object mattes',
  crypto_material: 'Material mattes',
};

const GROUPS: ReadonlyArray<readonly [PassClass, string, string]> = [
  ['light', 'Light passes', 'Scene-linear light split by path; together they add up to the picture.'],
  ['data', 'Data passes', 'Values about the first surface each pixel sees, for compositing and checks.'],
  ['id', 'ID passes', 'The object and material each pixel sees first, as numbers.'],
  ['cryptomatte', 'Mattes (Cryptomatte)', 'Soft-edged mattes per object or material name, for compositing programs.'],
];

const KNOWN: ReadonlyArray<readonly [string, PassClass]> = Object.keys(NAMES).map((name, i) => [name, i < 9 ? 'light' : name === 'object_id' || name === 'material_id' ? 'id' : name.startsWith('crypto_') ? 'cryptomatte' : 'data']);

export const passLabel =(name: string): string => t(NAMES[name] ?? name);

export function mountPasses(host: HTMLElement): () => void {
  const sec = section('Passes', 'fsh-render-passes');
  const summary = el('<p class="fsh-render-line" role="status"></p>');
  sec.appendChild(summary);
  const groupChecks = new Map<PassClass, Check>();
  const groupCounts = new Map<PassClass, HTMLElement>();
  const passChecks = new Map<string, Check>();
  const lists = new Map<PassClass, HTMLElement>();

  const send = (asked: Set<string>): void => {
    const order = store.passes.map((p) => p.name);
    void store.set({ passes: order.filter((n) => asked.has(n)) });
  };

  for (const [cls, title, note] of GROUPS) {
    const box = el(`<div class="fsh-render-group" data-class="${cls}"><div class="fsh-render-group-head"></div><p class="fsh-render-group-note"></p><div class="fsh-render-pass-grid"></div></div>`);
    const check = new Check(title, (on) => {
      const asked = new Set(store.values.passes);
      for (const p of store.passes) if (p.cls === cls) { if (on) asked.add(p.name); else asked.delete(p.name); }
      send(asked);
    }, 'is-group');
    const count = el('<span class="fsh-render-group-count fsh-tabular" data-no-i18n></span>');
    q(box, '.fsh-render-group-head').append(check.el, count);
    setText(q(box, '.fsh-render-group-note'), t(note));
    groupChecks.set(cls, check);
    groupCounts.set(cls, count);
    lists.set(cls, q(box, '.fsh-render-pass-grid'));
    sec.appendChild(box);
  }

  const ao = new NumberField({ label: 'Occlusion distance', min: 0.001, max: 1000, step: 0.1, digits: 3, unit: 'm', commit: (v) => void store.set({ aoDistance: v }) });
  ao.el.classList.add('fsh-render-ao');
  q(sec, '.fsh-render-group[data-class="data"]').appendChild(ao.el);
  host.appendChild(sec);

  const ensure = (): void => {
    const known = store.passes.length ? store.passes : KNOWN.map(([name, cls]) => ({ name, cls, channels: [], description: '' }));
    for (const p of known) {
      if (passChecks.has(p.name)) continue;
      const c = new Check(NAMES[p.name] ?? p.name, (on) => {
        const asked = new Set(store.values.passes);
        if (on) asked.add(p.name); else asked.delete(p.name);
        send(asked);
      }, 'is-pass');
      c.el.dataset.pass = p.name;
      if (!NAMES[p.name]) c.el.querySelector('span')?.setAttribute('data-no-i18n', '');
      lists.get(p.cls)?.appendChild(c.el);
      passChecks.set(p.name, c);
    }
  };

  const paint = (): void => {
    ensure();
    const asked = new Set(store.values.passes);
    const off = !store.has('render.set_settings') || !store.passes.length;
    for (const [name, c] of passChecks) {
      const p = store.passes.find((x) => x.name === name);
      c.set(asked.has(name));
      c.disable(off || !p);
      setTitle(c.el, p?.description ?? '');
    }
    for (const [cls] of GROUPS) {
      const of = (store.passes.length ? store.passes : KNOWN.map(([name, c]) => ({ name, cls: c }))).filter((p) => p.cls === cls);
      const on = of.filter((p) => asked.has(p.name)).length;
      groupChecks.get(cls)?.set(on > 0 && on === of.length, on > 0 && on < of.length);
      groupChecks.get(cls)?.disable(off || !of.length);
      setText(groupCounts.get(cls) ?? null, of.length ? `${on} / ${of.length}` : '');
    }
    const aoOn = asked.has('ambient_occlusion');
    ao.set(store.values.aoDistance);
    ao.disable(off || !aoOn);
    let line: string;
    if (!store.passes.length && store.loaded) line = t('This engine does not render passes.');
    else if (!asked.size) line = t('The picture alone, no passes.');
    else line = t('The picture and {n} passes.', { n: asked.size });
    setText(summary, line);
    setAttr(sec, 'data-count', String(asked.size));
  };
  paint();
  return store.onChange(paint);
}
