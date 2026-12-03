#include "bindings.wgsl"
#include "math.wgsl"
#include "env.wgsl"
#include "texture.wgsl"
#include "lighting.wgsl"

fn pin_ramp(half: f32, dist: f32, softness: f32) -> f32 {
    if dist < 0.0 {
        return 0.0;
    }
    if softness <= 0.0 {
        return 1.0;
    }
    return smooth_step(0.0, softness * half, dist);
}

fn pin_weight(p: PinRecord, w: vec3<f32>) -> f32 {
    let c = dot3(w, p.direction);
    if !(c > 0.0) {
        return 0.0;
    }
    if p.disc {
        let a = acos(clampf(c, -1.0, 1.0));
        return pin_ramp(p.half_w, p.half_w - a, p.softness);
    }
    let x = atan2(dot3(w, p.tangent), c);
    let y = atan2(dot3(w, p.bitangent), c);
    return pin_ramp(p.half_w, p.half_w - abs(x), p.softness) * pin_ramp(p.half_h, p.half_h - abs(y), p.softness);
}

fn pins_radiance(w: vec3<f32>, camera: bool) -> vec3<f32> {
    var sum = vec3<f32>(0.0);
    let n = lt_pin_count();
    for (var i = 0u; i < n; i += 1u) {
        let p = lt_pin(i);
        if camera && !p.camera {
            continue;
        }
        let k = pin_weight(p, w);
        if k > 0.0 {
            sum += p.radiance * k;
        }
    }
    return sum;
}

fn dome_lookup(dm: DomeRecord, o: vec3<f32>, w: vec3<f32>) -> vec3<f32> {
    let rel = o - dm.centre;
    let r2 = dm.radius * dm.radius;
    if dot3(rel, rel) > r2 || (dm.ground && o.y < dm.centre.y) {
        return w;
    }
    if dm.ground && w.y < 0.0 {
        let t = (dm.centre.y - o.y) / w.y;
        let x = o + w * t;
        let dx = x.x - dm.centre.x;
        let dz = x.z - dm.centre.z;
        if dx * dx + dz * dz <= r2 {
            return normalize_or(x - dm.projection, w);
        }
    }
    let b = dot3(rel, w);
    let c = dot3(rel, rel) - r2;
    let t = -b + sqrt(maxf(b * b - c, 0.0));
    return normalize_or(o + w * t - dm.projection, w);
}

fn env_extras_on() -> bool {
    return lt_pin_count() > 0u || lt_dome().valid;
}

fn env_through_dome(o: vec3<f32>, d: vec3<f32>) -> vec3<f32> {
    let dm = lt_dome();
    if dm.valid {
        return env_eval(dome_lookup(dm, o, d));
    }
    return env_eval(d);
}

fn env_radiance(o: vec3<f32>, d: vec3<f32>) -> vec3<f32> {
    let base = env_through_dome(o, d);
    if lt_pin_count() == 0u {
        return base;
    }
    return base + pins_radiance(d, false);
}

fn env_sample_from(p: vec3<f32>, u: vec2<f32>, extras: bool) -> EnvSample {
    if !extras {
        return env_sample(u);
    }
    var es = env_sample_direction(u);
    if es.valid {
        es.radiance = env_radiance(p, es.wi);
    }
    return es;
}

fn backplate_position(fit: u32, fx: f32, fy: f32, film_w: f32, film_h: f32, iw: f32, ih: f32) -> vec3<f32> {
    if !(iw > 0.0 && ih > 0.0 && film_w > 0.0 && film_h > 0.0) {
        return vec3<f32>(0.0);
    }
    if fit == 2u {
        return vec3<f32>(fx, fy, 1.0);
    }
    var sc = maxf(film_w / iw, film_h / ih);
    if fit == 1u {
        sc = minf(film_w / iw, film_h / ih);
    }
    let x = (fx * film_w - (film_w - iw * sc) * 0.5) / (iw * sc);
    let y = (fy * film_h - (film_h - ih * sc) * 0.5) / (ih * sc);
    if x >= 0.0 && x <= 1.0 && y >= 0.0 && y <= 1.0 {
        return vec3<f32>(x, y, 1.0);
    }
    return vec3<f32>(0.0);
}

fn backplate_at(f: vec2<f32>) -> vec4<f32> {
    let bk = lt_back();
    if !bk.valid || bk.backplate == NONE {
        return vec4<f32>(0.0);
    }
    let img = tex_image(bk.backplate);
    if img.levels == 0u {
        return vec4<f32>(0.0);
    }
    let lv = tex_level(img, 0u);
    let q = backplate_position(bk.fit, f.x, f.y, frame.cam_half_w / frame.cam_half_h, 1.0, f32(lv.width), f32(lv.height));
    if q.z == 0.0 {
        return vec4<f32>(0.0);
    }
    let v = tex_sample(bk.backplate, vec2<f32>(q.x, 1.0 - q.y), 0.0, TEX_WRAP_CLAMP, TEX_FILTER_BILINEAR, vec4<f32>(0.0));
    return vec4<f32>(v.xyz * bk.backplate_intensity, 1.0);
}

fn equirect_picture(t: u32, d: vec3<f32>, c: f32, s: f32) -> vec4<f32> {
    let img = tex_image(t);
    if img.levels == 0u {
        return vec4<f32>(0.0);
    }
    let lv = tex_level(img, 0u);
    let w = lv.width;
    let h = lv.height;
    let uv = equirect_uv_from_dir(vec3<f32>(c * d.x - s * d.z, d.y, s * d.x + c * d.z));
    if !finite_f32(uv.x) || !finite_f32(uv.y) {
        return vec4<f32>(0.0);
    }
    let x = uv.x * f32(w) - 0.5;
    let y = clamp(uv.y * f32(h) - 0.5, 0.0, f32(h - 1u));
    let xf = floor(x);
    let yf = floor(y);
    let fx = x - xf;
    let fy = y - yf;
    var i0 = i32(xf) % i32(w);
    if i0 < 0 {
        i0 += i32(w);
    }
    let i0u = u32(i0);
    let i1 = (i0u + 1u) % w;
    let j0 = min(u32(yf), h - 1u);
    let j1 = min(j0 + 1u, h - 1u);
    let a = tex_texel(img, lv, i0u, j0) * (1.0 - fx) + tex_texel(img, lv, i1, j0) * fx;
    let b = tex_texel(img, lv, i0u, j1) * (1.0 - fx) + tex_texel(img, lv, i1, j1) * fx;
    let v = tex_to_shading(img.space, a * (1.0 - fy) + b * fy);
    return vec4<f32>(v.xyz, 1.0);
}

fn seen_environment(o: vec3<f32>, d: vec3<f32>, from_camera: bool) -> vec3<f32> {
    let bk = lt_back();
    if bk.valid && bk.background != NONE && (from_camera || bk.reflections) {
        var look = d;
        let dm = lt_dome();
        if dm.valid {
            look = dome_lookup(dm, o, d);
        }
        let v = equirect_picture(bk.background, look, bk.cos_r, bk.sin_r);
        if v.w > 0.0 {
            return v.xyz * bk.background_intensity;
        }
    }
    let base = env_through_dome(o, d);
    if lt_pin_count() == 0u {
        return base;
    }
    return base + pins_radiance(d, from_camera);
}
