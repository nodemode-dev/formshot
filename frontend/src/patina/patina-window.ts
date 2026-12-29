import './patina.css';
import { MAKER, Maker } from './maker';

export interface PatinaMaps {
  key: string;
  /** What the render answers to: the recipe, or draft/... for a text that was not saved. */
  id: string;
  stem: string;
  title: string;
  recipe: string | null;
  pixels: number;
  size_m: number | [number, number] | null;
  relief_m: number;
  folder: string;
  maps: Partial<Record<'albedo' | 'normal' | 'roughness' | 'metallic' | 'height' | 'ao' | 'opacity' | 'emissive', string>>;
}

export interface PatinaShape {
  key: string;
  file: string;
  path: string;
  title: string;
  wear: number;
}

export interface PatinaAction<T> {
  id: string;
  label: string;
  blocked?: () => string;
  /** Asked before the drawing starts: a sentence when the action cannot be done now. */
  before?: () => Promise<string>;
  /** `numbers` holds what the person typed into the host's own fields; an empty field is left out. */
  run: (made: T, numbers: Record<string, number>) => Promise<string>;
}

/** A field of the app's own beside Size, such as how often a material repeats. */
export interface PatinaNumber { id: string; label: string; min: number; max: number; step: number; value?: number }

export interface PatinaHost {
  overlay: () => HTMLElement;
  request: (path: string, init?: RequestInit) => Promise<Response>;
  toast: (text: string, kind: 'info' | 'error') => void;
  t: (english: string) => string;
  materials: PatinaAction<PatinaMaps>[];
  numbers?: PatinaNumber[];
  shapes: PatinaAction<PatinaShape>[];
}

interface Job { state: string; stage: string; fraction: number; message: string }
interface Status { version: string; homepage: string; supported: boolean; reason: string; installed: boolean; download_mb: number; sizes: number[]; job: Job }
interface Recipe { id: string; name: string; about: string; yours: boolean; picture: boolean; original?: boolean; changed: number; text?: string; shelf?: string }
interface Kind { id: string; name: string; about: string }
interface Said { severity: string; message: string; hint: string | null; line: number | null }
interface Picture { key: string; file: string; text?: string }
type Item = { tab: Tab; id: string; name: string; about: string; yours: boolean; picture: boolean; original: boolean; changed: number; shelf: string };
type Tab = 'materials' | 'shapes';
type View = 'wait' | 'none' | 'get' | 'ready';

const STAGES: Record<string, string> = {
  tools: 'Downloading', source: 'Downloading', check: 'Checking every file', packages: 'Setting up Python and packages', try: 'Drawing a first small picture',
};
const ICONS: Record<string, string> = {
  close: '<path d="M6 6l12 12M18 6L6 18"/>',
  picture: '<rect x="3.5" y="5" width="17" height="14" rx="2"/><circle cx="9" cy="10" r="1.6"/><path d="M4 17l5-4.5 3.5 3 3-2.5 4.5 4"/>',
  brick: '<path d="M3.5 5.5h17v13h-17zM3.5 10h17M3.5 14.5h17M12 5.5V10M8 10v4.5M16 10v4.5M12 14.5v4"/>',
  shape: '<path d="M12 3.5l7.5 4.2v8.6L12 20.5l-7.5-4.2V7.7zM4.5 7.7L12 12l7.5-4.3M12 12v8.5"/>',
  file: '<path d="M6 3.5h8l4 4v13H6zM14 3.5v4h4M12 17.5v-6M9.2 14.3L12 11.5l2.8 2.8"/>',
};
const YOURS = 'yours';
/** Patina's preview: two views, and below them a caption that the window leaves out. */
const SHEET = { wide: 1048, tall: 531 };
const svg = (name: string): string => `<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${ICONS[name]}</svg>`;

