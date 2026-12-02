import { el, q, setAttr, setClass, setDisabled, setHidden, setPressed, setStyleVar, setText, setTitle, swapMedia } from '../shell/dom';
import { icon } from '../shell/icons';
import { registerPanel } from '../shell/registry';
import { t } from '../i18n';
import {
  cameraArgs, DEFAULT_POSE, frameBounds, orbit, pan, poseFromLook, samePose, verticalFov, zoom, type Pose,
} from '../engine/camera-nav';
import { vec3 } from '../engine/types';
import { ENGINE_COMMANDS } from '../shell/commands';
import { coalesce, frameLater, type Workspace } from './context';
import { glyph } from './glyphs';

const CAMERA_SET = 'camera.set';
const DEFAULT_SIZE = { width: 1920, height: 1080 };
const DRAG_SLOP_PX = 2;

type Shading = 'rendered' | 'solid' | 'wireframe' | 'material';
const SHADINGS: ReadonlyArray<readonly [Shading, string, boolean]> = [
  ['rendered', 'Rendered', true],
  ['solid', 'Solid', false],
  ['wireframe', 'Wireframe', false],
  ['material', 'Material preview', false],
];

export interface ViewportApi {
  frameAll(): void;
  screenshot(): void;
  hasFrame(): boolean;
}

export function outputSize(ws: Workspace): { width: number; height: number } {
  const r = ws.client.summary?.render;
  const w = typeof r?.width === 'number' && r.width > 0 ? r.width : DEFAULT_SIZE.width;
  const h = typeof r?.height === 'number' && r.height > 0 ? r.height : DEFAULT_SIZE.height;
  return { width: w, height: h };
}

