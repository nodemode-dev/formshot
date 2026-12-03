import { el, escapeHtml, patchList, pendingClass, q, setClass, setDisabled, setHidden, setText, setTitle } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Edits } from './edits';
import { ENV_CMD } from './env-store';
import { chooseFile, download, savePath, slug } from './files';
import { glyph } from './glyphs';
import type { Section } from './lights';
import { isObj } from './model';
import { action, selectRow, toggleRow } from './rows';

interface Preset { key: string; name: string; description: string; source: unknown; user: boolean; error: string }

const COUNT_KEY = 'formshot.lighting.presetCount';
const BUILTIN_COUNT = 7;

function expectedCount(): number {
  try {
    const n = Number(localStorage.getItem(COUNT_KEY));
    return Number.isInteger(n) && n >= 0 && n <= 64 && localStorage.getItem(COUNT_KEY) !== null ? n : BUILTIN_COUNT;
  } catch { return BUILTIN_COUNT; }
}

function rememberCount(n: number): void {
  try { localStorage.setItem(COUNT_KEY, String(n)); } catch { return; }
}

function presetsOf(out: unknown): Preset[] {
  const list = isObj(out) && Array.isArray(out.presets) ? out.presets : [];
  const seen = new Set<string>();
  const presets: Preset[] = [];
  for (const raw of list) {
    if (!isObj(raw)) continue;
    const inner = isObj(raw.preset) ? raw.preset : null;
    const id = String(raw.id ?? inner?.id ?? raw.path ?? raw.name ?? '');
    const key = `${typeof raw.source === 'string' ? raw.source : ''}:${id}`;
    if (!id || seen.has(key)) continue;
    seen.add(key);
    const name = typeof raw.name === 'string' && raw.name ? raw.name : typeof inner?.name === 'string' && inner.name ? inner.name : id;
    const description = typeof raw.description === 'string' ? raw.description : typeof inner?.description === 'string' ? inner.description : '';
    const source = typeof raw.path === 'string' && raw.path ? raw.path : inner ?? (raw.format ? raw : id);
    const error = raw.valid === false ? (typeof raw.error === 'string' && raw.error ? raw.error : t('This preset file does not validate.')) : '';
    presets.push({ key, name, description, source, user: raw.source === 'user', error });
  }
  return presets;
}

