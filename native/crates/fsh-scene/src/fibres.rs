//! Fibres grown on parts whose material asks for them: the settings' defaults and checks, and the curves the
//! snapshot carries per instance.

use crate::error::{range, Result, SceneError};
use crate::material::SurfaceParams;
use crate::mesh::Mesh;
use crate::snapshot::{Instance, RenderMaterial};
use fsh_core::{Pcg32, Rgb, Transform, Vec3};
use std::collections::HashMap;
use std::sync::{Arc, Mutex, OnceLock};

/// Default fibre length in metres.
pub const DEFAULT_LENGTH: f32 = 0.004;
/// Default thickness at the root in metres.
pub const DEFAULT_ROOT_WIDTH: f32 = 1.0e-4;
/// Default thickness at the tip in metres.
pub const DEFAULT_TIP_WIDTH: f32 = 4.0e-5;
/// Default comb direction (down).
pub const DEFAULT_COMB_DIRECTION: [f32; 3] = [0.0, -1.0, 0.0];
/// Default randomness.
pub const DEFAULT_RANDOMNESS: f32 = 0.15;
/// Default fibre colour.
pub const DEFAULT_COLOR: Rgb = Rgb::new(0.8, 0.8, 0.8);
/// Default longitudinal roughness.
pub const DEFAULT_ROUGHNESS: f32 = 0.3;
/// Default azimuthal roughness.
pub const DEFAULT_RADIAL_ROUGHNESS: f32 = 0.6;
/// Highest density accepted, fibres per square centimetre.
pub const MAX_DENSITY: f32 = 100_000.0;
/// Longest fibre accepted, metres.
pub const MAX_LENGTH: f32 = 1.0;
/// Thickest fibre accepted, metres.
pub const MAX_WIDTH: f32 = 0.01;

/// Field filters that leave default fibre settings out of the JSON.
pub(crate) mod skip {
    use super::*;

    pub fn density(v: &f32) -> bool {
        *v == 0.0
    }
    pub fn length(v: &f32) -> bool {
        *v == DEFAULT_LENGTH
    }
    pub fn root_width(v: &f32) -> bool {
        *v == DEFAULT_ROOT_WIDTH
    }
    pub fn tip_width(v: &f32) -> bool {
        *v == DEFAULT_TIP_WIDTH
    }
    pub fn zero(v: &f32) -> bool {
        *v == 0.0
    }
    pub fn comb_direction(v: &[f32; 3]) -> bool {
        *v == DEFAULT_COMB_DIRECTION
    }
    pub fn randomness(v: &f32) -> bool {
        *v == DEFAULT_RANDOMNESS
    }
    pub fn no(v: &bool) -> bool {
        !*v
    }
    pub fn color(v: &Rgb) -> bool {
        *v == DEFAULT_COLOR
    }
    pub fn roughness(v: &f32) -> bool {
        *v == DEFAULT_ROUGHNESS
    }
    pub fn radial_roughness(v: &f32) -> bool {
        *v == DEFAULT_RADIAL_ROUGHNESS
    }
    pub fn seed(v: &u32) -> bool {
        *v == 0
    }
}

/// True when the parameters grow fibres.
pub fn has_fibres(p: &SurfaceParams) -> bool {
    p.fibre_density > 0.0 && p.fibre_length > 0.0 && p.fibre_root_width.max(p.fibre_tip_width) > 0.0
}

pub(crate) fn validate(p: &SurfaceParams) -> Result<()> {
    range("fibre_density", p.fibre_density, 0.0, MAX_DENSITY)?;
    range("fibre_length", p.fibre_length, 0.0, MAX_LENGTH)?;
    range("fibre_root_width", p.fibre_root_width, 0.0, MAX_WIDTH)?;
    range("fibre_tip_width", p.fibre_tip_width, 0.0, MAX_WIDTH)?;
    for (f, v) in [
        ("fibre_comb", p.fibre_comb),
        ("fibre_randomness", p.fibre_randomness),
        ("fibre_curl", p.fibre_curl),
        ("fibre_clumping", p.fibre_clumping),
        ("fibre_roughness", p.fibre_roughness),
        ("fibre_radial_roughness", p.fibre_radial_roughness),
    ] {
        range(f, v, 0.0, 1.0)?;
    }
    if p.fibre_comb_direction.iter().any(|v| !v.is_finite()) {
        return Err(SceneError::value("fibre_comb_direction", "must be finite"));
    }
    for v in [p.fibre_color.r, p.fibre_color.g, p.fibre_color.b] {
        if !(v.is_finite() && (0.0..=1.0).contains(&v)) {
            return Err(SceneError::value("fibre_color", format!("component {v} is outside 0..1")));
        }
    }
    Ok(())
}