export function mountViewport(ws: Workspace): ViewportApi {
  const { client, render, ctx } = ws;
  let pose: Pose = { ...DEFAULT_POSE };
  let dragging = false;
  let fitted = { width: 0, height: 0 };
  let stage: HTMLElement | null = null;

  const fovY = (): number => {
    const f = ws.client.summary?.camera?.focal_length_mm;
    return verticalFov(typeof f === 'number' ? f : 50);
  };

  const sendPose = coalesce<Pose>((p) => ws.run(CAMERA_SET, cameraArgs(p)));

  const syncPose = (): void => {
    if (dragging) return;
    const cam = client.summary?.camera;
    const position = vec3(cam?.position), target = vec3(cam?.target);
    if (!position || !target) return;
    const next = poseFromLook(position, target);
    if (!samePose(next, pose)) pose = next;
  };

  const api: ViewportApi = {
    frameAll(): void {
      if (client.has(ENGINE_COMMANDS.frame)) { void ws.run(ENGINE_COMMANDS.frame, {}); return; }
      const b = client.summary?.bounds;
      if (!b) { client.message(t('Nothing to frame')); return; }
      if (!ws.canRun(CAMERA_SET)) { client.message(ws.why(CAMERA_SET), 'error'); return; }
      syncPose();
      const size = outputSize(ws);
      pose = frameBounds(pose, b.min, b.max, fovY(), size.width / size.height);
      sendPose(pose);
    },
    screenshot(): void {
      const blob = render.frameBlob;
      if (!blob) return;
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      const stamp = new Date().toISOString().replace(/[:T]/g, '-').slice(0, 19);
      a.href = url;
      a.download = `formshot-${stamp}.png`;
      a.click();
      window.setTimeout(() => URL.revokeObjectURL(url), 4000);
      client.message(t('Saved the viewport image'));
    },
    hasFrame: () => render.frameBlob !== null,
  };

  registerPanel({
    id: 'workspace.viewport',
    slot: 'viewport',
    order: 10,
    title: 'Viewport',
    mount(host) {
      const root = el(`<div class="fsh-ws-vp">
<div class="fsh-ws-vp-stage">
  <div class="fsh-ws-vp-frame"><img class="fsh-ws-vp-img" alt="" draggable="false" decoding="async"></div>
  <div class="fsh-ws-vp-note" role="status"><p class="fsh-ws-vp-note-title"></p><p class="fsh-ws-vp-note-text fsh-selectable"></p></div>
</div>
<div class="fsh-ws-island is-tl"><span class="fsh-ws-chip fsh-ws-state" role="status"><span class="fsh-ws-dot"></span><span class="fsh-ws-state-text fsh-tabular"></span></span></div>
<div class="fsh-ws-island is-tr">
  <button class="fsh-ws-tool" type="button" data-cmd="view.frame" title="Frame All" aria-label="Frame All">${glyph('frame')}</button>
  <button class="fsh-ws-tool fsh-ws-shading-btn" type="button" aria-haspopup="menu" aria-expanded="false" title="Shading" aria-label="Shading">${glyph('shading')}<span class="fsh-ws-tool-text">Rendered</span>${icon('chevronDown', 12)}</button>
  <button class="fsh-ws-tool fsh-ws-pause" type="button" data-cmd="viewport.pause" title="Pause Render" aria-label="Pause Render" aria-pressed="false">${icon('pause')}</button>
  <button class="fsh-ws-tool" type="button" data-cmd="viewport.screenshot" title="Save Viewport Image" aria-label="Save Viewport Image">${glyph('screenshot')}</button>
</div>
<div class="fsh-ws-island is-br"><span class="fsh-ws-chip fsh-ws-size fsh-tabular" data-no-i18n></span></div>
</div>`);
      host.appendChild(root);
      stage = q(root, '.fsh-ws-vp-stage');
      const frame = q(root, '.fsh-ws-vp-frame');
      const img = q<HTMLImageElement>(root, '.fsh-ws-vp-img');
      const note = q(root, '.fsh-ws-vp-note');
      const noteTitle = q(root, '.fsh-ws-vp-note-title');
      const noteText = q(root, '.fsh-ws-vp-note-text');
      const stateChip = q(root, '.fsh-ws-state');
      const stateText = q(root, '.fsh-ws-state-text');
      const sizeChip = q(root, '.fsh-ws-size');
      const pauseBtn = q<HTMLButtonElement>(root, '.fsh-ws-pause');
      const shotBtn = q<HTMLButtonElement>(root, '[data-cmd="viewport.screenshot"]');
      const shadingBtn = q<HTMLButtonElement>(root, '.fsh-ws-shading-btn');
      shadingMenu(ctx.slots.overlayRoot, shadingBtn);

      const layout = frameLater(() => {
        if (!stage) return;
        const box = stage.getBoundingClientRect();
        const out = outputSize(ws);
        const aspect = out.width / out.height;
        let w = box.width, h = w / aspect;
        if (h > box.height) { h = box.height; w = h * aspect; }
        w = Math.max(0, Math.floor(w));
        h = Math.max(0, Math.floor(h));
        if (w !== fitted.width || h !== fitted.height) {
          fitted = { width: w, height: h };
          setStyleVar(frame, '--fsh-ws-frame-w', `${w}px`);
          setStyleVar(frame, '--fsh-ws-frame-h', `${h}px`);
        }
        const dpr = Math.min(window.devicePixelRatio || 1, 2);
        const scale = Math.min(1, (w * dpr) / out.width, (h * dpr) / out.height);
        if (w > 0 && h > 0) render.setPreviewSize({ width: Math.max(1, Math.round(out.width * scale)), height: Math.max(1, Math.round(out.height * scale)) });
      });
      new ResizeObserver(layout).observe(stage);
      layout();

      const paintState = (): void => {
        const info = render.info;
        let key: string, title = '', text = '';
        let label: string;
        if (client.state === 'offline' || info.state === 'offline') {
          key = 'off'; label = t('Service not reachable');
          title = t('The FormShot service is not reachable'); text = client.reason || info.message;
        } else if (client.state === 'unavailable' || info.state === 'unavailable') {
          key = 'off'; label = t('Engine not available');
          title = t('The engine is not available'); text = info.state === 'unavailable' ? info.message : client.reason;
        } else if (info.state === 'paused') { key = 'paused'; label = t('Paused'); }
        else if (info.state === 'settled') { key = 'settled'; label = t('Settled · {n} samples', { n: info.samples }); }
        else if (info.state === 'converging') {
          key = 'busy';
          label = info.target > 0 ? t('Converging · {n} of {total}', { n: info.samples, total: info.target }) : t('Converging · {n} samples', { n: info.samples });
        } else if (info.state === 'starting' || client.state === 'connecting') { key = 'busy'; label = t('Starting'); }
        else if (info.state === 'error') { key = 'error'; label = t('Render stopped'); title = t('The render stopped'); text = info.message; }
        else { key = 'idle'; label = t('Stopped'); }
        setAttr(stateChip, 'data-state', key);
        setText(stateText, label);
        setHidden(note, !title || (render.frameUrl !== null && key !== 'off'));
        setText(noteTitle, title);
        setText(noteText, text);
        setPressed(pauseBtn, render.isPaused);
        const pauseLabel = render.isPaused ? t('Resume Render') : t('Pause Render');
        setTitle(pauseBtn, pauseLabel);
        setAttr(pauseBtn, 'aria-label', pauseLabel);
        setDisabled(pauseBtn, !render.active);
        setDisabled(shotBtn, render.frameBlob === null);
        const out = outputSize(ws);
        setText(sizeChip, `${out.width} × ${out.height}`);
        setClass(root, 'can-navigate', ws.canRun(CAMERA_SET));
      };

      render.onChange(paintState);
      client.onState(paintState);
      client.onCatalogue(paintState);
      client.onSummary(() => { syncPose(); layout(); paintState(); });
      render.onFrame(() => {
        const url = render.frameUrl;
        if (!url) return;
        swapMedia(img, url).then(() => { setClass(frame, 'has-frame', true); paintState(); }).catch(() => undefined);
      });
      paintState();
      navigation(stage, root);
    },
  });

  function navigation(target: HTMLElement, root: HTMLElement): void {
    let mode: 'orbit' | 'pan' | null = null;
    let lastX = 0, lastY = 0, startX = 0, startY = 0, moved = false, pointer = -1;
    target.addEventListener('pointerdown', (e) => {
      if (!ws.canRun(CAMERA_SET) || pointer !== -1) return;
      if (e.button === 0) mode = e.shiftKey ? 'pan' : 'orbit';
      else if (e.button === 1) mode = 'pan';
      else return;
      e.preventDefault();
      syncPose();
      pointer = e.pointerId;
      lastX = startX = e.clientX;
      lastY = startY = e.clientY;
      moved = false;
      target.setPointerCapture(e.pointerId);
    });
    target.addEventListener('pointermove', (e) => {
      if (e.pointerId !== pointer || !mode) return;
      if (!moved && Math.hypot(e.clientX - startX, e.clientY - startY) < DRAG_SLOP_PX) return;
      if (!moved) { moved = true; dragging = true; setClass(root, 'is-navigating', true); }
      const dx = e.clientX - lastX, dy = e.clientY - lastY;
      lastX = e.clientX;
      lastY = e.clientY;
      pose = mode === 'orbit' ? orbit(pose, dx, dy) : pan(pose, dx, dy, fitted.height || target.clientHeight, fovY());
      sendPose(pose);
    });
    const end = (e: PointerEvent): void => {
      if (e.pointerId !== pointer) return;
      pointer = -1;
      mode = null;
      dragging = false;
      setClass(root, 'is-navigating', false);
    };
    target.addEventListener('pointerup', end);
    target.addEventListener('pointercancel', end);
    target.addEventListener('auxclick', (e) => { if (e.button === 1) e.preventDefault(); });
    target.addEventListener('wheel', (e) => {
      if (!ws.canRun(CAMERA_SET)) return;
      e.preventDefault();
      if (!dragging) syncPose();
      const unit = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? 400 : 1;
      pose = zoom(pose, e.deltaY * unit);
      sendPose(pose);
    }, { passive: false });
  }

  return api;
}

