//! The soft ground shadow: for each texel of a square around the product on the ground, the share of the light
//! from the environment and the lamps that reaches it with the product in place (the shadow catcher's ratio), traced
//! against the product's triangles.

use super::light::{dir_of, lamp_light, lum, Env, V3};
use crate::error::{EngineError, Result};
use fsh_accel::{Instance as Placed, Intersector, MeshBvh, Scene, MASK_ALL};
use fsh_core::{Ray, Vec3};
use fsh_render_cpu::spec::{lamp_flags, EnvTable, LampRecord};
use fsh_scene::RenderSnapshot;
use std::collections::BTreeMap;
use std::sync::Arc;

pub(super) const SIZE: usize = 128;
const ENV_RAYS: usize = 128;
const LAMP_POINTS: usize = 4;

/// A shadow picture: `SIZE` squared bytes (255 fully lit), over x and z from `min` to `max` at `height`.
#[derive(Clone)]
pub(super) struct Shadow {
    pub min: [f32; 2],
    pub max: [f32; 2],
    pub height: f32,
    pub texels: Vec<u8>,
}

fn accel_error(e: fsh_accel::AccelError) -> EngineError {
    EngineError::Render { code: "export_failed", message: format!("the ground shadow could not build its scene: {e}") }
}

fn scene(snap: &RenderSnapshot) -> Result<Scene> {
    let mut built: BTreeMap<usize, Arc<MeshBvh>> = BTreeMap::new();
    let mut placed = Vec::with_capacity(snap.instances.len());
    for (i, inst) in snap.instances.iter().enumerate() {
        let k = inst.mesh.index();
        let Some(mesh) = snap.meshes.get(k) else { continue };
        let bvh = match built.get(&k) {
            Some(b) => Arc::clone(b),
            None => {
                let b = Arc::new(MeshBvh::build(&mesh.positions, &mesh.indices).map_err(accel_error)?);
                built.insert(k, Arc::clone(&b));
                b
            }
        };
        placed.push(Placed::new(bvh, inst.transform, i as u32, MASK_ALL).map_err(accel_error)?);
    }
    Scene::new(placed).map_err(accel_error)
}

/// Directions toward the environment from the ground, chosen in proportion to the irradiance they bring, and the
/// total irradiance (luminance) they stand for.
fn env_directions(table: &EnvTable) -> (Vec<V3>, f32) {
    let env = Env::new(table);
    let (w, h) = (64usize, 32usize);
    let mut dirs = Vec::with_capacity(w * h / 2);
    let mut weights = Vec::with_capacity(w * h / 2);
    for j in 0..h / 2 {
        let theta = (j as f32 + 0.5) / h as f32 * std::f32::consts::PI;
        let sa = (2.0 * std::f32::consts::PI / w as f32) * (std::f32::consts::PI / h as f32) * theta.sin();
        for i in 0..w {
            let d = dir_of((i as f32 + 0.5) / w as f32, (j as f32 + 0.5) / h as f32);
            let mut l = 0.0;
            for (a, b) in [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)] {
                l += lum(env.radiance(dir_of((i as f32 + a) / w as f32, (j as f32 + b) / h as f32))) * 0.25;
            }
            dirs.push(d);
            weights.push((l * d[1].max(0.0) * sa).max(0.0));
        }
    }
    let total: f32 = weights.iter().sum();
    if total.is_nan() || total <= 0.0 {
        return (Vec::new(), 0.0);
    }
    let mut cdf = Vec::with_capacity(weights.len());
    let mut run = 0.0;
    for wgt in &weights {
        run += wgt / total;
        cdf.push(run);
    }
    let picked = (0..ENV_RAYS)
        .map(|k| {
            let t = (k as f32 + 0.5) / ENV_RAYS as f32;
            let i = cdf.partition_point(|&c| c < t).min(dirs.len() - 1);
            dirs[i]
        })
        .collect();
    (picked, total)
}

fn v(a: V3) -> Vec3 {
    Vec3::new(a[0], a[1], a[2])
}

