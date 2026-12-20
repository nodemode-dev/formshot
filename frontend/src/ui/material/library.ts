import { Dialog } from '../../shell/dialog';
import { el, escapeHtml, q, setDisabled, setText, setTitle } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { glyph } from './glyphs';
import type { Section } from './list';
import { keyArg } from './model';
import { CMD, type MaterialStore } from './store';

export interface LibraryHost { current(): string | null }

const CATEGORIES = ['Metal', 'Plastic', 'Glass', 'Paint', 'Rubber', 'Fabric', 'Wood', 'Stone', 'Ceramic', 'Liquid', 'Gem', 'Emissive', 'Skin', 'Eye', 'Generic'];

export function mountLibraryHook(host: HTMLElement, ws: Workspace, store: MaterialStore, page: LibraryHost): Section {
  const root = el(`<div class="fsh-mat-lib">
<button type="button" class="fsh-btn is-sm fsh-mat-lib-save">${glyph('bookmark', 14)}<span>Save to library</span></button>
<span class="fsh-mat-lib-why"></span>
</div>`);
  host.appendChild(root);
  const save = q<HTMLButtonElement>(root, '.fsh-mat-lib-save');
  const why = q(root, '.fsh-mat-lib-why');

  const reason = (): string => {
    const row = store.row(page.current());
    if (!row) return t('Pick a material first');
    if (ws.client.state !== 'ready') return ws.why(CMD.librarySave);
    if (!ws.client.has(CMD.librarySave)) return t('Saving to the library needs an engine with library.save.');
    return '';
  };

  const update = (): void => {
    const r = reason();
    setDisabled(save, r !== '');
    setTitle(save, r || t('Keep this material as a preset in your library'));
    setText(why, store.row(page.current()) ? r : '');
  };

  const open = (): void => {
    const key = page.current();
    const row = store.row(key);
    if (!key || !row || reason()) return;
    const category = store.type(row.typeId)?.category ?? 'Generic';
    const d = new Dialog('Save to library');
    const cats = [...new Set([category, ...CATEGORIES])];
    d.body.appendChild(el(`<div class="fsh-mat-lib-form">
<label class="fsh-mat-lib-field"><span>Name</span><input class="fsh-input fsh-mat-lib-name" type="text" spellcheck="false" autocomplete="off" data-no-i18n></label>
<label class="fsh-mat-lib-field"><span>Category</span><select class="fsh-input fsh-mat-lib-cat">${cats.map((c) => `<option value="${escapeHtml(c)}">${escapeHtml(t(c))}</option>`).join('')}</select></label>
</div>`));
    const name = q<HTMLInputElement>(d.body, '.fsh-mat-lib-name');
    const cat = q<HTMLSelectElement>(d.body, '.fsh-mat-lib-cat');
    name.value = row.name;
    cat.value = category;
    const go = async (): Promise<void> => {
      const text = name.value.trim();
      if (!text) { name.focus(); return; }
      d.close();
      const out = await ws.run(CMD.librarySave, { material: keyArg(key), name: text, category: cat.value });
      if (out !== undefined) toast(t('Saved {name} to your library', { name: text }));
    };
    name.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); void go(); } });
    d.action('Cancel', () => d.close());
    d.action('Save', go, 'primary');
    d.open();
  };

  save.addEventListener('click', open);
  update();
  const offs = [store.onChange(update), ws.client.onState(update), ws.client.onCatalogue(update)];
  return { update, dispose: () => { for (const off of offs) off(); } };
}