function shadingMenu(overlayRoot: HTMLElement, button: HTMLButtonElement): HTMLElement {
  const items = SHADINGS.map(([id, label, ready]) => `<button class="fsh-ws-menu-item" type="button" role="menuitemradio" data-shading="${id}" aria-checked="${id === 'rendered'}"${ready ? '' : ' disabled aria-disabled="true"'}>
<span class="fsh-ws-menu-check">${id === 'rendered' ? icon('check', 14) : ''}</span><span class="fsh-ws-menu-text"><span>${t(label)}</span>${ready ? '' : `<span class="fsh-ws-menu-note">${t('Arrives with the GPU viewport')}</span>`}</span></button>`).join('');
  const menu = el(`<div class="fsh-ws-menu" role="menu" aria-label="Shading" hidden>${items}</div>`);
  overlayRoot.appendChild(menu);
  const close = (): void => {
    if (menu.hidden) return;
    setHidden(menu, true);
    setAttr(button, 'aria-expanded', 'false');
  };
  const open = (): void => {
    const r = button.getBoundingClientRect();
    setStyleVar(menu, '--fsh-ws-menu-x', `${Math.round(r.right)}px`);
    setStyleVar(menu, '--fsh-ws-menu-y', `${Math.round(r.bottom + 6)}px`);
    setHidden(menu, false);
    setAttr(button, 'aria-expanded', 'true');
    q<HTMLElement>(menu, '[data-shading="rendered"]').focus();
  };
  button.addEventListener('click', () => (menu.hidden ? open() : close()));
  menu.addEventListener('click', (e) => {
    const item = (e.target as HTMLElement).closest<HTMLButtonElement>('.fsh-ws-menu-item');
    if (item && !item.disabled) { close(); button.focus(); }
  });
  menu.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); close(); button.focus(); }
  });
  document.addEventListener('pointerdown', (e) => {
    const n = e.target as Node;
    if (!menu.contains(n) && !button.contains(n)) close();
  }, true);
  window.addEventListener('blur', close);
  return menu;
}