const MARKUP = `<div class="pt-scrim" hidden><div class="pt-window" role="dialog" aria-modal="true" aria-labelledby="pt-title" tabindex="-1">
<header class="pt-head"><h2 id="pt-title" data-no-i18n translate="no">FormMaterials</h2>
<div class="pt-tabs" role="tablist"><button type="button" class="pt-tab" role="tab" data-tab="materials">Materials</button><button type="button" class="pt-tab" role="tab" data-tab="shapes">Shapes</button></div>
<button type="button" class="pt-x" aria-label="Close" title="Close">${svg('close')}</button></header>
<section class="pt-get" data-view="get"><div class="pt-get-mark">${svg('brick')}</div>
<p class="pt-lead">FormMaterials draws seamless materials from short recipes: bricks, boards, cloth, stone, rust and more. It runs on your graphics card as a separate program, and nothing you make is sent anywhere.</p>
<p class="pt-note" data-part="size"></p>
<div class="pt-bar" role="progressbar" aria-valuemin="0" aria-valuemax="100"><i></i></div><p class="pt-stage" data-part="stage" aria-live="polite"></p>
<button type="button" class="pt-btn is-main" data-do="install">Download FormMaterials</button></section>
<section class="pt-get" data-view="none"><p class="pt-lead" data-part="reason"></p></section>
<section class="pt-body" data-view="ready">
<div class="pt-side"><div class="pt-find"><input type="search" class="pt-field" data-part="find" placeholder="Search materials" aria-label="Search materials" spellcheck="false">
<select class="pt-field" data-part="shelf" aria-label="Shelf" data-no-i18n translate="no"></select>
<div class="pt-start" data-part="start"><button type="button" class="pt-btn" data-do="from">${svg('picture')}<span>From a picture</span></button><button type="button" class="pt-btn" data-do="take">${svg('file')}<span>Add a file</span></button></div>
<input type="file" data-part="take" accept=".formpreset,.pat,.json,.txt" hidden></div>
<p class="pt-note pt-none" data-part="none" hidden></p>
<div class="pt-list" data-part="list" role="listbox" aria-label="Materials" tabindex="0" data-no-i18n translate="no"></div></div>
<div class="pt-main" data-pane="detail"><div class="pt-picture"><img data-part="picture" alt="" hidden><span class="pt-blank" data-part="blank"></span></div>
<div class="pt-name"><h3 data-part="name" data-no-i18n translate="no"></h3><p data-part="about" data-no-i18n translate="no"></p></div>
<div class="pt-row" data-part="tools"><input class="pt-field pt-savename" data-part="savename" maxlength="80" placeholder="Name" aria-label="Name" spellcheck="false"><button type="button" class="pt-btn" data-do="save">Save as my preset</button><button type="button" class="pt-btn" data-do="edit" aria-expanded="false">Edit recipe</button>
<button type="button" class="pt-btn" data-do="rename">Rename</button><button type="button" class="pt-btn" data-do="share">Share</button><button type="button" class="pt-btn is-danger" data-do="delete">Delete</button><button type="button" class="pt-btn" data-do="compare">Compare with the picture</button></div>
<p class="pt-said" data-part="said" aria-live="polite"></p>
<div class="pt-edit" data-part="edit" hidden><textarea class="pt-field pt-text" data-part="text" spellcheck="false" autocapitalize="off" autocomplete="off" aria-label="Recipe"></textarea>
<div class="pt-row"><button type="button" class="pt-btn" data-do="check">Check</button><button type="button" class="pt-btn" data-do="preview">Preview</button></div></div>
${MAKER}</div>
<form class="pt-main pt-from" data-pane="from" hidden><h3>From a picture</h3>
<p class="pt-note">FormMaterials measures the colours and the layout of a photo or an old texture and writes a recipe that starts from them. The picture itself is not used in the material.</p>
<label class="pt-line"><span>Picture</span><input type="file" class="pt-field" data-part="file" accept="image/png,image/jpeg" required></label>
<label class="pt-line"><span>Nearest material</span><select class="pt-field" data-part="kind" data-no-i18n translate="no"></select></label>
<p class="pt-note" data-part="kindabout" data-no-i18n translate="no"></p>
<label class="pt-line"><span>Name</span><input class="pt-field" data-part="fromname" maxlength="80" required spellcheck="false"></label>
<div class="pt-row"><button type="submit" class="pt-btn is-main">Make the recipe</button><button type="button" class="pt-btn" data-do="back">Cancel</button></div></form>
<footer class="pt-foot"><label class="pt-line" data-part="sizeline"><span>Size</span><select class="pt-field" data-part="pixels" data-no-i18n></select></label><span class="pt-numbers" data-part="numbers"></span>
<label class="pt-line" data-part="wearline"><span>Wear</span><input type="range" min="0" max="1" step="0.05" value="0" data-part="wear"></label>
<span class="pt-busy" data-part="busy" aria-live="off"></span><button type="button" class="pt-btn pt-stop" data-do="stop">Stop</button><span class="pt-gap"></span><span class="pt-actions" data-part="actions"></span></footer></section>
<div class="pt-credit"><span data-part="credit"></span><button type="button" class="pt-link" data-do="remove">Remove FormMaterials</button></div>
</div></div>`;

const text = (node: Element, value: string): void => { if (node.textContent !== value) node.textContent = value; };
const hide = (node: HTMLElement, hidden: boolean): void => { if (node.hidden !== hidden) node.hidden = hidden; };
const off = (node: HTMLElement, away: boolean): void => { node.classList.toggle('is-away', away); };

