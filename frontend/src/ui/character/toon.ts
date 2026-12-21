import '../graph/graph.css';
import '../lighting/lighting.css';
import './character.css';
import { el, escapeHtml, setDisabled } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';
import { EditorWindow } from '../graph/window';
import { colourRow, numberRow, toggleRow } from '../lighting/rows';
import { buttons, errorText, heading, hexToLinear, isObj, note } from './common';

export const TOON_CMD = { head: 'toon.head', outlines: 'toon.outlines' } as const;

export function addToonHead(ws: Workspace, opts: { colour?: string; height?: number; lit?: boolean } = {}): Promise<unknown> {
  const args: Record<string, unknown> = { lit: opts.lit === true };
  if (opts.colour) args.colour = hexToLinear(opts.colour);
  if (opts.height) args.params = { height_m: opts.height };
  return ws.client.dispatch(TOON_CMD.head, args);
}

export class ToonWindow {
  private readonly win: EditorWindow;
  private readonly head = { colour: '#f2c9a8', height: 0.23, lit: false };
  private readonly ink = { widthMm: 1.5, crease: 50, colour: '#1a1414', silhouettes: true, creases: true, boundaries: true, selected: false };
  private readonly addBtn: HTMLButtonElement;
  private readonly drawBtn: HTMLButtonElement;
  private readonly clearBtn: HTMLButtonElement;
  private readonly sayHead: (text: string, bad?: boolean) => void;
  private readonly sayInk: (text: string, bad?: boolean) => void;

  constructor(host: HTMLElement, private readonly ws: Workspace) {
    this.win = new EditorWindow(host, 'formshot.toon.window', 'fsh-toon-title');
    this.win.root.classList.add('fsh-chr-win');
    this.win.setTitle(t('Toon'));
    const body = el('<div class="fsh-chr-win-body"></div>');
    this.win.body.appendChild(body);

    const headBox = el('<section class="fsh-lit-fields"></section>');
    body.appendChild(headBox);
    heading(headBox, 'Stylised head');
    headBox.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t('A drawn head with flat toon colours, a painted mouth and eyes, as one group you can move and outline.'))}</p>`));
    colourRow(headBox, 'Skin colour', () => undefined, (hex) => { this.head.colour = hex; }).set(this.head.colour);
    numberRow(headBox, { label: 'Head height', min: 0.05, max: 2, step: 0.01, unit: 'm', onCommit: (v) => { this.head.height = v; } }).set(this.head.height);
    toggleRow(headBox, 'Shade with the scene light', (v) => { this.head.lit = v; }).set(this.head.lit);
    this.sayHead = note(headBox);
    this.addBtn = buttons(headBox, [['add', 'Add toon head', true]]).add;
    this.addBtn.addEventListener('click', () => void this.addHead());

    const inkBox = el('<section class="fsh-lit-fields"></section>');
    body.appendChild(inkBox);
    heading(inkBox, 'Outlines');
    inkBox.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t('Ink lines as the active camera sees the parts. Draw them again after moving the camera.'))}</p>`));
    numberRow(inkBox, { label: 'Line width', min: 0.1, max: 50, step: 0.1, unit: 'mm', onCommit: (v) => { this.ink.widthMm = v; } }).set(this.ink.widthMm);
    numberRow(inkBox, { label: 'Crease angle', min: 0, max: 180, step: 1, unit: '°', onCommit: (v) => { this.ink.crease = v; } }).set(this.ink.crease);
    colourRow(inkBox, 'Ink colour', () => undefined, (hex) => { this.ink.colour = hex; }).set(this.ink.colour);
    toggleRow(inkBox, 'Silhouettes', (v) => { this.ink.silhouettes = v; }).set(true);
    toggleRow(inkBox, 'Creases', (v) => { this.ink.creases = v; }).set(true);
    toggleRow(inkBox, 'Open edges', (v) => { this.ink.boundaries = v; }).set(true);
    toggleRow(inkBox, 'Selected parts only', (v) => { this.ink.selected = v; }).set(false);
    this.sayInk = note(inkBox);
    const act = buttons(inkBox, [['clear', 'Clear outlines'], ['draw', 'Draw outlines', true]]);
    this.drawBtn = act.draw;
    this.clearBtn = act.clear;
    this.drawBtn.addEventListener('click', () => void this.outlines(false));
    this.clearBtn.addEventListener('click', () => void this.outlines(true));
  }

  get open(): boolean { return this.win.open; }
  close(): void { this.win.close(); }
  show(): void { this.win.show(); this.update(); }

  update(): void {
    setDisabled(this.addBtn, !this.ws.canRun(TOON_CMD.head));
    const ink = this.ws.canRun(TOON_CMD.outlines);
    setDisabled(this.drawBtn, !ink);
    setDisabled(this.clearBtn, !ink);
  }

  private async addHead(): Promise<void> {
    setDisabled(this.addBtn, true);
    try {
      await addToonHead(this.ws, this.head);
      this.sayHead(t('Toon head added'));
    } catch (err) {
      this.sayHead(errorText(err), true);
    } finally {
      this.update();
    }
  }

  private async outlines(clear: boolean): Promise<void> {
    const args: Record<string, unknown> = clear ? { clear: true } : {
      width: this.ink.widthMm / 1000,
      crease_deg: this.ink.crease,
      colour: hexToLinear(this.ink.colour),
      silhouettes: this.ink.silhouettes,
      creases: this.ink.creases,
      boundaries: this.ink.boundaries,
    };
    if (this.ink.selected) {
      const sel = this.ws.client.summary?.selection ?? [];
      if (!sel.length) { this.sayInk(t('Select the parts to outline first'), true); return; }
      args.ids = sel.map(Number);
    }
    setDisabled(this.drawBtn, true);
    setDisabled(this.clearBtn, true);
    try {
      const out = await this.ws.client.dispatch(TOON_CMD.outlines, args);
      const n = isObj(out) && typeof out.segments === 'number' ? out.segments : null;
      this.sayInk(clear ? t('Outlines cleared') : n !== null ? t('{n} line segments drawn', { n }) : t('Outlines drawn'));
    } catch (err) {
      this.sayInk(errorText(err), true);
    } finally {
      this.update();
    }
  }
}