/// Most fibre segments one snapshot carries over all instances; past it every instance is thinned by the same factor.
pub const MAX_SEGMENTS: u64 = 2_000_000;

/// Where a fibre's root sits on its part: source triangle and the barycentric weights of corners 1 and 2.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct FibreRoot {
    /// Source triangle index in the mesh.
    pub prim: u32,
    /// Weight of corner 1.
    pub b1: f32,
    /// Weight of corner 2.
    pub b2: f32,
}

/// The fibres of one instance as polylines in the instance's local space.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct FibreCurves {
    /// Segments per fibre; fibre k owns points `k * (segments + 1) ..= k * (segments + 1) + segments`, root first.
    pub segments: u32,
    /// Every fibre's points, local space.
    pub points: Vec<Vec3>,
    /// Radius at the root in local units.
    pub root_radius: f32,
    /// Radius at the tip in local units; linear in between by point index.
    pub tip_radius: f32,
    /// Root of each fibre on the part's surface; empty for authored strands, which grow from no surface.
    pub roots: Vec<FibreRoot>,
    /// Radius at every point (authored strands); empty when the root and tip radii apply.
    pub radii: Vec<f32>,
    /// Colour at every point, ACEScg (authored strands); empty when the material colours the fibres.
    pub colours: Vec<Rgb>,
}

impl FibreCurves {
    /// Number of fibres.
    pub fn fibre_count(&self) -> usize {
        self.points.len() / (self.segments as usize + 1)
    }

    /// Number of segments over all fibres.
    pub fn segment_count(&self) -> usize {
        self.fibre_count() * self.segments as usize
    }

    /// Radius at point `k` of a fibre (0 is the root).
    pub fn radius_at(&self, k: u32) -> f32 {
        let t = k as f32 / self.segments.max(1) as f32;
        self.root_radius + (self.tip_radius - self.root_radius) * t
    }

    /// Radius at point `k` of fibre `fibre`: the authored radius when there is one, else `radius_at(k)`.
    pub fn point_radius(&self, fibre: usize, k: u32) -> f32 {
        let i = fibre * (self.segments as usize + 1) + k as usize;
        self.radii.get(i).copied().unwrap_or_else(|| self.radius_at(k))
    }

    /// The authored colour at position `along` (0..1 of a segment) of segment `k` of fibre `fibre`, when the strands
    /// carry colours.
    pub fn colour_at(&self, fibre: usize, k: u32, along: f32) -> Option<Rgb> {
        let i = fibre * (self.segments as usize + 1) + k as usize;
        let (a, b) = (self.colours.get(i)?, self.colours.get(i + 1).unwrap_or(self.colours.get(i)?));
        let t = along.clamp(0.0, 1.0);
        Some(Rgb::new(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t))
    }

    /// Heap bytes held.
    pub fn memory_bytes(&self) -> usize {
        self.points.len() * std::mem::size_of::<Vec3>()
            + self.roots.len() * std::mem::size_of::<FibreRoot>()
            + self.radii.len() * 4
            + self.colours.len() * std::mem::size_of::<Rgb>()
    }
}

/// Most segments an authored strand is resampled to.
pub const MAX_STRAND_SEGMENTS: u32 = 64;