export function mountStudio(host: HTMLElement, ws: Workspace, edits: Edits): Section {
  const root = el(`<div class="fsh-lit-block">
<div class="fsh-lit-preset-area"><div class="fsh-lit-presets" role="list"></div>
<p class="fsh-lit-empty" hidden></p></div>
<div class="fsh-lit-fields fsh-lit-apply-opts"></div>
<div class="fsh-lit-tools">
<button type="button" class="fsh-btn is-sm fsh-lit-apply-file">${glyph('file', 14)}<span>${escapeHtml(t('Apply a preset file...'))}</span></button>
</div>
<div class="fsh-lit-capture">
<input class="fsh-input fsh-lit-text fsh-lit-capture-name" type="text" spellcheck="false" autocomplete="off" data-no-i18n>
<button type="button" class="fsh-btn is-sm fsh-lit-capture-btn">${glyph('capture', 14)}<span>${escapeHtml(t('Save as preset'))}</span></button>
</div>
<p class="fsh-ws-hint fsh-lit-capture-note" hidden></p>
</div>`);
  host.appendChild(root);
  const list = q(root, '.fsh-lit-presets');
  const empty = q(root, '.fsh-lit-empty');
  const opts = q(root, '.fsh-lit-apply-opts');
  const fileBtn = q<HTMLButtonElement>(root, '.fsh-lit-apply-file');
  const nameInput = q<HTMLInputElement>(root, '.fsh-lit-capture-name');
  const captureBtn = q<HTMLButtonElement>(root, '.fsh-lit-capture-btn');
  const captureNote = q(root, '.fsh-lit-capture-note');
  nameInput.placeholder = t('Preset name');
  nameInput.setAttribute('aria-label', t('Preset name'));

  const choice = { selection: false, centre: '', stand: '', front: '', keepCameras: false, keepLights: false };
  const tri: ReadonlyArray<readonly [string, string]> = [['', 'As the preset says'], ['yes', 'Yes'], ['no', 'No']];
  const onlySel = toggleRow(opts, 'Selected parts only',(v) => { choice.selection = v; });
  const centre = selectRow(opts, 'Centre the product', tri, (v) => { choice.centre = v; });
  const stand = selectRow(opts, 'Stand it on the ground', tri, (v) => { choice.stand = v; });
  const front = selectRow(opts, 'Product front faces', [['', 'As the preset says'], ['+z', '+Z'], ['-z', '-Z'], ['+x', '+X'], ['-x', '-X']], (v) => { choice.front = v; });
  const keepCameras = toggleRow(opts, 'Keep the cameras', (v) => { choice.keepCameras = v; });
  const keepLights = toggleRow(opts, 'Keep the current lights', (v) => { choice.keepLights = v; });
  const optControls = [onlySel, centre, stand, front, keepCameras, keepLights];

  let presets: Preset[] = [];
  const skeletons = expectedCount();
  let state: 'idle' | 'loading' | 'done' | 'failed' = 'idle';
  let failure = '';
  let applying = false;

  const options = (): Record<string, unknown> => {
    const out: Record<string, unknown> = {};
    if (choice.selection) out.nodes = ws.client.summary?.selection ?? [];
    if (choice.centre) out.centre = choice.centre === 'yes';
    if (choice.stand) out.stand = choice.stand === 'yes';
    if (choice.front) out.front = choice.front;
    if (choice.keepCameras) out.keep_cameras = true;
    if (choice.keepLights) out.keep_lights = true;
    return out;
  };

  const apply = async (preset: unknown, name: string, node: HTMLElement): Promise<void> => {
    if (applying) return;
    applying = true;
    const done = pendingClass(node);
    update();
    try {
      const out = await edits.once(ENV_CMD.apply, { preset, ...options() });
      if (out !== undefined) ws.client.message(t('Applied the studio preset {name}', { name }));
    } finally {
      applying = false;
      done();
      update();
    }
  };

  const load = async (): Promise<void> => {
    if (!ws.canRun(ENV_CMD.list) || state === 'loading') return;
    state = 'loading';
    update();
    try {
      presets = presetsOf(await ws.client.dispatch(ENV_CMD.list, {}));
      state = 'done';
      rememberCount(presets.length);
    } catch (err) {
      failure = err instanceof Error ? err.message : String(err);
      state = 'failed';
    }
    update();
  };

  fileBtn.addEventListener('click', async () => {
    let chosen = null;
    try { chosen = await chooseFile('preset', () => undefined); } catch (err) { toast(err instanceof Error ? err.message : String(err), 'error'); return; }
    if (!chosen) return;
    if (chosen.text === null) { await apply(chosen.path, chosen.name, fileBtn); return; }
    let preset: unknown;
    try { preset = JSON.parse(chosen.text); } catch { toast(t('{name} is not a studio preset file.', { name: chosen.name }), 'error'); return; }
    await apply(preset, chosen.name, fileBtn);
  });

  captureBtn.addEventListener('click', async () => {
    const name = nameInput.value.trim() || t('My studio');
    const done = pendingClass(captureBtn);
    try {
      const path = await savePath(slug(name));
      if (path === null) return;
      const args: Record<string, unknown> = { name };
      if (path) args.path = path;
      if (choice.selection) args.nodes = ws.client.summary?.selection ?? [];
      const out = await ws.run(ENV_CMD.capture, args);
      if (!isObj(out) || !isObj(out.preset)) return;
      if (!path) download(`${slug(name)}.json`, JSON.stringify(out.preset, null, 2) + '\n');
      const notes = Array.isArray(out.notes) ? out.notes.filter((n): n is string => typeof n === 'string') : [];
      setText(captureNote, notes.join(' '));
      setHidden(captureNote, notes.length === 0);
      ws.client.message(path ? t('Saved the studio preset to {path}', { path }) : t('Downloaded the studio preset {name}', { name: `${slug(name)}.json` }));
    } finally {
      done();
    }
  });
  nameInput.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); captureBtn.click(); } e.stopPropagation(); });

  list.addEventListener('click', (e) => {
    const b = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-lit-preset-apply');
    const row = b?.closest<HTMLElement>('.fsh-lit-preset');
    const p = presets.find((x) => `p:${x.key}` === row?.dataset.key);
    if (b && p) void apply(p.source, p.name, row as HTMLElement);
  });

  const paintPreset = (row: HTMLElement, p: Preset): void => {
    setText(q(row, '.fsh-lit-preset-name'), p.user ? t('{name} (yours)', { name: p.name }) : p.name);
    setText(q(row, '.fsh-lit-preset-desc'), p.error || p.description);
    setTitle(q(row, '.fsh-lit-preset-text'), p.error || p.description);
    setClass(row, 'is-invalid', p.error !== '');
    const b = q<HTMLButtonElement>(row, '.fsh-lit-preset-apply');
    const ok = ws.canRun(ENV_CMD.apply) && !applying && !p.error;
    setDisabled(b, !ok);
    setTitle(b, ok ? t('Apply {name}', { name: p.name }) : p.error ? p.error : applying ? t('Applying a preset') : ws.why(ENV_CMD.apply));
  };

  function update(): void {
    if (state === 'idle' && ws.client.state === 'ready' && ws.canRun(ENV_CMD.list)) { void load(); return; }
    const loading = state === 'idle' || state === 'loading';
    const rows: Array<Preset | number> = loading ? Array.from({ length: Math.max(1, skeletons) }, (_, i) => i) : presets;
    patchList(list, rows, {
      key: (r) => (typeof r === 'number' ? `skeleton-${r}` : `p:${r.key}`),
      create: (r) => {
        if (typeof r === 'number') return el('<div class="fsh-lit-preset is-skeleton" role="listitem" aria-hidden="true"><span class="fsh-lit-preset-glyph"></span><span class="fsh-lit-preset-text"><span class="fsh-lit-skel"></span><span class="fsh-lit-skel is-short"></span></span></div>');
        const row = el(`<div class="fsh-lit-preset" role="listitem">
<span class="fsh-lit-preset-glyph">${glyph('preset')}</span>
<span class="fsh-lit-preset-text"><span class="fsh-lit-preset-name" data-no-i18n></span><span class="fsh-lit-preset-desc" data-no-i18n></span></span>
<button type="button" class="fsh-btn is-sm fsh-lit-preset-apply">${escapeHtml(t('Apply'))}</button>
</div>`);
        paintPreset(row, r);
        return row;
      },
      update: (row, r) => { if (typeof r !== 'number') paintPreset(row, r); },
    });
    const msg = state === 'failed' ? t('The studio presets could not be listed: {reason}', { reason: failure })
      : state === 'done' && presets.length === 0 ? t('No studio presets are installed yet. Apply a preset file or save the current lighting as one.')
      : !ws.canRun(ENV_CMD.list) && ws.client.state === 'ready' ? ws.why(ENV_CMD.list) : '';
    setText(empty, msg);
    setHidden(empty, msg === '');
    setHidden(list, !loading && presets.length === 0);
    const canApply = ws.canRun(ENV_CMD.apply) && !applying;
    action(fileBtn, 'Apply a preset file...', canApply, applying ? t('Applying a preset') : ws.why(ENV_CMD.apply));
    action(captureBtn, 'Save as preset', ws.canRun(ENV_CMD.capture), ws.why(ENV_CMD.capture));
    for (const c of optControls) c.enable(ws.canRun(ENV_CMD.apply), ws.why(ENV_CMD.apply));
    onlySel.set(choice.selection); centre.set(choice.centre); stand.set(choice.stand); front.set(choice.front);
    keepCameras.set(choice.keepCameras); keepLights.set(choice.keepLights);
  }

  update();
  const offs = [ws.client.onState(update), ws.client.onCatalogue(() => { if (state !== 'loading') state = 'idle'; update(); })];
  return { update, dispose: () => { for (const off of offs) off(); } };
}
