import { el, escapeHtml, q, setAttr, setClass, setHidden, setStyleVar, setText } from '../../shell/dom';
import { toast } from '../../shell/toast';
import { rootZoom } from '../../shell/ui-scale';
import { t } from '../../i18n';
import type { Preset, Scope } from './data';
import { dropTarget, type DropHit } from './drop';

const SLOP_PX = 5;

function quietly(fn: () => void): void {
  try { fn(); } catch { return; }
}

export interface DragHooks {
  thumb(preset: Preset): string | null;
  drop(preset: Preset, node: string, scope: Scope): void;
}

export class PresetDrag {
  private readonly ghost: HTMLElement;
  private readonly img: HTMLImageElement;
  private readonly name: HTMLElement;
  private readonly hint: HTMLElement;
  private preset: Preset | null = null;
  private pointer = -1;
  private start = { x: 0, y: 0 };
  private last = { x: 0, y: 0 };
  private dragging = false;
  private scope: Scope = 'part';
  private hit: DropHit = { inside: false, node: null, name: '' };
  private frame = 0;

  constructor(overlayRoot: HTMLElement, private readonly capture: HTMLElement, private readonly hooks: DragHooks) {
    this.ghost = el(`<div class="fsh-lib-ghost" aria-hidden="true" hidden><span class="fsh-lib-ghost-thumb"><img alt="" draggable="false"></span><span class="fsh-lib-ghost-text"><span class="fsh-lib-ghost-name" data-no-i18n></span><span class="fsh-lib-ghost-hint" data-no-i18n></span><span class="fsh-lib-ghost-keys">${escapeHtml(t('Alt: whole group. Shift: same material.'))}</span></span></div>`);
    overlayRoot.appendChild(this.ghost);
    this.img = q<HTMLImageElement>(this.ghost, 'img');
    this.name = q(this.ghost, '.fsh-lib-ghost-name');
    this.hint = q(this.ghost, '.fsh-lib-ghost-hint');
    window.addEventListener('pointermove', (e) => this.move(e), true);
    window.addEventListener('pointerup', (e) => this.up(e), true);
    window.addEventListener('pointercancel', (e) => { if (e.pointerId === this.pointer) this.cancel(); }, true);
    window.addEventListener('keydown', (e) => this.key(e), true);
    window.addEventListener('keyup', (e) => this.key(e), true);
    window.addEventListener('blur', () => this.cancel());
  }

  get active(): boolean { return this.dragging; }

  press(preset: Preset, e: PointerEvent): void {
    if (e.pointerType === 'touch' || this.pointer !== -1) return;
    this.preset = preset;
    this.pointer = e.pointerId;
    this.start = { x: e.clientX, y: e.clientY };
    this.last = this.start;
  }

  private scopeOf(e: { altKey: boolean; shiftKey: boolean }): Scope {
    if (e.altKey) return 'group';
    if (e.shiftKey) return 'same_material';
    return 'part';
  }

  private move(e: PointerEvent): void {
    if (e.pointerId !== this.pointer || !this.preset) return;
    this.last = { x: e.clientX, y: e.clientY };
    if (!this.dragging) {
      if (Math.hypot(e.clientX - this.start.x, e.clientY - this.start.y) < SLOP_PX) return;
      this.begin();
    }
    e.preventDefault();
    this.scope = this.scopeOf(e);
    this.schedule();
  }

  private begin(): void {
    const p = this.preset as Preset;
    this.dragging = true;
    quietly(() => this.capture.setPointerCapture(this.pointer));
    setClass(this.capture, 'is-dragging', true);
    setText(this.name, p.name);
    const url = this.hooks.thumb(p);
    if (url) { if (this.img.getAttribute('src') !== url) this.img.src = url; } else this.img.removeAttribute('src');
    this.hit = { inside: false, node: null, name: '' };
    this.paint();
    setHidden(this.ghost, false);
  }

  private schedule(): void {
    if (this.frame) return;
    this.frame = requestAnimationFrame(() => {
      this.frame = 0;
      if (!this.dragging) return;
      const target = dropTarget();
      this.hit = target ? target.over(this.last.x, this.last.y, this.scope) : { inside: false, node: null, name: '' };
      this.paint();
    });
  }

  private paint(): void {
    const z = rootZoom();
    setStyleVar(this.ghost, '--fsh-lib-ghost-x', `${Math.round(this.last.x / z + 14)}px`);
    setStyleVar(this.ghost, '--fsh-lib-ghost-y', `${Math.round(this.last.y / z + 14)}px`);
    let hint: string;
    if (!this.hit.inside) hint = t('Drop on a part in the viewport');
    else if (this.hit.node === null) hint = t('No part here');
    else if (this.scope === 'group') hint = t('Apply to the group of {name}', { name: this.hit.name });
    else if (this.scope === 'same_material') hint = t('Apply to every part with the material of {name}', { name: this.hit.name });
    else hint = t('Apply to {name}', { name: this.hit.name });
    setText(this.hint, hint);
    setAttr(this.ghost, 'data-state', !this.hit.inside ? 'out' : this.hit.node === null ? 'empty' : 'part');
  }

  private key(e: KeyboardEvent): void {
    if (!this.dragging) return;
    if (e.type === 'keydown' && e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      this.cancel();
      return;
    }
    if (e.key !== 'Alt' && e.key !== 'Shift') return;
    e.preventDefault();
    const next = this.scopeOf(e);
    if (next !== this.scope) { this.scope = next; this.schedule(); }
  }

  private up(e: PointerEvent): void {
    if (e.pointerId !== this.pointer) return;
    const preset = this.preset;
    const was = this.dragging;
    const scope = this.scopeOf(e);
    this.reset();
    if (!was || !preset) return;
    e.preventDefault();
    const target = dropTarget();
    if (!target) return;
    void target.settle(e.clientX, e.clientY).then((hit) => {
      target.clear();
      if (!hit.inside) return;
      if (hit.node === null) { toast('Drop the material on a part', 'info'); return; }
      this.hooks.drop(preset, hit.node, scope);
    });
  }

  private cancel(): void {
    if (this.pointer === -1) return;
    const was = this.dragging;
    this.reset();
    if (was) dropTarget()?.clear();
  }

  private reset(): void {
    if (this.dragging) {
      quietly(() => this.capture.releasePointerCapture(this.pointer));
    }
    if (this.frame) { cancelAnimationFrame(this.frame); this.frame = 0; }
    this.dragging = false;
    this.pointer = -1;
    this.preset = null;
    this.scope = 'part';
    setClass(this.capture, 'is-dragging', false);
    setHidden(this.ghost, true);
  }
}
