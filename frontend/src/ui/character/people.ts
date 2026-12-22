import '../graph/graph.css';
import '../lighting/lighting.css';
import './character.css';
import { el, escapeHtml, patchList, type PatchListOptions, q,setDisabled, setHidden, setText } from '../../shell/dom';
import { api } from '../../shell/api';
import { confirmDialog } from '../../shell/dialog';
import { events } from '../../shell/events';
import { signedUrl } from '../../shell/signed-url';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { EditorWindow } from '../graph/window';
import { numberRow, selectRow, toggleRow, type Control } from '../lighting/rows';
import { SELECT } from '../picking';
import { buttons, errorText, fillSelect, heading, isObj, note } from './common';

export const PEOPLE_CMD = { list: 'character.list', add: 'character.add', update: 'character.update', model: 'character.add_model' } as const;
const RECIPE_TAG = 'character.recipe';
const CORRECTIVES = 'characters.mhr_correctives';
const CORRECTIVES_WARNING = 'MHR pose correctives may be covered by third-party patents. Turn them on only if you have the right to use them.';

type Recipe = Record<string, unknown>;
type Pair = readonly [string, string];
interface Base { id: string; name: string; packs: string[]; installed: boolean; expressions: boolean; sliders: boolean }
interface Dial { id: string; name: string; min: number; max: number; default: number; unit?: string }
interface Named { id: string; name: string; values?: Record<string, number> }
interface Pose { id: string; name: string; category: string; supported: boolean }
interface Model { id: string; name: string; category: string; keys: string[]; depicts?: string | null; key_depicts: Record<string, string> }
interface Listing {
  characters: Base[];
  packs: Record<string, boolean>;
  looks: { skin: Named[]; skin_sliders: Dial[]; details: Named[]; hair_colours: Named[]; hair_sliders: Dial[]; eyes: Named[] };
  defaults: Recipe;
  styles: { hair: string[]; brows: string[]; lashes: string[] } | null;
  sliders: { sliders: Dial[] } | null;
  models: Model[] | null;
  poses?: { poses: Pose[] } | null;
  clips?: unknown;
  garments?: string[];
  garment_pairs?: { over: string; under: string }[];
  outfit?: string[];
}
interface Pack { name: string; title: string; about: string; bytes: number; version: string; installed: boolean; current: boolean }
interface Job { state: string; name: string; fraction: number; message: string }
interface PackStatus { packs: Pack[]; fetch: Job }

const PICTURES = import.meta.glob<string>('./pictures/*.webp', { query: '?url', import: 'default', eager: true });

const title = (id: string): string => id.replace(/_/g, ' ').replace(/^./, (c) => c.toUpperCase());
const megabytes = (bytes: number): string => (bytes < 1e6 ? '< 1 MB' : `${Math.round(bytes / 1e6)} MB`);
const text = (v: unknown): string => (typeof v === 'string' ? v : '');
const drawList = <T>(host: HTMLElement, items: readonly T[], o: PatchListOptions<T>): void =>
  patchList(host, items, { ...o, create: (i) => { const n = o.create(i); o.update(n, i); return n; } });
const select = (c: Control<string>): HTMLSelectElement => q<HTMLSelectElement>(c.root, 'select');

export class PeopleWindow {
  private readonly win: EditorWindow;
  private list: Listing | null = null;
  private packs: Pack[] = [];
  private job: Job = { state: 'idle', name: '', fraction: 0, message: '' };
  private listed = '';
  private recipe: Recipe = {};
  private editing: string | null = null;
  private queued = false;
  private sending = false;
  private readonly choices: Record<string, Control<string>> = {};
  private readonly flags: Record<string, Control<boolean>> = {};
  private readonly dials = new Map<string, Control<number>>();
  private readonly boxes: Record<string, HTMLElement> = {};
  private readonly amount: Control<number>;
  private readonly time: Control<number>;
  private readonly density: Control<number>;
  private readonly correctives: Control<boolean>;
  private readonly addBtn: HTMLButtonElement;
  private readonly getBtn: HTMLButtonElement;
  private readonly say: (text: string, bad?: boolean) => void;
  private readonly sayPacks: (text: string, bad?: boolean) => void;
  private readonly target: HTMLElement;
  private readonly bodies: HTMLElement;
  private readonly wearList: HTMLElement;
  private readonly worn = new Map<string, Control<boolean>>();
  private readonly packList: HTMLElement;
  private readonly modelList: HTMLElement;

