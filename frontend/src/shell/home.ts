import '../styles/home.css';
import type { ModuleContext } from './app-shell';
import { brandMark } from './brand';
import { Dialog } from './dialog';
import { el, escapeHtml, inTauri, patchList, pendingClass, setChecked, setClass, setDisabled, setHidden, setText, swapMedia, type Disposer } from './dom';
import { settleUnsaved } from './unsaved';
import { icon } from './icons';
import { callCommand, getCommand, registerCommands, registerSettingsPage, runCommand } from './registry';
import { toast } from './toast';
import { windowKeyReady } from './window-key';
import { t } from '../i18n';
import { barFloor, fitCap, fitMore, FIT_PILL, viewHeight, viewWidth, watchFit } from '../ui/menu-fit';
import { rootZoom } from './ui-scale';
import { library, projectPath, registerLibraryCommands, type ProjectSummary, type TemplateSummary, type TrashedProject } from './project-library';

type HomePage = 'start' | 'recent' | 'templates' | 'trash';

interface ShotTemplate { id: string; name: string; category: string; description: string; tags: string[]; service: string[]; art: string; demo?: string }

const NAV_KEY = 'formshot.homeNav';
const NAV_HIDDEN_KEY = 'formshot.homeNavHidden';
const NAV_WIDTH = 232;
const PREF_LAUNCH = 'homeAtLaunch';
const PREF_CLOSE = 'homeOnLastClose';
const MODEL_EXTS = ['glb', 'gltf', 'obj', 'stl', 'ply', '3mf', 'fbx', 'usd', 'usda', 'usdc', 'usdz', '3dm', 'ifc', 'abc'];
const PROJECT_EXT = 'fshot';
const RECENT_ON_START = 6;

const svgIcon = (body: string, size: number): string => `<span class="fsh-icon" style="width:${size}px;height:${size}px" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">${body}</svg></span>`;
const cloudOff = (size: number): string => svgIcon('<path d="M7.5 18.5h9.8a3.7 3.7 0 0 0 1.6-7M15.3 7.2A5.5 5.5 0 0 0 6.6 10 4.3 4.3 0 0 0 5 17.8"/><path d="m3.5 3.5 17 17"/>', size);
const pinIcon = (size: number): string => svgIcon('<path d="M9 4.5h6M10 4.5v5.2L7 13.5h10l-3-3.8V4.5M12 13.5v6"/>', size);

const art = (kind: string, body: string): string => `<svg class="fsh-home-art is-${kind}" viewBox="0 0 160 90" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${body}</svg>`;

const TEMPLATES: ShotTemplate[] = [
  {
    id: 'empty-studio', name: 'Empty studio', category: 'Studio', tags: ['studio', 'blank', 'empty', 'sweep'], service: ['empty-studio', 'empty'],
    description: 'A seamless studio with soft light and nothing in it yet.',
    art: art('empty', '<rect class="wall" width="160" height="90"/><ellipse class="glow" cx="80" cy="34" rx="64" ry="30"/><path class="floor" d="M0 62Q80 54 160 62V90H0z"/><path class="edge" d="M0 62Q80 54 160 62"/>'),
  },
  {
    id: 'product-white', name: 'Product on white', category: 'Studio', tags: ['white', 'packshot', 'shadow', 'catalogue'], service: ['product-white', 'studio-light'],
    description: 'A bright white sweep with a shadow-catching floor, for clean packshots.',
    art: art('white', '<rect class="wall" width="160" height="90"/><path class="floor" d="M0 62Q80 56 160 62V90H0z"/><ellipse class="shadow" cx="80" cy="71" rx="24" ry="3.4"/><rect class="subject" x="68" y="38" width="24" height="33" rx="5"/><rect class="subject is-cap" x="74" y="31" width="12" height="8" rx="2"/><path class="shine" d="M72 44v20"/>'),
  },
  {
    id: 'dark-studio', name: 'Dark studio', category: 'Studio', tags: ['dark', 'rim light', 'hero', 'reflections'], service: ['studio-dark', 'dark-studio'],
    description: 'A dark stage with a key light and two rim lights that pick out edges.',
    art: art('dark', '<rect class="wall" width="160" height="90"/><path class="floor" d="M0 64Q80 58 160 64V90H0z"/><ellipse class="pool" cx="80" cy="70" rx="40" ry="6"/><circle class="subject" cx="80" cy="50" r="17"/><path class="rim" d="M64.5 43a17 17 0 0 1 11-9.3M95.5 43a17 17 0 0 0-11-9.3"/><path class="beam" d="M18 6 60 44M142 6 100 44"/>'),
  },
  {
    id: 'turntable', name: 'Turntable', category: 'Animation', tags: ['turntable', 'orbit', '360', 'animation', 'spin'], service: ['turntable'],
    description: 'A round plinth with a camera that orbits once, ready for a 360 render.',
    art: art('turntable', '<rect class="wall" width="160" height="90"/><path class="floor" d="M0 64Q80 58 160 64V90H0z"/><path class="plinth" d="M48 66v6a32 7 0 0 0 64 0v-6"/><ellipse class="plinth-top" cx="80" cy="66" rx="32" ry="7"/><path class="subject" d="M80 34 94 42v16L80 66 66 58V42z"/><path class="facet" d="M66 42l14 8 14-8M80 50v16"/><path class="orbit" d="M26 52a54 15 0 0 0 108 0"/><path class="orbit-head" d="m129 47 5 5-6 3"/>'),
  },
  {
    id: 'demo-headphones', name: 'Headphones', category: 'Demo', tags: ['headphones', 'audio', 'metal', 'leather', 'variants', 'floating'], service: ['demo:headphones'], demo: 'headphones', art: '',
    description: 'Over-ear headphones floating in the studio, with a black and a silver finish.',
  },
  {
    id: 'demo-helmet', name: 'Racing helmet', category: 'Demo', tags: ['helmet', 'motorcycle', 'goggles', 'chrome', 'leather', 'floating'], service: ['demo:helmet'], demo: 'helmet', art: '',
    description: 'An open-face helmet with aviator goggles and leather chin straps.',
  },
  {
    id: 'demo-chess', name: 'Chess set', category: 'Demo', tags: ['chess', 'glass', 'transmission', 'textured', 'board game'], service: ['demo:chess'], demo: 'chess', art: '',
    description: 'A carved chess set on its board, the pawns topped with glass.',
  },
  {
    id: 'demo-shoe', name: 'Running shoe', category: 'Demo', tags: ['shoe', 'sneaker', 'fabric', 'variants', 'colourway'], service: ['demo:shoe'], demo: 'shoe', art: '',
    description: 'A running shoe with three colourways to switch between.',
  },
  {
    id: 'demo-toycar', name: 'Toy car', category: 'Demo', tags: ['car', 'toy', 'clearcoat', 'chrome', 'glass'], service: ['demo:toycar'], demo: 'toycar', art: '',
    description: 'A toy car in clear-coated paint with chrome trim and glass windows.',
  },
];
const DEFAULT_TEMPLATE = 'empty-studio';
const GALLERY = TEMPLATES.filter((x) => !!x.demo);
const CATEGORIES = ['All', ...Array.from(new Set(GALLERY.map((x) => x.category)))];

function pref(key: string): boolean {
  return getCommand('settings.get')?.run({ key }) !== false;
}
function setPref(key: string, on: boolean): void {
  void callCommand('settings.set', { key, value: on }).catch(() => undefined);
}

