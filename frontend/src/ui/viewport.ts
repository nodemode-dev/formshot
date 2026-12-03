import './viewport-pick.css';
import { el, q, setAttr, setClass, setDisabled, setHidden, setPressed, setStyleVar, setText, setTitle } from '../shell/dom';
import { icon } from '../shell/icons';
import { onCommandRun, refreshState, registerPanel } from '../shell/registry';
import { t } from '../i18n';
import { ENGINE_COMMANDS } from '../shell/commands';
import { streamedProvider, STREAMED_KIND } from '../engine/render';
import { chooseViewportEngine, drawingKind, registerViewportEngine, type ViewportEngine } from '../engine/viewport-engine';
import { frameLater, type Workspace } from './context';
import { glyph } from './glyphs';
import { IslandMenu } from './island-menu';
import { DeviceMenu } from './device-menu';
import { showStacked, stackedHtml } from './stacked';
import { REGION_COMMAND, regionArgs, type Region } from '../engine/devices';
import { rayAt } from '../engine/raster/renderer';
import { DEFAULT_POSE } from '../engine/camera-nav';

const VIEW_FRAME = 'view.frame';
import { createPicker, type PickHit } from './picking';
import { attachInput } from './viewport-input';
import { attachPresetDrop } from './library/drop';
import { GizmoControl } from './gizmo-control';
import { Overlay } from './overlay';
import { hud, hudTitle } from './hud';
import { RasterView } from './raster-view';
import { CAMERA_SET, ViewCamera } from './view-camera';
import { GUIDE_LABEL, MODE_LABEL, VIEW_MODES, ViewState, type GuideName, type ViewMode } from './view-state';
import { SET_TRANSFORM } from './gizmo';
import { setGlyph } from './glyphs';

const GUIDES: readonly GuideName[] = ['thirds', 'center', 'safe'];

const DEFAULT_SIZE = { width: 1920, height: 1080 };
const RASTER_HOLD_MS = 5000;

export interface ViewportApi {
  frameAll(): void;
  screenshot(): void;
  hasFrame(): boolean;
}

export interface ViewportControls extends ViewportApi {
  readonly view: ViewState;
  readonly camera: ViewCamera;
  raster(): RasterView | null;
  modeReady(mode: ViewMode): boolean;
  modeNote(mode: ViewMode): string;
  setMode(mode: ViewMode): void;
  frame(selection: boolean): void;
  look(view: StandardView): void;
  canTransform(): boolean;
  regionMode(): RegionMode;
  regionNote(): string;
  canRegion(): boolean;
  toggleRegion(): void;
}

export type RegionMode = 'off' | 'armed' | 'on';

export interface ViewportPick extends PickHit {
  x: number;
  y: number;
  width: number;
  height: number;
  part: string;
}

export interface PickRequest {
  pick(hit: ViewportPick): void;
  cancel?(): void;
}

let pickRequest: PickRequest | null = null;
let pickRoot: HTMLElement | null = null;

function paintPick(): void {
  if (pickRoot) setClass(pickRoot, 'is-pick-armed', pickRequest !== null);
  if (pickRequest) window.addEventListener('keydown', pickKey, true);
  else window.removeEventListener('keydown', pickKey, true);
}

function takePick(): PickRequest | null {
  const req = pickRequest;
  pickRequest = null;
  paintPick();
  return req;
}

function pickKey(e: KeyboardEvent): void {
  if (e.key !== 'Escape' || !pickRequest) return;
  e.preventDefault();
  e.stopPropagation();
  takePick()?.cancel?.();
}

export function armViewportPick(req: PickRequest): () => void {
  const before = pickRequest;
  pickRequest = req;
  paintPick();
  if (before && before !== req) before.cancel?.();
  return () => { if (pickRequest === req) takePick(); };
}

export type StandardView = 'front' | 'back' | 'left' | 'right' | 'top' | 'bottom' | 'home';
const LOOKS: Record<StandardView, [number, number]> = {
  front: [0, 0], back: [Math.PI, 0], right: [Math.PI / 2, 0], left: [-Math.PI / 2, 0],
  top: [0, Math.PI / 2 - 2e-3], bottom: [0, -Math.PI / 2 + 2e-3], home: [DEFAULT_POSE.yaw, DEFAULT_POSE.pitch],
};

