#include "bindings.wgsl"
#include "math.wgsl"

const TEX_SPACE_SRGB: u32 = 0u;
const TEX_SPACE_LINEAR: u32 = 1u;
const TEX_STORAGE_RGBA8: u32 = 0u;
const TEX_STORAGE_RGB8: u32 = 2u;
const TEX_WRAP_CLAMP: u32 = 1u;
const TEX_WRAP_MIRROR: u32 = 2u;
const TEX_FILTER_NEAREST: u32 = 0u;
const TEX_FILTER_BILINEAR: u32 = 1u;

struct TexImage {
    levels: u32,
    space: u32,
    storage: u32,
    level0: u32,
}

struct TexLevel {
    width: u32,
    height: u32,
    base: u32,
}

fn tex_word(i: u32) -> u32 {
    return u32(tables[i]);
}

fn tex_image(t: u32) -> TexImage {
    if frame.textures == NONE || t >= tex_word(frame.textures) {
        return TexImage(0u, 0u, 0u, 0u);
    }
    let r = frame.textures + 4u + 4u * t;
    return TexImage(tex_word(r), tex_word(r + 1u), tex_word(r + 2u), frame.textures + tex_word(r + 3u));
}

fn tex_level(img: TexImage, l: u32) -> TexLevel {
    let r = img.level0 + 4u * l;
    return TexLevel(tex_word(r), tex_word(r + 1u), frame.textures + tex_word(r + 2u) * 65536u + tex_word(r + 3u));
}

fn tex_texel(img: TexImage, lv: TexLevel, x: u32, y: u32) -> vec4<f32> {
    let i = y * lv.width + x;
    if img.storage == TEX_STORAGE_RGB8 {
        let w = tex_word(lv.base + i);
        let c = vec3<u32>(w & 255u, (w >> 8u) & 255u, w >> 16u);
        if img.space == TEX_SPACE_SRGB {
            let lut = frame.textures + tex_word(frame.textures + 1u);
            return vec4<f32>(tables[lut + c.x], tables[lut + c.y], tables[lut + c.z], 1.0);
        }
        return vec4<f32>(f32(c.x) / 255.0, f32(c.y) / 255.0, f32(c.z) / 255.0, 1.0);
    }
    if img.storage == TEX_STORAGE_RGBA8 {
        let o = lv.base + 2u * i;
        let rg = tex_word(o);
        let ba = tex_word(o + 1u);
        let c = vec4<u32>(rg & 255u, rg >> 8u, ba & 255u, ba >> 8u);
        if img.space == TEX_SPACE_SRGB {
            let lut = frame.textures + tex_word(frame.textures + 1u);
            return vec4<f32>(tables[lut + c.x], tables[lut + c.y], tables[lut + c.z], f32(c.w) / 255.0);
        }
        return vec4<f32>(f32(c.x) / 255.0, f32(c.y) / 255.0, f32(c.z) / 255.0, f32(c.w) / 255.0);
    }
    let o = lv.base + 4u * i;
    return vec4<f32>(tables[o], tables[o + 1u], tables[o + 2u], tables[o + 3u]);
}

fn tex_wrap(i: i32, n: i32, mode: u32) -> u32 {
    if mode == TEX_WRAP_CLAMP {
        return u32(clamp(i, 0, n - 1));
    }
    if mode == TEX_WRAP_MIRROR {
        let p = 2 * n;
        var m = i % p;
        if m < 0 {
            m += p;
        }
        if m >= n {
            m = p - 1 - m;
        }
        return u32(m);
    }
    var m = i % n;
    if m < 0 {
        m += n;
    }
    return u32(m);
}

fn tex_coord(x: f32) -> i32 {
    return i32(clamp(x, -1073741824.0, 1073741824.0));
}

fn tex_nearest(img: TexImage, uv: vec2<f32>, wrap: u32) -> vec4<f32> {
    let lv = tex_level(img, 0u);
    let w = i32(lv.width);
    let h = i32(lv.height);
    let x = tex_wrap(tex_coord(floor(uv.x * f32(w))), w, wrap);
    let y = tex_wrap(tex_coord(floor((1.0 - uv.y) * f32(h))), h, wrap);
    return tex_texel(img, lv, x, y);
}

fn tex_bilinear(img: TexImage, l: u32, uv: vec2<f32>, wrap: u32) -> vec4<f32> {
    let lv = tex_level(img, l);
    let w = i32(lv.width);
    let h = i32(lv.height);
    let x = uv.x * f32(w) - 0.5;
    let y = (1.0 - uv.y) * f32(h) - 0.5;
    let fx = floor(x);
    let fy = floor(y);
    let tx = x - fx;
    let ty = y - fy;
    let ix = tex_coord(fx);
    let iy = tex_coord(fy);
    let x0 = tex_wrap(ix, w, wrap);
    let x1 = tex_wrap(ix + 1, w, wrap);
    let y0 = tex_wrap(iy, h, wrap);
    let y1 = tex_wrap(iy + 1, h, wrap);
    let top = tex_texel(img, lv, x0, y0) * (1.0 - tx) + tex_texel(img, lv, x1, y0) * tx;
    let bottom = tex_texel(img, lv, x0, y1) * (1.0 - tx) + tex_texel(img, lv, x1, y1) * tx;
    return top * (1.0 - ty) + bottom * ty;
}

fn tex_to_shading(space: u32, v: vec4<f32>) -> vec4<f32> {
    if space == TEX_SPACE_SRGB || space == TEX_SPACE_LINEAR {
        return vec4<f32>(
            0.6130974 * v.x + 0.33952315 * v.y + 0.04737945 * v.z,
            0.07019372 * v.x + 0.9163539 * v.y + 0.0134524 * v.z,
            0.020615593 * v.x + 0.10956977 * v.y + 0.8698146 * v.z,
            v.w,
        );
    }
    return v;
}

fn tex_sample(t: u32, uv: vec2<f32>, footprint: f32, wrap: u32, mode: u32, fallback: vec4<f32>) -> vec4<f32> {
    let img = tex_image(t);
    if img.levels == 0u || !finite_f32(uv.x) || !finite_f32(uv.y) {
        return fallback;
    }
    var v: vec4<f32>;
    if mode == TEX_FILTER_NEAREST {
        v = tex_nearest(img, uv, wrap);
    } else if mode == TEX_FILTER_BILINEAR {
        v = tex_bilinear(img, 0u, uv, wrap);
    } else {
        let lv = tex_level(img, 0u);
        let fp = select(0.0, maxf(footprint, 0.0), finite_f32(footprint));
        let size = maxf(maxf(fp * f32(lv.width), fp * f32(lv.height)), 1e-8);
        let lod = clampf(log2(size), 0.0, f32(img.levels - 1u));
        let l0 = floor(lod);
        let f = lod - l0;
        let i0 = u32(l0);
        v = tex_bilinear(img, i0, uv, wrap);
        if f > 0.0 && i0 + 1u < img.levels {
            v = v + (tex_bilinear(img, i0 + 1u, uv, wrap) - v) * f;
        }
    }
    return tex_to_shading(img.space, v);
}
