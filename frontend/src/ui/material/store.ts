import { api } from '../../shell/api';
import type { Workspace } from '../context';
import {
  deepMerge, parseMaterial, parseTextures, parseTypes, signature, uses,
  type MaterialDoc, type MaterialRow, type MaterialType, type Metal, type TextureInfo,
} from './model';
import { readStoredZip } from './zip';

export const CMD = {
  types: 'material.types',
  get: 'material.get',
  create: 'material.create',
  rename: 'material.rename',
  remove: 'material.remove',
  assign: 'material.assign',
  setParams: 'material.set_params',
  setType: 'material.set_type',
  setSlot: 'material.set_slot',
  clearSlot: 'material.clear_slot',
  setGraph: 'material.set_graph',
  preview: 'material.preview_maps',
  barrier: 'history.barrier',
  librarySave: 'library.save',
} as const;

const QUIET = /^(scene\.(summary|meshes|mesh_data)|render\.|view\.|camera\.|selection\.|app\.|history\.(barrier|begin_group)|file\.(snapshot|export_image|export_model|save|recover_list)|material\.(types|node_kinds|program|preview_maps|get)|import\.(probe|status))/;
const CHANGE_EVENTS = ['scene.changed', 'document.changed', 'history.changed', 'hello', 'resync', 'ui.workspace.loaded'];
const READ_DELAY_MS = 90;

export class MaterialStore {
  types: MaterialType[] = [];
  metals: Metal[] = [];
  rows: MaterialRow[] = [];
  textures = new Map<string, TextureInfo>();
  error = '';
  private docs = new Map<string, MaterialDoc>();
  private sigs = new Map<string, string>();
  private fns = new Set<() => void>();
  private holds = 0;
  private epoch = 0;
  private stale = true;
  private visible = false;
  private reading = false;
  private again = false;
  private timer: number | undefined;
  private typesFor: unknown = null;
  private contentRevision = '';
  private rowsKey = '';