  constructor(host: HTMLElement, private readonly ws: Workspace) {
    this.win = new EditorWindow(host, 'formshot.people.window', 'fsh-people-title', () => ({ x: 16, y: 64, w: 520, h: Math.round(window.innerHeight * 0.82) }));
    this.win.root.classList.add('fsh-chr-win');
    this.win.setTitle(t('Characters'));
    const body = el('<div class="fsh-chr-win-body"></div>');
    this.win.body.appendChild(body);
    const box = (id: string, label: string): HTMLElement => {
      const b = el('<section class="fsh-lit-fields"></section>');
      body.appendChild(b);
      heading(b, label);
      this.boxes[id] = b;
      return b;
    };
    const pick = (host_: HTMLElement, id: string, label: string): void => {
      this.choices[id] = selectRow(host_, label, [], (v) => this.change({ [id]: v }));
    };

    const who = box('who', 'Character');
    this.target = el('<p class="fsh-ws-hint" data-no-i18n></p>');
    who.appendChild(this.target);
    this.bodies = el(`<div class="fsh-chr-models" role="group" aria-label="${escapeHtml(t('Body'))}"></div>`);
    who.appendChild(this.bodies);
    this.say = note(who);
    const act = buttons(who, [['get', 'Download'], ['add', 'Add character', true]]);
    this.getBtn = act.get;
    this.addBtn = act.add;
    this.getBtn.addEventListener('click', () => void this.install(this.missing()));
    this.addBtn.addEventListener('click', () => void this.add());

    const pose = box('pose', 'Pose');
    pick(pose, 'pose', 'Whole body');
    pick(pose, 'hand', 'Hands');
    pick(pose, 'face', 'Face');
    this.amount = numberRow(pose, { label: 'Amount', min: 0, max: 100, step: 1, unit: '%', onCommit: (v) => this.change({ amount: v / 100 }) });
    this.flags.mirrored = toggleRow(pose, 'Mirrored', (v) => this.change({ mirrored: v }));
    pick(pose, 'clip', 'Clip');
    this.time = numberRow(pose, { label: 'Clip time', min: 0, max: 600, step: 0.1, unit: 's', onCommit: (v) => this.change({ time: v }) });
    this.flags.play = toggleRow(pose, 'Play along the timeline', (v) => this.change({ play: v }));
    this.correctives = toggleRow(pose, 'MHR pose correctives', (v) => void this.setCorrectives(v));

    const skin = box('skin', 'Skin and eyes');
    this.choices.skin = selectRow(skin, 'Skin', [], (v) => this.change({ skin: v, skin_values: {} }));
    pick(skin, 'detail', 'Pores and lines');
    pick(skin, 'eyes', 'Eyes');
    const hair = box('hair', 'Hair');
    pick(hair, 'hair', 'Hairstyle');
    this.choices.hair_colour = selectRow(hair, 'Colour', [], (v) => this.change({ hair_colour: v, hair_values: {} }));
    this.density = numberRow(hair, { label: 'Strands', min: 1, max: 100, step: 1, unit: '%', onCommit: (v) => this.change({ hair_density: v / 100 }) });
    pick(hair, 'brows', 'Brows');
    pick(hair, 'lashes', 'Lashes');
    this.wearList = box('wear', 'Clothes');
    box('body', 'Body');

    const models = box('models', 'Base meshes');
    models.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t('Heads, skull, skeleton, hands, feet, eyes and jaws to look at or to dress a scene with.'))}</p>`));
    this.modelList = el('<div class="fsh-chr-models" role="list"></div>');
    models.appendChild(this.modelList);

    const packs = box('packs', 'Character packs');
    packs.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t('Downloaded only when you ask, checked before use, and yours to remove.'))}</p>`));
    this.packList = el('<div class="fsh-chr-packs" role="list"></div>');
    packs.appendChild(this.packList);
    this.sayPacks = note(packs);

    events.on('packs.fetch', (e) => {
      this.job = { state: text(e.state), name: text(e.name), fraction: Number(e.fraction) || 0, message: text(e.message) };
      if (this.job.state !== 'running') void this.refresh();
      this.showPacks();
    });
  }

  get open(): boolean { return this.win.open; }
  close(): void { this.win.close(); }
  show(): void { this.update(); this.win.show(); void this.refresh(); }

  update(): void {
    const s = this.ws.client.summary;
    const byId = new Map((s?.nodes ?? []).map((n) => [String(n.id), n]));
    let at = s?.selection.length ? byId.get(String(s.selection[0])) : undefined;
    let found: string | null = null;
    while (at) {
      const raw = isObj(at.raw.tags) ? at.raw.tags[RECIPE_TAG] : undefined;
      if (typeof raw === 'string') {
        found = String(at.id);
        if (!this.sending && !this.queued) {
          try { this.recipe = { ...this.list?.defaults, ...(JSON.parse(raw) as Recipe) }; } catch { found = null; }
        }
        setText(this.target, found ? t('Changes go to {name}, the character selected in the scene.', { name: at.name }) : '');
        break;
      }
      at = at.parent === null ? undefined : byId.get(String(at.parent));
    }
    if (!found) setText(this.target, t('Choose how the character looks, then add it. Select one in the scene to change it here.'));
    const moved = found !== this.editing;
    this.editing = found;
    if (this.list && text(this.recipe.base) !== this.listed) void this.refresh();
    else if (moved || found) this.fill();
  }

  private base(): Base | undefined {
    return this.list?.characters.find((b) => b.id === this.recipe.base);
  }

  private missing(): string[] {
    const need = [...(this.base()?.packs ?? []), ...(text(this.recipe.detail) ? ['looks'] : [])];
    return need.filter((p) => !this.packs.find((k) => k.name === p)?.current);
  }

  private async refresh(): Promise<void> {
    try {
      const wanted = text(this.recipe.base);
      const [list, packs, settings] = await Promise.all([
        this.ws.client.dispatch(PEOPLE_CMD.list, wanted ? { base: wanted } : {}) as Promise<unknown>,
        api.get<PackStatus>('/api/packs'),
        api.get<Record<string, unknown>>('/api/settings'),
      ]);
      this.list = list as Listing;
      this.packs = packs.packs;
      this.job = packs.fetch;
      this.correctives.set(settings[CORRECTIVES] === true);
      if (!wanted) {
        this.recipe = { ...this.list.defaults };
        this.listed = '';
        return await this.refresh();
      }
      this.listed = wanted;
      this.fill();
      this.showPacks();
    } catch (err) {
      this.say(errorText(err), true);
    }
  }

  private async chooseBase(id: string): Promise<void> {
    this.change({ base: id, sliders: {}, pose: '', hand: '', face: '', clip: '', play: false, wear: null }, false);
    await this.refresh();
    if (this.editing && !this.missing().length) this.send();
  }

  private change(patch: Recipe, send = true): void {
    this.recipe = { ...this.recipe, ...patch };
    this.fill();
    if (send && this.editing) this.send();
  }

  private send(): void {
    this.queued = true;
    if (!this.sending) void this.flush();
  }

  private async flush(): Promise<void> {
    this.sending = true;
    try {
      while (this.queued && this.editing) {
        this.queued = false;
        this.say(t('Working...'));
        await this.ws.client.dispatch(PEOPLE_CMD.update, { ...this.recipe, id: Number(this.editing) });
        this.say('');
      }
    } catch (err) {
      this.queued = false;
      this.say(errorText(err), true);
    } finally {
      this.sending = false;
    }
  }

  private async add(): Promise<void> {
    setDisabled(this.addBtn, true);
    this.say(t('Building the character. This takes a moment.'));
    try {
      const made: unknown = await this.ws.client.dispatch(PEOPLE_CMD.add, this.recipe);
      this.say(t('Character added'));
      if (isObj(made) && Number(made.character)) await this.ws.client.dispatch(SELECT, { ids: [Number(made.character)] });
    } catch (err) {
      this.say(errorText(err), true);
    } finally {
      this.fill();
    }
  }

  private async setCorrectives(on: boolean): Promise<void> {
    if (on && !(await confirmDialog('MHR pose correctives', CORRECTIVES_WARNING, { ok: 'Turn On' }))) {
      this.correctives.set(false);
      return;
    }
    try {
      await api.post('/api/settings', { [CORRECTIVES]: on });
      if (this.editing) this.send();
    } catch (err) {
      this.correctives.set(!on);
      this.say(errorText(err), true);
    }
  }

  private async install(names: string[]): Promise<void> {
    if (!names.length) return;
    this.sayPacks('');
    try {
      const out = await api.post<{ fetch: Job }>('/api/packs/install', { names });
      this.job = out.fetch;
      this.showPacks();
    } catch (err) {
      this.sayPacks(errorText(err), true);
    }
  }

  private async remove(p: Pack): Promise<void> {
    if (!(await confirmDialog(t('Remove {name}?', { name: t(p.title) }), 'Characters already in a project stay as they are. Changing them needs the pack again.', { ok: 'Remove' }))) return;
    try {
      const out = await api.post<PackStatus>('/api/packs/remove', { name: p.name });
      this.packs = out.packs;
      await this.refresh();
    } catch (err) {
      this.sayPacks(errorText(err), true);
    }
  }

  private options(id: string, items: readonly Pair[], none?: string): void {
    fillSelect(select(this.choices[id]), none === undefined ? items : [['', t(none)], ...items], false);
    this.choices[id].set(text(this.recipe[id]));
  }

  private rows(box: string, field: string, dials: readonly Dial[], preset: Record<string, number>): void {
    const over = isObj(this.recipe[field]) ? this.recipe[field] : {};
    for (const d of dials) {
      const key = `${field}.${d.id}`;
      let c = this.dials.get(key);
      if (!c) {
        c = numberRow(this.boxes[box], {
          label: d.name, min: d.min, max: d.max, step: d.max - d.min > 5 ? 1 : 0.01, unit: d.unit || undefined,
          onCommit: (v) => this.change({ [field]: { ...(isObj(this.recipe[field]) ? this.recipe[field] : {}), [d.id]: v } }),
        });
        this.dials.set(key, c);
      }
      c.set(Number(over[d.id] ?? preset[d.id] ?? d.default));
    }
  }

  private fill(): void {
    const l = this.list;
    if (!l) return;
    const r = this.recipe;
    const base = this.base();
    const ellie = !!base && base.packs[0] === 'ellie';
    drawList(this.bodies, l.characters, {
      key: (b) => b.id,
      create: (b) => {
        const card = el(`<button type="button" class="fsh-chr-model is-person"><img alt="" width="288" height="360" src="${escapeHtml(PICTURES[`./pictures/${b.id}.webp`] ?? '')}"><span class="fsh-chr-model-name"></span></button>`);
        card.addEventListener('click', () => { if (this.recipe.base !== b.id) void this.chooseBase(b.id); });
        return card;
      },
      update: (card, b) => {
        setText(q(card, '.fsh-chr-model-name'), t(b.name));
        const on = String(b.id === r.base);
        if (card.getAttribute('aria-pressed') !== on) card.setAttribute('aria-pressed', on);
      },
    });
    const poses = (l.poses?.poses ?? []).filter((p) => p.supported);
    const of = (...kinds: string[]): Pair[] => poses.filter((p) => kinds.includes(p.category)).map((p) => [p.id, t(p.name)] as const);
    this.options('pose', of('full'), 'At rest');
    this.options('hand', of('hands'), 'As the pose has them');
    this.options('face', of('face', 'eyes', 'mouth'), 'Neutral');
    const clips = Array.isArray(l.clips) ? l.clips : isObj(l.clips) && Array.isArray(l.clips.clips) ? l.clips.clips : [];
    this.options('clip', clips.filter(isObj).map((c) => [text(c.name), t(text(c.title) || text(c.name))] as const), ellie ? 'Relaxed' : 'None');
    const { looks, styles } = l;
    this.options('skin', looks.skin.map((s) => [s.id, t(s.name)] as const));
    this.options('detail', looks.details.map((s) => [s.id, t(s.name)] as const), 'None');
    this.options('eyes', looks.eyes.map((s) => [s.id, t(s.name)] as const));
    this.options('hair_colour', looks.hair_colours.map((s) => [s.id, t(s.name)] as const));
    for (const k of ['hair', 'brows', 'lashes'] as const) this.options(k, (styles?.[k] ?? []).map((s) => [s, t(title(s))] as const), 'None');
    this.amount.set(Math.round(Number(r.amount ?? 1) * 100));
    this.time.set(Number(r.time ?? 0));
    this.density.set(Math.round(Number(r.hair_density ?? 0.35) * 100));
    this.flags.mirrored.set(r.mirrored === true);
    this.flags.play.set(r.play === true);
    this.rows('skin', 'skin_values', looks.skin_sliders, looks.skin.find((s) => s.id === r.skin)?.values ?? {});
    this.rows('hair', 'hair_values', looks.hair_sliders, looks.hair_colours.find((s) => s.id === r.hair_colour)?.values ?? {});
    if (base?.sliders && l.sliders) this.rows('body', 'sliders', l.sliders.sliders, {});

    const offered = l.garments ?? [];
    const wear = (): string[] => (Array.isArray(this.recipe.wear) ? this.recipe.wear as string[] : this.list?.outfit ?? []);
    const together = (a: string, b: string): boolean => (this.list?.garment_pairs ?? []).some((p) => (p.over === a && p.under === b) || (p.over === b && p.under === a));
    for (const g of offered) {
      if (this.worn.has(g)) continue;
      this.worn.set(g, toggleRow(this.wearList, title(g), (on) => {
        const kept = wear().filter((k) => k !== g && (!on || together(k, g)));
        this.change({ wear: on ? [...kept, g] : kept });
      }));
    }
    for (const [g, c] of this.worn) { c.show(offered.includes(g)); c.set(wear().includes(g)); }
    setHidden(this.wearList, !offered.length);

    const clip = !!text(r.clip);
    for (const k of ['pose', 'hand']) this.choices[k].show(!ellie);
    this.choices.face.show(!ellie && !!base?.expressions);
    this.amount.show(!ellie);
    this.flags.mirrored.show(!ellie);
    this.time.show(clip && r.play !== true);
    this.flags.play.show(clip);
    this.correctives.show(base?.id === 'mhr');
    setHidden(this.boxes.skin, ellie);
    setHidden(this.boxes.hair, ellie);
    setHidden(this.boxes.body, !base?.sliders || !l.sliders);
    setHidden(this.boxes.models, !l.models?.length);
    const missing = this.missing();
    const running = this.job.state === 'running';
    setHidden(this.getBtn, !missing.length);
    setDisabled(this.getBtn, running);
    const size = this.packs.filter((p) => missing.includes(p.name)).reduce((n, p) => n + p.bytes, 0);
    setText(this.getBtn, t('Download ({size})', { size: megabytes(size) }));
    setHidden(this.addBtn, this.editing !== null);
    setDisabled(this.addBtn, missing.length > 0 || !this.ws.canRun(PEOPLE_CMD.add));
    this.showModels(l.models ?? []);
  }

  private showModels(models: readonly Model[]): void {
    const child = (d: string | null | undefined): string => (d === 'child' ? ` (${t('child, a head on its own')})` : '');
    const rows = models.flatMap((m) => [
      { id: m.id, model: m, key: '', label: t(m.name) + child(m.depicts) },
      ...m.keys.map((k) => ({ id: `${m.id}#${k}`, model: m, key: k, label: `${t(m.name)}: ${title(k)}${child(m.key_depicts[k])}` })),
    ]);
    drawList(this.modelList, rows, {
      key: (r) => r.id,
      create: (r) => {
        const b = el(`<button type="button" class="fsh-chr-model" role="listitem"><img alt="" loading="lazy" width="56" height="56"><span class="fsh-chr-model-name"></span></button>`);
        q<HTMLImageElement>(b, 'img').src = signedUrl(api.url(`/api/packs/thumb/${encodeURIComponent(r.model.id)}`));
        b.addEventListener('click', () => void this.addModel(r.model.id, r.key));
        return b;
      },
      update: (b, r) => setText(q(b, '.fsh-chr-model-name'), r.label),
    });
  }

  private async addModel(model: string, key: string): Promise<void> {
    try {
      await this.ws.client.dispatch(PEOPLE_CMD.model, { model, shapes: key ? { [key]: 1 } : {} });
    } catch (err) {
      this.say(errorText(err), true);
    }
  }

  private showPacks(): void {
    const job = this.job;
    drawList(this.packList, this.packs, {
      key: (p) => p.name,
      create: (p) => {
        const row = el(`<div class="fsh-chr-pack" role="listitem"><span class="fsh-chr-pack-text"><span class="fsh-chr-pack-name"></span><span class="fsh-chr-pack-about"></span></span><button type="button" class="fsh-btn is-sm"></button></div>`);
        q(row, 'button').addEventListener('click', () => {
          const now = this.packs.find((k) => k.name === p.name) ?? p;
          void (now.current ? this.remove(now) : this.install([now.name]));
        });
        return row;
      },
      update: (row, p) => {
        const mine = job.state === 'running' && job.name === p.name;
        setText(q(row, '.fsh-chr-pack-name'), `${t(p.title)} (${megabytes(p.bytes)})`);
        setText(q(row, '.fsh-chr-pack-about'), mine ? `${Math.round(job.fraction * 100)}%` : t(p.about));
        const b = q<HTMLButtonElement>(row, 'button');
        setText(b, t(p.current ? 'Remove' : p.installed ? 'Update' : 'Download'));
        setDisabled(b, job.state === 'running');
      },
    });
    if (job.state === 'failed') this.sayPacks(job.message, true);
    this.fill();
  }
}
