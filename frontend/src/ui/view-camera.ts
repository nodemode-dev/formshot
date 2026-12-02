import {
  cameraArgs, DEFAULT_POSE, eyeOf, frameBounds, orbit, pan, poseFromLook, samePose, zoom, type Pose,
} from '../engine/camera-nav';
import type { RasterCamera } from '../engine/raster/renderer';
import { vec3, type Vec3 } from '../engine/types';
import type { ViewportCamera } from '../engine/viewport-engine';
import { coalesce, type Workspace } from './context';

export const CAMERA_SET = 'camera.set';
export const INTERACTION = 'render.interaction';
export const BARRIER = 'history.barrier';
const DEFAULT_FOCAL = 50;
const DEFAULT_SENSOR = 36;
const MIN_FOCAL = 6;
const MAX_FOCAL = 800;
const FOV_PER_WHEEL_UNIT = 0.0015;

export class ViewCamera {
  pose: Pose = { ...DEFAULT_POSE };
  focal = DEFAULT_FOCAL;
  sensor = DEFAULT_SENSOR;
  orthoHeight: number | null = null;
  aspect = 16 / 9;
  private holding = 0;
  private readonly fns = new Set<() => void>();
  private readonly interactionFns = new Set<(active: boolean) => void>();
  private readonly sendPose: (p: Pose) => void;
  private readonly sendFocal: (f: number) => void;

  constructor(private readonly ws: Workspace) {
    this.sendPose = coalesce<Pose>((p) => this.quiet(CAMERA_SET, cameraArgs(p)));
    this.sendFocal = coalesce<number>((f) => this.quiet(CAMERA_SET, { focal_length_mm: +f.toFixed(3) }));
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  get editable(): boolean { return this.ws.canRun(CAMERA_SET); }
  get tanX(): number { return this.sensor / (2 * Math.max(this.focal, 1e-3)); }
  get fovY(): number { return 2 * Math.atan(this.tanX / Math.max(this.aspect, 1e-3)); }

  hold(on: boolean): void {
    this.holding = Math.max(0, this.holding + (on ? 1 : -1));
    if (!on && this.holding === 0) this.sync();
  }

  sync(): void {
    if (this.holding > 0) return;
    const cam = this.ws.client.summary?.camera;
    if (!cam) return;
    let changed = false;
    const position = vec3(cam.position), target = vec3(cam.target);
    if (position && target) {
      const next = poseFromLook(position, target);
      if (!samePose(next, this.pose)) { this.pose = next; changed = true; }
    }
    const f = typeof cam.focal_length_mm === 'number' && cam.focal_length_mm > 0 ? cam.focal_length_mm : this.focal;
    const s = typeof cam.sensor_width_mm === 'number' && cam.sensor_width_mm > 0 ? cam.sensor_width_mm : this.sensor;
    const ortho = cam.projection === 'orthographic' && typeof cam.ortho_height === 'number' && cam.ortho_height > 0 ? cam.ortho_height : null;
    if (f !== this.focal || s !== this.sensor || ortho !== this.orthoHeight) { this.focal = f; this.sensor = s; this.orthoHeight = ortho; changed = true; }
    if (changed) this.emit();
  }

  setPose(pose: Pose, send = true): void {
    if (samePose(pose, this.pose)) return;
    this.pose = pose;
    this.emit();
    if (send && this.editable) this.sendPose(pose);
  }

  orbitBy(dx: number, dy: number): void { this.setPose(orbit(this.pose, dx, dy)); }
  panBy(dx: number, dy: number, viewportHeight: number): void {
    if (this.orthoHeight) {
      const k = this.orthoHeight / Math.max(viewportHeight, 1);
      const scaled = pan({ ...this.pose, distance: 1 }, dx * k, dy * k, 1, 2 * Math.atan(0.5));
      this.setPose({ ...this.pose, target: scaled.target });
      return;
    }
    this.setPose(pan(this.pose, dx, dy, viewportHeight, this.fovY));
  }
  zoomBy(delta: number): void { this.setPose(zoom(this.pose, delta)); }

  dollyTo(point: Vec3, delta: number): void {
    const next = zoom(this.pose, delta);
    const k = 1 - next.distance / this.pose.distance;
    const target: Vec3 = [
      this.pose.target[0] + (point[0] - this.pose.target[0]) * k,
      this.pose.target[1] + (point[1] - this.pose.target[1]) * k,
      this.pose.target[2] + (point[2] - this.pose.target[2]) * k,
    ];
    this.setPose({ ...next, target });
  }

  fieldOfViewBy(delta: number): void {
    const f = Math.min(MAX_FOCAL, Math.max(MIN_FOCAL, this.focal * Math.exp(-delta * FOV_PER_WHEEL_UNIT)));
    if (Math.abs(f - this.focal) < 1e-6) return;
    this.focal = f;
    this.emit();
    if (this.editable) this.sendFocal(f);
  }

  look(yaw: number, pitch: number): void { this.setPose({ ...this.pose, yaw, pitch }); }

  frame(min: Vec3, max: Vec3): void {
    this.setPose(frameBounds(this.pose, min, max, this.fovY, this.aspect));
  }

  onInteraction(fn: (active: boolean) => void): () => void { this.interactionFns.add(fn); return () => { this.interactionFns.delete(fn); }; }

  interaction(active: boolean): void {
    for (const fn of this.interactionFns) fn(active);
    void this.quiet(INTERACTION, { active });
    if (!active) void this.quiet(BARRIER, {});
  }

  raster(): RasterCamera {
    return { eye: eyeOf(this.pose), target: [...this.pose.target], up: [0, 1, 0], tanX: this.tanX, orthoHeight: this.orthoHeight };
  }

  engineCamera(): ViewportCamera {
    return { position: eyeOf(this.pose), target: [...this.pose.target], up: [0, 1, 0], focalLengthMm: this.focal, sensorWidthMm: this.sensor, orthoHeight: this.orthoHeight };
  }

  private async quiet(name: string, args: Record<string, unknown>): Promise<unknown> {
    if (!this.ws.canRun(name)) return undefined;
    try { return await this.ws.client.dispatch(name, args); } catch (err) {
      if (name === CAMERA_SET) this.ws.client.message(err instanceof Error ? err.message : String(err), 'error');
      return undefined;
    }
  }

  private emit(): void { for (const fn of this.fns) fn(); }
}
