use std::sync::OnceLock;

use super::uplift::Sigmoid;

/// Grid points per axis of the uplift table.
pub const UPLIFT_TABLE_RES: usize = 32;

static DATA: &[u8] = include_bytes!("uplift_table.bin");

/// Brightness (the largest channel) of grid layer `k`: twice smoothstepped, so layers crowd near 0 and 1.
pub fn uplift_table_z(k: usize) -> f32 {
    let s = |x: f32| x * x * (3.0 - 2.0 * x);
    s(s(k as f32 / (UPLIFT_TABLE_RES - 1) as f32))
}

struct Table {
    coeffs: Vec<f32>,
    z: Vec<f32>,
}

fn table() -> &'static Table {
    static T: OnceLock<Table> = OnceLock::new();
    T.get_or_init(|| {
        let n = 3 * UPLIFT_TABLE_RES * UPLIFT_TABLE_RES * UPLIFT_TABLE_RES * 3;
        let coeffs = if DATA.len() == n * 4 {
            DATA.as_chunks::<4>().0.iter().map(|b| f32::from_le_bytes(*b)).collect()
        } else {
            Vec::new()
        };
        Table { coeffs, z: (0..UPLIFT_TABLE_RES).map(uplift_table_z).collect() }
    })
}

/// Sigmoid coefficients of an ACEScg reflectance (clamped to 0..1) from the table: the largest channel picks one of
/// three blocks and a brightness layer, the other two over it the cell; trilinear between grid points. Greys are
/// exact; without the table every colour falls back to the grey of its mean.
pub fn uplift_lookup(rgb: [f32; 3]) -> Sigmoid {
    let c = rgb.map(|v| if v.is_finite() { v.clamp(0.0, 1.0) } else { 0.0 });
    if c[0] == c[1] && c[1] == c[2] {
        return Sigmoid::flat(c[0]);
    }
    let t = table();
    if t.coeffs.is_empty() {
        return Sigmoid::flat((c[0] + c[1] + c[2]) / 3.0);
    }
    let i = if c[0] >= c[1] && c[0] >= c[2] {
        0
    } else if c[1] >= c[2] {
        1
    } else {
        2
    };
    let z = c[i];
    let r = UPLIFT_TABLE_RES;
    let last = (r - 1) as f32;
    let x = (c[(i + 1) % 3] / z * last).clamp(0.0, last);
    let y = (c[(i + 2) % 3] / z * last).clamp(0.0, last);
    let zi = (t.z.partition_point(|&v| v <= z).max(1) - 1).min(r - 2);
    let zf = ((z - t.z[zi]) / (t.z[zi + 1] - t.z[zi])).clamp(0.0, 1.0);
    let xi = (x as usize).min(r - 2);
    let yi = (y as usize).min(r - 2);
    let (xf, yf) = (x - xi as f32, y - yi as f32);
    let mut out = [0.0f32; 3];
    for (dz, wz) in [(0, 1.0 - zf), (1, zf)] {
        for (dy, wy) in [(0, 1.0 - yf), (1, yf)] {
            for (dx, wx) in [(0, 1.0 - xf), (1, xf)] {
                let w = wz * wy * wx;
                if w == 0.0 {
                    continue;
                }
                let o = ((((i * r) + zi + dz) * r + yi + dy) * r + xi + dx) * 3;
                for (k, v) in out.iter_mut().enumerate() {
                    *v += w * t.coeffs[o + k];
                }
            }
        }
    }
    Sigmoid(out)
}