const why = (e: unknown): string => (e instanceof Error ? e.message : String(e));
const extOf = (name: string): string => (/\.([a-z0-9]+)$/i.exec(name)?.[1] ?? '').toLowerCase();
const baseName = (name: string): string => name.replace(/\.[^.]+$/, '').trim() || name;

function ago(iso?: string): string {
  if (!iso) return '';
  const when = Date.parse(iso);
  if (!Number.isFinite(when)) return '';
  const s = (Date.now() - when) / 1000;
  if (s < 60) return t('just now');
  if (s < 3600) return t('{n} min ago', { n: Math.round(s / 60) });
  if (s < 86400) return t('{n} h ago', { n: Math.round(s / 3600) });
  return new Date(when).toLocaleDateString([], { month: 'short', day: 'numeric' });
}

const partCount = (n: number | null): string => (n === null ? '' : n === 1 ? t('1 part') : t('{n} parts', { n }));

interface DocState { hasDocument: boolean; title: string; dirty: boolean }

class Home {
  readonly root: HTMLElement;
  private view: HomePage = 'start';
  private category = 'All';
  private tplQuery = '';
  private projectQuery = '';
  private service: TemplateSummary[] = [];
  private projects: ProjectSummary[] = [];
  private folder = '';
  private trashed: TrashedProject[] = [];
  private pinned: string[] = [];
  private hiddenRecent: string[] = [];
  private readonly selected = new Set<string>();
  private anchor = '';
  private loaded = false;
  private reachable = true;
  private loads = 0;
  private busy = false;
  private forced = false;
  private hadDocument = false;
  private doc: DocState = { hasDocument: false, title: '', dirty: false };
  private onConfirm: (() => void) | null = null;
  private readonly menuRun = new Map<string, () => void>();
  private readonly tplGrid: HTMLElement;
  private readonly tplGridFull: HTMLElement;
  private readonly recentGrid: HTMLElement;
  private readonly recentGridFull: HTMLElement;
  private readonly trashList: HTMLElement;
  private readonly confirmBar: HTMLElement;
  private readonly back: HTMLElement;
  private readonly menu: HTMLElement;
  private readonly menuList: HTMLElement;
  private readonly picker: HTMLInputElement;

  constructor(private readonly ctx: ModuleContext) {
    const nav = (v: HomePage, ic: string, label: string, count = ''): string => `<button class="fsh-home-nav-item${v === 'start' ? ' is-active' : ''}" type="button" data-v="${v}">${ic}<span>${label}</span>${count ? `<span class="fsh-home-badge ${count}" data-no-i18n>0</span>` : ''}</button>`;
    const formats = MODEL_EXTS.map((f) => `<span class="fsh-home-format">${f.toUpperCase()}</span>`).join('');
    const search = (cls: string, label: string): string => `<label class="fsh-home-search">${icon('search', 14)}<input type="search" class="${cls}" placeholder="${label}" aria-label="${label}" spellcheck="false"></label>`;
    const skeleton = '<button class="fsh-home-card is-skeleton" type="button" tabindex="-1" data-key="__skeleton" aria-hidden="true"><span class="fsh-home-card-preview"></span><span class="fsh-home-card-body"><span class="fsh-home-card-name">&nbsp;</span><span class="fsh-home-card-meta">&nbsp;</span></span></button>';
    this.root = el(`<section class="fsh-home" aria-label="Home" tabindex="-1">
<div class="fsh-home-drag" data-tauri-drag-region></div>
<nav class="fsh-home-nav" aria-label="Home">
<div class="fsh-home-brand" translate="no">${brandMark(26)}<span class="fsh-home-brand-text"><b>FormShot</b><span>by nodemode.ai</span></span></div>
${nav('start', icon('home', 16), 'Start')}${nav('recent', icon('layers', 16), 'Recent projects', 'fsh-home-project-count')}${nav('templates', icon('grid', 16), 'Templates', 'fsh-home-tpl-count')}${nav('trash', icon('trash', 16), 'Trash', 'fsh-home-trash-count')}
<div class="fsh-home-open" hidden><div class="fsh-home-nav-sep"></div><div class="fsh-home-nav-title">Open project</div><button class="fsh-home-nav-item" type="button" data-a="back">${icon('scene', 16)}<span class="fsh-home-open-name" data-no-i18n></span></button></div>
<div class="fsh-home-nav-sep"></div>
<div class="fsh-home-nav-title">Agents</div>
<button class="fsh-home-nav-item fsh-home-nav-agents" type="button" data-a="agents">${icon('agent', 16)}<span translate="no">Claude Code, Codex, Cursor, Antigravity, Grok Build</span></button>
<div class="fsh-home-nav-foot">
<button class="fsh-home-nav-item fsh-home-back" type="button" data-a="back" hidden>${icon('chevronLeft', 16)}<span>Back to Workspace</span></button>
<button class="fsh-home-nav-item" type="button" data-a="local" title="Your projects stay on this computer">${cloudOff(16)}<span>Local only</span></button>
<button class="fsh-home-nav-item" type="button" data-a="prefs" data-prefs-open aria-haspopup="dialog" aria-expanded="false">${icon('settings', 16)}<span>Preferences</span></button>
</div></nav>
<div class="fsh-home-resizer" role="separator" aria-orientation="vertical" aria-label="Resize the side panel" tabindex="0" aria-valuemin="180" aria-valuemax="420" aria-valuenow="232"></div>
<button class="fsh-home-nav-hide" type="button" title="Hide the side panel" aria-label="Hide the side panel">${icon('chevronLeft', 14)}</button>
<button class="fsh-home-nav-show" type="button" title="Show the side panel" aria-label="Show the side panel">${icon('chevronRight', 14)}</button>
<div class="fsh-home-main">
<div class="fsh-home-narrow"><button class="fsh-home-nav-item is-active" type="button" data-v="start">${icon('home', 16)}<span>Start</span></button><button class="fsh-home-nav-item" type="button" data-v="recent">${icon('layers', 16)}<span>Recent</span></button><button class="fsh-home-nav-item" type="button" data-v="templates">${icon('grid', 16)}<span>Templates</span></button><button class="fsh-home-nav-item" type="button" data-v="trash">${icon('trash', 16)}<span>Trash</span></button></div>
<div class="fsh-home-confirm" role="alertdialog" aria-live="assertive" hidden><span class="fsh-home-confirm-text" data-no-i18n></span><button class="fsh-btn is-sm" type="button" data-a="confirm-no">Cancel</button><button class="fsh-btn is-sm is-danger" type="button" data-a="confirm-yes" data-no-i18n></button></div>
<div data-page="start">
<div class="fsh-home-head"><div><h1 class="fsh-home-title" data-no-i18n></h1><p class="fsh-home-sub">Render your product in a studio, or start from a template.</p></div><div class="fsh-home-head-actions"><button class="fsh-btn" type="button" data-a="open">${icon('folder', 14)}Open project</button><button class="fsh-btn" type="button" data-a="blank">${icon('plus', 14)}New project</button></div></div>
<div class="fsh-home-hero">
<span class="fsh-home-hero-icon">${icon('import', 26)}</span>
<div class="fsh-home-hero-text"><div class="fsh-home-hero-title">Start from your model</div>
<div class="fsh-home-hero-sub">Drop a model anywhere in this window, or choose one. FormShot sets it in a studio with lights, materials and a camera, and your agent can take it from there.</div>
<div class="fsh-home-formats" translate="no">${formats}</div></div>
<div class="fsh-home-hero-actions"><button class="fsh-btn is-primary" type="button" data-a="import">${icon('import', 14)}Import a model</button><button class="fsh-btn" type="button" data-v="templates">${icon('grid', 14)}Start from a template</button><button class="fsh-btn is-ghost" type="button" data-a="agents">${icon('agent', 14)}Use your agent</button></div>
</div>
<section class="fsh-home-section"><div class="fsh-home-section-head"><h2 class="fsh-home-section-title">Recent projects</h2><button class="fsh-btn is-ghost is-sm" type="button" data-v="recent">See all</button></div><div class="fsh-home-grid fsh-home-recent">${skeleton}<button class="fsh-home-card is-empty" type="button" tabindex="-1" hidden><span class="fsh-home-card-preview is-blank">${icon('scene', 28)}</span><span class="fsh-home-card-body"><span class="fsh-home-card-name">No projects yet</span><span class="fsh-home-card-meta fsh-home-empty-meta">Import a model or start from a template</span></span></button></div></section>
<section class="fsh-home-section"><div class="fsh-home-section-head"><h2 class="fsh-home-section-title">Templates</h2><div class="fsh-home-filters fsh-home-cats"></div>${search('fsh-home-tpl-search', 'Search templates')}</div><div class="fsh-home-grid fsh-home-tpl"></div><p class="fsh-note fsh-home-tpl-none" hidden>No templates match.</p></section>
</div>
<div data-page="recent" hidden><div class="fsh-home-head"><div><h1 class="fsh-home-title">Recent projects</h1><p class="fsh-home-sub">Everything in your library, newest first. A project is saved when you choose Save.</p></div><div class="fsh-home-head-actions">${search('fsh-home-project-search', 'Search projects')}</div></div><div class="fsh-home-grid fsh-home-recent-full"></div><p class="fsh-note fsh-home-recent-none" hidden>No projects yet. Import a model or start from a template, then save.</p><p class="fsh-note fsh-home-project-none" hidden>No projects match.</p></div>
<div data-page="trash" hidden><div class="fsh-home-head"><div><h1 class="fsh-home-title">Trash</h1><p class="fsh-home-sub">Deleted projects wait here until you restore them or delete them permanently.</p></div><div class="fsh-home-head-actions"><button class="fsh-btn fsh-home-empty-trash" type="button" data-a="empty-trash" disabled>${icon('trash', 14)}Empty Trash</button></div></div><div class="fsh-home-trash"></div><p class="fsh-note fsh-home-trash-none" hidden>Trash is empty.</p></div>
<div data-page="templates" hidden><div class="fsh-home-head"><div><h1 class="fsh-home-title">Templates</h1><p class="fsh-home-sub">Ready-made projects to start from. Each one opens as a copy in your library.</p></div></div>
<div class="fsh-home-section-head"><div class="fsh-home-filters fsh-home-cats"></div>${search('fsh-home-tpl-search', 'Search templates')}</div><div class="fsh-home-grid fsh-home-tpl-full"></div><p class="fsh-note fsh-home-tpl-none" hidden>No templates match.</p></div>
</div>
<input class="fsh-home-picker" type="file" tabindex="-1" aria-hidden="true" hidden>
</section>`);
    const find = (sel: string): HTMLElement => this.root.querySelector(sel) as HTMLElement;
    this.tplGrid = find('.fsh-home-tpl');
    this.tplGridFull = find('.fsh-home-tpl-full');
    this.recentGrid = find('.fsh-home-recent');
    this.recentGridFull = find('.fsh-home-recent-full');
    this.trashList = find('.fsh-home-trash');
    this.confirmBar = find('.fsh-home-confirm');
    this.back = find('.fsh-home-back');
    this.picker = find('.fsh-home-picker') as HTMLInputElement;
    this.menu = el(`<div class="fsh-home-menu fsh-fit" role="menu" hidden><div class="fsh-home-menu-list fsh-fit-list" role="none"></div>${FIT_PILL}</div>`);
    this.menuList = this.menu.firstElementChild as HTMLElement;
    watchFit(this.menu, this.menuList);
    ctx.slots.overlayRoot.appendChild(this.menu);
    ctx.slots.home.appendChild(this.root);
    this.greet();
    this.sidePanel();
    this.wire();
    this.renderTemplates();
    this.renderCounts();
  }

