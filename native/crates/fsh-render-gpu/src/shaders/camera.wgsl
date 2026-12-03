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
    let p = frame.cam_projection;
    if p == PROJ_ORTHOGRAPHIC {
        return vec2<f32>(2.0 * frame.cam_half_h / frame.film_h, 0.0);
    }
    if p == PROJ_FISHEYE_EQUIDISTANT || p == PROJ_FISHEYE_EQUISOLID {
        return vec2<f32>(0.0, frame.cam_fish_fov / (frame.cam_fish_edge * frame.film_h));
    }
    if p == PROJ_EQUIRECTANGULAR {
        return vec2<f32>(0.0, PI / frame.film_h);
    }
    if p == PROJ_CYLINDRICAL {
        return vec2<f32>(0.0, TWO_PI / frame.film_w);
    }
    return vec2<f32>(0.0, atan(2.0 * frame.cam_tan_y / frame.film_h));
}

fn camera_aperture_point(u: vec2<f32>) -> vec2<f32> {
    if frame.cam_blades < 3u {
        return concentric_disk(u);
    }
    let n = f32(frame.cam_blades);
    let f = u.x * n;
    let i = min(floor(f), n - 1.0);
    let a = clamp(f - i, 0.0, 1.0);
    let step = TWO_PI / n;
    let p0 = frame.cam_blade_rot + HALF_PI + i * step;
    let p1 = p0 + step;
    let c0 = sin_cos(p0);
    let c1 = sin_cos(p1);
    let s = sqrt(a);
    let b = u.y;
    return vec2<f32>(s * ((1.0 - b) * c0.y + b * c1.y), s * ((1.0 - b) * c0.x + b * c1.x));
}

fn camera_lens_point(u: vec2<f32>) -> vec2<f32> {
    var p = camera_aperture_point(u);
    if frame.cam_squeeze != 1.0 {
        let k = sqrt(max(frame.cam_squeeze, 1.0e-3));
        p = vec2<f32>(p.x / k, p.y * k);
    }
    return p * frame.cam_aperture;
}

fn camera_direction(sx: f32, sy: f32) -> vec4<f32> {
    let p = frame.cam_projection;
    if p == PROJ_SHIFTED {
        return vec4<f32>((sx + 2.0 * frame.cam_shift_x) * frame.cam_tan_x, (sy + 2.0 * frame.cam_shift_y) * frame.cam_tan_y, -1.0, 1.0);
    }
    if p == PROJ_EQUIRECTANGULAR {
        let lon = sin_cos(sx * PI);
        let lat = sin_cos(sy * HALF_PI);
        return vec4<f32>(lat.y * lon.x, lat.x, -lat.y * lon.y, 1.0);
    }
    if p == PROJ_CYLINDRICAL {
        let lon = sin_cos(sx * PI);
        return vec4<f32>(lon.x, sy * frame.cam_tan_y, -lon.y, 1.0);
    }
    let px = sx * frame.cam_aspect;
    let py = sy;
    let r = sqrt(px * px + py * py);
    let rho = r / frame.cam_fish_edge;
    if rho > 1.0 && frame.cam_fish_edge == 1.0 {
        return vec4<f32>(0.0);
    }
    let half = 0.5 * frame.cam_fish_fov;
    var theta = rho * half;
    if p == PROJ_FISHEYE_EQUISOLID {
        theta = 2.0 * safe_asin(rho * sin_cos(0.5 * half).x);
    }
    if r < 1.0e-7 {
        return vec4<f32>(0.0, 0.0, -1.0, 1.0);
    }
    let t = sin_cos(theta);
    let s = t.x / r;
    return vec4<f32>(px * s, py * s, -t.y, 1.0);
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
    var d = vec3<f32>(sx * frame.cam_tan_x, sy * frame.cam_tan_y, -1.0);
    if frame.cam_projection != PROJ_PERSPECTIVE {
        let e = camera_direction(sx, sy);
        if e.w == 0.0 {
            return TraceRay(frame.cam_position, 0.0, fwd, -1.0);
        }
        d = e.xyz;
        if frame.cam_projection != PROJ_SHIFTED {
            let pn = normalize_or(d, vec3<f32>(0.0));
            let pw = normalize_or(right * pn.x + up * pn.y - fwd * pn.z, vec3<f32>(0.0));
            return TraceRay(frame.cam_position, 0.0, pw, f32_inf());
        }
    }
    if frame.cam_aperture > 0.0 {
        let l = camera_lens_point(lens);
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
