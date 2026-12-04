import type { Workspace } from '../context';
import { parseCount, parseProblems, parseState, type ConfigState, type Count, type Problem } from './model';

export const CONFIG_CMD = {
  get: 'config.get',
  check: 'config.check',
  list: 'config.list',
  select: 'config.select',
  addOption: 'config.add_option',
  setOption: 'config.set_option',
  removeOption: 'config.remove_option',
  moveOption: 'config.move_option',
  addChoice: 'config.add_choice',
  setChoice: 'config.set_choice',
  removeChoice: 'config.remove_choice',
  moveChoice: 'config.move_choice',
  addRule: 'config.add_rule',
  removeRule: 'config.remove_rule',
  renderAll: 'config.render_all',
} as const;

const SHAPE_KEY = 'formshot.configurator.shape';

export interface Shape { options: number; chips: number[]; rules: number }

export function rememberedShape(): Shape {
  try {
    const raw = JSON.parse(localStorage.getItem(SHAPE_KEY) ?? 'null') as Partial<Shape> | null;
    const chips = Array.isArray(raw?.chips) ? raw.chips.filter((n): n is number => typeof n === 'number').slice(0, 24) : [];
    return { options: Math.min(24, Math.max(0, Number(raw?.options) || 0)), chips, rules: Math.min(24, Math.max(0, Number(raw?.rules) || 0)) };
  } catch {
    return { options: 2, chips: [3, 3], rules: 1 };
  }
}

function keepShape(s: ConfigState): void {
  const shape: Shape = { options: s.options.length, chips: s.options.map((o) => o.choices.length), rules: s.rules.length };
  try { localStorage.setItem(SHAPE_KEY, JSON.stringify(shape)); } catch { return; }
}

const EMPTY: ConfigState = { options: [], rules: [], name: '', valid: true };

export class ConfigStore {
  state: ConfigState = EMPTY;
  problems: Problem[] = [];
  count: Count = { total: 0, complete: true };
  loaded = false;
  error = '';
  private revision = -1;
  private loading = false;
  private again = false;
  private visible = false;
  private readonly fns = new Set<() => void>();
  private readonly offs: Array<() => void>;

  constructor(private readonly ws: Workspace) {
    const follow = (): void => {
      const rev = ws.client.summary?.revision ?? -1;
      if (rev !== this.revision) void this.reload();
    };
    this.offs = [ws.client.onSummary(follow), ws.client.onCatalogue(() => void this.reload())];
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  available(): boolean { return this.ws.canRun(CONFIG_CMD.get); }

  setVisible(on: boolean): void {
    if (on === this.visible) return;
    this.visible = on;
    if (on && this.revision !== (this.ws.client.summary?.revision ?? -1)) void this.reload();
  }

  async reload(): Promise<void> {
    if (!this.visible) return;
    if (this.loading) { this.again = true; return; }
    if (!this.available()) { this.emit(); return; }
    this.loading = true;
    const rev = this.ws.client.summary?.revision ?? -1;
    try {
      const [state, check, list] = await Promise.all([
        this.ws.client.dispatch(CONFIG_CMD.get, {}),
        this.ws.canRun(CONFIG_CMD.check) ? this.ws.client.dispatch(CONFIG_CMD.check, {}) : Promise.resolve({}),
        this.ws.canRun(CONFIG_CMD.list) ? this.ws.client.dispatch(CONFIG_CMD.list, { limit: 1 }) : Promise.resolve({}),
      ]);
      this.state = parseState(state);
      this.problems = parseProblems(check);
      this.count = parseCount(list);
      this.revision = rev;
      this.loaded = true;
      this.error = '';
      keepShape(this.state);
    } catch (err) {
      this.error = err instanceof Error ? err.message : String(err);
    } finally {
      this.loading = false;
    }
    this.emit();
    if (this.again) { this.again = false; void this.reload(); }
  }

  async fetchState(): Promise<ConfigState> {
    return parseState(await this.ws.client.dispatch(CONFIG_CMD.get, {}));
  }

  dispose(): void { for (const off of this.offs) off(); this.fns.clear(); }

  private emit(): void { for (const fn of this.fns) fn(); }
}