export class PatinaWindow {
  private readonly scrim: HTMLElement;
  private readonly rows = new Map<string, HTMLButtonElement>();
  private readonly pictures = new Map<string, string>();
  private readonly seen: IntersectionObserver;
  private status: Status | null = null;
  private items: Item[] = [];
  private kinds: Kind[] = [];
  private tab: Tab = 'materials';
  private chosen: Item | null = null;
  private saved = '';
  private readonly maker: Maker;
  private live = 0;
  private again = false;
  private busy = 0;
  private busyTimer = 0;
  private poll = 0;
  private shown = 0;
  private confirming = 0;
  private before: Element | null = null;

  constructor(private readonly host: PatinaHost) {
    const holder = document.createElement('template');
    holder.innerHTML = MARKUP;
    this.scrim = holder.content.firstElementChild as HTMLElement;
    this.seen = new IntersectionObserver((entries) => {
      for (const e of entries) if (e.isIntersecting) { this.seen.unobserve(e.target); void this.thumb(e.target as HTMLButtonElement); }
    }, { root: this.part('list'), rootMargin: '120px' });
    this.maker = new Maker(this.part('make'), () => this.tuned());
    this.actions();
    this.wire();
    this.view('wait');
    hide(this.scrim.querySelector<HTMLElement>('.pt-tabs')!, !host.shapes.length);
    host.overlay().append(this.scrim);
  }

  get isOpen(): boolean { return !this.scrim.hidden; }

  /** `mine` opens the shelf of the person's own presets. */
  async open(tab: Tab = this.tab, mine = false): Promise<void> {
    if (!this.isOpen) this.before = document.activeElement;
    hide(this.scrim, false);
    this.scrim.querySelector<HTMLElement>('.pt-window')!.focus();
    this.showTab(tab);
    try { await this.refresh(); } catch (error) { this.wrong(error); return; }
    if (mine) this.toShelf(YOURS);
  }

  private toShelf(shelf: string): void {
    this.part<HTMLSelectElement>('shelf').value = shelf;
    this.part<HTMLInputElement>('find').value = '';
    this.filter();
  }

  close(): void {
    window.clearTimeout(this.poll);
    hide(this.scrim, true);
    if (this.before instanceof HTMLElement) this.before.focus();
  }

  private part<T extends HTMLElement = HTMLElement>(name: string): T { return this.scrim.querySelector<T>(`[data-part="${name}"]`)!; }
  private doing<T extends HTMLElement = HTMLButtonElement>(name: string): T { return this.scrim.querySelector<T>(`[data-do="${name}"]`)!; }

