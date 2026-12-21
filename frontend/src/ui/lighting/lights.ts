import { el, escapeHtml, patchList, q, setAttr, setClass, setDisabled, setHidden, setText, setTitle } from '../../shell/dom';
import { icon, setIcon } from '../../shell/icons';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { glyph, setLitGlyph, type LitGlyph } from './glyphs';
import { createdId, flagsOf, keyArg, lightsOf, newLight, SHAPES, STUDIO_KINDS, type FlagView, type LightView, type ShapeKind, type StudioKind } from './model';
import { Popover } from './popover';
import { action } from './rows';
import { STUDIO_CMD, STUDIO_NAMES, StudioAdd } from './studio-add';

type Row = { light: LightView; flag?: undefined } | { flag: FlagView; light?: undefined };
const STUDIO_GLYPH: Record<StudioKind, LitGlyph> = { softbox: 'softbox', key_disk: 'area_disc', close_light: 'area_rect', flag: 'flag' };

export const LIGHT_CMD = {
  add: 'scene.add_light',
  set: 'scene.set_light',
  remove: 'node.remove',
  visible: 'node.set_visible',
  rename: 'node.rename',
  select: 'selection.set',
  setIes: 'light.set_ies',
  loadIes: 'light.load_ies',
  iesInfo: 'light.ies_info',
  links: 'light.set_links',
} as const;

export const SHAPE_NAMES: Record<ShapeKind, string> = {
  area_rect: 'Rectangle light', area_disc: 'Disc light', point: 'Point light', spot: 'Spot light', sun: 'Sun light',
};

const UNIT_MARK: Record<string, string> = { lumen: 'lm', candela: 'cd', nit: 'nt', lux: 'lx' };
const PENDING_MS = 6000;

export interface LightHost {
  current(): LightView | null;
  pick(key: string | null): void;
}

export interface Section { update(): void; dispose(): void }

function powerText(l: LightView): string {
  const v = l.power >= 100 ? Math.round(l.power).toString() : +l.power.toPrecision(3) + '';
  const kind = l.studio ? `${t(STUDIO_NAMES[l.studio])}${l.grid ? `, ${t('grid')}` : ''}` : t(SHAPE_NAMES[l.shape]);
  return `${kind} · ${v} ${UNIT_MARK[l.unit]}`;
}

function flagText(f: FlagView, lights: readonly LightView[]): string {
  const cut = f.block ? lights.find((l) => l.key === f.block) : undefined;
  return cut ? t('Flag · cuts {light}', { light: cut.name }) : f.block ? t('Flag · its light is gone') : t('Flag · blocks every light');
}