  get isOpen(): boolean { return !this.ctx.slots.home.hidden; }

  private greet(): void {
    const h = new Date().getHours();
    setText(this.root.querySelector('[data-page="start"] .fsh-home-title'), t(h < 12 ? 'Good morning' : h < 18 ? 'Good afternoon' : 'Good evening'));
  }

  private sidePanel(): void {
    const root = this.root;
    const bar = root.querySelector<HTMLElement>('.fsh-home-resizer');
    if (!bar) return;
    const save = (): void => {
      try {
        localStorage.setItem(NAV_KEY, root.style.getPropertyValue('--fsh-home-nav-w'));
        localStorage.setItem(NAV_HIDDEN_KEY, root.classList.contains('is-nav-hidden') ? '1' : '0');
      } catch { return; }
    };
    const hide = (on: boolean): void => {
      setClass(root, 'is-nav-hidden', on);
      save();
      root.querySelector<HTMLElement>(on ? '.fsh-home-nav-show' : '.fsh-home-nav-hide')?.focus();
    };
    let width = NAV_WIDTH;
    const paint = (w: number): void => {
      width = Math.round(Math.max(180, Math.min(420, w)));
      root.style.setProperty('--fsh-home-nav-w', `${width}px`);
      bar.setAttribute('aria-valuenow', String(width));
    };
    try {
      const w = parseFloat(localStorage.getItem(NAV_KEY) ?? '');
      if (Number.isFinite(w)) paint(w);
      if (localStorage.getItem(NAV_HIDDEN_KEY) === '1') root.classList.add('is-nav-hidden');
    } catch { void 0; }
    bar.addEventListener('dblclick', () => { paint(NAV_WIDTH); save(); });
    bar.addEventListener('keydown', (e) => {
      const step = e.shiftKey ? 32 : 8;
      const to = e.key === 'ArrowRight' ? width + step : e.key === 'ArrowLeft' ? width - step : e.key === 'Home' ? 180 : e.key === 'End' ? 420 : e.key === 'Enter' ? NAV_WIDTH : Number.NaN;
      if (Number.isNaN(to)) return;
      e.preventDefault();
      e.stopPropagation();
      paint(to);
      save();
    });
    root.querySelector('.fsh-home-nav-hide')?.addEventListener('click', () => hide(true));
    root.querySelector('.fsh-home-nav-show')?.addEventListener('click', () => hide(false));
    bar.addEventListener('pointerdown', (e) => {
      if (e.button !== 0) return;
      e.preventDefault();
      const x0 = e.clientX;
      const start = root.querySelector('.fsh-home-nav')?.getBoundingClientRect().width || NAV_WIDTH;
      bar.classList.add('is-dragging');
      const mv = (ev: PointerEvent): void => {
        const raw = start + ev.clientX - x0;
        const collapse = raw < 120;
        if (root.classList.contains('is-nav-hidden') !== collapse) setClass(root, 'is-nav-hidden', collapse);
        if (!collapse) paint(raw);
      };
      const up = (): void => {
        bar.classList.remove('is-dragging');
        window.removeEventListener('pointermove', mv);
        window.removeEventListener('pointerup', up);
        window.removeEventListener('pointercancel', up);
        save();
      };
      window.addEventListener('pointermove', mv);
      window.addEventListener('pointerup', up);
      window.addEventListener('pointercancel', up);
    });
  }