/// An authored strand mesh as fibre curves: every strand brought to the same number of segments (one fewer than the
/// longest strand's points, at most `MAX_STRAND_SEGMENTS`), radii and colours carried along; `keep` chooses which
/// strands stay (the snapshot's thinning). A strand that fits keeps every authored point (its longest spans are split
/// to make up the count), so corners stay; only a longer strand is resampled by arc length.
pub fn strand_curves(mesh: &Mesh, keep: impl Fn(usize) -> bool) -> FibreCurves {
    let longest = mesh.strands.iter().copied().max().unwrap_or(2);
    let segs = (longest - 1).clamp(1, MAX_STRAND_SEGMENTS);
    let coloured = mesh.colours.len() == mesh.positions.len();
    let mut out = FibreCurves { segments: segs, ..FibreCurves::default() };
    let mut start = 0usize;
    for (s, &n) in mesh.strands.iter().enumerate() {
        let n = n as usize;
        let range = start..start + n;
        start += n;
        if !keep(s) {
            continue;
        }
        let (Some(pts), Some(rad)) = (mesh.positions.get(range.clone()), mesh.radii.get(range.clone())) else { continue };
        let mut along = Vec::with_capacity(n);
        let mut acc = 0.0f32;
        along.push(0.0);
        for w in pts.windows(2) {
            acc += (w[1] - w[0]).length();
            along.push(acc);
        }
        let stops: Vec<(usize, f32)> = if n - 1 <= segs as usize {
            kept_stops(&along, segs as usize)
        } else {
            (0..=segs)
                .map(|k| {
                    let target = acc * k as f32 / segs as f32;
                    let j = along.partition_point(|d| *d < target).clamp(1, n - 1);
                    let span = along[j] - along[j - 1];
                    (j, if span > 0.0 { ((target - along[j - 1]) / span).clamp(0.0, 1.0) } else { 0.0 })
                })
                .collect()
        };
        for (j, t) in stops {
            out.points.push(lerp3(pts[j - 1], pts[j], t));
            out.radii.push(rad[j - 1] + (rad[j] - rad[j - 1]) * t);
            if coloured {
                let (a, b) = (mesh.colours[range.start + j - 1], mesh.colours[range.start + j]);
                let c = [a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t];
                out.colours.push(Rgb::from_linear_srgb(c.map(|v| if v.is_finite() { v.max(0.0) } else { 0.0 })));
            }
        }
    }
    out
}

fn kept_stops(along: &[f32], segs: usize) -> Vec<(usize, f32)> {
    let spans: Vec<f32> = along.windows(2).map(|w| w[1] - w[0]).collect();
    let mut pieces = vec![1usize; spans.len()];
    for _ in spans.len()..segs {
        let mut best = 0usize;
        for i in 1..spans.len() {
            if spans[i] * pieces[best] as f32 > spans[best] * pieces[i] as f32 {
                best = i;
            }
        }
        pieces[best] += 1;
    }
    let mut stops = Vec::with_capacity(segs + 1);
    stops.push((1, 0.0));
    for (i, &m) in pieces.iter().enumerate() {
        for q in 1..=m {
            stops.push((i + 1, q as f32 / m as f32));
        }
    }
    stops
}

/// The fibres grown on one instance of a snapshot.
#[derive(Clone, Debug)]
pub struct RenderFibres {
    /// Index into `RenderSnapshot::instances`.
    pub instance: u32,
    /// The curves, in the instance's local space.
    pub curves: Arc<FibreCurves>,
    /// Fibres the density asked for before the snapshot's cap thinned them.
    pub requested: u64,
}

impl PartialEq for RenderFibres {
    fn eq(&self, o: &Self) -> bool {
        self.instance == o.instance && self.requested == o.requested && (Arc::ptr_eq(&self.curves, &o.curves) || self.curves == o.curves)
    }
}

/// Totals over a snapshot's fibres.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct FibreTotals {
    /// Instances wearing fibres.
    pub instances: usize,
    /// Fibres grown.
    pub fibres: u64,
    /// Fibres the densities asked for.
    pub requested: u64,
    /// Segments grown.
    pub segments: u64,
    /// Heap bytes of the curves.
    pub bytes: u64,
}

/// Totals over `fibres`.
pub fn totals(fibres: &[RenderFibres]) -> FibreTotals {
    let mut t = FibreTotals { instances: fibres.len(), ..FibreTotals::default() };
    for f in fibres {
        t.fibres += f.curves.fibre_count() as u64;
        t.requested += f.requested;
        t.segments += f.curves.segment_count() as u64;
        t.bytes += f.curves.memory_bytes() as u64;
    }
    t
}