export function mountLights(host: HTMLElement, ws: Workspace, edits: Edits, page: LightHost): Section {
  const root = el(`<div class="fsh-lit-block">
<div class="fsh-lit-tools" role="toolbar">
<button type="button" class="fsh-btn is-sm fsh-lit-add" aria-haspopup="dialog">${icon('plus', 14)}<span>${escapeHtml(t('Add light'))}</span>${icon('chevronDown', 12)}</button>
<span class="fsh-lit-gap"></span>
<button type="button" class="fsh-icon-btn fsh-lit-remove">${icon('trash', 16)}</button>
</div>
<div class="fsh-lit-list" role="listbox"></div>
<div class="fsh-lit-item is-pending" aria-hidden="true" hidden><span class="fsh-lit-item-glyph"></span><span class="fsh-lit-item-text"><span class="fsh-lit-item-name"></span></span></div>
<p class="fsh-lit-empty" hidden></p>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-lit-list');
  const pending = q(root, '.fsh-lit-item.is-pending');
  let pendingKey: string | null = null;
  let pendingTimer: number | undefined;
  const endPending = (): void => {
    window.clearTimeout(pendingTimer);
    pendingKey = null;
    setHidden(pending, true);
  };
  const beginPending = (kind: ShapeKind): void => {
    setLitGlyph(q(pending, '.fsh-lit-item-glyph'), kind);
    setText(q(pending, '.fsh-lit-item-name'), t(SHAPE_NAMES[kind]));
    pendingKey = '';
    setHidden(pending, false);
    setHidden(empty, true);
    window.clearTimeout(pendingTimer);
    pendingTimer = window.setTimeout(() => { endPending(); update(); }, PENDING_MS);
  };
  const empty = q(root, '.fsh-lit-empty');
  const addBtn = q<HTMLButtonElement>(root, '.fsh-lit-add');
  const removeBtn = q<HTMLButtonElement>(root, '.fsh-lit-remove');
  setAttr(list, 'aria-label', t('Lights'));
  setAttr(q(root, '.fsh-lit-tools'), 'aria-label', t('Light actions'));
  setAttr(removeBtn, 'aria-label', t('Delete light'));

  const picker = new Popover('fsh-lit-types', t('Light types'));
  picker.root.innerHTML = `<div class="fsh-lit-menu">${SHAPES.map((k) => `<button type="button" class="fsh-lit-menu-item" data-shape="${k}">${glyph(k)}<span>${escapeHtml(t(SHAPE_NAMES[k]))}</span></button>`).join('')}
<p class="fsh-lit-pop-title">${escapeHtml(t('Studio, around the subject'))}</p>
${STUDIO_KINDS.map((k) => `<button type="button" class="fsh-lit-menu-item" data-studio="${k}">${glyph(STUDIO_GLYPH[k])}<span>${escapeHtml(t(STUDIO_NAMES[k]))}...</span></button>`).join('')}</div>`;
  const studio = new StudioAdd(ws, (id) => { page.pick(id); selectNode(keyArg(id)); });
  picker.root.addEventListener('click', (e) => {
    const s = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-studio]');
    if (s) {
      picker.close();
      if (ws.canRun(STUDIO_CMD)) studio.open(s.dataset.studio as StudioKind, addBtn);
      return;
    }
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('button[data-shape]');
    if (!b) return;
    picker.close();
    void add(b.dataset.shape as ShapeKind);
  });
  let flagPicked: string | null = null;

  const selectNode = (id: string | number): void => {
    if (!ws.canRun(LIGHT_CMD.select)) return;
    void ws.run(LIGHT_CMD.select, { ids: [id] }).then(() => ws.client.scheduleRefresh(0));
  };

  const add = async (kind: ShapeKind): Promise<void> => {
    const s = ws.client.summary;
    const count = lightsOf(s).length;
    beginPending(kind);
    const reply = await edits.once(LIGHT_CMD.add, newLight(kind, s, count, t(SHAPE_NAMES[kind])));
    const id = createdId(reply);
    if (!id) { endPending(); update(); return; }
    if (lightsOf(ws.client.summary).some((l) => l.key === id)) endPending();
    else pendingKey = id;
    page.pick(id);
    selectNode(keyArg(id));
  };

  const pickedFlag = (): FlagView | null => (flagPicked === null ? null : flagsOf(ws.client.summary).find((f) => f.key === flagPicked) ?? null);
  const remove = async (): Promise<void> => {
    const f = pickedFlag();
    if (f) { flagPicked = null; await edits.once(LIGHT_CMD.remove, { id: f.id }); update(); return; }
    const l = page.current();
    if (!l) return;
    const lights = lightsOf(ws.client.summary);
    const at = lights.findIndex((x) => x.key === l.key);
    await edits.once(LIGHT_CMD.remove, { id: l.id });
    const next = lights.filter((x) => x.key !== l.key)[Math.max(0, at - 1)];
    page.pick(next?.key ?? null);
  };

  const paintRow = (row: HTMLElement, r: Row): void => {
    const lights = lightsOf(ws.client.summary);
    const { key, name, visible } = r.light ?? r.flag;
    const chosen = r.light ? flagPicked === null && page.current()?.key === key : flagPicked === key;
    setAttr(row, 'aria-selected', chosen ? 'true' : 'false');
    setLitGlyph(q(row, '.fsh-lit-item-glyph'), r.light ? (r.light.studio ? STUDIO_GLYPH[r.light.studio] : r.light.shape) : 'flag');
    setText(q(row, '.fsh-lit-item-name'), name);
    setText(q(row, '.fsh-lit-item-sub'), r.light ? powerText(r.light) : flagText(r.flag, lights));
    setClass(row, 'is-off', !visible);
    const eye = q<HTMLButtonElement>(row, '.fsh-lit-item-eye');
    setIcon(eye, visible ? 'eye' : 'eyeOff');
    const label = visible ? t('Turn off') : t('Turn on');
    setAttr(eye, 'aria-label', label);
    setAttr(eye, 'aria-pressed', visible ? 'false' : 'true');
    const ok = ws.canRun(LIGHT_CMD.visible);
    setDisabled(eye, !ok);
    setTitle(eye, ok ? label : ws.why(LIGHT_CMD.visible));
  };

  const update = (): void => {
    const lights = lightsOf(ws.client.summary);
    const flags = flagsOf(ws.client.summary);
    if (flagPicked !== null && !flags.some((f) => f.key === flagPicked)) flagPicked = null;
    const rows: Row[] = [...lights.map((light) => ({ light })), ...flags.map((flag) => ({ flag }))];
    patchList(list, rows, {
      key: (r) => (r.light ?? r.flag).key,
      create: (l) => {
        const row = el(`<div class="fsh-lit-item" role="option" tabindex="-1">
<span class="fsh-lit-item-glyph"></span>
<span class="fsh-lit-item-text"><span class="fsh-lit-item-name" data-no-i18n></span><span class="fsh-lit-item-sub fsh-tabular" data-no-i18n></span></span>
<button type="button" class="fsh-icon-btn fsh-lit-item-eye"></button>
</div>`);
        paintRow(row, l);
        return row;
      },
      update: paintRow,
    });
    if (pendingKey && lights.some((l) => l.key === pendingKey)) endPending();
    const ready = ws.client.state === 'ready' && ws.client.summary !== null;
    const msg = !ready || pendingKey !== null ? '' : lights.length ? '' : t('No lights yet. The environment lights the scene; add a light with Add light.');
    setText(empty, msg);
    setHidden(empty, msg === '');
    const cur = pickedFlag() ?? page.current();
    action(addBtn, 'Add light', ws.canRun(LIGHT_CMD.add), ws.why(LIGHT_CMD.add));
    action(removeBtn, 'Delete light', !!cur && !cur.locked && ws.canRun(LIGHT_CMD.remove),
      !cur ? t('Pick a light first') : cur.locked ? t('This light is locked') : ws.why(LIGHT_CMD.remove));
  };

  addBtn.addEventListener('click', () => { studio.close(); picker.toggle(addBtn); });
  removeBtn.addEventListener('click', () => { void remove(); });

  const rowOf = (target: EventTarget | null): HTMLElement | null => (target as HTMLElement | null)?.closest<HTMLElement>('.fsh-lit-item') ?? null;
  list.addEventListener('click', (e) => {
    const row = rowOf(e.target);
    const key = row?.dataset.key;
    if (!row || !key) return;
    const l = lightsOf(ws.client.summary).find((x) => x.key === key) ?? flagsOf(ws.client.summary).find((x) => x.key === key);
    if (!l) return;
    if ((e.target as HTMLElement).closest('.fsh-lit-item-eye')) {
      void edits.once(LIGHT_CMD.visible, { id: l.id, visible: !l.visible });
      return;
    }
    row.focus();
    const isFlag = key.startsWith('flag:');
    flagPicked = isFlag ? key : null;
    if (!isFlag) page.pick(key);
    selectNode(l.id);
    update();
  });
  list.addEventListener('keydown', (e) => {
    const row = rowOf(e.target);
    if (!row || (e.key !== 'ArrowDown' && e.key !== 'ArrowUp')) return;
    const next = (e.key === 'ArrowDown' ? row.nextElementSibling : row.previousElementSibling) as HTMLElement | null;
    if (next) { next.focus(); next.click(); }
    e.preventDefault();
    e.stopPropagation();
  });

  update();
  return { update, dispose: () => { window.clearTimeout(pendingTimer); picker.dispose(); studio.dispose(); } };
}
