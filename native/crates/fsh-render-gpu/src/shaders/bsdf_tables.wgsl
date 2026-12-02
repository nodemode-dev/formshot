#include "bindings.wgsl"
#include "math.wgsl"

const BSDF_ETA_X_MAX: f32 = 0.6;

struct TableCoord {
    i: u32,
    t: f32,
}

fn bsdf_tables_present() -> bool {
    return (frame.flags & FRAME_BSDF_TABLES) != 0u;
}

fn table_coord(v: f32, n: u32) -> TableCoord {
    var c = 0.0;
    if (finite_f32(v)) {
        c = clamp(v, 0.0, 1.0);
    }
    let f = c * f32(n - 1u);
    let i = min(u32(f), n - 2u);
    return TableCoord(i, f - f32(i));
}

fn table_row(base: u32, mu: f32) -> f32 {
    let c = table_coord(mu, BSDF_NM);
    let a = tables[base + c.i];
    let b = tables[base + c.i + 1u];
    return a + (b - a) * c.t;
}

fn bsdf_table_cond(mu: f32, alpha: f32) -> f32 {
    if (!bsdf_tables_present()) {
        return 1.0;
    }
    let r = table_coord(safe_sqrt(alpha), BSDF_NR);
    let a = table_row(frame.bsdf_cond + r.i * BSDF_NM, mu);
    let b = table_row(frame.bsdf_cond + (r.i + 1u) * BSDF_NM, mu);
    return a + (b - a) * r.t;
}

fn bsdf_table_cond_avg(alpha: f32) -> f32 {
    if (!bsdf_tables_present()) {
        return 1.0;
    }
    let r = table_coord(safe_sqrt(alpha), BSDF_NR);
    let a = tables[frame.bsdf_cond_avg + r.i];
    let b = tables[frame.bsdf_cond_avg + r.i + 1u];
    return a + (b - a) * r.t;
}

fn diel_pair(side: u32, k: u32, i: u32, m: TableCoord) -> vec2<f32> {
    let base = frame.bsdf_diel + 2u * (((side * BSDF_NX + k) * BSDF_NR + i) * BSDF_NM + m.i);
    let a = vec2<f32>(tables[base], tables[base + 1u]);
    let b = vec2<f32>(tables[base + 2u], tables[base + 3u]);
    return vec2<f32>(a.x + (b.x - a.x) * m.t, a.y + (b.y - a.y) * m.t);
}

fn diel_mix(p: vec2<f32>, q: vec2<f32>, t: f32) -> vec2<f32> {
    return vec2<f32>(p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t);
}

fn bsdf_table_diel(mu: f32, alpha: f32, eta: f32) -> vec2<f32> {
    if (!bsdf_tables_present()) {
        return vec2<f32>(0.0, 1.0);
    }
    var side = 0u;
    var x = (eta - 1.0) / (eta + 1.0);
    if (!(eta >= 1.0)) {
        side = 1u;
        x = (1.0 - eta) / (1.0 + eta);
    }
    let k = table_coord(x / BSDF_ETA_X_MAX, BSDF_NX);
    let r = table_coord(safe_sqrt(alpha), BSDF_NR);
    let m = table_coord(mu, BSDF_NM);
    let v = diel_mix(
        diel_mix(diel_pair(side, k.i, r.i, m), diel_pair(side, k.i, r.i + 1u, m), r.t),
        diel_mix(diel_pair(side, k.i + 1u, r.i, m), diel_pair(side, k.i + 1u, r.i + 1u, m), r.t),
        k.t,
    );
    return vec2<f32>(maxf(v.x, 0.0), maxf(v.y, 0.0));
}

fn bsdf_table_sheen(mu: f32, r: f32) -> f32 {
    if (!bsdf_tables_present()) {
        return 0.0;
    }
    let c = table_coord(r, BSDF_NS);
    let a = table_row(frame.bsdf_sheen + c.i * BSDF_NM, mu);
    let b = table_row(frame.bsdf_sheen + (c.i + 1u) * BSDF_NM, mu);
    return a + (b - a) * c.t;
}