  constructor(private readonly ws: Workspace) {
    const { client, ctx } = ws;
    client.onSummary(() => this.summaryChanged());
    client.onCatalogue(() => { void this.loadTypes(); this.markStale(); });
    client.onState(() => { if (client.state === 'ready') { void this.loadTypes(); this.markStale(); } });
    client.onDispatch((n) => {
      if (QUIET.test(n.name) || client.entry(n.name)?.mutates === false) return;
      if (n.change === 'none') client.scheduleRefresh();
      this.markStale();
    });
    for (const type of CHANGE_EVENTS) ctx.events.on(type, () => this.markStale());
    this.summaryChanged();
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  type(id: string): MaterialType | null { return this.types.find((t) => t.id === id) ?? null; }
  doc(key: string | null): MaterialDoc | null { return key === null ? null : this.docs.get(key) ?? null; }
  sig(key: string): string { return this.sigs.get(key) ?? ''; }
  row(key: string | null): MaterialRow | null { return this.rows.find((r) => r.key === key) ?? null; }
  hasDocs(): boolean { return this.docs.size > 0 || this.rows.length === 0; }

  setVisible(on: boolean): void {
    this.visible = on;
    if (on && this.stale) this.schedule();
  }

  markStale(): void {
    this.stale = true;
    this.schedule();
  }

  hold(): () => void {
    this.holds++;
    this.epoch++;
    let released = false;
    return () => {
      if (released) return;
      released = true;
      this.holds--;
      this.markStale();
    };
  }

  patchParams(key: string, values: Record<string, unknown>): void {
    const d = this.docs.get(key);
    if (!d) return;
    this.epoch++;
    d.params = { ...d.params, ...values };
    this.commit(d);
  }

  patchSlot(key: string, input: string, slot: Record<string, unknown> | null): void {
    const d = this.docs.get(key);
    if (!d) return;
    this.epoch++;
    const next = { ...d.slots };
    if (slot === null) delete next[input];
    else next[input] = deepMerge(next[input] ?? {}, slot);
    d.slots = next;
    this.commit(d);
  }

  private commit(d: MaterialDoc): void {
    this.sigs.set(d.key, signature(d));
    this.emit();
  }

  private emit(): void { for (const fn of this.fns) fn(); }

  private summaryChanged(): void {
    const s = this.ws.client.summary;
    const counts = uses(s?.nodes ?? []);
    const rows: MaterialRow[] = (s?.materials ?? []).map((m) => {
      const key = String(m.key ?? '');
      return { key, name: typeof m.name === 'string' ? m.name : key, typeId: typeof m.type_id === 'string' ? m.type_id : 'generic', uses: counts.get(key) ?? 0 };
    }).filter((r) => r.key !== '');
    const rowsKey = JSON.stringify(rows);
    if (rowsKey === this.rowsKey) { this.emit(); return; }
    const keysBefore = this.rows.map((r) => r.key).join(',');
    this.rowsKey = rowsKey;
    this.rows = rows;
    for (const r of rows) {
      const d = this.docs.get(r.key);
      if (d && (d.name !== r.name || d.typeId !== r.typeId)) this.stale = true;
    }
    if (keysBefore !== rows.map((r) => r.key).join(',')) this.stale = true;
    this.emit();
    if (this.stale) this.schedule();
  }

  private async loadTypes(): Promise<void> {
    const { client } = this.ws;
    if (client.state !== 'ready' || !client.has(CMD.types)) return;
    const token = client.entry(CMD.types);
    if (token === this.typesFor && this.types.length) return;
    this.typesFor = token;
    try {
      const parsed = parseTypes(await client.dispatch(CMD.types, {}));
      this.types = parsed.types;
      this.metals = parsed.metals;
      this.emit();
    } catch (err) {
      this.typesFor = null;
      this.error = err instanceof Error ? err.message : String(err);
      this.emit();
    }
  }

  private schedule(): void {
    if (!this.visible || this.holds > 0) return;
    window.clearTimeout(this.timer);
    this.timer = window.setTimeout(() => { void this.read(); }, READ_DELAY_MS);
  }

  private async read(): Promise<void> {
    if (!this.stale || !this.visible || this.holds > 0) return;
    if (this.reading) { this.again = true; return; }
    const { client } = this.ws;
    if (client.state !== 'ready') return;
    this.reading = true;
    this.stale = false;
    const epoch = this.epoch;
    try {
      const got = client.has(CMD.get) ? await this.readByCommand() : await this.readSnapshot();
      if (got && epoch === this.epoch && this.holds === 0) this.apply(got.docs, got.textures);
      else if (got) this.stale = true;
      if (this.error) { this.error = ''; this.emit(); }
    } catch (err) {
      this.error = err instanceof Error ? err.message : String(err);
      this.emit();
    } finally {
      this.reading = false;
      if (this.again || this.stale) { this.again = false; this.schedule(); }
    }
  }

  private async readByCommand(): Promise<{ docs: Map<string, MaterialDoc>; textures: Map<string, TextureInfo> }> {
    const docs = new Map<string, MaterialDoc>();
    const textures = new Map<string, TextureInfo>();
    for (const r of this.rows) {
      const raw = await this.ws.client.dispatch<Record<string, unknown>>(CMD.get, { key: Number(r.key) });
      const d = parseMaterial(r.key, raw);
      if (d) docs.set(r.key, d);
      const tex = raw && typeof raw === 'object' ? (raw.textures_info ?? raw.texture_refs) : undefined;
      for (const [k, v] of parseTextures(tex)) textures.set(k, v);
    }
    return { docs, textures };
  }

  private async readSnapshot(): Promise<{ docs: Map<string, MaterialDoc>; textures: Map<string, TextureInfo> } | null> {
    const res = await fetch(api.url('/api/engine/snapshot'), { cache: 'no-store' });
    if (!res.ok) throw new Error(`The material settings could not be read (${res.status})`);
    const revision = res.headers.get('X-Formshot-Content-Revision') ?? '';
    if (revision && revision === this.contentRevision && this.docs.size) return null;
    const members = readStoredZip(await res.arrayBuffer(), (n) => n === 'scene.json' || /^materials\/\d+\.json$/.test(n));
    const text = new TextDecoder();
    const docs = new Map<string, MaterialDoc>();
    let textures = new Map<string, TextureInfo>();
    for (const m of members) {
      const value: unknown = JSON.parse(text.decode(m.bytes));
      if (m.name === 'scene.json') {
        textures = parseTextures((value as Record<string, unknown> | null)?.textures);
        continue;
      }
      const key = m.name.slice('materials/'.length, -'.json'.length);
      const d = parseMaterial(key, value);
      if (d) docs.set(key, d);
    }
    this.contentRevision = revision;
    return { docs, textures };
  }

  private apply(docs: Map<string, MaterialDoc>, textures: Map<string, TextureInfo>): void {
    let changed = false;
    for (const key of [...this.docs.keys()]) if (!docs.has(key)) { this.docs.delete(key); this.sigs.delete(key); changed = true; }
    for (const [key, d] of docs) {
      const sig = signature(d);
      const old = this.docs.get(key);
      if (old && this.sigs.get(key) === sig && old.name === d.name) continue;
      this.docs.set(key, d);
      this.sigs.set(key, sig);
      changed = true;
    }
    const texKey = JSON.stringify([...textures.values()]);
    if (texKey !== JSON.stringify([...this.textures.values()])) { this.textures = textures; changed = true; }
    if (changed) this.emit();
  }
}
