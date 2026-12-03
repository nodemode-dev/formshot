#include "bindings.wgsl"
#include "math.wgsl"
#include "sampler.wgsl"
#include "features.wgsl"

const INST_MOVING: u32 = 256u;
const TR_MOTION_MAP: u32 = 1u;
const TR_CAMERA: u32 = 2u;
const POSE_FLOATS: u32 = 16u;
const CAMERA_KEY_FLOATS: u32 = 8u;
const SLERP_LINEAR_DOT: f32 = 0.9995;
const MOTION_STILL: f32 = -1.0;

var<private> path_time: f32;

struct Pose {
    t: vec3<f32>,
    q: vec4<f32>,
    s0: vec3<f32>,
    s1: vec3<f32>,
    s2: vec3<f32>,
}

struct CameraPose {
    position: vec3<f32>,
    right: vec3<f32>,
    up: vec3<f32>,
    forward: vec3<f32>,
}

fn transport_on() -> bool {
    return (USE_MOTION || USE_SPECTRAL) && frame.transport != NONE;
}

fn transport_offset(word: u32) -> u32 {
    return u32(tables[frame.transport + word]);
}

fn motion_on() -> bool {
    return USE_MOTION && frame.transport != NONE && (transport_offset(TR_MOTION_MAP) != 0u || transport_offset(TR_CAMERA) != 0u);
}

fn begin_path_time(sp: PixelSampler, centre: bool) {
    path_time = 0.0;
    if motion_on() {
        path_time = select(sampler_1d(sp, DIM_TIME), 0.5, centre);
    }
}

fn quat_normalize(q: vec4<f32>) -> vec4<f32> {
    let l = sqrt(q.x * q.x + q.y * q.y + q.z * q.z + q.w * q.w);
    if l > 0.0 && finite_f32(l) {
        return q / l;
    }
    return vec4<f32>(0.0, 0.0, 0.0, 1.0);
}

fn quat_slerp(a: vec4<f32>, b0: vec4<f32>, t: f32) -> vec4<f32> {
    var d = a.x * b0.x + a.y * b0.y + a.z * b0.z + a.w * b0.w;
    var b = b0;
    if d < 0.0 {
        d = -d;
        b = -b0;
    }
    var wa = 1.0 - t;
    var wb = t;
    if !(d > SLERP_LINEAR_DOT) {
        let th = safe_acos(d);
        let s = sin(th);
        wa = sin((1.0 - t) * th) / s;
        wb = sin(t * th) / s;
    }
    return quat_normalize(a * wa + b * wb);
}

fn quat_rotate(q: vec4<f32>, v: vec3<f32>) -> vec3<f32> {
    let u = q.xyz;
    let t = cross3(u, v) * 2.0;
    return v + t * q.w + cross3(u, t);
}

fn quat_rows(q0: vec4<f32>) -> array<vec3<f32>, 3> {
    let q = quat_normalize(q0);
    let x = q.x;
    let y = q.y;
    let z = q.z;
    let w = q.w;
    return array<vec3<f32>, 3>(
        vec3<f32>(1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - z * w), 2.0 * (x * z + y * w)),
        vec3<f32>(2.0 * (x * y + z * w), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - x * w)),
        vec3<f32>(2.0 * (x * z - y * w), 2.0 * (y * z + x * w), 1.0 - 2.0 * (x * x + y * y)),
    );
}

fn read3(o: u32) -> vec3<f32> {
    return vec3<f32>(tables[o], tables[o + 1u], tables[o + 2u]);
}

fn read_pose(o: u32) -> Pose {
    let q = vec4<f32>(tables[o + 3u], tables[o + 4u], tables[o + 5u], tables[o + 6u]);
    return Pose(read3(o), q, read3(o + 7u), read3(o + 10u), read3(o + 13u));
}

fn pose_lerp(a: Pose, b: Pose, f: f32) -> Pose {
    return Pose(
        a.t + (b.t - a.t) * f,
        quat_slerp(a.q, b.q, f),
        a.s0 + (b.s0 - a.s0) * f,
        a.s1 + (b.s1 - a.s1) * f,
        a.s2 + (b.s2 - a.s2) * f,
    );
}

fn key_segment(count: u32, time: f32) -> vec2<f32> {
    let n = f32(count - 1u);
    var x = 0.0;
    if finite_f32(time) {
        x = clampf(time, 0.0, 1.0) * n;
    }
    let i = min(floor(x), n - 1.0);
    return vec2<f32>(i, x - i);
}

fn cof(a: array<vec3<f32>, 3>, r0: u32, c0: u32, r1: u32, c1: u32) -> f32 {
    return a[r0][c0] * a[r1][c1] - a[r0][c1] * a[r1][c0];
}

fn finite_rows(r: array<vec4<f32>, 3>) -> bool {
    return finite_v3(r[0].xyz) && finite_f32(r[0].w) && finite_v3(r[1].xyz) && finite_f32(r[1].w) && finite_v3(r[2].xyz) && finite_f32(r[2].w);
}