  private actions(): void {
    const place = this.part('actions');
    const make = (tab: Tab, id: string, label: string, main: boolean, run: () => Promise<void>): void => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = `pt-btn${main ? ' is-main' : ''}`;
      b.dataset.tab = tab;
      b.dataset.action = id;
      b.textContent = label;
      b.addEventListener('click', () => void run());
      place.append(b);
    };
    this.scrim.querySelector('.pt-foot')!.classList.toggle('has-numbers', !!this.host.numbers?.length);
    for (const n of this.host.numbers ?? []) {
      const line = document.createElement('label');
      line.className = 'pt-line';
      const name = document.createElement('span');
      name.textContent = n.label;
      const field = document.createElement('input');
      Object.assign(field, { type: 'number', className: 'pt-field pt-number', min: String(n.min), max: String(n.max), step: String(n.step), value: n.value === undefined ? '' : String(n.value), placeholder: 'Auto' });
      field.dataset.number = n.id;
      line.append(name, field);
      this.part('numbers').append(line);
    }
    this.host.materials.forEach((a, i) => make('materials', a.id, a.label, i === 0, () => this.useMaterial(a)));
    this.host.shapes.forEach((a, i) => make('shapes', a.id, a.label, i === 0, () => this.useShape(a)));
  }

  private wire(): void {
    const s = this.scrim;
    s.addEventListener('pointerdown', (e) => { if (e.target === s) this.close(); });
    s.addEventListener('keydown', (e) => {
      e.stopPropagation();
      if (e.key === 'Escape') { e.preventDefault(); this.close(); }
      if (e.key === 'Tab') this.keepFocus(e);
    });
    document.addEventListener('keydown', (e) => {
      if (!this.isOpen || s.contains(e.target as Node)) return;
      e.stopPropagation();
      e.preventDefault();
      if (e.key === 'Escape') this.close(); else s.querySelector<HTMLElement>('.pt-window')!.focus();
    }, true);
    s.querySelector('.pt-x')!.addEventListener('click', () => this.close());
    for (const b of s.querySelectorAll<HTMLButtonElement>('.pt-tab')) b.addEventListener('click', () => this.showTab(b.dataset.tab as Tab));
    const does: Record<string, () => unknown> = {
      install: () => this.install(), from: () => this.pane('from'), back: () => this.pane('detail'), stop: () => this.ask('stop', {}).catch(() => undefined),
      edit: () => this.toggleEdit(), check: () => this.check(), preview: () => this.draw(), save: () => this.save(), compare: () => this.compare(),
      take: () => this.part('take').click(), rename: () => this.rename(), share: () => this.share(),
      delete: () => this.sure('delete', () => this.remove()), remove: () => this.sure('remove', () => this.uninstall()),
    };
    for (const [name, run] of Object.entries(does)) this.doing(name).addEventListener('click', () => void run());
    this.part('find').addEventListener('input', () => this.filter());
    this.part('shelf').addEventListener('change', () => this.filter());
    this.part('take').addEventListener('change', () => void this.take());
    this.part('savename').addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); void this.save(); } });
    this.part('text').addEventListener('change', () => this.maker.show(this.part<HTMLTextAreaElement>('text').value, this.saved));
    this.part('list').addEventListener('keydown', (e) => this.listKey(e));
    this.part('text').addEventListener('keydown', (e) => {
      if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') { e.preventDefault(); void this.draw(); }
    });
    this.part<HTMLSelectElement>('kind').addEventListener('change', () => this.kindAbout());
    s.querySelector<HTMLFormElement>('.pt-from')!.addEventListener('submit', (e) => { e.preventDefault(); void this.remake(); });
  }

  private keepFocus(e: KeyboardEvent): void {
    const all = [...this.scrim.querySelectorAll<HTMLElement>('button, input, select, textarea, [tabindex="0"]')].filter((n) => n.offsetParent !== null && !(n as HTMLButtonElement).disabled);
    const first = all[0], last = all[all.length - 1];
    if (!first || !last) return;
    if (e.shiftKey && (document.activeElement === first || document.activeElement?.classList.contains('pt-window'))) { e.preventDefault(); last.focus(); }
    else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus(); }
  }

  private async ask<T>(path: string, body?: unknown): Promise<T> {
    const response = await this.host.request(`/api/patina/${path}`, body === undefined ? undefined
      : body instanceof Blob ? { method: 'POST', body } : { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) });
    const answer = await response.json().catch(() => ({})) as T & { detail?: unknown; error?: { message?: unknown }; diagnostics?: Said[] };
    if (response.ok) return answer;
    const hint = answer.diagnostics?.find((d) => d.severity === 'error')?.hint;
    const why = [answer.detail, answer.error?.message].find((x) => typeof x === 'string') ?? `FormMaterials: ${response.status}`;
    throw new Error(`${why}${hint ? `\n${hint}` : ''}`);
  }

  private async blob(path: string): Promise<string> {
    const response = await this.host.request(`/api/patina/${path}`);
    if (!response.ok) throw new Error(String(response.status));
    return URL.createObjectURL(await response.blob());
  }

  private view(view: View): void {
    for (const node of this.scrim.querySelectorAll<HTMLElement>('[data-view]')) hide(node, node.dataset.view !== view);
    off(this.doing('remove'), view !== 'ready');
  }

  private pane(name: 'detail' | 'from'): void {
    for (const node of this.scrim.querySelectorAll<HTMLElement>('[data-pane]')) hide(node, node.dataset.pane !== name);
    this.enable();
    if (name === 'from') this.part('file').focus();
  }

  private async refresh(): Promise<void> {
    const now = await this.ask<Status>('status');
    this.status = now;
    text(this.part('credit'), `Uses Patina ${now.version} by Kim2091, Apache License 2.0: ${now.homepage.replace('https://', '')}`);
    text(this.part('size'), `The download is about ${now.download_mb} MB, and every Form app shares it. It uses Patina by Kim2091, under the Apache License 2.0.`);
    if (!now.supported) { text(this.part('reason'), now.reason); this.view('none'); return; }
    if (!now.installed) { this.view('get'); this.progress(now.job); return; }
    const pixels = this.part<HTMLSelectElement>('pixels');
    if (!pixels.options.length) { for (const n of now.sizes) pixels.add(new Option(`${n} x ${n}`, String(n))); pixels.value = '2048'; }
    await this.load();
    this.view('ready');
  }

  private progress(job: Job): void {
    const running = job.state === 'running';
    const bar = this.scrim.querySelector<HTMLElement>('.pt-bar')!;
    const share = ['tools', 'source'].includes(job.stage) ? job.fraction : 0;
    bar.classList.toggle('is-on', running);
    bar.classList.toggle('is-open', running && !share);
    bar.style.setProperty('--pt-done', String(share));
    if (share) bar.setAttribute('aria-valuenow', String(Math.round(share * 100))); else bar.removeAttribute('aria-valuenow');
    text(this.part('stage'), running ? STAGES[job.stage] ?? 'Downloading' : job.state === 'failed' ? job.message : '');
    this.part('stage').classList.toggle('is-wrong', job.state === 'failed');
    this.doing('install').disabled = running;
    window.clearTimeout(this.poll);
    if (running && this.isOpen) this.poll = window.setTimeout(() => void this.refresh().catch((error) => this.wrong(error)), 700);
  }

  private async install(): Promise<void> {
    try { this.progress(await this.ask<Job>('install', {})); } catch (error) { this.progress({ state: 'failed', stage: '', fraction: 0, message: this.words(error) }); }
  }

  private async uninstall(): Promise<void> {
    try {
      await this.ask('remove', {});
      this.chosen = null;
      this.items = [];
      this.list();
      await this.refresh();
    } catch (error) { this.wrong(error); }
  }

  private async load(): Promise<void> {
    const found = await this.ask<{ recipes: Recipe[]; kinds: Kind[]; shapes: Kind[] }>('recipes');
    this.items = [
      ...found.recipes.map((r) => ({ tab: 'materials' as const, id: r.id, name: r.name, about: r.about, yours: r.yours, picture: r.picture, original: !!r.original, changed: r.changed, shelf: r.yours ? YOURS : r.shelf ?? '' })),
      ...found.shapes.map((x) => ({ tab: 'shapes' as const, id: x.id, name: x.name, about: x.about, yours: false, picture: false, original: false, changed: 0, shelf: '' })),
    ];
    const shelf = this.part<HTMLSelectElement>('shelf');
    if (!shelf.options.length) {
      shelf.add(new Option(this.host.t('Every material'), ''));
      shelf.add(new Option(this.host.t('My presets'), YOURS));
      const many = new Map<string, number>();
      for (const i of this.items) if (i.shelf && i.shelf !== YOURS) many.set(i.shelf, (many.get(i.shelf) ?? 0) + 1);
      for (const [s, n] of many) shelf.add(new Option(`${s} (${n})`, s));
    }
    this.kinds = found.kinds;
    const kind = this.part<HTMLSelectElement>('kind');
    if (!kind.options.length) for (const k of this.kinds) kind.add(new Option(k.name, k.id));
    this.kindAbout();
    this.list();
    this.pickFirst();
  }

  private list(): void {
    const list = this.part('list');
    let at: Element | null = list.firstElementChild;
    const kept = new Set<string>();
    for (const item of this.items) {
      const key = `${item.tab}:${item.id}`;
      kept.add(key);
      let row = this.rows.get(key);
      if (!row) {
        row = document.createElement('button');
        row.type = 'button';
        row.className = 'pt-item';
        row.tabIndex = -1;
        row.setAttribute('role', 'option');
        row.dataset.key = key;
        row.innerHTML = `<span class="pt-thumb">${svg(item.tab === 'shapes' ? 'shape' : 'brick')}<img alt="" hidden></span><span class="pt-label"></span><span class="pt-tag"></span>`;
        row.addEventListener('click', () => this.choose(item.tab, item.id));
        this.rows.set(key, row);
      }
      text(row.querySelector('.pt-label')!, item.name);
      text(row.querySelector('.pt-tag')!, item.yours ? this.host.t('Yours') : '');
      if (item.picture && row.dataset.changed !== String(item.changed)) { row.dataset.changed = String(item.changed); this.seen.observe(row); }
      if (row !== at) list.insertBefore(row, at); else at = at.nextElementSibling;
    }
    for (const [key, row] of this.rows) if (!kept.has(key)) { row.remove(); this.rows.delete(key); }
    this.filter();
  }

  private filter(): void {
    const words = this.part<HTMLInputElement>('find').value.toLowerCase().split(/\s+/).filter(Boolean);
    const shelf = this.tab === 'materials' ? this.part<HTMLSelectElement>('shelf').value : '';
    let some = false;
    for (const item of this.items) {
      const hay = `${item.name} ${item.about} ${item.shelf}`.toLowerCase();
      const away = item.tab !== this.tab || (!!shelf && item.shelf !== shelf) || !words.every((w) => hay.includes(w));
      hide(this.rows.get(`${item.tab}:${item.id}`)!, away);
      some ||= !away;
    }
    text(this.part('none'), words.length || shelf !== YOURS ? 'Nothing here has that name.' : 'You have no presets of your own yet. Change any material and press Save as my preset.');
    hide(this.part('none'), some);
  }

  private async thumb(row: HTMLButtonElement): Promise<void> {
    const [, id] = /^materials:(.*)$/.exec(row.dataset.key ?? '') ?? [];
    if (!id) return;
    try {
      const url = await this.blob(`picture?id=${encodeURIComponent(id)}`);
      const old = this.pictures.get(id);
      this.pictures.set(id, url);
      const img = row.querySelector('img')!;
      img.src = url;
      await img.decode();
      img.classList.toggle('is-strip', id.startsWith('patina/'));
      img.classList.toggle('is-ball', id.startsWith('form/'));
      img.classList.toggle('is-sheet', img.naturalWidth === SHEET.wide);
      hide(img, false);
      if (old) URL.revokeObjectURL(old);
    } catch { return; }
  }

  private showTab(tab: Tab): void {
    this.tab = tab;
    for (const b of this.scrim.querySelectorAll<HTMLElement>('.pt-tab')) b.setAttribute('aria-selected', String(b.dataset.tab === tab));
    hide(this.part('start'), tab !== 'materials');
    hide(this.part('shelf'), tab !== 'materials');
    const find = this.part<HTMLInputElement>('find');
    find.placeholder = this.host.t(tab === 'shapes' ? 'Search shapes' : 'Search materials');
    find.setAttribute('aria-label', find.placeholder);
    hide(this.part('sizeline'), tab !== 'materials');
    hide(this.part('numbers'), tab !== 'materials');
    hide(this.part('wearline'), tab !== 'shapes');
    hide(this.part('tools'), tab !== 'materials');
    for (const b of this.part('actions').querySelectorAll<HTMLElement>('button')) hide(b, b.dataset.tab !== tab);
    this.pane('detail');
    this.filter();
    if (this.chosen?.tab !== tab) { this.chosen = null; this.pickFirst(); }
  }

  private pickFirst(): void {
    const still = this.chosen && this.items.find((i) => i.tab === this.chosen!.tab && i.id === this.chosen!.id);
    const next = still ?? this.items.find((i) => i.tab === this.tab);
    if (next && next !== still) this.choose(next.tab, next.id); else if (still) this.chosen = still;
    this.enable();
  }

  private listKey(e: KeyboardEvent): void {
    const step = { ArrowDown: 1, ArrowUp: -1 }[e.key];
    if (!step) return;
    e.preventDefault();
    const open = this.items.filter((i) => !this.rows.get(`${i.tab}:${i.id}`)!.hidden);
    const at = open.findIndex((i) => i === this.chosen);
    const next = open[Math.max(0, Math.min(open.length - 1, at + step))];
    if (next) { this.choose(next.tab, next.id); this.rows.get(`${next.tab}:${next.id}`)!.scrollIntoView({ block: 'nearest' }); }
  }

  private choose(tab: Tab, id: string): void {
    const item = this.items.find((i) => i.tab === tab && i.id === id);
    if (!item) return;
    this.chosen = item;
    this.saved = '';
    for (const [key, row] of this.rows) row.setAttribute('aria-selected', String(key === `${tab}:${id}`));
    text(this.part('name'), item.name);
    text(this.part('about'), item.about);
    this.say('');
    window.clearTimeout(this.live);
    this.again = false;
    this.part<HTMLTextAreaElement>('text').value = '';
    this.part<HTMLInputElement>('savename').value = item.yours ? item.name : this.freeName(item.name);
    text(this.doing('save'), item.yours ? 'Save' : 'Save as my preset');
    hide(this.part('edit'), true);
    this.doing('edit').setAttribute('aria-expanded', 'false');
    hide(this.doing('compare'), !item.original);
    for (const name of ['delete', 'rename', 'share']) hide(this.doing(name), !item.yours);
    if (tab === 'shapes') hide(this.part('make'), true);
    this.pane('detail');
    void this.showOwn(item);
    if (tab === 'materials') void this.readText(item);
  }

  private freeName(name: string): string {
    const taken = new Set(this.items.filter((i) => i.yours).map((i) => i.name.toLowerCase()));
    let n = 2;
    while (taken.has(`${name} ${n}`.toLowerCase())) n++;
    return `${name} ${n}`;
  }

  private async readText(item: Item): Promise<void> {
    try {
      const recipe = await this.ask<Recipe>(`recipe?id=${encodeURIComponent(item.id)}`);
      if (this.chosen !== item) return;
      this.saved = recipe.text ?? '';
      this.part<HTMLTextAreaElement>('text').value = this.saved;
      this.maker.show(this.saved);
    } catch (error) { if (this.chosen === item) this.wrong(error); }
  }

  /** A control of the maker was let go: its recipe goes into the text, and the picture follows. */
  private tuned(): void {
    if (!this.saved) return;
    this.part<HTMLTextAreaElement>('text').value = this.maker.recipe;
    window.clearTimeout(this.live);
    this.live = window.setTimeout(() => { if (this.busy) this.again = true; else void this.draw(); }, 250);
  }

  private async showOwn(item: Item): Promise<void> {
    if (item.tab === 'shapes') { this.blank('Built when you use it. That can take a minute or more.'); return; }
    if (!item.picture) { this.blank(''); if (!this.busy) await this.draw(); return; }
    const mine = ++this.shown;
    try {
      const url = this.pictures.get(item.id) ?? await this.blob(`picture?id=${encodeURIComponent(item.id)}`);
      this.pictures.set(item.id, url);
      await this.show(url, mine);
    } catch { if (mine === this.shown) this.blank(''); }
  }

  private async show(url: string, mine = ++this.shown): Promise<void> {
    const probe = new Image();
    probe.src = url;
    await probe.decode();
    if (mine !== this.shown) return;
    const img = this.part<HTMLImageElement>('picture');
    img.src = url;
    img.style.height = probe.naturalWidth === SHEET.wide ? `${(100 * probe.naturalHeight) / SHEET.tall}%` : '';
    hide(img, false);
    text(this.part('blank'), '');
  }

  private blank(words: string): void {
    this.shown++;
    hide(this.part('picture'), true);
    text(this.part('blank'), words);
  }

  private toggleEdit(): void {
    const box = this.part('edit');
    const open = box.hidden;
    if (open && !this.saved) return;
    hide(box, !open);
    this.doing('edit').setAttribute('aria-expanded', String(open));
    if (open) this.part('text').focus();
  }

  private words(error: unknown): string { return error instanceof Error ? error.message : String(error); }
  private wrong(error: unknown): void { this.say(this.words(error), true); if (this.status && !this.status.installed) this.host.toast(this.words(error), 'error'); }
  private say(words: string, wrong = false): void {
    text(this.part('said'), words);
    this.part('said').classList.toggle('is-wrong', wrong);
  }

  /** The recipe the buttons work with: the chosen one, or its text when the person changed it. */
  private draft(): { id: string; text?: string } {
    const value = this.part<HTMLTextAreaElement>('text').value;
    return { id: this.chosen!.id, ...(this.saved && value !== this.saved ? { text: value } : {}) };
  }

  private enable(): void {
    const work = this.busy > 0;
    for (const b of this.scrim.querySelectorAll<HTMLButtonElement>('.pt-body button:not(.pt-item):not(.pt-stop), .pt-credit button')) {
      const action = b.dataset.action ? [...this.host.materials, ...this.host.shapes].find((a) => a.id === b.dataset.action) : undefined;
      const why = action?.blocked?.() ?? '';
      const from = !this.scrim.querySelector<HTMLElement>('[data-pane="from"]')!.hidden && !!action;
      b.disabled = work || from || !!why || (!!action && !this.chosen);
      if (action && b.title !== why) b.title = why;
    }
    off(this.doing('stop'), !work);
  }

  private async working<T>(run: () => Promise<T>): Promise<T | undefined> {
    if (this.busy) return undefined;
    this.busy = performance.now();
    this.say('');
    this.enable();
    const tick = (): void => text(this.part('busy'), `FormMaterials is working: ${Math.round((performance.now() - this.busy) / 1000)} s`);
    const first = window.setTimeout(() => { tick(); this.busyTimer = window.setInterval(tick, 1000); }, 300);
    try { return await run(); } catch (error) { this.wrong(error); return undefined; } finally {
      window.clearTimeout(first);
      window.clearInterval(this.busyTimer);
      this.busy = 0;
      text(this.part('busy'), '');
      this.enable();
    }
  }

  private async check(): Promise<void> {
    await this.working(async () => {
      const answer = await this.ask<{ ok: boolean; diagnostics: Said[] }>('check', this.draft());
      const lines = answer.diagnostics.map((d) => `${d.line ? `Line ${d.line}: ` : ''}${d.message}${d.hint ? ` (${d.hint})` : ''}`);
      this.say(lines.length ? lines.join('\n') : 'The recipe is right.', !answer.ok);
    });
  }

  private async draw(): Promise<void> {
    const item = this.chosen;
    if (!item) return;
    await this.working(async () => {
      const made = await this.ask<Picture>('preview', this.draft());
      if (this.chosen === item) await this.show(await this.blob(`made/${made.key}/${made.file}`));
    });
    if (!this.again) return;
    this.again = false;
    await this.draw();
  }

  private async compare(): Promise<void> {
    await this.working(async () => {
      const made = await this.ask<Picture>('compare', { id: this.chosen!.id });
      await this.show(await this.blob(`made/${made.key}/${made.file}`));
    });
  }

  private async save(): Promise<void> {
    const field = this.part<HTMLInputElement>('savename');
    if (!field.value.trim() || !this.saved) { field.focus(); return; }
    window.clearTimeout(this.live);
    await this.keep(() => this.ask<Recipe>('save', { id: this.chosen!.id, name: field.value, text: this.part<HTMLTextAreaElement>('text').value }), 'Saved among your presets.');
  }

  /** Runs something that makes a preset of the person's own, shows it on their shelf and gives it its picture. */
  private async keep(make: () => Promise<Recipe>, said: string): Promise<void> {
    const made = await this.working(async () => {
      const recipe = await make();
      await this.load();
      return recipe;
    });
    if (!made) return;
    if (this.part<HTMLSelectElement>('shelf').value) this.toShelf(YOURS);
    this.choose('materials', made.id);
    this.rows.get(`materials:${made.id}`)?.scrollIntoView({ block: 'nearest' });
    if (!this.chosen?.picture) {
      await this.draw();
      await this.load().catch((error) => this.wrong(error));
    }
    if (!this.part('said').textContent) this.say(said);
  }

  private async rename(): Promise<void> {
    const name = this.part<HTMLInputElement>('savename').value.trim(), id = this.chosen?.id;
    if (!name || !id || name === this.chosen?.name) { this.part('savename').focus(); return; }
    await this.keep(() => this.ask<Recipe>('rename', { id, name }), 'Saved among your presets.');
  }

  private async share(): Promise<void> {
    const item = this.chosen;
    if (!item) return;
    await this.working(async () => {
      const held = await this.ask<{ name: string }>(`share?id=${encodeURIComponent(item.id)}`);
      const link = document.createElement('a');
      link.href = URL.createObjectURL(new Blob([JSON.stringify(held, null, 1)], { type: 'application/json' }));
      link.download = `${item.id.replace('yours/', '')}.formpreset`;
      this.scrim.append(link);
      link.click();
      link.remove();
      window.setTimeout(() => URL.revokeObjectURL(link.href), 60000);
      this.say('The preset is saved as a file. Any Form app with FormMaterials can add it.');
    });
  }

  private async take(): Promise<void> {
    const field = this.part<HTMLInputElement>('take');
    const file = field.files?.[0];
    if (!file) return;
    const data = await file.text();
    field.value = '';
    await this.keep(() => this.ask<Recipe>('take', { data, name: file.name.replace(/\.[^.]+$/, '').replace(/[-_]+/g, ' ') }), 'Added to your presets.');
  }

  private async remove(): Promise<void> {
    const id = this.chosen?.id;
    if (!id) return;
    await this.working(async () => { await this.ask('delete', { id }); this.chosen = null; await this.load(); });
  }

  private sure(name: 'delete' | 'remove', run: () => Promise<void>): void {
    const b = this.doing(name);
    if (b.classList.contains('is-asking')) {
      window.clearTimeout(this.confirming);
      b.classList.remove('is-asking');
      text(b, name === 'delete' ? 'Delete' : 'Remove FormMaterials');
      void run();
      return;
    }
    b.classList.add('is-asking');
    text(b, 'Press again to confirm');
    this.confirming = window.setTimeout(() => { b.classList.remove('is-asking'); text(b, name === 'delete' ? 'Delete' : 'Remove FormMaterials'); }, 4000);
  }

  private kindAbout(): void {
    text(this.part('kindabout'), this.kinds.find((k) => k.id === this.part<HTMLSelectElement>('kind').value)?.about ?? '');
  }

  private async remake(): Promise<void> {
    const file = this.part<HTMLInputElement>('file').files?.[0];
    const name = this.part<HTMLInputElement>('fromname').value.trim();
    if (!file || !name) return;
    const kind = this.part<HTMLSelectElement>('kind').value;
    const made = await this.working(async () => {
      const recipe = await this.ask<Recipe>(`remake?kind=${encodeURIComponent(kind)}&name=${encodeURIComponent(name)}`, file);
      await this.load();
      return recipe;
    });
    if (!made) { this.pane('detail'); return; }
    this.scrim.querySelector<HTMLFormElement>('.pt-from')!.reset();
    this.choose('materials', made.id);
  }

  private numbers(): Record<string, number> {
    const out: Record<string, number> = {};
    for (const n of this.host.numbers ?? []) {
      const value = this.scrim.querySelector<HTMLInputElement>(`[data-number="${n.id}"]`)!.valueAsNumber;
      if (Number.isFinite(value)) out[n.id] = Math.min(n.max, Math.max(n.min, value));
    }
    return out;
  }

  private async useMaterial(action: PatinaAction<PatinaMaps>): Promise<void> {
    await this.working(async () => {
      const no = await action.before?.();
      if (no) throw new Error(no);
      const made = await this.ask<PatinaMaps>('render', { ...this.draft(), size: Number(this.part<HTMLSelectElement>('pixels').value) });
      const done = await action.run(made, this.numbers());
      this.say(done);
      this.host.toast(done, 'info');
    });
  }

  private async useShape(action: PatinaAction<PatinaShape>): Promise<void> {
    await this.working(async () => {
      const no = await action.before?.();
      if (no) throw new Error(no);
      const made = await this.ask<PatinaShape>('shape', { id: this.chosen!.id, wear: Number(this.part<HTMLInputElement>('wear').value) });
      const done = await action.run(made, {});
      this.say(done);
      this.host.toast(done, 'info');
    });
  }
}