/// Segments per fibre for the settings: more when the fibres curl.
pub fn segments_for(p: &SurfaceParams) -> u32 {
    3 + (p.fibre_curl.clamp(0.0, 1.0) * 6.0).ceil() as u32
}

fn mean_scale(t: &Transform) -> f32 {
    (t.vector(Vec3::X).length() + t.vector(Vec3::Y).length() + t.vector(Vec3::Z).length()) / 3.0
}

fn world_areas(mesh: &Mesh, t: &Transform) -> Vec<f64> {
    (0..mesh.triangle_count())
        .map(|k| {
            let ix = mesh.triangle(k);
            let c = ix.map(|i| mesh.positions.get(i as usize).map_or(Vec3::ZERO, |p| t.point(*p)));
            let a = 0.5 * (c[1] - c[0]).cross(c[2] - c[0]).length() as f64;
            if a.is_finite() {
                a
            } else {
                0.0
            }
        })
        .collect()
}

/// Fibres the settings ask for on `mesh` placed by `t`: density times the part's world area.
pub fn requested_count(mesh: &Mesh, t: &Transform, p: &SurfaceParams) -> u64 {
    if !has_fibres(p) {
        return 0;
    }
    count_for_area(p, world_areas(mesh, t).iter().sum())
}

fn count_for_area(p: &SurfaceParams, area: f64) -> u64 {
    let n = p.fibre_density as f64 * 1.0e4 * area;
    if n.is_finite() {
        n.round().min(u32::MAX as f64) as u64
    } else {
        0
    }
}

fn lerp3(a: Vec3, b: Vec3, t: f32) -> Vec3 {
    a + (b - a) * t
}

fn uniform_sphere(u: f32, v: f32) -> Vec3 {
    let z = 1.0 - 2.0 * u;
    let r = (1.0 - z * z).max(0.0).sqrt();
    let phi = 2.0 * std::f32::consts::PI * v;
    Vec3::new(r * phi.cos(), r * phi.sin(), z)
}

fn basis(n: Vec3) -> (Vec3, Vec3) {
    let a = if n.x.abs() > 0.9 { Vec3::Y } else { Vec3::X };
    let e1 = n.cross(a).normalize_or(Vec3::Z);
    (e1, n.cross(e1))
}

/// Grows `count` fibres on `mesh` (placed by `t`, which fixes the comb direction and the thickness in local units):
/// roots spread over the surface in proportion to world area with stratified, area-weighted triangle sampling, each
/// fibre a polyline of `segments_for(p)` segments. The same inputs give the same fibres on every platform.
pub fn grow(mesh: &Mesh, t: &Transform, p: &SurfaceParams, count: u64) -> FibreCurves {
    grow_over(mesh, t, p, count, world_areas(mesh, t))
}