/// The shadow of the snapshot's visible parts; `None` when the document has no shadow catcher or nothing to cast.
pub(super) fn shadow(snap: &RenderSnapshot, table: &EnvTable, lamps: &[LampRecord]) -> Result<Option<Shadow>> {
    if !snap.ground.shadow_catcher || snap.instances.is_empty() {
        return Ok(None);
    }
    let b = snap.instances.iter().fold(None::<(V3, V3)>, |acc, i| {
        let (lo, hi) = ([i.bounds.min.x, i.bounds.min.y, i.bounds.min.z], [i.bounds.max.x, i.bounds.max.y, i.bounds.max.z]);
        Some(match acc {
            None => (lo, hi),
            Some((a, c)) => ([a[0].min(lo[0]), a[1].min(lo[1]), a[2].min(lo[2])], [c[0].max(hi[0]), c[1].max(hi[1]), c[2].max(hi[2])]),
        })
    });
    let Some((lo, hi)) = b.filter(|(lo, hi)| lo.iter().chain(hi.iter()).all(|x| x.is_finite())) else { return Ok(None) };
    let scene = scene(snap)?;
    let ground = snap.ground.height;
    let foot = (hi[0] - lo[0]).max(hi[2] - lo[2]).max(1.0e-4);
    let tall = (hi[1] - ground).max(0.0);
    let half = 0.5 * foot + 1.2 * tall.max(0.4 * foot);
    let centre = [(lo[0] + hi[0]) * 0.5, (lo[2] + hi[2]) * 0.5];
    let min = [centre[0] - half, centre[1] - half];
    let max = [centre[0] + half, centre[1] + half];
    let (dirs, env_total) = env_directions(table);
    let lit: Vec<&LampRecord> = lamps.iter().filter(|l| l.flags & lamp_flags::LIGHTS_SURFACES != 0).collect();
    let eps = 1.0e-4 * (foot + tall).max(1.0e-3);
    let texel = |i: usize, j: usize| -> f32 {
        let p = [min[0] + (i as f32 + 0.5) / SIZE as f32 * (max[0] - min[0]), ground + eps, min[1] + (j as f32 + 0.5) / SIZE as f32 * (max[1] - min[1])];
        let open = |d: V3, dist: f32| {
            let mut r = Ray::new(v(p), v(d));
            r.tmin = eps;
            r.tmax = if dist.is_finite() { (dist * (1.0 - 1.0e-4)).max(eps * 2.0) } else { f32::INFINITY };
            !scene.occluded(&r, MASK_ALL)
        };
        let mut total = env_total;
        let mut seen = if dirs.is_empty() { 0.0 } else { env_total * dirs.iter().filter(|d| open(**d, f32::INFINITY)).count() as f32 / dirs.len() as f32 };
        for l in &lit {
            for (d, e, dist) in lamp_light(l, p, LAMP_POINTS) {
                let cos = d[1];
                if cos <= 0.0 {
                    continue;
                }
                let k = lum(e) * cos;
                total += k;
                if open(d, dist) {
                    seen += k;
                }
            }
        }
        if total > 0.0 {
            (seen / total).clamp(0.0, 1.0)
        } else {
            1.0
        }
    };
    let mut ratio = vec![1.0f32; SIZE * SIZE];
    let threads = std::thread::available_parallelism().map_or(1, |n| n.get()).clamp(1, 8);
    let rows_per = SIZE.div_ceil(threads);
    std::thread::scope(|s| {
        for (t, chunk) in ratio.chunks_mut(rows_per * SIZE).enumerate() {
            let texel = &texel;
            s.spawn(move || {
                for (k, o) in chunk.iter_mut().enumerate() {
                    let j = t * rows_per + k / SIZE;
                    *o = texel(k % SIZE, j);
                }
            });
        }
    });
    let mut soft = ratio.clone();
    for j in 0..SIZE {
        for i in 0..SIZE {
            let mut s = 0.0;
            let mut n = 0.0;
            for dj in -1i32..=1 {
                for di in -1i32..=1 {
                    let (x, y) = (i as i32 + di, j as i32 + dj);
                    if x >= 0 && y >= 0 && (x as usize) < SIZE && (y as usize) < SIZE {
                        let wgt = if di == 0 && dj == 0 { 4.0 } else if di == 0 || dj == 0 { 2.0 } else { 1.0 };
                        s += ratio[y as usize * SIZE + x as usize] * wgt;
                        n += wgt;
                    }
                }
            }
            let edge = (i.min(j).min(SIZE - 1 - i).min(SIZE - 1 - j) as f32 / (SIZE as f32 * 0.08)).min(1.0);
            soft[j * SIZE + i] = 1.0 - (1.0 - s / n) * edge;
        }
    }
    Ok(Some(Shadow { min, max, height: ground, texels: soft.iter().map(|r| (r * 255.0 + 0.5) as u8).collect() }))
}
