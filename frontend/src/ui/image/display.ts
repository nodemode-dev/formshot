import {
  el, escapeHtml, patchList, q, setAttr, setChecked, setClass, setDisabled, setHidden, setText, setTitle, setValue,
} from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { ImageEdits } from './edits';
import { GLYPHS } from './glyphs';
import { parseInfo, type OcioChoice, type OcioInfo } from './model';
import { canPick, chooseConfigFiles, fileName, pickConfig, recentConfigs, rememberConfig, uploadConfig } from './pick';
import { collapsible } from './section';
import { CMD, type ImageStore } from './store';

const DEFAULT_TONE = 'neutral';
const OCIO = 'ocio';

const LABELS: Record<string, string> = {
  neutral: 'PBR Neutral',
  agx: 'AgX',
  aces: 'ACES 1.3 sRGB',
  srgb: 'sRGB (clipped)',
  raw: 'Raw (linear)',
  ocio: 'OpenColorIO config',
};

const NOTES: Record<string, string> = {
  neutral: 'Keeps base colours close to their values and rolls very bright light off softly.',
  agx: 'A film-like curve: very bright light fades towards white instead of clipping.',
  aces: 'The ACES 1.3 output transform for an sRGB display.',
  srgb: 'No curve: values above display white clip.',
  raw: 'Linear values without a curve or encoding, for checking light levels.',
  ocio: 'A display and view from an OpenColorIO config file.',
};

interface Choice { name: string; label: string; note: string }