fn grow_over(mesh: &Mesh, t: &Transform, p: &SurfaceParams, count: u64, areas: Vec<f64>) -> FibreCurves {
    let segs = segments_for(p);
    let s = mean_scale(t);
    let inv_s = if s > 0.0 && s.is_finite() { 1.0 / s } else { 1.0 };
    let mut out = FibreCurves {
        segments: segs,
        points: Vec::new(),
        root_radius: 0.5 * p.fibre_root_width * inv_s,
        tip_radius: 0.5 * p.fibre_tip_width * inv_s,
        roots: Vec::new(),
        radii: Vec::new(),
        colours: Vec::new(),
    };
    let total: f64 = areas.iter().sum();
    if count == 0 || total.is_nan() || total <= 0.0 {
        return out;
    }
    let mut cdf = Vec::with_capacity(areas.len());
    let mut acc = 0.0f64;
    for a in &areas {
        acc += a;
        cdf.push(acc / total);
    }
    let comb_world = Vec3::from_array(p.fibre_comb_direction);
    let comb_local = t.inv.transform_vector(comb_world).try_normalize().filter(|v| v.is_finite());
    let length = p.fibre_length * inv_s;
    let randomness = p.fibre_randomness.clamp(0.0, 1.0);
    let comb_angle = p.fibre_comb.clamp(0.0, 1.0) * 1.4;
    let curl = p.fibre_curl.clamp(0.0, 1.0);
    let n = count as usize;
    let per = segs as usize + 1;
    out.points.reserve(n * per);
    out.roots.reserve(n);
    for i in 0..n {
        let mut rng = Pcg32::new(u64::from(p.fibre_seed), i as u64);
        let u0 = ((i as f64 + rng.next_f32() as f64) / n as f64).min(1.0);
        let tri = cdf.partition_point(|c| *c < u0).min(areas.len() - 1);
        let (u1, u2) = (rng.next_f32(), rng.next_f32());
        let su = u1.sqrt();
        let (b1, b2) = (su * (1.0 - u2), su * u2);
        let ix = mesh.triangle(tri);
        let c = ix.map(|k| mesh.positions.get(k as usize).copied().unwrap_or(Vec3::ZERO));
        let root = c[0] * (1.0 - b1 - b2) + c[1] * b1 + c[2] * b2;
        let ng = (c[1] - c[0]).cross(c[2] - c[0]).normalize_or(Vec3::Y);
        let normal = if mesh.has_normals() {
            let nn = ix.map(|k| mesh.normals.get(k as usize).copied().unwrap_or(ng));
            (nn[0] * (1.0 - b1 - b2) + nn[1] * b1 + nn[2] * b2).try_normalize().filter(|v| v.is_finite() && v.dot(ng) > -0.5).unwrap_or(ng)
        } else {
            ng
        };
        let jitter = uniform_sphere(rng.next_f32(), rng.next_f32());
        let mut base = (normal + jitter * (0.8 * randomness)).normalize_or(normal);
        if base.dot(normal) < 0.2 {
            base = (base + normal).normalize_or(normal);
        }
        let mut tip = base;
        if let Some(c) = comb_local {
            if let Some(ct) = (c - normal * normal.dot(c)).try_normalize().filter(|v| v.is_finite()) {
                tip = (base * comb_angle.cos() + ct * comb_angle.sin()).normalize_or(base);
                if tip.dot(normal) < 0.05 {
                    tip = (tip + normal * (0.05 - tip.dot(normal))).normalize_or(base);
                }
            }
        }
        let len = length * (1.0 - 0.5 * randomness * rng.next_f32());
        let step = len / segs as f32;
        let (e1, e2) = basis(base);
        let phase = 2.0 * std::f32::consts::PI * rng.next_f32();
        let curl_radius = curl * len * 0.12;
        let mut axis = root;
        out.points.push(root);
        for k in 1..=segs {
            let tk = k as f32 / segs as f32;
            let dir = lerp3(base, tip, (k as f32 - 0.5) / segs as f32).normalize_or(base);
            axis += dir * step;
            let a = phase + 2.0 * std::f32::consts::TAU * tk;
            let offset = (e1 * a.cos() + e2 * a.sin()) * (curl_radius * tk);
            out.points.push(axis + offset);
        }
        out.roots.push(FibreRoot { prim: tri as u32, b1, b2 });
    }
    if p.fibre_clumping > 0.0 {
        let guides = n.div_ceil(CLUMP_SIZE);
        let spacing = (total as f32 / guides as f32).sqrt() * inv_s;
        clump(&mut out, spacing, p.fibre_clumping.clamp(0.0, 1.0));
    }
    out
}

/// Fibres per clump: every this many fibres (in the stratified root order, so spread evenly) one leads a clump.
const CLUMP_SIZE: usize = 24;