  private wire(): void {
    this.root.addEventListener('click', (e) => {
      const target = e.target as HTMLElement;
      this.closeMenu();
      const v = (target.closest('[data-v]') as HTMLElement | null)?.dataset.v as HomePage | undefined;
      if (v) { this.page(v); return; }
      const a = (target.closest('[data-a]') as HTMLElement | null)?.dataset.a;
      const row = (target.closest('[data-entry]') as HTMLElement | null)?.dataset.entry;
      if (a === 'confirm-yes') { const go = this.onConfirm; this.askClose(); go?.(); return; }
      if (a === 'confirm-no') { this.askClose(); return; }
      if (a === 'empty-trash') { this.ask(t('Permanently delete everything in the Trash ({n})? This cannot be undone.', { n: this.trashed.length }), t('Empty Trash'), () => void this.purge(null)); return; }
      if (a === 'restore' && row) { void this.restore([row]); return; }
      if (a === 'purge' && row) { const x = this.trashed.find((d) => d.entry === row); this.ask(t('Permanently delete "{title}"? This cannot be undone.', { title: x?.title ?? row }), t('Delete permanently'), () => void this.purge(row)); return; }
      const more = target.closest('.fsh-home-card-more') as HTMLElement | null;
      if (more) {
        e.stopPropagation();
        const id = (more.closest('.fsh-home-card') as HTMLElement).dataset.project;
        const r = more.getBoundingClientRect();
        if (id) this.openMenu(id, r.left, r.bottom + 4);
        return;
      }
      const hit = target.closest('.fsh-home-card') as HTMLElement | null;
      if (hit?.dataset.project && (e.ctrlKey || e.metaKey || e.shiftKey)) { this.pickCard(hit, e.shiftKey); return; }
      if (a === 'blank') { void this.create(DEFAULT_TEMPLATE); return; }
      if (a === 'open') { this.pick('open'); return; }
      if (a === 'import') { this.pick('import'); return; }
      if (a === 'prefs') { runCommand('app.settings'); return; }
      if (a === 'agents') { this.leave(true); runCommand('agent.claude'); return; }
      if (a === 'back') { this.leave(); return; }
      if (a === 'local') { toast('Your projects, models and renders stay in your FormShot folder on this computer.'); return; }
      if (hit?.dataset.project) { void this.openProject(hit.dataset.project, hit); return; }
      if (hit?.dataset.template) {
        const tpl = TEMPLATES.find((x) => x.id === hit.dataset.template);
        if (tpl) this.useTemplate(tpl);
        return;
      }
      const chip = target.closest('.fsh-home-chip') as HTMLElement | null;
      if (chip?.dataset.cat) { this.category = chip.dataset.cat; this.renderTemplates(); }
    });
    const mirror = (cls: string, set: (q: string) => void): void => {
      const inputs = Array.from(this.root.querySelectorAll<HTMLInputElement>(`.${cls}`));
      for (const input of inputs) {
        input.addEventListener('input', () => {
          set(input.value.trim().toLowerCase());
          for (const other of inputs) if (other !== input && other.value !== input.value) other.value = input.value;
        });
      }
    };
    mirror('fsh-home-tpl-search', (q) => { this.tplQuery = q; this.renderTemplates(); });
    mirror('fsh-home-project-search', (q) => { this.projectQuery = q; this.renderProjects(); });
    this.root.addEventListener('contextmenu', (e) => {
      const card = (e.target as HTMLElement).closest('.fsh-home-card') as HTMLElement | null;
      if (!card?.dataset.project) return;
      e.preventDefault();
      if (!this.selected.has(card.dataset.project)) { this.clearSelection(); this.setSelected(card.dataset.project, true); }
      this.openMenu(card.dataset.project, e.clientX, e.clientY);
    });
    this.root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') {
        if (!this.confirmBar.hidden) { this.askClose(); e.stopPropagation(); return; }
        if (this.selected.size) { this.clearSelection(); e.stopPropagation(); return; }
        if (this.doc.hasDocument) { this.leave(); e.stopPropagation(); }
        return;
      }
      if (e.key !== 'Delete' && e.key !== 'Backspace') return;
      if ((e.target as HTMLElement).closest('input')) return;
      const card = (e.target as HTMLElement).closest('.fsh-home-card') as HTMLElement | null;
      const id = card?.dataset.project;
      if (!id) return;
      e.preventDefault();
      e.stopPropagation();
      this.requestDelete(this.selected.has(id) ? [...this.selected] : [id]);
    });
    this.menu.addEventListener('contextmenu', (e) => e.preventDefault());
    this.menu.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.stopPropagation(); this.closeMenu(); this.root.focus({ preventScroll: true }); return; }
      if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp' && e.key !== 'Home' && e.key !== 'End') return;
      e.preventDefault();
      const rows = Array.from(this.menu.querySelectorAll<HTMLElement>('.fsh-home-menu-item'));
      if (e.key === 'Home' || e.key === 'End') { rows[e.key === 'Home' ? 0 : rows.length - 1]?.focus(); return; }
      const i = rows.indexOf(document.activeElement as HTMLElement);
      rows[(i + (e.key === 'ArrowDown' ? 1 : rows.length - 1)) % rows.length]?.focus();
    });
    window.addEventListener('resize', () => this.closeMenu());
    document.addEventListener('pointerdown', (e) => { if (!this.menu.hidden && !this.menu.contains(e.target as Node)) this.closeMenu(); }, true);
    const hero = this.root.querySelector('.fsh-home-hero') as HTMLElement;
    hero.addEventListener('dragover', (e) => { e.preventDefault(); setClass(hero, 'is-drag-over', true); });
    hero.addEventListener('dragleave', () => setClass(hero, 'is-drag-over', false));
    hero.addEventListener('drop', () => setClass(hero, 'is-drag-over', false));
    this.root.addEventListener('dragover', (e) => { if (e.dataTransfer?.types.includes('Files')) e.preventDefault(); });
    this.root.addEventListener('drop', (e) => {
      const files = Array.from(e.dataTransfer?.files ?? []);
      if (!files.length) return;
      e.preventDefault();
      void this.openFiles(files);
    });
    this.picker.addEventListener('change', () => {
      const files = Array.from(this.picker.files ?? []);
      this.picker.value = '';
      if (files.length) void this.openFiles(files);
    });
  }

  private async openInPlace(): Promise<void> {
    let name = '';
    try {
      const { invoke } = await import('@tauri-apps/api/core');
      const path = await invoke<string | null>('plugin:dialog|open', { options: { multiple: false, directory: false, filters: [{ name: 'FormShot', extensions: [PROJECT_EXT, ...MODEL_EXTS] }] } });
      if (!path) return;
      name = path.split(/[\\/]/).pop() ?? path;
      if (extOf(name) === PROJECT_EXT) {
        await callCommand('workspace.load', { path, title: baseName(name), saved: true });
        return;
      }
      const before = this.doc;
      await this.create(DEFAULT_TEMPLATE, baseName(name));
      if (this.doc !== before && this.doc.hasDocument) runCommand('import.recent', { path });
    } catch (e) {
      toast(t('Could not open {name}: {reason}', { name, reason: why(e) }), 'error');
    }
  }

  pick(kind: 'open' | 'import'): void {
    if (kind === 'open' && inTauri()) { void this.openInPlace(); return; }
    const models = MODEL_EXTS.map((x) => `.${x}`).join(',');
    this.picker.accept = kind === 'open' ? `.${PROJECT_EXT},${models}` : models;
    this.picker.click();
  }

  async openFiles(files: File[]): Promise<void> {
    const file = files.find((f) => extOf(f.name) === PROJECT_EXT) ?? files.find((f) => MODEL_EXTS.includes(extOf(f.name)));
    if (!file) { toast(t('FormShot opens .fshot projects and {formats} models.', { formats: MODEL_EXTS.map((x) => x.toUpperCase()).join(', ') }), 'error'); return; }
    if (this.busy) return;
    if (extOf(file.name) !== PROJECT_EXT && getCommand('import.files')) {
      const before = this.doc;
      await this.create(DEFAULT_TEMPLATE, baseName(file.name));
      if (this.doc !== before && this.doc.hasDocument) runCommand('import.files', { files });
      return;
    }
    this.busy = true;
    const project = extOf(file.name) === PROJECT_EXT;
    try {
      if (!await settleUnsaved()) return;
      const made = await library.create(project ? { title: baseName(file.name) } : { title: baseName(file.name), mesh: file.name });
      if (project) await library.putFile(made.id, file);
      else await library.putMesh(made.id, file, file.name);
      this.ctx.events.emit({ type: 'ui.home.created', project: made.id, source: project ? 'file' : 'model' });
      await this.load(made.id, {
        title: made.title,
        saved: project,
        isNew: !project,
        template: project ? '' : DEFAULT_TEMPLATE,
        sample: project ? '' : made.sample || DEFAULT_TEMPLATE,
        mesh: project ? '' : file.name,
        meshUrl: project ? '' : library.meshUrl(made.id),
      });
      if (project) toast(t('Opened a copy in your projects.'));
    } catch (e) {
      toast(t('Could not open {name}: {reason}', { name: file.name, reason: why(e) }), 'error');
    } finally {
      this.busy = false;
      void this.refresh(true);
    }
  }

  private serviceId(local: string): string | undefined {
    const tpl = TEMPLATES.find((x) => x.id === local);
    if (!tpl) return undefined;
    return tpl.service.find((id) => this.service.some((s) => s.id === id));
  }

  private async load(id: string, extra: Record<string, unknown>): Promise<boolean> {
    const path = projectPath(this.folder, id);
    const res = await callCommand('workspace.load', { path, project: id, file: library.fileUrl(id), ...extra, asked: true });
    if (!res.ran) throw new Error(t('The workspace is not ready to open projects yet.'));
    if (res.result === false) return false;
    if (!extra.isNew) void library.opened(id).catch(() => undefined);
    this.doc = { hasDocument: true, title: String(extra.title ?? id), dirty: false };
    this.hadDocument = true;
    this.ctx.events.emit({ type: 'ui.home.opened', project: id, path });
    this.forced = false;
    this.sync();
    return true;
  }

  async openProject(id: string, card?: HTMLElement): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    const done: Disposer | null = card ? pendingClass(card) : null;
    card?.setAttribute('aria-busy', 'true');
    const d = this.projects.find((x) => x.id === id);
    try {
      if (!await settleUnsaved()) return;
      await this.load(id, { title: d?.title ?? id, saved: d?.saved ?? true, template: d?.template ?? '', mesh: d?.mesh ?? '', meshUrl: d?.meshStored ? library.meshUrl(id) : '', isNew: false });
    } catch (e) {
      toast(t('Could not open {name}: {reason}', { name: d?.title ?? id, reason: why(e) }), 'error');
    } finally {
      this.busy = false;
      done?.();
      card?.removeAttribute('aria-busy');
    }
  }

  async create(template: string, title?: string): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    const tpl = TEMPLATES.find((x) => x.id === template) ?? TEMPLATES[0];
    const cards = Array.from(this.root.querySelectorAll<HTMLElement>(`.fsh-home-card[data-template="${CSS.escape(tpl.id)}"]`));
    const undo = cards.map((c) => { c.setAttribute('aria-busy', 'true'); return pendingClass(c); });
    try {
      if (!await settleUnsaved()) return;
      const made = await library.create({ title: title || t(tpl.name), template: tpl.demo ? tpl.service[0] : this.serviceId(tpl.id) });
      this.ctx.events.emit({ type: 'ui.home.created', project: made.id, template: tpl.id });
      if (tpl.demo) await this.load(made.id, { title: made.title, saved: true, isNew: false, template: tpl.id });
      else await this.load(made.id, { title: made.title, saved: false, isNew: true, template: tpl.id, sample: made.sample || tpl.id });
    } catch (e) {
      toast(t('Could not start the project: {reason}', { reason: why(e) }), 'error');
    } finally {
      this.busy = false;
      for (const c of cards) c.removeAttribute('aria-busy');
      for (const u of undo) u();
      void this.refresh(true);
    }
  }

  private useTemplate(tpl: ShotTemplate): void {
    const d = new Dialog(tpl.name);
    const form = el(`<div class="fsh-home-form"><p class="fsh-home-form-about"></p><label class="fsh-home-field"><span>Title</span><input class="fsh-input fsh-home-form-title" type="text" maxlength="120" spellcheck="false" placeholder="Project title"></label></div>`);
    setText(form.querySelector('.fsh-home-form-about'), t(tpl.description));
    const credit = tpl.demo ? this.service.find((s) => s.id === tpl.service[0])?.credit : '';
    if (credit) {
      const line = el('<p class="fsh-note fsh-home-form-credit" data-no-i18n></p>');
      setText(line, credit);
      form.insertBefore(line, form.querySelector('.fsh-home-field'));
    }
    const title = form.querySelector('.fsh-home-form-title') as HTMLInputElement;
    title.value = t(tpl.name);
    d.body.appendChild(form);
    const go = (): void => { d.close(); void this.create(tpl.id, title.value.trim() || undefined); };
    title.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); go(); } });
    d.action('Cancel', () => d.close());
    d.action('Use template', go, 'primary');
    d.open();
    title.select();
  }

  private rename(id: string): void {
    const cur = this.projects.find((x) => x.id === id);
    const d = new Dialog('Rename project');
    const form = el('<div class="fsh-home-form"><label class="fsh-home-field"><span>Title</span><input class="fsh-input" type="text" maxlength="120" spellcheck="false"></label></div>');
    const input = form.querySelector('input') as HTMLInputElement;
    input.value = cur?.title ?? id;
    d.body.appendChild(form);
    const go = (): void => {
      const title = input.value.trim();
      d.close();
      if (!title || title === cur?.title) return;
      void library.putInfo(id, { title }).then(() => this.refresh(true)).catch((e) => toast(t('Could not rename: {reason}', { reason: why(e) }), 'error'));
    };
    input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); go(); } });
    d.action('Cancel', () => d.close());
    d.action('Rename', go, 'primary');
    d.open();
    input.select();
  }

  async refresh(force = false): Promise<void> {
    if (!force && !this.isOpen) return;
    const run = ++this.loads;
    const [tp, pr, tr, st] = await Promise.all([
      library.templates().catch(() => null),
      library.projects().catch(() => null),
      library.trash().catch(() => null),
      library.state().catch(() => null),
    ]);
    if (run !== this.loads) return;
    this.loaded = true;
    this.reachable = !!pr;
    if (st) { this.pinned = st.settings.pinned; this.hiddenRecent = st.settings.recentHidden; }
    if (tp) this.service = tp.templates;
    if (pr) { this.projects = pr.projects; this.folder = pr.folder ?? this.folder; }
    if (tr) this.trashed = tr.projects;
    for (const id of [...this.selected]) if (!this.projects.some((d) => d.id === id)) this.selected.delete(id);
    this.renderProjects();
    this.renderTrash();
    this.renderCounts();
  }

  private ask(text: string, action: string, go: () => void): void {
    this.onConfirm = go;
    setText(this.confirmBar.querySelector('.fsh-home-confirm-text'), text);
    setText(this.confirmBar.querySelector('[data-a="confirm-yes"]'), action);
    setHidden(this.confirmBar, false);
    (this.confirmBar.querySelector('[data-a="confirm-no"]') as HTMLElement).focus();
  }

  private askClose(): void {
    this.onConfirm = null;
    setHidden(this.confirmBar, true);
  }

  private closeMenu(): void { setHidden(this.menu, true); }

  private openMenu(id: string, x: number, y: number): void {
    const ids = this.selected.has(id) && this.selected.size > 1 ? [...this.selected] : [id];
    const many = ids.length > 1;
    const rows: Array<[string, string, () => void]> = [];
    if (!many) {
      rows.push([t('Open'), 'open', () => void this.openProject(id)]);
      rows.push([t('Rename'), 'rename', () => this.rename(id)]);
      rows.push([t('Duplicate'), 'dup', () => { void library.duplicate(id).then(() => this.refresh(true)).then(() => toast('Duplicated.')).catch((e) => toast(t('Could not duplicate: {reason}', { reason: why(e) }), 'error')); }]);
    }
    const allPinned = ids.every((p) => this.pinned.includes(p));
    rows.push([allPinned ? t('Unpin from Start') : t('Pin to Start'), 'pin', () => this.setPinned(ids, !allPinned)]);
    const allHidden = ids.every((p) => this.hiddenRecent.includes(p));
    rows.push([allHidden ? t('Show on Start') : t('Hide from Start'), 'hide', () => this.setHiddenRecent(ids, !allHidden)]);
    rows.push([many ? t('Move {n} projects to the Trash', { n: ids.length }) : t('Move to Trash'), 'del', () => this.requestDelete(ids)]);
    this.menuRun.clear();
    for (const [, key, run] of rows) this.menuRun.set(key, run);
    patchList(this.menuList, rows, {
      key: (r) => r[1],
      create: (r) => {
        const b = el<HTMLButtonElement>(`<button class="fsh-home-menu-item${r[1] === 'del' ? ' is-danger' : ''}" role="menuitem" type="button"><span class="fsh-home-menu-label" data-no-i18n></span></button>`);
        setText(b.firstElementChild, r[0]);
        b.addEventListener('click', () => { this.closeMenu(); this.menuRun.get(r[1])?.(); });
        return b;
      },
      update: (b, r) => setText(b.firstElementChild, r[0]),
    });
    const floor = barFloor();
    this.menu.style.visibility = 'hidden';
    setHidden(this.menu, false);
    fitCap(this.menu, floor);
    this.menuList.scrollTop = 0;
    const w = this.menu.offsetWidth, h = this.menu.offsetHeight;
    const z = rootZoom();
    this.menu.style.left = `${Math.round(Math.max(4, Math.min(x / z, viewWidth() - w - 4)))}px`;
    this.menu.style.top = `${Math.round(Math.max(floor, Math.min(y / z, viewHeight() - h - 4)))}px`;
    fitMore(this.menu, this.menuList, true);
    this.menu.style.visibility = '';
    (this.menuList.firstElementChild as HTMLElement | null)?.focus();
  }

  private saveLists(): void {
    this.renderProjects();
    void library.setSettings({ pinned: this.pinned, recentHidden: this.hiddenRecent }).catch((e) => toast(t('Could not save the list: {reason}', { reason: why(e) }), 'error'));
  }

  private setPinned(ids: string[], on: boolean): void {
    this.pinned = on ? [...this.pinned.filter((x) => !ids.includes(x)), ...ids] : this.pinned.filter((x) => !ids.includes(x));
    if (on) this.hiddenRecent = this.hiddenRecent.filter((x) => !ids.includes(x));
    this.saveLists();
  }

  private setHiddenRecent(ids: string[], on: boolean): void {
    this.hiddenRecent = on ? [...this.hiddenRecent.filter((x) => !ids.includes(x)), ...ids] : this.hiddenRecent.filter((x) => !ids.includes(x));
    if (on) this.pinned = this.pinned.filter((x) => !ids.includes(x));
    this.saveLists();
  }

  private setSelected(id: string, on: boolean): void {
    if (on) this.selected.add(id); else this.selected.delete(id);
    for (const grid of [this.recentGrid, this.recentGridFull]) {
      const n = grid.querySelector<HTMLElement>(`.fsh-home-card[data-project="${CSS.escape(id)}"]`);
      if (n) setClass(n, 'is-selected', on);
    }
  }

  private clearSelection(): void {
    for (const id of [...this.selected]) this.setSelected(id, false);
    this.anchor = '';
  }

  private pickCard(card: HTMLElement, range: boolean): void {
    const id = card.dataset.project as string;
    if (range && this.anchor && this.anchor !== id) {
      const order = Array.from((card.parentElement as HTMLElement).querySelectorAll<HTMLElement>('.fsh-home-card[data-project]')).map((n) => n.dataset.project as string);
      const a = order.indexOf(this.anchor), b = order.indexOf(id);
      if (a >= 0 && b >= 0) for (let i = Math.min(a, b); i <= Math.max(a, b); i++) this.setSelected(order[i], true);
      return;
    }
    this.setSelected(id, !this.selected.has(id));
    this.anchor = id;
  }

  private requestDelete(ids: string[]): void {
    if (!ids.length) return;
    if (ids.length === 1) { void this.trashProjects(ids); return; }
    this.ask(t('Move {n} projects to the Trash?', { n: ids.length }), t('Move {n} to Trash', { n: ids.length }), () => void this.trashProjects(ids));
  }

  private async trashProjects(ids: string[]): Promise<void> {
    const done: string[] = [];
    const entries: string[] = [];
    for (const id of ids) {
      try { entries.push((await library.remove(id)).entry); done.push(id); } catch (e) { toast(t('Could not delete: {reason}', { reason: why(e) }), 'error'); }
    }
    if (!done.length) return;
    for (const id of done) this.selected.delete(id);
    const titles = done.map((id) => this.projects.find((d) => d.id === id)?.title ?? id);
    this.projects = this.projects.filter((d) => !done.includes(d.id));
    this.pinned = this.pinned.filter((x) => !done.includes(x));
    this.hiddenRecent = this.hiddenRecent.filter((x) => !done.includes(x));
    this.renderProjects();
    this.ctx.events.emit({ type: 'ui.home.trashed', projects: done });
    const tr = await library.trash().catch(() => null);
    if (tr) this.trashed = tr.projects;
    this.renderTrash();
    this.renderCounts();
    const text = done.length === 1 ? t('Moved "{title}" to the Trash.', { title: titles[0] }) : t('Moved {n} projects to the Trash.', { n: done.length });
    toast(text, 'info', { label: 'Undo', run: () => void this.restore(entries) });
  }

  private async restore(entries: string[]): Promise<void> {
    let n = 0;
    for (const entry of entries) {
      try { await library.restore(entry); n++; } catch (e) { toast(t('Could not restore: {reason}', { reason: why(e) }), 'error'); }
    }
    if (!n) return;
    await this.refresh(true);
    toast(n === 1 ? t('Project restored.') : t('{n} projects restored.', { n }));
  }

  private async purge(entry: string | null): Promise<void> {
    try {
      if (entry) await library.purge(entry); else await library.emptyTrash();
    } catch (e) { toast(t('Could not delete: {reason}', { reason: why(e) }), 'error'); }
    const tr = await library.trash().catch(() => null);
    this.trashed = tr ? tr.projects : entry ? this.trashed.filter((d) => d.entry !== entry) : [];
    this.renderTrash();
    this.renderCounts();
  }

  private renderCounts(): void {
    setText(this.root.querySelector('.fsh-home-project-count'), String(this.projects.length));
    setText(this.root.querySelector('.fsh-home-tpl-count'), String(GALLERY.length));
    setText(this.root.querySelector('.fsh-home-trash-count'), String(this.trashed.length));
  }

  private renderTrash(): void {
    const empty = this.root.querySelector<HTMLButtonElement>('.fsh-home-empty-trash');
    if (empty) setDisabled(empty, !this.trashed.length);
    const none = this.root.querySelector<HTMLElement>('.fsh-home-trash-none');
    if (none) setHidden(none, !this.loaded || this.trashed.length > 0);
    const update = (n: HTMLElement, d: TrashedProject): void => {
      setText(n.querySelector('.fsh-home-card-name'), d.title);
      setText(n.querySelector('.fsh-home-card-meta'), [partCount(d.parts), t('Deleted {when}', { when: ago(new Date(d.deletedAt * 1000).toISOString()) })].filter(Boolean).join(' · '));
    };
    const create = (d: TrashedProject): HTMLElement => {
      const n = el(`<div class="fsh-home-trash-row" data-entry="${escapeHtml(d.entry)}"><span class="fsh-home-trash-icon">${icon('scene', 18)}</span><span class="fsh-home-trash-text"><span class="fsh-home-card-name" data-no-i18n></span><span class="fsh-home-card-meta" data-no-i18n></span></span><button class="fsh-btn is-sm" type="button" data-a="restore">${icon('undo', 14)}Restore</button><button class="fsh-btn is-sm fsh-home-btn-danger" type="button" data-a="purge">${icon('trash', 14)}Delete permanently</button></div>`);
      update(n, d);
      return n;
    };
    patchList(this.trashList, this.trashed, { key: (d) => d.entry, create, update });
  }

  private page(v: HomePage): void {
    this.view = v;
    for (const p of Array.from(this.root.querySelectorAll<HTMLElement>('[data-page]'))) setHidden(p, p.dataset.page !== v);
    for (const b of Array.from(this.root.querySelectorAll<HTMLElement>('.fsh-home-nav-item[data-v]'))) setClass(b, 'is-active', b.dataset.v === v);
    const main = this.root.querySelector('.fsh-home-main');
    if (main) main.scrollTop = 0;
  }

  get currentPage(): HomePage { return this.view; }

  show(page?: HomePage): void {
    if (page) this.page(page);
    this.forced = true;
    this.sync();
    void this.refreshDoc();
  }

  leave(always = false): void {
    if (!always && !this.doc.hasDocument) return;
    this.forced = false;
    if (always) { this.close(); return; }
    this.sync();
  }

  documentOpened(title: string): void {
    this.doc = { hasDocument: true, title, dirty: false };
    this.hadDocument = true;
    this.forced = false;
    this.sync();
  }

  documentClosed(): void {
    this.doc = { hasDocument: false, title: '', dirty: false };
    this.sync();
  }

  async refreshDoc(): Promise<void> {
    try {
      const res = await callCommand('workspace.state');
      const s = res.result as Partial<DocState> | undefined;
      if (res.ran && s && typeof s === 'object') {
        this.doc = { hasDocument: !!s.hasDocument, title: typeof s.title === 'string' ? s.title : '', dirty: !!s.dirty };
        if (this.doc.hasDocument) this.hadDocument = true;
      }
    } catch { return; }
    this.renderDoc();
  }

  private renderDoc(): void {
    setHidden(this.back, !this.doc.hasDocument);
    const open = this.root.querySelector<HTMLElement>('.fsh-home-open');
    if (open) setHidden(open, !this.doc.hasDocument);
    setText(this.root.querySelector('.fsh-home-open-name'), this.doc.title || t('Untitled project'));
  }

  sync(): void {
    const has = this.doc.hasDocument;
    const on = this.forced || (!has && (this.hadDocument ? pref(PREF_CLOSE) : pref(PREF_LAUNCH)));
    this.renderDoc();
    if (on) this.open(); else this.close();
  }

  private open(): void {
    if (this.isOpen) return;
    this.greet();
    setHidden(this.ctx.slots.home, false);
    document.documentElement.classList.add('fsh-home-open');
    void this.refresh(true);
    this.root.focus({ preventScroll: true });
    this.ctx.events.emit({ type: 'ui.home.shown' });
  }

  private close(): void {
    if (!this.isOpen) return;
    setHidden(this.ctx.slots.home, true);
    this.closeMenu();
    this.askClose();
    this.clearSelection();
    document.documentElement.classList.remove('fsh-home-open');
    this.ctx.events.emit({ type: 'ui.home.hidden' });
  }

  private renderTemplates(): void {
    const q = this.tplQuery;
    const hay = (x: ShotTemplate): string => `${x.name} ${t(x.name)} ${x.category} ${t(x.category)} ${x.tags.join(' ')} ${x.description} ${t(x.description)}`.toLowerCase();
    const shown = new Set(GALLERY.filter((x) => (this.category === 'All' || x.category === this.category) && (!q || hay(x).includes(q))).map((x) => x.id));
    for (const host of Array.from(this.root.querySelectorAll<HTMLElement>('.fsh-home-cats'))) {
      setHidden(host, CATEGORIES.length < 3);
      const chip = (n: HTMLElement, c: string): void => {
        setClass(n, 'is-active', c === this.category);
        setText(n.querySelector('.fsh-home-chip-count'), String(c === 'All' ? GALLERY.length : GALLERY.filter((x) => x.category === c).length));
      };
      patchList(host, CATEGORIES, {
        key: (c) => c,
        create: (c) => { const n = el(`<button class="fsh-home-chip" type="button" data-cat="${escapeHtml(c)}"><span>${escapeHtml(c)}</span><span class="fsh-home-chip-count" data-no-i18n></span></button>`); chip(n, c); return n; },
        update: chip,
      });
    }
    const card = (x: ShotTemplate): HTMLElement => {
      const preview = x.demo ? '<img alt="" decoding="async" draggable="false">' : x.art;
      const n = el(`<button class="fsh-home-card" type="button" data-template="${escapeHtml(x.id)}"><span class="fsh-home-card-preview" aria-hidden="true">${preview}</span><span class="fsh-home-card-body"><span class="fsh-home-card-name">${escapeHtml(x.name)}</span><span class="fsh-home-card-meta">${escapeHtml(x.category)}</span></span></button>`);
      n.title = t(x.description);
      const img = x.demo ? n.querySelector('img') : null;
      const demo = x.demo;
      if (img && demo) {
        img.onerror = () => this.blank(n);
        void windowKeyReady().then(() => { img.src = library.demoThumbUrl(demo); });
      }
      return n;
    };
    const grid = (host: HTMLElement): void => patchList(host, GALLERY, {
      key: (x) => x.id,
      create: (x) => { const n = card(x); n.hidden = !shown.has(x.id); return n; },
      update: (n, x) => setHidden(n, !shown.has(x.id)),
    });
    grid(this.tplGrid);
    grid(this.tplGridFull);
    for (const none of Array.from(this.root.querySelectorAll<HTMLElement>('.fsh-home-tpl-none'))) setHidden(none, shown.size > 0);
  }

  private blank(card: HTMLElement): void {
    const prev = card.querySelector('.fsh-home-card-preview') as HTMLElement;
    if (prev.classList.contains('is-blank')) return;
    prev.classList.add('is-blank');
    prev.replaceChildren(el(icon('scene', 28)));
  }

  private preview(card: HTMLElement, d: ProjectSummary): void {
    const want = d.thumb ? library.thumbUrl(d.id, d.modified) : '';
    if (card.dataset.thumb === want) return;
    const first = card.dataset.thumb === undefined;
    card.dataset.thumb = want;
    if (!want) { this.blank(card); return; }
    const prev = card.querySelector('.fsh-home-card-preview') as HTMLElement;
    let img = prev.querySelector('img');
    if (!img) {
      img = el<HTMLImageElement>('<img alt="" decoding="async" draggable="false">');
      prev.classList.remove('is-blank');
      prev.replaceChildren(img);
    }
    const node = img;
    node.onerror = () => { if (card.dataset.thumb === want) this.blank(card); };
    if (first || !node.getAttribute('src')) node.src = want;
    else void swapMedia(node, new URL(want, location.href).href).catch(() => undefined);
  }

  private renderProjects(): void {
    const card = (d: ProjectSummary): HTMLElement => el(`<button class="fsh-home-card" type="button" data-project="${escapeHtml(d.id)}"><span class="fsh-home-card-preview"><img alt="" decoding="async" draggable="false"></span><span class="fsh-home-card-body"><span class="fsh-home-card-name" data-no-i18n></span><span class="fsh-home-card-meta" data-no-i18n></span></span><span class="fsh-home-card-pin" title="Pinned">${pinIcon(14)}</span><span class="fsh-home-card-more" role="button" tabindex="-1" title="More actions" aria-label="More actions">${icon('more', 16)}</span></button>`);
    const update = (n: HTMLElement, d: ProjectSummary): void => {
      const pinned = this.pinned.includes(d.id);
      setText(n.querySelector('.fsh-home-card-name'), d.title);
      setText(n.querySelector('.fsh-home-card-meta'), [d.saved ? '' : t('Not saved yet'), partCount(d.parts), ago(d.recent || d.modified)].filter(Boolean).join(' · '));
      setClass(n, 'is-pinned', pinned);
      setClass(n, 'is-selected', this.selected.has(d.id));
      this.preview(n, d);
    };
    const make = (d: ProjectSummary): HTMLElement => { const n = card(d); update(n, d); return n; };
    const pinnedFirst = (list: ProjectSummary[]): ProjectSummary[] => [...list.filter((d) => this.pinned.includes(d.id)), ...list.filter((d) => !this.pinned.includes(d.id))];
    const recent = pinnedFirst(this.projects.filter((d) => !this.hiddenRecent.includes(d.id)));
    patchList(this.recentGrid, recent.slice(0, RECENT_ON_START), { key: (d) => d.id, create: make, update });
    const q = this.projectQuery;
    const all = pinnedFirst(this.projects).filter((d) => !q || `${d.title} ${d.mesh} ${d.template}`.toLowerCase().includes(q));
    patchList(this.recentGridFull, all, { key: (d) => d.id, create: make, update });
    const none = this.recentGrid.querySelector<HTMLElement>('.fsh-home-card.is-empty');
    if (none) setHidden(none, recent.length > 0);
    setText(this.root.querySelector('.fsh-home-empty-meta'), this.reachable ? t('Import a model or start from a template') : t('The FormShot service is not reachable'));
    const noneFull = this.root.querySelector<HTMLElement>('.fsh-home-recent-none');
    if (noneFull) setHidden(noneFull, !this.loaded || this.projects.length > 0);
    const noMatch = this.root.querySelector<HTMLElement>('.fsh-home-project-none');
    if (noMatch) setHidden(noMatch, !this.projects.length || all.length > 0);
  }
}