export function mountDisplay(host: HTMLElement, ws: Workspace, store: ImageStore, edits: ImageEdits): () => void {
  const reset = (): void => { pending = false; store.patchTone(DEFAULT_TONE, null); void edits.once({ tone_map: DEFAULT_TONE }); };
  const sec = collapsible(host, 'display', 'Display transform', reset);
  const root = el(`<div class="fsh-img-display">
<label class="fsh-ws-row"><span class="fsh-ws-row-label">${escapeHtml(t('Display transform'))}</span><select class="fsh-input fsh-ws-select fsh-img-tone"></select></label>
<p class="fsh-ws-hint fsh-img-desc"></p>
<div class="fsh-img-ocio" hidden>
<div class="fsh-img-config">
<span class="fsh-ws-row-label">${escapeHtml(t('Config file'))}</span>
<div class="fsh-img-config-ctl">
<span class="fsh-img-config-icon" aria-hidden="true">${GLYPHS.file}</span>
<input class="fsh-input fsh-img-path" type="text" spellcheck="false" autocomplete="off" list="fsh-img-recent" placeholder="${escapeHtml(t('Path of a config.ocio file'))}" aria-label="${escapeHtml(t('Path of a config.ocio file'))}">
<button class="fsh-btn is-sm fsh-img-choose" type="button">${escapeHtml(t('Choose...'))}</button>
</div>
<datalist id="fsh-img-recent" data-no-i18n></datalist>
<div class="fsh-img-upload"><button class="fsh-btn is-sm fsh-img-up-folder" type="button">${escapeHtml(t('Upload folder...'))}</button><button class="fsh-btn is-sm fsh-img-up-zip" type="button">${escapeHtml(t('Upload zip...'))}</button></div>
</div>
<p class="fsh-img-status" role="status"></p>
<label class="fsh-ws-row"><span class="fsh-ws-row-label">${escapeHtml(t('Display device'))}</span><select class="fsh-input fsh-ws-select fsh-img-device" data-no-i18n></select></label>
<label class="fsh-ws-row"><span class="fsh-ws-row-label">${escapeHtml(t('Display view'))}</span><select class="fsh-input fsh-ws-select fsh-img-view" data-no-i18n></select></label>
<div class="fsh-img-looks-head"><span class="fsh-ws-row-label">${escapeHtml(t('Looks'))}</span><span class="fsh-img-looks-count fsh-tabular" data-no-i18n></span></div>
<div class="fsh-img-looks" role="group" aria-label="${escapeHtml(t('Looks'))}"><p class="fsh-img-looks-none"></p></div>
</div>
</div>`);
  sec.body.appendChild(root);
  const tone = q<HTMLSelectElement>(root, '.fsh-img-tone');
  const desc = q(root, '.fsh-img-desc');
  const block = q(root, '.fsh-img-ocio');
  const path = q<HTMLInputElement>(root, '.fsh-img-path');
  const choose = q<HTMLButtonElement>(root, '.fsh-img-choose');
  const recent = q(root, '#fsh-img-recent');
  const status = q(root, '.fsh-img-status');
  const device = q<HTMLSelectElement>(root, '.fsh-img-device');
  const view = q<HTMLSelectElement>(root, '.fsh-img-view');
  const looks = q(root, '.fsh-img-looks');
  const looksNone = q(root, '.fsh-img-looks-none');
  const looksCount = q(root, '.fsh-img-looks-count');
  const uploadRow = q(root, '.fsh-img-upload');
  const upFolder = q<HTMLButtonElement>(root, '.fsh-img-up-folder');
  const upZip = q<HTMLButtonElement>(root, '.fsh-img-up-zip');
  setHidden(choose, !canPick());
  setHidden(uploadRow, canPick());
  setClass(root, 'can-pick', canPick());

  const infos = new Map<string, OcioInfo>();
  const errors = new Map<string, string>();
  let loading = '';
  let uploading = '';
  let uploadError = '';
  let pending = false;
  let draft = store.style.ocio?.config ?? '';

  const mode = (): string => (pending ? OCIO : store.style.tone);
  const current = (): OcioChoice | null => store.style.ocio;
  const engineReady = (): boolean => store.ready();
  const ocioUsable = (): boolean => engineReady() && store.transforms.ocioAvailable && ws.client.has(CMD.info);

  const apply = (choice: OcioChoice): void => {
    pending = false;
    draft = choice.config;
    store.patchTone(OCIO, choice);
    void edits.once({ tone_map: { ocio: choice } });
  };

  const firstChoice = (info: OcioInfo, config: string): OcioChoice => {
    const d = info.displays.find((x) => x.name === info.defaultDisplay) ?? info.displays[0];
    const v = d ? d.defaultView ?? d.views[0] ?? '' : '';
    return { config, display: d?.name ?? '', view: v, looks: [] };
  };

  const load = async (raw: string, applyAfter: boolean): Promise<void> => {
    const p = raw.trim();
    if (!p || !ocioUsable()) return;
    loading = p;
    paint();
    try {
      const info = parseInfo(await ws.client.dispatch(CMD.info, { path: p }));
      infos.set(p, info);
      errors.delete(p);
      paintRecent(rememberConfig(p));
      if (applyAfter && draft === p) apply(firstChoice(info, p));
    } catch (err) {
      errors.set(p, err instanceof Error ? err.message : String(err));
    } finally {
      if (loading === p) loading = '';
      paint();
    }
  };

  const submitPath = (): void => {
    const p = path.value.trim();
    if (!p) return;
    uploadError = '';
    draft = p;
    infos.delete(p);
    errors.delete(p);
    void load(p, true);
  };

  tone.addEventListener('change', () => {
    const v = tone.value;
    if (v === OCIO) {
      const cur = current();
      if (cur?.config && !errors.has(cur.config)) { apply(cur); return; }
      pending = true;
      paint();
      if (canPick()) void pickAndLoad();
      else path.focus();
      return;
    }
    pending = false;
    store.patchTone(v, null);
    void edits.once({ tone_map: v });
  });

  const pickAndLoad = async (): Promise<void> => {
    const picked = await pickConfig();
    if (typeof picked !== 'string' || !picked) return;
    path.value = picked;
    submitPath();
  };

  choose.addEventListener('click', () => { void pickAndLoad(); });

  const upload = async (folder: boolean): Promise<void> => {
    const files = await chooseConfigFiles(folder);
    if (!files.length) return;
    uploading = folder ? files[0].name.split('/')[0] : files[0].name;
    uploadError = '';
    paint();
    try {
      const up = await uploadConfig(files);
      uploading = '';
      path.value = up.path;
      submitPath();
    } catch (err) {
      uploadError = err instanceof Error ? err.message : String(err);
    } finally {
      uploading = '';
      paint();
    }
  };
  upFolder.addEventListener('click', () => { void upload(true); });
  upZip.addEventListener('click', () => { void upload(false); });
  path.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') { e.preventDefault(); submitPath(); }
    else if (e.key === 'Escape') { e.preventDefault(); path.value = draft; path.blur(); }
    e.stopPropagation();
  });
  path.addEventListener('change', () => { if (path.value.trim() && path.value.trim() !== draft) submitPath(); });

  device.addEventListener('change', () => {
    const cur = current();
    const info = cur ? infos.get(cur.config) : undefined;
    if (!cur || !info) return;
    const d = info.displays.find((x) => x.name === device.value);
    const keep = d?.views.includes(cur.view) ? cur.view : d?.defaultView ?? d?.views[0] ?? '';
    apply({ ...cur, display: device.value, view: keep });
  });
  view.addEventListener('change', () => {
    const cur = current();
    if (cur) apply({ ...cur, view: view.value });
  });
  looks.addEventListener('change', (e) => {
    const box = e.target as HTMLInputElement;
    const cur = current();
    const info = cur ? infos.get(cur.config) : undefined;
    if (!cur || !info || box.type !== 'checkbox') return;
    const on = new Set(cur.looks);
    const name = box.dataset.look ?? '';
    if (box.checked) on.add(name); else on.delete(name);
    apply({ ...cur, looks: info.looks.filter((l) => on.has(l)) });
  });

  const paintRecent = (list: string[]): void => {
    patchList(recent, list, {
      key: (p) => p,
      create: (p) => { const o = document.createElement('option'); o.value = p; return o; },
      update: () => undefined,
    });
  };

  const options = (select: HTMLSelectElement, items: ReadonlyArray<{ value: string; label: string; title?: string; disabled?: boolean }>): void => {
    patchList(select, items, {
      key: (i) => i.value,
      create: (i) => { const o = document.createElement('option'); o.value = i.value; return o; },
      update: (node, i) => {
        const o = node as HTMLOptionElement;
        setText(o, i.label);
        if (i.title !== undefined) setTitle(o, i.title);
        if (o.disabled !== (i.disabled ?? false)) o.disabled = i.disabled ?? false;
      },
    });
    for (const o of Array.from(select.options)) {
      const i = items.find((x) => x.value === o.value);
      if (i && o.textContent !== i.label) setText(o, i.label);
    }
  };

  const choices = (): Choice[] => {
    const list: Choice[] = store.transforms.list.length
      ? store.transforms.list.map((x) => ({ name: x.name, label: LABELS[x.name] ? t(LABELS[x.name]) : x.label, note: NOTES[x.name] ? t(NOTES[x.name]) : x.description }))
      : ['neutral', 'agx', 'aces', 'srgb', 'raw'].map((n) => ({ name: n, label: t(LABELS[n]), note: t(NOTES[n]) }));
    list.push({ name: OCIO, label: t(LABELS.ocio), note: t(NOTES.ocio) });
    return list;
  };

  const paintStatus = (cur: OcioChoice | null, info: OcioInfo | undefined): void => {
    let text = '';
    let kind = '';
    const shown = (draft || cur?.config || '').trim();
    if (!store.transforms.ocioAvailable && store.loaded) { text = store.transforms.ocioNote || t('This engine cannot read OpenColorIO configs.'); kind = 'error'; }
    else if (uploading) text = t('Uploading {name}...', { name: uploading });
    else if (uploadError) { text = uploadError; kind = 'error'; }
    else if (loading && loading === shown) text = t('Reading {name}...', { name: fileName(loading) });
    else if (shown && errors.has(shown)) { text = errors.get(shown) ?? ''; kind = 'error'; }
    else if (info && !info.sceneLinear) { text = t('This config names no ACEScg colour space, so its views cannot be used; the picture shows PBR Neutral.'); kind = 'warn'; }
    else if (info) text = t('Displays: {displays} · Looks: {looks} · Colour spaces: {spaces} · Scene space: {space}', { displays: info.displays.length, looks: info.looks.length, spaces: info.spaces, space: info.sceneLinear ?? '' });
    else if (!shown) text = canPick() ? t('Choose a config file, or type its path and press Enter.') : t('Type the path of a config.ocio file on this computer and press Enter.');
    setText(status, text);
    setAttr(status, 'data-kind', kind || null);
    setAttr(status, 'role', kind === 'error' ? 'alert' : 'status');
  };

  function paint(): void {
    const ready = engineReady();
    const why = ready ? '' : ws.why(CMD.set);
    if (store.style.tone === OCIO) pending = false;
    const shownMode = mode();
    const list = choices();
    options(tone, list.map((c) => ({ value: c.name, label: c.label, title: c.note, disabled: c.name === OCIO && !ocioUsable() })));
    setValue(tone, shownMode);
    setDisabled(tone, !ready);
    setTitle(tone, why);
    setText(desc, list.find((c) => c.name === shownMode)?.note ?? '');

    const isOcio = shownMode === OCIO;
    setHidden(block, !isOcio);
    const cur = current();
    if (document.activeElement !== path) path.value = draft || cur?.config || '';
    const usable = ocioUsable();
    setDisabled(path, !usable);
    setDisabled(choose, !usable || loading !== '');
    setAttr(choose, 'aria-busy', loading ? 'true' : null);
    setDisabled(upFolder, !usable || loading !== '' || uploading !== '');
    setDisabled(upZip, !usable || loading !== '' || uploading !== '');

    const info = cur && store.style.tone === OCIO ? infos.get(cur.config) : undefined;
    if (isOcio && cur?.config && !infos.has(cur.config) && !errors.has(cur.config) && loading !== cur.config && usable) void load(cur.config, false);
    paintStatus(cur, info);

    const displays = info?.displays ?? [];
    options(device, displays.length ? displays.map((d) => ({ value: d.name, label: d.name })) : [{ value: '', label: cur?.display || t('No config read') }]);
    setValue(device, info ? cur?.display ?? '' : '');
    setDisabled(device, !info || !usable);
    const d = displays.find((x) => x.name === cur?.display);
    const views = d?.views ?? [];
    options(view, views.length ? views.map((v) => ({ value: v, label: v === d?.defaultView ? t('{name} (default)', { name: v }) : v })) : [{ value: '', label: cur?.view || t('No config read') }]);
    setValue(view, info ? cur?.view ?? '' : '');
    setDisabled(view, !info || !usable);

    const names = info?.looks ?? [];
    const on = new Set(cur?.looks ?? []);
    patchList(looks, names, {
      key: (n) => `look:${n}`,
      create: (n) => {
        const row = el(`<label class="fsh-img-look"><input type="checkbox"><span class="fsh-img-look-name" data-no-i18n></span></label>`);
        q<HTMLInputElement>(row, 'input').dataset.look = n;
        setText(q(row, '.fsh-img-look-name'), n);
        return row;
      },
      update: (row, n) => {
        const box = q<HTMLInputElement>(row, 'input');
        setChecked(box, on.has(n));
        setDisabled(box, !usable);
      },
    });
    if (!looks.contains(looksNone)) looks.appendChild(looksNone);
    setText(looksNone, info ? t('This config has no looks.') : '');
    setHidden(looksNone, names.length > 0);
    setText(looksCount, names.length ? `${on.size} / ${names.length}` : '');

    sec.setModified(store.style.tone !== DEFAULT_TONE, why);
  }

  paintRecent(recentConfigs());
  paint();
  const offs = [store.onChange(paint), ws.client.onState(paint), ws.client.onCatalogue(paint)];
  return () => { for (const off of offs) off(); };
}