/// Pulls each fibre toward the nearest clump leader's polyline, more toward the tip, so tips gather into tufts.
fn clump(c: &mut FibreCurves, spacing: f32, amount: f32) {
    if spacing.is_nan() || spacing <= 0.0 {
        return;
    }
    let per = c.segments as usize + 1;
    let key = |p: Vec3| ((p.x / spacing).floor() as i32, (p.y / spacing).floor() as i32, (p.z / spacing).floor() as i32);
    let leaders: Vec<usize> = (0..c.roots.len()).step_by(CLUMP_SIZE).collect();
    let mut grid: HashMap<(i32, i32, i32), Vec<usize>> = HashMap::new();
    for &g in &leaders {
        grid.entry(key(c.points[g * per])).or_default().push(g);
    }
    let lead: Vec<Vec3> = leaders.iter().flat_map(|&g| c.points[g * per..(g + 1) * per].to_vec()).collect();
    let slot: HashMap<usize, usize> = leaders.iter().enumerate().map(|(k, &g)| (g, k)).collect();
    for (i, f) in c.points.chunks_exact_mut(per).enumerate() {
        if slot.contains_key(&i) {
            continue;
        }
        let root = f[0];
        let (kx, ky, kz) = key(root);
        let mut best: Option<(f32, usize)> = None;
        for dx in -1..=1 {
            for dy in -1..=1 {
                for dz in -1..=1 {
                    for &g in grid.get(&(kx + dx, ky + dy, kz + dz)).into_iter().flatten() {
                        let d = (lead[slot[&g] * per] - root).length_squared();
                        if best.is_none_or(|b| d < b.0) {
                            best = Some((d, g));
                        }
                    }
                }
            }
        }
        let Some((_, g)) = best else { continue };
        let target = &lead[slot[&g] * per..(slot[&g] + 1) * per];
        for (j, p) in f.iter_mut().enumerate().skip(1) {
            let tj = j as f32 / (per - 1) as f32;
            *p = lerp3(*p, target[j] + (root - target[0]) * (1.0 - tj), amount * tj);
        }
    }
}

type CacheKey = (usize, Vec<u32>, u64);

struct CacheEntry {
    mesh: Arc<Mesh>,
    key: CacheKey,
    curves: Arc<FibreCurves>,
}

const CACHE_ENTRIES: usize = 8;

fn cache() -> &'static Mutex<Vec<CacheEntry>> {
    static CACHE: OnceLock<Mutex<Vec<CacheEntry>>> = OnceLock::new();
    CACHE.get_or_init(|| Mutex::new(Vec::new()))
}

fn cache_key(mesh: &Arc<Mesh>, t: &Transform, p: &SurfaceParams, count: u64) -> CacheKey {
    let mut bits = vec![
        p.fibre_density.to_bits(),
        p.fibre_length.to_bits(),
        p.fibre_root_width.to_bits(),
        p.fibre_tip_width.to_bits(),
        p.fibre_comb.to_bits(),
        p.fibre_randomness.to_bits(),
        p.fibre_curl.to_bits(),
        p.fibre_clumping.to_bits(),
        p.fibre_seed,
        mean_scale(t).to_bits(),
    ];
    if p.fibre_comb > 0.0 {
        bits.extend(p.fibre_comb_direction.iter().map(|v| v.to_bits()));
        for r in 0..3 {
            bits.extend((0..3).map(|c| t.m.m[r][c].to_bits()));
        }
    }
    (Arc::as_ptr(mesh) as usize, bits, count)
}

/// `grow`, remembering the last few results so a snapshot rebuilt without a change to the part, its scale (and, for
/// combed fibres, its rotation) or the fibre settings reuses the same curves.
pub fn grow_cached(mesh: &Arc<Mesh>, t: &Transform, p: &SurfaceParams, count: u64) -> Arc<FibreCurves> {
    grow_cached_over(mesh, t, p, count, None)
}

fn grow_cached_over(mesh: &Arc<Mesh>, t: &Transform, p: &SurfaceParams, count: u64, areas: Option<Vec<f64>>) -> Arc<FibreCurves> {
    let key = cache_key(mesh, t, p, count);
    if let Ok(mut c) = cache().lock() {
        if let Some(i) = c.iter().position(|e| Arc::ptr_eq(&e.mesh, mesh) && e.key == key) {
            let e = c.remove(i);
            let curves = Arc::clone(&e.curves);
            c.push(e);
            return curves;
        }
    }
    let areas = areas.unwrap_or_else(|| world_areas(mesh, t));
    let curves = Arc::new(grow_over(mesh, t, p, count, areas));
    if let Ok(mut c) = cache().lock() {
        if c.len() >= CACHE_ENTRIES {
            c.remove(0);
        }
        c.push(CacheEntry { mesh: Arc::clone(mesh), key, curves: Arc::clone(&curves) });
    }
    curves
}

