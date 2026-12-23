import '../character/character.css';
import { escapeHtml, q, setDisabled, setText } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { createdId, lightsOf, type StudioKind } from './model';
import { Popover } from './popover';
import { numberRow, selectRow, toggleRow, type Control } from './rows';

export const STUDIO_CMD = 'studio.add_light';

export const STUDIO_NAMES: Record<StudioKind, string> = { softbox: 'Softbox', key_disk: 'Key disk', close_light: 'Close light', flag: 'Flag' };

const PLACE: Record<StudioKind, [number, number]> = { softbox: [35, 25], key_disk: [0, 30], close_light: [-20, 5], flag: [90, 0] };

interface Form { kind: StudioKind; azimuth: number; elevation: number; autoDistance: boolean; distance: number; grid: boolean; block: string; at: number; selected: boolean }

export class StudioAdd {
  private readonly pop: Popover;
  private readonly title: HTMLElement;
  private readonly note: HTMLElement;
  private readonly addBtn: HTMLButtonElement;
  private readonly form: Form = { kind: 'softbox', azimuth: 35, elevation: 25, autoDistance: true, distance: 1, grid: false, block: '', at: 0.5, selected: false };
  private readonly az: Control<number>;
  private readonly elev: Control<number>;
  private readonly auto: Control<boolean>;
  private readonly dist: Control<number>;
  private readonly grid: Control<boolean>;
  private readonly block: Control<string>;
  private readonly blockSelect: HTMLSelectElement;
  private readonly at: Control<number>;
  private readonly sel: Control<boolean>;

  constructor(private readonly ws: Workspace, private readonly added: (id: string) => void) {
    this.pop = new Popover('fsh-lit-picker fsh-lit-studio', t('Studio light'));
    this.pop.root.innerHTML = `<p class="fsh-lit-pop-title"></p><div class="fsh-lit-fields"></div><p class="fsh-chr-note" role="status" data-no-i18n></p><div class="fsh-chr-actions"><button type="button" class="fsh-btn is-sm is-primary">${escapeHtml(t('Add'))}</button></div>`;
    this.title = q(this.pop.root, '.fsh-lit-pop-title');
    this.note = q(this.pop.root, '.fsh-chr-note');
    const f = q(this.pop.root, '.fsh-lit-fields');
    this.az = numberRow(f, { label: 'Azimuth', min: -180, max: 180, step: 1, unit: '°', onCommit: (v) => { this.form.azimuth = v; } });
    this.elev = numberRow(f, { label: 'Elevation', min: -89, max: 89, step: 1, unit: '°', onCommit: (v) => { this.form.elevation = v; } });
    this.auto = toggleRow(f, 'Distance sized to the subject', (v) => { this.form.autoDistance = v; this.paint(); });
    this.dist = numberRow(f, { label: 'Distance', min: 0.01, max: 1000, step: 0.01, unit: 'm', onCommit: (v) => { this.form.distance = v; } });
    this.grid = toggleRow(f, 'Grid', (v) => { this.form.grid = v; });
    this.block = selectRow(f, 'Cuts the light', [['', 'None']], (v) => { this.form.block = v; this.paint(); });
    this.blockSelect = q<HTMLSelectElement>(this.block.root, 'select');
    this.at = numberRow(f, { label: 'Way to the subject', min: 0.05, max: 0.95, step: 0.05, onCommit: (v) => { this.form.at = v; } });
    this.sel = toggleRow(f, 'Selected parts are the subject', (v) => { this.form.selected = v; });
    this.addBtn = q<HTMLButtonElement>(this.pop.root, '.fsh-chr-actions button');
    this.addBtn.addEventListener('click', () => void this.add());
  }

  open(kind: StudioKind, anchor: HTMLElement): void {
    const [az, elev] = PLACE[kind];
    Object.assign(this.form, { kind, azimuth: az, elevation: elev, grid: false, block: '', at: 0.5 });
    setText(this.title, t(STUDIO_NAMES[kind]));
    setText(this.note, '');
    const lights = lightsOf(this.ws.client.summary);
    const items = [['', t('None')], ...lights.map((l) => [l.key, l.name] as const)];
    this.blockSelect.innerHTML = items.map(([v, l]) => `<option value="${escapeHtml(v)}">${escapeHtml(l)}</option>`).join('');
    this.paint();
    this.pop.open(anchor);
  }

  close(): void { this.pop.close(); }
  dispose(): void { this.pop.dispose(); }

  private paint(): void {
    const f = this.form;
    this.az.set(f.azimuth);
    this.elev.set(f.elevation);
    this.auto.set(f.autoDistance);
    this.dist.set(f.distance);
    this.dist.show(!f.autoDistance);
    this.grid.set(f.grid);
    this.grid.show(f.kind === 'softbox');
    this.block.set(f.block);
    this.block.show(f.kind === 'flag');
    this.at.set(f.at);
    this.at.show(f.kind === 'flag' && f.block !== '');
    this.sel.set(f.selected);
    const ok = this.ws.canRun(STUDIO_CMD);
    setDisabled(this.addBtn, !ok);
    this.addBtn.title = ok ? '' : this.ws.why(STUDIO_CMD);
  }

  private async add(): Promise<void> {
    const f = this.form;
    const args: Record<string, unknown> = { kind: f.kind, azimuth: f.azimuth, elevation: f.elevation };
    if (!f.autoDistance) args.distance = f.distance;
    if (f.kind === 'softbox' && f.grid) args.grid = true;
    if (f.kind === 'flag' && f.block) { args.block = Number(f.block); args.at = f.at; }
    if (f.selected) {
      const ids = this.ws.client.summary?.selection ?? [];
      if (!ids.length) { setText(this.note, t('Select the subject first')); return; }
      args.nodes = ids.map(Number);
    }
    setDisabled(this.addBtn, true);
    try {
      const out = await this.ws.client.dispatch(STUDIO_CMD, args);
      const id = createdId(out);
      this.pop.close();
      if (id) this.added(id);
    } catch (err) {
      setText(this.note, err instanceof Error ? err.message : String(err));
    } finally {
      setDisabled(this.addBtn, false);
    }
  }
}