export function outputSize(ws: Workspace): { width: number; height: number } {
  const r = ws.client.summary?.render;
  const w = typeof r?.width === 'number' && r.width > 0 ? r.width : DEFAULT_SIZE.width;
  const h = typeof r?.height === 'number' && r.height > 0 ? r.height : DEFAULT_SIZE.height;
  return { width: w, height: h };
}

export function mountViewport(ws: Workspace): ViewportControls {
  const { client, render, ctx } = ws;
  const view = new ViewState();
  const camera = new ViewCamera(ws);
  let fitted = { width: 0, height: 0 };
  let stage: HTMLElement | null = null;
  let raster: RasterView | null = null;
  let gizmo: GizmoControl | null = null;
  let overlay: Overlay | null = null;
  let engine: ViewportEngine = render;
  let engineCanvas: HTMLCanvasElement | null = null;
  let applyMode: () => void = () => undefined;
  let paintState: () => void = () => undefined;
  let paintDevices: () => void = () => undefined;
  let providerLabel = 'Streamed frames';
  let choiceNote = '';
  let applied: ViewMode | null = null;
  const sizeFns: ((w: number, h: number, dpr: number) => void)[] = [];
  const streaming = (): boolean => drawingKind(engine, STREAMED_KIND) === STREAMED_KIND;
  let region: RegionMode = 'off';
  let regionBox: HTMLElement | null = null;
  const setRegion = (next: RegionMode, rect: Region | null = null): void => {
    region = next;
    if (regionBox) {
      if (rect) {
        setStyleVar(regionBox, '--fsh-ws-region-x', `${rect.x * 100}%`);
        setStyleVar(regionBox, '--fsh-ws-region-y', `${rect.y * 100}%`);
        setStyleVar(regionBox, '--fsh-ws-region-w', `${rect.width * 100}%`);
        setStyleVar(regionBox, '--fsh-ws-region-h', `${rect.height * 100}%`);
      }
      setHidden(regionBox, next !== 'on');
      setClass(regionBox.closest('.fsh-ws-vp') as HTMLElement, 'is-region-armed', next === 'armed');
    }
    refreshState();
    paintDevices();
  };
  const sendRegion = (rect: Region | null): void => {
    ws.client.dispatch(REGION_COMMAND, regionArgs(rect)).then(() => setRegion(rect ? 'on' : 'off', rect), (err: unknown) => {
      ws.client.message(err instanceof Error ? err.message : String(err), 'error');
      setRegion('off');
    });
  };
  registerViewportEngine(streamedProvider(render));

  const modeReady = (mode: ViewMode): boolean => mode === 'rendered' || (raster !== null && raster.state !== 'unsupported' && raster.state !== 'missing');
  const modeNote = (mode: ViewMode): string => {
    if (mode === 'rendered' || modeReady(mode)) return '';
    if (raster?.state === 'unsupported') return t('WebGL2 is not available in this window');
    if (client.state !== 'ready') return ws.why('scene.meshes');
    return t('The engine has no command {name} yet', { name: 'scene.meshes' });
  };

  const api: ViewportControls = {
    view,
    camera,
    raster: () => raster,
    modeReady,
    modeNote,
    setMode(mode: ViewMode): void {
      if (!modeReady(mode)) { client.message(modeNote(mode), 'error'); return; }
      view.setMode(mode);
    },
    canTransform: () => ws.canRun(SET_TRANSFORM),
    regionMode: () => region,
    canRegion: () => ws.canRun(REGION_COMMAND),
    regionNote(): string {
      if (!ws.canRun(REGION_COMMAND)) return ws.why(REGION_COMMAND);
      return region === 'on' ? t('Choose again to render the whole frame') : t('Drag a rectangle in the viewport');
    },
    toggleRegion(): void {
      if (!ws.canRun(REGION_COMMAND)) { client.message(ws.why(REGION_COMMAND), 'error'); return; }
      if (region === 'on') sendRegion(null);
      else setRegion(region === 'armed' ? 'off' : 'armed');
    },
    frameAll(): void { api.frame(true); },
    frame(selection: boolean): void {
      const picked = selection ? (client.summary?.selection ?? []).map(String) : [];
      if (ws.canRun(VIEW_FRAME)) {
        const args: Record<string, unknown> = { fill: 0.8, width: fitted.width || undefined, height: fitted.height || undefined };
        if (picked.length) args.nodes = picked;
        void ws.run(VIEW_FRAME, args).then(() => client.refresh());
        return;
      }
      if (!picked.length && client.has(ENGINE_COMMANDS.frame)) { void ws.run(ENGINE_COMMANDS.frame, {}); return; }
      const nodes = picked.length && raster ? raster.graph.withDescendants(picked) : undefined;
      const b = raster?.renderer.bounds(nodes) ?? (picked.length ? null : client.summary?.bounds);
      if (!b) { client.message(t('Nothing to frame')); return; }
      if (!ws.canRun(CAMERA_SET)) { client.message(ws.why(CAMERA_SET), 'error'); return; }
      camera.sync();
      camera.frame(b.min, b.max);
    },
    look(which: StandardView): void {
      if (!ws.canRun(CAMERA_SET)) { client.message(ws.why(CAMERA_SET), 'error'); return; }
      camera.sync();
      const [yaw, pitch] = LOOKS[which];
      camera.look(yaw, pitch);
      const b = which === 'home' ? raster?.renderer.bounds() ?? client.summary?.bounds : null;
      if (b) camera.frame(b.min, b.max);
    },
    screenshot(): void {
      if (view.raster && raster?.usable) {
        raster.renderer.render();
        raster.canvas.toBlob((b) => { if (b) download(b); }, 'image/png');
        return;
      }
      if (render.frameBlob) download(render.frameBlob);
    },
    hasFrame: () => render.frameBlob !== null || (view.raster && raster !== null && raster.usable),
  };

  function download(blob: Blob): void {
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    const stamp = new Date().toISOString().replace(/[:T]/g, '-').slice(0, 19);
    a.href = url;
    a.download = `formshot-${stamp}.png`;
    a.click();
    window.setTimeout(() => URL.revokeObjectURL(url), 4000);
    client.message(t('Saved the viewport image'));
  }

  registerPanel({
    id: 'workspace.viewport',
    slot: 'viewport',
    order: 10,
    title: 'Viewport',
    mount(host) {
      const root = el(`<div class="fsh-ws-vp">
<div class="fsh-ws-vp-stage">
  <div class="fsh-ws-vp-frame">
    <canvas class="fsh-ws-vp-canvas is-engine" aria-hidden="true"></canvas>
    <canvas class="fsh-ws-vp-canvas is-raster" aria-hidden="true"></canvas>
    <canvas class="fsh-ws-vp-canvas is-overlay" aria-hidden="true"></canvas>
    <div class="fsh-ws-vp-box" hidden></div>
    <div class="fsh-ws-vp-region" hidden></div>
  </div>
  <div class="fsh-ws-vp-note" role="status"><p class="fsh-ws-vp-note-title"></p><p class="fsh-ws-vp-note-text fsh-selectable"></p></div>
</div>
<div class="fsh-ws-island is-tl"><span class="fsh-ws-chip fsh-ws-state" role="status"><span class="fsh-ws-dot"></span><span class="fsh-ws-state-text fsh-tabular"></span><span class="fsh-ws-state-meta" data-no-i18n></span></span></div>
<div class="fsh-ws-island is-tr">
  <button class="fsh-ws-tool" type="button" data-cmd="view.frame" title="Frame All" aria-label="Frame All">${glyph('frame')}</button>
  <button class="fsh-ws-tool fsh-ws-shading-btn" type="button" aria-haspopup="menu" aria-expanded="false" title="Shading" aria-label="Shading">${glyph('shading')}<span class="fsh-ws-tool-text fsh-ws-mode-text fsh-ws-stack">${stackedHtml(Object.fromEntries(VIEW_MODES.map((m) => [m, t(MODE_LABEL[m])])))}</span>${icon('chevronDown', 12)}</button>
  <button class="fsh-ws-tool fsh-ws-guides-btn" type="button" aria-haspopup="menu" aria-expanded="false" title="Composition Guides" aria-label="Composition Guides">${glyph('guides')}${icon('chevronDown', 12)}</button>
  <button class="fsh-ws-tool fsh-ws-device-btn" type="button" aria-haspopup="menu" aria-expanded="false" title="Device and Quality" aria-label="Device and Quality">${glyph('chip')}${icon('chevronDown', 12)}</button>
  <button class="fsh-ws-tool fsh-ws-pause" type="button" data-cmd="viewport.pause" title="Pause Render" aria-label="Pause Render" aria-pressed="false">${icon('pause')}</button>
  <button class="fsh-ws-tool" type="button" data-cmd="viewport.screenshot" title="Save Viewport Image" aria-label="Save Viewport Image">${glyph('screenshot')}</button>
</div>
<div class="fsh-ws-island is-l" role="toolbar" aria-label="Transform">
  <button class="fsh-ws-tool" type="button" data-cmd="gizmo.universal" data-gizmo="universal" title="Universal (Q)" aria-label="Universal" aria-pressed="false">${glyph('universal')}</button>
  <button class="fsh-ws-tool" type="button" data-cmd="gizmo.move" data-gizmo="move" title="Move (W)" aria-label="Move" aria-pressed="false">${glyph('move')}</button>
  <button class="fsh-ws-tool" type="button" data-cmd="gizmo.rotate" data-gizmo="rotate" title="Rotate (E)" aria-label="Rotate" aria-pressed="false">${glyph('rotate')}</button>
  <button class="fsh-ws-tool" type="button" data-cmd="gizmo.scale" data-gizmo="scale" title="Scale (R)" aria-label="Scale" aria-pressed="false">${glyph('scale')}</button>
  <span class="fsh-ws-island-sep" aria-hidden="true"></span>
  <button class="fsh-ws-tool fsh-ws-space" type="button" data-cmd="gizmo.space" title="World Axes" aria-label="World Axes">${glyph('world')}</button>
</div>
<div class="fsh-ws-island is-br"><span class="fsh-ws-chip fsh-ws-size fsh-tabular" data-no-i18n></span></div>
</div>`);
      host.appendChild(root);
      pickRoot = root;
      paintPick();
      stage = q(root, '.fsh-ws-vp-stage');
      const frame = q(root, '.fsh-ws-vp-frame');
      engineCanvas = q<HTMLCanvasElement>(root, '.fsh-ws-vp-canvas.is-engine');
      const rasterCanvas = q<HTMLCanvasElement>(root, '.fsh-ws-vp-canvas.is-raster');
      raster = new RasterView(ws, rasterCanvas, camera);
      overlay = new Overlay(q<HTMLCanvasElement>(root, '.fsh-ws-vp-canvas.is-overlay'), view);
      gizmo = new GizmoControl(ws, view, raster, overlay);
      const ov = overlay, gz = gizmo;
      gz.interacting = (active) => engine.setInteraction?.(active);
      camera.onInteraction((active) => engine.setInteraction?.(active));
      sizeFns.push((w, h, dpr) => ov.setSize(w, h, dpr));
      camera.onChange(() => ov.invalidate());
      view.onChange((what) => { if (what === 'guides') ov.invalidate(); });
      raster.onChange(() => gz.refresh());
      const modeText = q(root, '.fsh-ws-mode-text');
      const note = q(root, '.fsh-ws-vp-note');
      const noteTitle = q(root, '.fsh-ws-vp-note-title');
      const noteText = q(root, '.fsh-ws-vp-note-text');
      const stateChip = q(root, '.fsh-ws-state');
      const stateText = q(root, '.fsh-ws-state-text');
      const stateMeta = q(root, '.fsh-ws-state-meta');
      const sizeChip = q(root, '.fsh-ws-size');
      for (const [k, v] of [['data-cmd', 'render.outputSize'], ['role', 'button'], ['tabindex', '0'], ['title', 'Output Size...']]) sizeChip.setAttribute(k, v);
      const pauseBtn = q<HTMLButtonElement>(root, '.fsh-ws-pause');
      const shotBtn = q<HTMLButtonElement>(root, '[data-cmd="viewport.screenshot"]');
      const shadingBtn = q<HTMLButtonElement>(root, '.fsh-ws-shading-btn');
      const shading = new IslandMenu(ctx.slots.overlayRoot, shadingBtn, 'Shading', VIEW_MODES.map((mode) => ({
        id: mode,
        label: MODE_LABEL[mode],
        checked: () => view.mode === mode,
        enabled: () => modeReady(mode),
        note: () => modeNote(mode),
        run: () => api.setMode(mode),
      })), true);

      const guides = new IslandMenu(ctx.slots.overlayRoot, q<HTMLButtonElement>(root, '.fsh-ws-guides-btn'), 'Composition Guides', GUIDES.map((g) => ({
        id: g,
        label: GUIDE_LABEL[g],
        checked: () => view.guide(g),
        enabled: () => true,
        note: () => '',
        run: () => view.toggleGuide(g),
      })), false);
      const deviceBtn = q<HTMLButtonElement>(root, '.fsh-ws-device-btn');
      const devices = new DeviceMenu(ws, ctx.slots.overlayRoot, deviceBtn, () => {
        const s = engine.status();
        return { device: s.device, backend: s.backend, label: engine.label ?? providerLabel, note: s.note ?? '' };
      }, {
        state: () => ({ checked: region !== 'off', enabled: api.canRegion(), note: api.regionNote() }),
        toggle: () => api.toggleRegion(),
      });
      regionBox = q(root, '.fsh-ws-vp-region');
      paintDevices = (): void => {
        if (devices.isOpen) devices.paint();
        setTitle(deviceBtn, t('Device and Quality: {device}', { device: devices.summary() }));
      };
      client.onCatalogue(() => { void devices.refresh(); });
      const gizmoBtns = [...root.querySelectorAll<HTMLButtonElement>('[data-gizmo]')];
      const spaceBtn = q<HTMLButtonElement>(root, '.fsh-ws-space');
      const paintTools = (): void => {
        const can = ws.canRun(SET_TRANSFORM);
        const reason = can ? (gz.note ? t(gz.note) : '') : ws.why(SET_TRANSFORM);
        for (const b of gizmoBtns) {
          setPressed(b, b.dataset.gizmo === view.gizmo);
          setDisabled(b, !can);
        }
        setDisabled(spaceBtn, !can);
        const local = view.space === 'local';
        setGlyph(spaceBtn, local ? 'local' : 'world', 16);
        const spaceLabel = local ? t('Local Axes') : t('World Axes');
        setTitle(spaceBtn, spaceLabel);
        setAttr(spaceBtn, 'aria-label', spaceLabel);
        setAttr(q(root, '.fsh-ws-island.is-l'), 'title', reason);
        guides.paint();
      };
      view.onChange(paintTools);
      gz.onChange(paintTools);
      client.onCatalogue(paintTools);
      client.onState(paintTools);
      paintTools();

      let rasterHold = 0;
      const releaseRaster = (): void => {
        window.clearTimeout(rasterHold);
        rasterHold = 0;
        if (applied === 'rendered') raster?.setMode('overlay');
      };
      render.onFrame(() => { if (rasterHold) releaseRaster(); });
      applyMode = (): void => {
        const r = raster as RasterView;
        let mode = view.mode;
        if (!modeReady(mode)) mode = 'rendered';
        if (mode === applied) { shading.paint(); return; }
        const fromRaster = applied !== null && applied !== 'rendered';
        applied = mode;
        const rasterOn = mode !== 'rendered';
        window.clearTimeout(rasterHold);
        rasterHold = 0;
        if (rasterOn) r.setMode(mode as 'solid' | 'wireframe' | 'material');
        else if (fromRaster && streaming() && r.usable) rasterHold = window.setTimeout(releaseRaster, RASTER_HOLD_MS);
        else r.setMode('overlay');
        setAttr(root, 'data-mode', mode);
        showStacked(modeText, mode);
        if (engine === render) render.suspend(rasterOn);
        else if (rasterOn) engine.stop();
        else void engine.start(engineCanvas ?? undefined);
        shading.paint();
        refreshState();
        paintState();
      };
      view.onChange((what) => { if (what === 'mode') applyMode(); });
      raster.onChange(() => { applyMode(); paintState(); });
      onCommandRun((cmd) => { if (cmd.id === 'render.start' && view.raster) api.setMode('rendered'); });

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
        if (w > 0 && h > 0) {
          render.setPreviewSize({ width: Math.max(1, Math.round(out.width * scale)), height: Math.max(1, Math.round(out.height * scale)) });
          raster?.setSize(w, h, dpr);
          for (const fn of sizeFns) fn(w, h, dpr);
        }
        camera.aspect = aspect;
      });
      new ResizeObserver(layout).observe(stage);
      layout();

      paintState = (): void => {
        const shown = applied ?? view.mode;
        const input = {
          client: client.state, clientReason: client.reason, mode: shown, status: engine.status(),
          engineLabel: engine.label ?? providerLabel, engineNote: engine.fallbackReason || choiceNote,
          raster, paused: streaming() && render.isPaused,
        };
        const h = hud(input);
        setAttr(frame, 'data-engine', drawingKind(engine, STREAMED_KIND));
        setAttr(stateChip, 'data-state', h.key);
        setText(stateText, h.label);
        setText(stateMeta, h.meta);
        setTitle(stateChip, hudTitle(input, h));
        const framed = shown === 'rendered' ? render.frameUrl !== null : raster?.usable === true;
        setHidden(note, !h.noteTitle || (framed && h.key !== 'off'));
        setText(noteTitle, h.noteTitle);
        setText(noteText, h.noteText);
        setPressed(pauseBtn, render.isPaused);
        const pauseLabel = render.isPaused ? t('Resume Render') : t('Pause Render');
        setTitle(pauseBtn, pauseLabel);
        setAttr(pauseBtn, 'aria-label', pauseLabel);
        setDisabled(pauseBtn, !streaming() || !render.active);
        setDisabled(shotBtn, !api.hasFrame());
        const out = outputSize(ws);
        setText(sizeChip, `${out.width} × ${out.height}`);
        setClass(root, 'can-navigate', ws.canRun(CAMERA_SET));
        paintDevices();
      };

      render.onChange(paintState);
      client.onState(paintState);
      client.onCatalogue(paintState);
      client.onSummary(() => { camera.sync(); raster?.sync(); layout(); paintState(); });
      client.onCatalogue(() => raster?.sync());
      client.onState(() => raster?.sync());
      render.attach(engineCanvas);
      render.onFrame(() => { setClass(frame, 'has-frame', true); paintState(); });
      paintState();
      applyMode();
      inputs(stage, root, frame);
      void chooseEngine(frame);
    },
  });

  async function chooseEngine(frame: HTMLElement): Promise<void> {
    const { provider, reasons } = await chooseViewportEngine(STREAMED_KIND);
    choiceNote = reasons.join(' ');
    paintState();
    if (!provider || provider.kind === STREAMED_KIND) return;
    try {
      const next = provider.create();
      const canvas = document.createElement('canvas');
      canvas.className = 'fsh-ws-vp-canvas is-gpu';
      canvas.setAttribute('aria-hidden', 'true');
      frame.insertBefore(canvas, frame.firstChild);
      render.suspend(true);
      engine = next;
      engineCanvas = canvas;
      providerLabel = provider.label;
      choiceNote = '';
      next.onStatus?.(() => paintState());
      next.onStatus?.(() => refreshState());
      next.setCamera(camera.engineCamera());
      camera.onChange(() => next.setCamera(camera.engineCamera()));
      applied = null;
      applyMode();
    } catch (err) {
      choiceNote = err instanceof Error ? err.message : String(err);
      paintState();
      console.warn('the chosen viewport engine did not start', err);
    }
  }

  function inputs(target: HTMLElement, root: HTMLElement, frame: HTMLElement): void {
    const box = q(root, '.fsh-ws-vp-box');
    const dpr = (): number => Math.min(window.devicePixelRatio || 1, 2);
    const picker = createPicker(ws, () => raster, dpr);
    attachInput(target, camera, view, {
      frame: () => frame.getBoundingClientRect(),
      pointAt: (p) => {
        const m = raster?.renderer.matrices();
        if (!m || fitted.width <= 0 || fitted.height <= 0) return null;
        const ray = rayAt(m, (p.x / fitted.width) * 2 - 1, 1 - (p.y / fitted.height) * 2);
        const n = m.back;
        const denom = ray.dir[0] * n[0] + ray.dir[1] * n[1] + ray.dir[2] * n[2];
        if (Math.abs(denom) < 1e-6) return null;
        const tg = camera.pose.target;
        const s = ((tg[0] - ray.origin[0]) * n[0] + (tg[1] - ray.origin[1]) * n[1] + (tg[2] - ray.origin[2]) * n[2]) / denom;
        return s > 0 ? [ray.origin[0] + ray.dir[0] * s, ray.origin[1] + ray.dir[1] * s, ray.origin[2] + ray.dir[2] * s] : null;
      },
      gizmoHit: (p) => gizmo?.hit(p) ?? false,
      gizmoStart: (p) => gizmo?.start(p),
      gizmoMove: (p, m) => gizmo?.move(p, m),
      gizmoEnd: () => gizmo?.end(),
      hover: (p) => gizmo?.hover(p),
      click: (p, m, double) => {
        if (p.x < 0 || p.y < 0 || p.x > fitted.width || p.y > fitted.height) { if (!m.shift && !m.mod) void picker.clear(); return; }
        void picker.click(p.x, p.y, fitted.width, fitted.height, m, double);
      },
      box: (a, b, m) => picker.box(a.x, a.y, b.x, b.y, m),
      boxPreview: (a, b) => {
        if (!a || !b) { setHidden(box, true); return; }
        setStyleVar(box, '--fsh-ws-box-x', `${Math.min(a.x, b.x)}px`);
        setStyleVar(box, '--fsh-ws-box-y', `${Math.min(a.y, b.y)}px`);
        setStyleVar(box, '--fsh-ws-box-w', `${Math.abs(a.x - b.x)}px`);
        setStyleVar(box, '--fsh-ws-box-h', `${Math.abs(a.y - b.y)}px`);
        setHidden(box, false);
      },
      navigating: (on) => setClass(root, 'is-navigating', on),
      regionArmed: () => region === 'armed',
      region: (a, b) => {
        const w = fitted.width, h = fitted.height;
        const x0 = Math.max(0, Math.min(a.x, b.x)), y0 = Math.max(0, Math.min(a.y, b.y));
        const x1 = Math.min(w, Math.max(a.x, b.x)), y1 = Math.min(h, Math.max(a.y, b.y));
        if (w <= 0 || h <= 0 || x1 - x0 < 4 || y1 - y0 < 4) return;
        sendRegion({ x: x0 / w, y: y0 / h, width: (x1 - x0) / w, height: (y1 - y0) / h });
      },
      pickArmed: () => pickRequest !== null,
      pick: (p) => {
        const req = takePick();
        if (!req) return;
        const w = fitted.width, h = fitted.height;
        if (w <= 0 || h <= 0 || p.x < 0 || p.y < 0 || p.x > w || p.y > h) { req.cancel?.(); return; }
        void picker.hit(p.x, p.y, w, h).then((hit) => {
          const found: PickHit = hit ?? { node: null, point: null, normal: null, distance: null, locked: false };
          const part = found.node === null ? '' : client.summary?.nodes.find((n) => String(n.id) === found.node)?.name ?? '';
          req.pick({ ...found, part, x: p.x / w, y: p.y / h, width: w, height: h });
        });
      },
    });
    attachPresetDrop(ws, { frame: () => frame.getBoundingClientRect(), size: () => fitted, raster: () => raster, dpr });
  }

  return api;
}