type StrandCache = Mutex<Vec<(std::sync::Weak<Mesh>, u64, Arc<FibreCurves>)>>;

/// `strand_curves` of a strand mesh at a thinning factor, remembering the last few so a snapshot rebuilt without a
/// change to the strands reuses the same curves (and the tracer its curve hierarchy).
fn strands_cached(mesh: &Arc<Mesh>, thin: f64) -> Arc<FibreCurves> {
    static CACHE: OnceLock<StrandCache> = OnceLock::new();
    let cache = CACHE.get_or_init(|| Mutex::new(Vec::new()));
    let bits = thin.to_bits();
    if let Ok(mut c) = cache.lock() {
        c.retain(|(w, _, _)| w.strong_count() > 0);
        if let Some((_, _, curves)) = c.iter().find(|(w, b, _)| *b == bits && w.upgrade().is_some_and(|m| Arc::ptr_eq(&m, mesh))) {
            return Arc::clone(curves);
        }
    }
    let keep = |s: usize| thin >= 1.0 || ((s + 1) as f64 * thin).floor() > (s as f64 * thin).floor();
    let curves = Arc::new(strand_curves(mesh, keep));
    if let Ok(mut c) = cache.lock() {
        if c.len() >= CACHE_ENTRIES {
            c.remove(0);
        }
        c.push((Arc::downgrade(mesh), bits, Arc::clone(&curves)));
    }
    curves
}

/// The fibres of every instance whose material grows them, thinned evenly when the total would pass `MAX_SEGMENTS`.
pub(crate) fn build(meshes: &[Arc<Mesh>], instances: &[Instance], materials: &[RenderMaterial], default_material: usize) -> Vec<RenderFibres> {
    let mut wanted: Vec<(usize, &SurfaceParams, u64, Vec<f64>)> = Vec::new();
    let mut authored: Vec<usize> = Vec::new();
    let mut segments = 0u64;
    for (i, inst) in instances.iter().enumerate() {
        if let Some(mesh) = meshes.get(inst.mesh.index()).filter(|m| m.is_strands()) {
            let longest = mesh.strands.iter().copied().max().unwrap_or(2);
            segments += mesh.strands.len() as u64 * u64::from((longest - 1).clamp(1, MAX_STRAND_SEGMENTS));
            authored.push(i);
            continue;
        }
        let Some(m) = materials.get(inst.material.index()).or_else(|| materials.get(default_material)) else { continue };
        if !has_fibres(&m.params) {
            continue;
        }
        let Some(mesh) = meshes.get(inst.mesh.index()) else { continue };
        let areas = world_areas(mesh, &inst.transform);
        let n = count_for_area(&m.params, areas.iter().sum());
        if n > 0 {
            segments += n * u64::from(segments_for(&m.params));
            wanted.push((i, &m.params, n, areas));
        }
    }
    let thin = if segments > MAX_SEGMENTS { MAX_SEGMENTS as f64 / segments as f64 } else { 1.0 };
    let mut out: Vec<RenderFibres> = wanted
        .into_iter()
        .filter_map(|(i, p, n, areas)| {
            let inst = &instances[i];
            let mesh = meshes.get(inst.mesh.index())?;
            let count = (n as f64 * thin).floor() as u64;
            let curves = grow_cached_over(mesh, &inst.transform, p, count, Some(areas));
            (curves.fibre_count() > 0).then_some(RenderFibres { instance: i as u32, curves, requested: n })
        })
        .collect();
    for i in authored {
        let Some(mesh) = meshes.get(instances[i].mesh.index()) else { continue };
        let curves = strands_cached(mesh, thin);
        if curves.fibre_count() > 0 {
            out.push(RenderFibres { instance: i as u32, curves, requested: mesh.strands.len() as u64 });
        }
    }
    out.sort_by_key(|f| f.instance);
    out
}
