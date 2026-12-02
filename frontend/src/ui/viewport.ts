import { el, q, setAttr, setClass, setDisabled, setHidden, setPressed, setStyleVar, setText, setTitle } from '../shell/dom';
import { icon } from '../shell/icons';
import { onCommandRun, refreshState, registerPanel } from '../shell/registry';
import { t } from '../i18n';
import { ENGINE_COMMANDS } from '../shell/commands';
import { streamedProvider, STREAMED_KIND } from '../engine/render';
import { chooseViewportEngine, registerViewportEngine, type ViewportEngine } from '../engine/viewport-engine';
import { frameLater, type Workspace } from './context';
import { glyph } from './glyphs';
import { IslandMenu } from './island-menu';
import { RasterView } from './raster-view';
import { CAMERA_SET, ViewCamera } from './view-camera';
import { MODE_LABEL, VIEW_MODES, ViewState, type ViewMode } from './view-state';

const DEFAULT_SIZE = { width: 1920, height: 1080 };
const DRAG_SLOP_PX = 2;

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
}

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
  let dragging = false;
  let fitted = { width: 0, height: 0 };
  let stage: HTMLElement | null = null;
  let raster: RasterView | null = null;
  let engine: ViewportEngine = render;
  let engineCanvas: HTMLCanvasElement | null = null;
  let applyMode: () => void = () => undefined;
  let applied: ViewMode | null = null;
  const sizeFns: ((w: number, h: number, dpr: number) => void)[] = [];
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
    frameAll(): void {
      if (client.has(ENGINE_COMMANDS.frame)) { void ws.run(ENGINE_COMMANDS.frame, {}); return; }
      const b = raster?.renderer.bounds() ?? client.summary?.bounds;
      if (!b) { client.message(t('Nothing to frame')); return; }
      if (!ws.canRun(CAMERA_SET)) { client.message(ws.why(CAMERA_SET), 'error'); return; }
      camera.sync();
      camera.frame(b.min, b.max);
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
  </div>
  <div class="fsh-ws-vp-note" role="status"><p class="fsh-ws-vp-note-title"></p><p class="fsh-ws-vp-note-text fsh-selectable"></p></div>
</div>
<div class="fsh-ws-island is-tl"><span class="fsh-ws-chip fsh-ws-state" role="status"><span class="fsh-ws-dot"></span><span class="fsh-ws-state-text fsh-tabular"></span></span></div>
<div class="fsh-ws-island is-tr">
  <button class="fsh-ws-tool" type="button" data-cmd="view.frame" title="Frame All" aria-label="Frame All">${glyph('frame')}</button>
  <button class="fsh-ws-tool fsh-ws-shading-btn" type="button" aria-haspopup="menu" aria-expanded="false" title="Shading" aria-label="Shading">${glyph('shading')}<span class="fsh-ws-tool-text fsh-ws-mode-text"></span>${icon('chevronDown', 12)}</button>
  <button class="fsh-ws-tool fsh-ws-pause" type="button" data-cmd="viewport.pause" title="Pause Render" aria-label="Pause Render" aria-pressed="false">${icon('pause')}</button>
  <button class="fsh-ws-tool" type="button" data-cmd="viewport.screenshot" title="Save Viewport Image" aria-label="Save Viewport Image">${glyph('screenshot')}</button>
</div>
<div class="fsh-ws-island is-br"><span class="fsh-ws-chip fsh-ws-size fsh-tabular" data-no-i18n></span></div>
</div>`);
      host.appendChild(root);
      stage = q(root, '.fsh-ws-vp-stage');
      const frame = q(root, '.fsh-ws-vp-frame');
      engineCanvas = q<HTMLCanvasElement>(root, '.fsh-ws-vp-canvas.is-engine');
      const rasterCanvas = q<HTMLCanvasElement>(root, '.fsh-ws-vp-canvas.is-raster');
      raster = new RasterView(ws, rasterCanvas, camera);
      const modeText = q(root, '.fsh-ws-mode-text');
      const note = q(root, '.fsh-ws-vp-note');
      const noteTitle = q(root, '.fsh-ws-vp-note-title');
      const noteText = q(root, '.fsh-ws-vp-note-text');
      const stateChip = q(root, '.fsh-ws-state');
      const stateText = q(root, '.fsh-ws-state-text');
      const sizeChip = q(root, '.fsh-ws-size');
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

      applyMode = (): void => {
        const r = raster as RasterView;
        let mode = view.mode;
        if (!modeReady(mode)) mode = 'rendered';
        if (mode === applied) { shading.paint(); return; }
        applied = mode;
        const rasterOn = mode !== 'rendered';
        r.setMode(rasterOn ? mode as 'solid' | 'wireframe' | 'material' : 'overlay');
        setAttr(root, 'data-mode', mode);
        setText(modeText, t(MODE_LABEL[mode]));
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
      client.onSummary(() => { camera.sync(); raster?.sync(); layout(); paintState(); });
      client.onCatalogue(() => raster?.sync());
      client.onState(() => raster?.sync());
      render.attach(engineCanvas);
      render.onFrame(() => { setClass(frame, 'has-frame', true); paintState(); });
      paintState();
      applyMode();
      navigation(stage, root);
      void chooseEngine(frame);
    },
  });

  async function chooseEngine(frame: HTMLElement): Promise<void> {
    const { provider } = await chooseViewportEngine(STREAMED_KIND);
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
      setAttr(frame, 'data-engine', next.kind);
      next.onStatus?.(() => refreshState());
      next.setCamera(camera.engineCamera());
      camera.onChange(() => next.setCamera(camera.engineCamera()));
      applied = null;
      applyMode();
    } catch (err) {
      console.warn('the chosen viewport engine did not start', err);
    }
  }

  function navigation(target: HTMLElement, root: HTMLElement): void {
    let mode: 'orbit' | 'pan' | null = null;
    let lastX = 0, lastY = 0, startX = 0, startY = 0, moved = false, pointer = -1;
    target.addEventListener('pointerdown', (e) => {
      if (!ws.canRun(CAMERA_SET) || pointer !== -1) return;
      if (e.button === 0) mode = e.shiftKey ? 'pan' : 'orbit';
      else if (e.button === 1) mode = 'pan';
      else return;
      e.preventDefault();
      camera.sync();
      camera.hold(true);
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
      if (mode === 'orbit') camera.orbitBy(dx, dy);
      else camera.panBy(dx, dy, fitted.height || target.clientHeight);
    });
    const end = (e: PointerEvent): void => {
      if (e.pointerId !== pointer) return;
      pointer = -1;
      mode = null;
      dragging = false;
      camera.hold(false);
      setClass(root, 'is-navigating', false);
    };
    target.addEventListener('pointerup', end);
    target.addEventListener('pointercancel', end);
    target.addEventListener('auxclick', (e) => { if (e.button === 1) e.preventDefault(); });
    target.addEventListener('wheel', (e) => {
      if (!ws.canRun(CAMERA_SET)) return;
      e.preventDefault();
      if (!dragging) camera.sync();
      const unit = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? 400 : 1;
      camera.zoomBy(e.deltaY * unit);
    }, { passive: false });
  }

  return api;
}

