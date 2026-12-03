import { el, q, setDisabled, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { openGraphEditor } from '../graph';
import { glyph } from './glyphs';
import type { Section } from './list';
import { fieldLabel } from './model';
import type { MaterialStore } from './store';

export interface GraphHost { current(): string | null }

export function mountGraph(host: HTMLElement, ws: Workspace, store: MaterialStore, page: GraphHost): Section {
  const root = el(`<div class="fsh-mat-graph">
<div class="fsh-mat-graph-text"><span class="fsh-mat-graph-state"></span><span class="fsh-mat-graph-drives"></span></div>
<button type="button" class="fsh-btn is-sm fsh-mat-graph-edit">${glyph('graph', 14)}<span>Edit graph</span></button>
</div>`);
  host.appendChild(root);
  const state = q(root, '.fsh-mat-graph-state');
  const drives = q(root, '.fsh-mat-graph-drives');
  const edit = q<HTMLButtonElement>(root, '.fsh-mat-graph-edit');

  const update = (): void => {
    const key = page.current();
    const row = store.row(key);
    const d = store.doc(key);
    const type = store.type(d?.typeId ?? row?.typeId ?? '');
    const g = d?.graph ?? null;
    setText(state, !row ? '' : !d ? t('Reading the material') : g
      ? (g.nodes === 1 ? t('A graph of 1 node') : t('A graph of {n} nodes', { n: g.nodes }))
      : type?.needsGraph ? t('No graph. This type looks right only with its graph; reset to type to get it back.') : t('No graph'));
    const names = (g?.outputs ?? []).map((o) => t(fieldLabel(o)));
    setText(drives, names.length ? t('Drives {inputs}', { inputs: names.join(', ') }) : g ? t('Drives no input yet') : '');
    setDisabled(edit, !row);
    setTitle(edit, row ? t('Open the node editor for this material') : '');
  };

  edit.addEventListener('click', () => {
    const key = page.current();
    if (key) openGraphEditor(ws, key);
  });

  update();
  const offs = [store.onChange(update), ws.client.onState(update)];
  return { update, dispose: () => { for (const off of offs) off(); } };
}
