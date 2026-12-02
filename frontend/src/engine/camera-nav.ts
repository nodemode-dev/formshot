import type { Vec3 } from './types';

export interface Pose {
  target: Vec3;
  distance: number;
  yaw: number;
  pitch: number;
}

export const ORBIT_RAD_PER_PX = 0.008;
export const ZOOM_PER_WHEEL_UNIT = 0.0015;
export const SENSOR_HEIGHT_MM = 24;
const PITCH_LIMIT = Math.PI / 2 - 1e-3;
const MIN_DISTANCE = 1e-3;
const MAX_DISTANCE = 1e6;
const UP: Vec3 = [0, 1, 0];

export const DEFAULT_POSE: Pose = { target: [0, 0, 0], distance: 4, yaw: Math.PI / 6, pitch: Math.PI / 9 };

const add = (a: Vec3, b: Vec3): Vec3 => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const sub = (a: Vec3, b: Vec3): Vec3 => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const scale = (a: Vec3, s: number): Vec3 => [a[0] * s, a[1] * s, a[2] * s];
const cross = (a: Vec3, b: Vec3): Vec3 => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const length = (a: Vec3): number => Math.hypot(a[0], a[1], a[2]);
const normalize = (a: Vec3): Vec3 => { const l = length(a); return l > 1e-12 ? scale(a, 1 / l) : [0, 0, 1]; };
const clamp = (v: number, lo: number, hi: number): number => Math.min(hi, Math.max(lo, v));

export function direction(pose: Pose): Vec3 {
  const cp = Math.cos(pose.pitch);
  return [cp * Math.sin(pose.yaw), Math.sin(pose.pitch), cp * Math.cos(pose.yaw)];
}

export function eyeOf(pose: Pose): Vec3 {
  return add(pose.target, scale(direction(pose), pose.distance));
}

export function poseFromLook(position: Vec3, target: Vec3): Pose {
  const v = sub(position, target);
  const d = length(v);
  if (d < 1e-9) return { ...DEFAULT_POSE, target };
  const n = scale(v, 1 / d);
  return { target, distance: d, yaw: Math.atan2(n[0], n[2]), pitch: clamp(Math.asin(clamp(n[1], -1, 1)), -PITCH_LIMIT, PITCH_LIMIT) };
}

export function orbit(pose: Pose, dx: number, dy: number): Pose {
  return { ...pose, yaw: pose.yaw - dx * ORBIT_RAD_PER_PX, pitch: clamp(pose.pitch + dy * ORBIT_RAD_PER_PX, -PITCH_LIMIT, PITCH_LIMIT) };
}

export function verticalFov(focalMm: number): number {
  const f = Number.isFinite(focalMm) && focalMm > 0 ? focalMm : 50;
  return 2 * Math.atan(SENSOR_HEIGHT_MM / (2 * f));
}

export function pan(pose: Pose, dx: number, dy: number, viewportHeight: number, fovY: number): Pose {
  const forward = scale(direction(pose), -1);
  const right = normalize(cross(forward, UP));
  const up = cross(right, forward);
  const unit = (2 * pose.distance * Math.tan(fovY / 2)) / Math.max(viewportHeight, 1);
  return { ...pose, target: add(pose.target, add(scale(right, -dx * unit), scale(up, dy * unit))) };
}

export function zoom(pose: Pose, wheelDelta: number): Pose {
  const factor = Math.exp(wheelDelta * ZOOM_PER_WHEEL_UNIT);
  return { ...pose, distance: clamp(pose.distance * factor, MIN_DISTANCE, MAX_DISTANCE) };
}

export function frameBounds(pose: Pose, min: Vec3, max: Vec3, fovY: number, aspect: number): Pose {
  const center = scale(add(min, max), 0.5);
  const radius = Math.max(length(sub(max, min)) / 2, MIN_DISTANCE);
  const fovX = 2 * Math.atan(Math.tan(fovY / 2) * Math.max(aspect, 1e-3));
  const half = Math.min(fovY, fovX) / 2;
  const distance = clamp((radius / Math.sin(Math.max(half, 1e-3))) * 1.05, MIN_DISTANCE, MAX_DISTANCE);
  return { ...pose, target: center, distance };
}

export function cameraArgs(pose: Pose): { position: Vec3; target: Vec3; up: Vec3 } {
  const round = (v: Vec3): Vec3 => [+v[0].toFixed(6), +v[1].toFixed(6), +v[2].toFixed(6)];
  return { position: round(eyeOf(pose)), target: round(pose.target), up: UP };
}

export function samePose(a: Pose, b: Pose): boolean {
  const eps = 1e-6;
  return Math.abs(a.distance - b.distance) < eps && Math.abs(a.yaw - b.yaw) < eps && Math.abs(a.pitch - b.pitch) < eps
    && length(sub(a.target, b.target)) < eps;
}