function settingsPage(host: HTMLElement): void {
  const page = el(`<div class="fsh-home-prefs">
<label class="fsh-home-pref"><input type="checkbox" data-pref="${PREF_LAUNCH}"><span>Show Home when FormShot starts</span></label>
<label class="fsh-home-pref"><input type="checkbox" data-pref="${PREF_CLOSE}"><span>Show Home after closing a project</span></label>
<p class="fsh-note">Projects are kept in <span class="fsh-home-folder fsh-selectable" data-no-i18n></span></p>
</div>`);
  for (const box of Array.from(page.querySelectorAll<HTMLInputElement>('input[data-pref]'))) {
    const key = box.dataset.pref as string;
    setChecked(box, pref(key));
    box.addEventListener('change', () => setPref(key, box.checked));
  }
  host.appendChild(page);
  void library.state().then((s) => setText(page.querySelector('.fsh-home-folder'), s.counts.folder)).catch(() => setText(page.querySelector('.fsh-home-folder'), t('your FormShot folder')));
}

export function mount(ctx: ModuleContext): void {
  const home = new Home(ctx);
  const isPage = (v: unknown): v is HomePage => v === 'start' || v === 'recent' || v === 'templates' || v === 'trash';
  registerLibraryCommands(() => { void home.refresh(); });
  registerCommands([
    { id: 'app.home', label: 'Home', icon: 'home', group: 'File', run: (a) => home.show(isPage(a?.page) ? a.page : undefined) },
    { id: 'file.new', label: 'New Project', icon: 'plus', group: 'File', keys: ['Mod+N'], run: (a) => home.create(typeof a?.template === 'string' ? a.template : DEFAULT_TEMPLATE, typeof a?.title === 'string' ? a.title : undefined) },
    { id: 'file.open', label: 'Open...', icon: 'folder', group: 'File', keys: ['Mod+O'], run: () => home.pick('open') },
    {
      id: 'file.recent', label: 'Open Recent', icon: 'layers', group: 'File',
      run: (a) => (typeof a?.project === 'string' ? home.openProject(a.project) : home.show('recent')),
    },
    { id: 'home.templates', label: 'New from Template', icon: 'grid', group: 'File', run: () => home.show('templates') },
    { id: 'home.trash', label: 'Trash', icon: 'trash', group: 'File', run: () => home.show('trash') },
    { id: 'home.importModel', label: 'Import a Model into a New Project', icon: 'import', group: 'File', run: () => home.pick('import') },
  ]);
  registerSettingsPage({ id: 'home', title: 'Home', icon: 'home', order: 15, keywords: ['home', 'start', 'projects', 'library', 'launch'], mount: settingsPage });
  ctx.events.on('ui.workspace.loaded', (e) => home.documentOpened(typeof e.title === 'string' ? e.title : ''));
  ctx.events.on('ui.workspace.closed', () => home.documentClosed());
  ctx.events.on('ui.workspace.saved', () => { void home.refresh(); });
  ctx.events.on('resync', () => { void home.refresh(); });
  home.sync();
  ctx.onReady(() => { void home.refreshDoc().then(() => home.sync()); });
}
