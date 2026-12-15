import { api } from '../../shell/api';
import { el, patchList, q, setDisabled, setHidden, setText, setValue } from '../../shell/dom';
import type { BlockEnv, Row } from '../../shell/settings-pages';
import { t } from '../../i18n';

export interface Provider { id: string; kind: 'preset' | 'custom'; name: string; base_url: string; model: string; key_ref: string }
export interface ProviderList { active: string; list: Provider[] }
interface KeyView { id: string; present: boolean; last4: string | null; error?: string }
interface View { providers: ProviderList; assistant: { enabled: boolean }; keys: KeyView[]; where: string }

const LOCAL_PRESETS = new Set(['ollama', 'lmstudio']);

function field(label: string, control: string): HTMLElement {
  const root = el(`<label class="fsh-settings-field"><span class="fsh-settings-text"><span class="fsh-settings-name"></span></span>${control}</label>`);
  setText(q(root, '.fsh-settings-name'), t(label));
  return root;
}

export function readProviders(): Promise<View> {
  return api.cmd<View>('providers.get');
}

export function providersBlock(env: BlockEnv): Row {
  const root = el('<div class="fsh-settings-stack fsh-providers"></div>');
  const pick = field('Provider', '<select class="fsh-input fsh-settings-select" translate="no"></select>');
  const name = field('Name', '<input class="fsh-input fsh-settings-textbox" type="text" spellcheck="false" maxlength="80" data-no-i18n>');
  const address = field('Address', '<input class="fsh-input fsh-settings-textbox" type="text" spellcheck="false" data-no-i18n>');
  const model = field('Model', '<input class="fsh-input fsh-settings-textbox" type="text" spellcheck="false" list="fsh-provider-models" data-no-i18n>');
  const key = field('Key', '<input class="fsh-input fsh-settings-textbox" type="password" autocomplete="off" spellcheck="false" data-no-i18n>');
  const actions = el(`<div class="fsh-providers-actions">
  <button type="button" class="fsh-btn is-sm" data-a="save-key">Save key</button>
  <button type="button" class="fsh-btn is-sm" data-a="clear-key">Remove key</button>
  <button type="button" class="fsh-btn is-sm" data-a="models">List models</button>
  <button type="button" class="fsh-btn is-sm" data-a="add">Add your own provider</button>
  <button type="button" class="fsh-btn is-sm" data-a="remove">Remove this provider</button>
</div>`);
  const status = el('<p class="fsh-settings-note fsh-providers-status" role="status"></p>');
  const where = el('<p class="fsh-settings-note fsh-providers-where"></p>');
  const listed = el('<datalist id="fsh-provider-models"></datalist>');
  root.append(pick, name, address, model, key, actions, status, where, listed);
  const sel = q<HTMLSelectElement>(pick, 'select');
  const nameBox = q<HTMLInputElement>(name, 'input');
  const addressBox = q<HTMLInputElement>(address, 'input');
  const modelBox = q<HTMLInputElement>(model, 'input');
  const keyBox = q<HTMLInputElement>(key, 'input');
  const button = (a: string): HTMLButtonElement => q<HTMLButtonElement>(actions, `[data-a="${a}"]`);
  keyBox.placeholder = t('Paste the key here');
  sel.setAttribute('aria-label', t('Provider'));

  let view: View | null = null;
  let asked = false;
  let note = '';
  env.onClose(() => { asked = false; });

  const current = (): Provider | undefined => view?.providers.list.find((p) => p.id === view?.providers.active);
  const keyOf = (id: string): KeyView | undefined => view?.keys.find((k) => k.id === id);

  const paint = (): void => {
    const p = current();
    patchList(sel, view?.providers.list ?? [], {
      key: (x) => x.id,
      create: (x) => { const o = document.createElement('option'); o.value = x.id; setText(o, x.name || x.id); return o; },
      update: (o, x) => setText(o, x.name || x.id),
    });
    if (p) setValue(sel, p.id);
    const custom = p?.kind === 'custom';
    setHidden(name, !custom);
    setHidden(button('remove'), !custom);
    setValue(nameBox, p?.name ?? '');
    setValue(addressBox, p?.base_url ?? '');
    addressBox.readOnly = !(custom || (p && LOCAL_PRESETS.has(p.id)));
    setValue(modelBox, p?.model ?? '');
    const k = p ? keyOf(p.id) : undefined;
    const keyText = k?.error ?? (k?.present ? (k.last4 ? t('A key is saved, ending in {last4}', { last4: k.last4 }) : t('A key is saved')) : t('No key saved'));
    setText(status, note || keyText);
    setDisabled(button('clear-key'), !k?.present);
    for (const box of [sel, nameBox, addressBox, modelBox, keyBox]) setDisabled(box, !view);
    setText(where, view?.where ?? '');
  };

  const fail = (err: unknown): void => { note = err instanceof Error ? err.message : String(err); paint(); };
  const take = (v: View): void => { view = v; paint(); env.sync(); };
  const save = (change: (list: ProviderList) => void): void => {
    if (!view) return;
    const next: ProviderList = { active: view.providers.active, list: view.providers.list.map((p) => ({ ...p })) };
    change(next);
    note = '';
    void api.cmd<View>('providers.save', { value: next }).then(take, fail);
  };
  const edit = (prop: 'name' | 'base_url' | 'model', value: string): void => save((list) => {
    const p = list.list.find((x) => x.id === list.active);
    if (p) p[prop] = value.trim();
  });

  sel.addEventListener('change', () => { note = ''; save((list) => { list.active = sel.value; }); });
  nameBox.addEventListener('change', () => edit('name', nameBox.value));
  addressBox.addEventListener('change', () => edit('base_url', addressBox.value));
  modelBox.addEventListener('change', () => edit('model', modelBox.value));
  button('save-key').addEventListener('click', () => {
    const p = current();
    if (!p || !keyBox.value.trim()) return;
    void api.cmd<View>('providers.key', { id: p.id, key: keyBox.value }).then((v) => { keyBox.value = ''; note = ''; take(v); }, fail);
  });
  button('clear-key').addEventListener('click', () => {
    const p = current();
    if (p) void api.cmd<View>('providers.key', { id: p.id, key: '' }).then((v) => { note = ''; take(v); }, fail);
  });
  button('models').addEventListener('click', () => {
    const p = current();
    if (!p) return;
    void api.cmd<{ models: string[] }>('providers.models', { id: p.id }).then((r) => {
      patchList(listed, r.models, {
        key: (m) => m,
        create: (m) => { const o = document.createElement('option'); o.value = m; return o; },
        update: () => undefined,
      });
      note = t('{count} models found', { count: r.models.length });
      paint();
      modelBox.focus();
    }, fail);
  });
  button('add').addEventListener('click', () => save((list) => {
    let n = 1;
    while (list.list.some((p) => p.id === `custom-${n}`)) n += 1;
    const id = `custom-${n}`;
    list.list.push({ id, kind: 'custom', name: t('My provider'), base_url: '', model: '', key_ref: `provider:${id}` });
    list.active = id;
  }));
  button('remove').addEventListener('click', () => {
    const p = current();
    if (!p || p.kind !== 'custom') return;
    const drop = (): void => save((list) => {
      list.list = list.list.filter((x) => x.id !== p.id);
      list.active = list.list[0]?.id ?? '';
    });
    if (keyOf(p.id)?.present) void api.cmd<View>('providers.key', { id: p.id, key: '' }).then(drop, fail);
    else drop();
  });

  return {
    el: root,
    sync: () => {
      paint();
      if (asked || !env.isOpen()) return;
      asked = true;
      void readProviders().then((v) => { view = v; note = ''; paint(); }, fail);
    },
  };
}
