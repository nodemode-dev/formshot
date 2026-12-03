#include "bindings.wgsl"
#include "math.wgsl"

fn tent_axis(u: f32) -> f32 {
    if u < 0.5 {
        return -1.0 + sqrt(2.0 * u);
    }
    return 1.0 - sqrt(maxf(2.0 - 2.0 * u, 0.0));
}

fn filter_offset(u: vec2<f32>) -> vec2<f32> {
    if frame.filter_kind == FILTER_BOX {
        return vec2<f32>(u.x - 0.5, u.y - 0.5);
    }
    if frame.filter_kind == FILTER_TENT {
        let r = clamp(frame.filter_param, 0.0, 4.0);
        return vec2<f32>(tent_axis(u.x) * r, tent_axis(u.y) * r);
    }
    let s = clamp(frame.filter_param, 0.0, 2.0);
    let r = min(sqrt(-2.0 * log(maxf(1.0 - u.x, 1.0e-12))), 3.0);
    let phi = TWO_PI * u.y;
    return vec2<f32>(r * cos(phi) * s, r * sin(phi) * s);
}

fn camera_cone() -> vec2<f32> {
    if frame.cam_projection == PROJ_ORTHOGRAPHIC {
        return vec2<f32>(2.0 * frame.cam_half_h / frame.film_h, 0.0);
    }
    return vec2<f32>(0.0, atan(2.0 * frame.cam_tan_y / frame.film_h));
}

fn camera_ray(fx: f32, fy: f32, lens: vec2<f32>) -> TraceRay {
    let sx = 2.0 * fx / frame.film_w - 1.0;
    let sy = 1.0 - 2.0 * fy / frame.film_h;
    let right = frame.cam_right;
    let up = frame.cam_up;
    let fwd = frame.cam_forward;
    if frame.cam_projection == PROJ_ORTHOGRAPHIC {
        let o = frame.cam_position + right * (sx * frame.cam_half_w) + up * (sy * frame.cam_half_h);
        return TraceRay(o, 0.0, fwd, f32_inf());
    }
    let d = vec3<f32>(sx * frame.cam_tan_x, sy * frame.cam_tan_y, -1.0);
    if frame.cam_aperture > 0.0 {
        let l = concentric_disk(lens) * frame.cam_aperture;
        let focus = d * frame.cam_focus;
        let dir = normalize_or(focus - vec3<f32>(l.x, l.y, 0.0), vec3<f32>(0.0));
        let o = frame.cam_position + right * l.x + up * l.y;
        let w = normalize_or(right * dir.x + up * dir.y - fwd * dir.z, vec3<f32>(0.0));
        return TraceRay(o, 0.0, w, f32_inf());
    }
    let dn = normalize_or(d, vec3<f32>(0.0));
    let w = normalize_or(right * dn.x + up * dn.y - fwd * dn.z, vec3<f32>(0.0));
    return TraceRay(frame.cam_position, 0.0, w, f32_inf());
}
