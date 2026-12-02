import { setText } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import type { Catalogue, Graph } from './model';
import { GraphSource, type TextureInfo } from './source';
import { EditorWindow } from './window';

export class GraphEditor {
  readonly win: EditorWindow;
  readonly source: GraphSource;
  material: string | null = null;
  cat: Catalogue | null = null;
  graph: Graph | null = null;
  textures: TextureInfo[] = [];
  private opening = 0;

  constructor(readonly ws: Workspace) {
    this.win = new EditorWindow(ws.ctx.slots.overlayRoot);
    this.source = new GraphSource(ws);
    this.win.root.addEventListener('keydown', (e) => this.key(e));
  }

  async open(material: string): Promise<void> {
    const token = ++this.opening;
    if (this.win.open && this.material === material) { this.focus(); return; }
    try {
      const cat = await this.source.catalogue();
      const data = await this.source.read(material);
      if (token !== this.opening) return;
      this.cat = cat;
      this.material = material;
      this.graph = data.graph;
      this.textures = data.textures;
      this.win.setTitle(data.name ? t('Node editor: {name}', { name: data.name }) : t('Node editor'));
      setText(this.win.status, '');
      this.win.show();
      this.focus();
    } catch (err) {
      this.ws.ctx.toast(t('The node editor could not open: {reason}', { reason: err instanceof Error ? err.message : String(err) }), 'error');
    }
  }

  focus(): void { this.win.body.focus(); }

  private key(e: KeyboardEvent): void {
    if (e.key === 'Escape' && !e.defaultPrevented) {
      e.preventDefault();
      e.stopPropagation();
      this.win.close();
    }
  }
}