fn place_pose(rec: ptr<function, Instance>, p: Pose) -> bool {
    var s = array<vec3<f32>, 3>(p.s0, p.s1, p.s2);
    let d = s[0][0] * (s[1][1] * s[2][2] - s[1][2] * s[2][1]) - s[0][1] * (s[1][0] * s[2][2] - s[1][2] * s[2][0])
        + s[0][2] * (s[1][0] * s[2][1] - s[1][1] * s[2][0]);
    if d == 0.0 || !finite_f32(d) {
        return false;
    }
    var it = array<vec3<f32>, 3>(
        vec3<f32>(cof(s, 1u, 1u, 2u, 2u), -cof(s, 1u, 0u, 2u, 2u), cof(s, 1u, 0u, 2u, 1u)) / d,
        vec3<f32>(-cof(s, 0u, 1u, 2u, 2u), cof(s, 0u, 0u, 2u, 2u), -cof(s, 0u, 0u, 2u, 1u)) / d,
        vec3<f32>(cof(s, 0u, 1u, 1u, 2u), -cof(s, 0u, 0u, 1u, 2u), cof(s, 0u, 0u, 1u, 1u)) / d,
    );
    var r = quat_rows(p.q);
    var world: array<vec4<f32>, 3>;
    var inv: array<vec4<f32>, 3>;
    for (var i = 0u; i < 3u; i += 1u) {
        let l = vec3<f32>(
            r[i][0] * s[0][0] + r[i][1] * s[1][0] + r[i][2] * s[2][0],
            r[i][0] * s[0][1] + r[i][1] * s[1][1] + r[i][2] * s[2][1],
            r[i][0] * s[0][2] + r[i][1] * s[1][2] + r[i][2] * s[2][2],
        );
        world[i] = vec4<f32>(l, p.t[i]);
        let li = vec3<f32>(
            it[0][i] * r[0][0] + it[1][i] * r[0][1] + it[2][i] * r[0][2],
            it[0][i] * r[1][0] + it[1][i] * r[1][1] + it[2][i] * r[1][2],
            it[0][i] * r[2][0] + it[1][i] * r[2][1] + it[2][i] * r[2][2],
        );
        inv[i] = vec4<f32>(li, 0.0);
    }
    for (var i = 0u; i < 3u; i += 1u) {
        inv[i].w = -(inv[i].x * p.t.x + inv[i].y * p.t.y + inv[i].z * p.t.z);
    }
    if !finite_rows(world) || !finite_rows(inv) {
        return false;
    }
    (*rec).world = world;
    (*rec).inv = inv;
    (*rec).flags = ((*rec).flags & ~INST_FLIP) | select(0u, INST_FLIP, d < 0.0);
    return true;
}

fn instance_at(i: u32) -> Instance {
    var rec = instances[i];
    if USE_MOTION && (rec.flags & INST_MOVING) != 0u && frame.transport != NONE && path_time != MOTION_STILL {
        let map = transport_offset(TR_MOTION_MAP);
        let keys = select(0u, u32(tables[frame.transport + map + i]), map != 0u);
        if keys != 0u {
            let o = frame.transport + keys;
            let count = u32(tables[o]);
            if count >= 2u {
                let seg = key_segment(count, path_time);
                let k = u32(seg.x);
                let a = read_pose(o + 1u + k * POSE_FLOATS);
                let b = read_pose(o + 1u + (k + 1u) * POSE_FLOATS);
                if !place_pose(&rec, pose_lerp(a, b, seg.y)) {
                    if seg.y < 0.5 {
                        place_pose(&rec, a);
                    } else {
                        place_pose(&rec, b);
                    }
                }
            }
        }
    }
    return rec;
}

fn camera_pose() -> CameraPose {
    var c = CameraPose(frame.cam_position, frame.cam_right, frame.cam_up, frame.cam_forward);
    if USE_MOTION && frame.transport != NONE {
        let cam = transport_offset(TR_CAMERA);
        if cam != 0u {
            let o = frame.transport + cam;
            let count = u32(tables[o]);
            if count >= 2u {
                let seg = key_segment(count, path_time);
                let a = o + 1u + u32(seg.x) * CAMERA_KEY_FLOATS;
                let b = a + CAMERA_KEY_FLOATS;
                let pa = read3(a);
                let qa = vec4<f32>(tables[a + 4u], tables[a + 5u], tables[a + 6u], tables[a + 7u]);
                let qb = vec4<f32>(tables[b + 4u], tables[b + 5u], tables[b + 6u], tables[b + 7u]);
                let q = quat_slerp(qa, qb, seg.y);
                c.position = pa + (read3(b) - pa) * seg.y;
                c.right = normalize_or(quat_rotate(q, vec3<f32>(1.0, 0.0, 0.0)), vec3<f32>(1.0, 0.0, 0.0));
                c.up = normalize_or(quat_rotate(q, vec3<f32>(0.0, 1.0, 0.0)), vec3<f32>(0.0, 1.0, 0.0));
                c.forward = normalize_or(quat_rotate(q, vec3<f32>(0.0, 0.0, -1.0)), vec3<f32>(0.0, 0.0, -1.0));
            }
        }
    }
    return c;
}
