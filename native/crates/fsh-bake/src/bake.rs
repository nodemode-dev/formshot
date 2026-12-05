use crate::layout::Layout;
use crate::raster::{cover, NONE};
use crate::surface::{point, to_object_normal, unit, Placement, Surface};
use fsh_core::{orthonormal_basis, Vec3, Vec4};
use fsh_materials::{Program, TextureSampler};
use fsh_scene::SCENE_UNITS_PER_NIT;

/// Smallest bake size.
pub const MIN_SIZE: u32 = 16;
/// Largest bake size.
pub const MAX_SIZE: u32 = 4096;

/// Floats kept per texel.
const CH: usize = 15;

/// One picture of a bake, as four channels per texel.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub enum Group {
    /// Base colour (base weight times base colour) in linear sRGB, opacity in alpha.
    BaseColour,
    /// Occlusion (1), specular roughness and metalness, alpha 1.
    Orm,
    /// Emitted luminance in linear sRGB nits, alpha 1.
    Emission,
    /// Coat weight and coat roughness, blue 0, alpha 1.
    Coat,
    /// Transmission weight, green and blue 0, alpha 1.
    Transmission,
    /// Tangent-space shading normal, components in -1..1 (z towards the surface normal), alpha 1.
    Normal,
}

impl Group {
    /// Every group.
    pub const ALL: [Group; 6] = [Group::BaseColour, Group::Orm, Group::Emission, Group::Coat, Group::Transmission, Group::Normal];

    fn slots(self) -> [Option<usize>; 4] {
        match self {
            Group::BaseColour => [Some(0), Some(1), Some(2), Some(3)],
            Group::Orm => [None, Some(4), Some(5), None],
            Group::Emission => [Some(6), Some(7), Some(8), None],
            Group::Coat => [Some(9), Some(10), None, None],
            Group::Transmission => [Some(11), None, None, None],
            Group::Normal => [Some(12), Some(13), Some(14), None],
        }
    }

    fn filler(self) -> [f32; 4] {
        match self {
            Group::Orm => [1.0, 0.0, 0.0, 1.0],
            _ => [0.0, 0.0, 0.0, 1.0],
        }
    }
}

/// How to bake.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct BakeOptions {
    /// Square picture size in texels (clamped to `MIN_SIZE..=MAX_SIZE`).
    pub size: u32,
    /// Texels the covered area is grown by around every island, so filtering never reads empty texels.
    pub padding: u32,
    /// Threads; 0 uses every core.
    pub threads: usize,
}

impl BakeOptions {
    /// Options for `size` with the default padding (`default_padding`) on every core.
    pub fn new(size: u32) -> Self {
        let size = size.clamp(MIN_SIZE, MAX_SIZE);
        Self { size, padding: default_padding(size), threads: 0 }
    }
}

/// Gutter for a bake size: a 256th of the size, at least 2 texels.
pub fn default_padding(size: u32) -> u32 {
    (size / 256).max(2)
}

/// What to bake: a material program on a placed surface, through a layout, with a tangent frame per layout vertex.
#[derive(Clone, Copy)]
pub struct BakeJob<'a> {
    /// The material's compiled program.
    pub program: &'a Program,
    /// Pixels of the textures the program samples, by the program's texture indices.
    pub textures: &'a (dyn TextureSampler + Sync),
    /// The geometry, in object space.
    pub surface: Surface<'a>,
    /// Its placement and part tint.
    pub placement: Placement,
    /// Where its triangles land.
    pub layout: &'a Layout,
    /// Object-space tangent with handedness per layout vertex: the frame the baked normal is expressed in.
    pub frame: &'a [Vec4],
}

/// Baked pictures: the program's outputs at every covered texel, grown by the padding, the rest filled with the mean.
#[derive(Clone, Debug, PartialEq)]
pub struct Baked {
    /// Square size in texels.
    pub size: u32,
    /// Texels the triangles cover.
    pub covered: usize,
    texels: Vec<[f32; CH]>,
    lo: [f32; CH],
    hi: [f32; CH],
    mean: [f32; CH],
}

impl Baked {
    /// The group's picture, row 0 at v = 1, four floats per texel.
    pub fn picture(&self, g: Group) -> Vec<[f32; 4]> {
        let slots = g.slots();
        let fill = g.filler();
        self.texels.iter().map(|t| core::array::from_fn(|k| slots[k].map_or(fill[k], |s| t[s]))).collect()
    }

    /// Smallest and largest value of each channel of the group over the covered texels.
    pub fn range(&self, g: Group) -> ([f32; 4], [f32; 4]) {
        let slots = g.slots();
        let fill = g.filler();
        (core::array::from_fn(|k| slots[k].map_or(fill[k], |s| self.lo[s])), core::array::from_fn(|k| slots[k].map_or(fill[k], |s| self.hi[s])))
    }

    /// Mean of each channel of the group over the covered texels.
    pub fn mean(&self, g: Group) -> [f32; 4] {
        let slots = g.slots();
        let fill = g.filler();
        core::array::from_fn(|k| slots[k].map_or(fill[k], |s| self.mean[s]))
    }

    /// The group's value when no channel varies by more than `tolerance` over the covered texels.
    pub fn uniform(&self, g: Group, tolerance: f32) -> Option<[f32; 4]> {
        let (lo, hi) = self.range(g);
        (0..4).all(|k| hi[k] - lo[k] <= tolerance).then(|| self.mean(g))
    }
}

fn texel(job: &BakeJob, size: u32, t: usize, w: [f32; 3]) -> [f32; CH] {
    let s = &job.surface;
    let xf = &job.placement.transform;
    let footprint = footprint(job, size, t);
    let Some(pt) = point(s, xf, t, w, footprint) else { return blank() };
    let sh = job.program.evaluate(&pt.ctx, job.textures);
    let mut m = sh.inputs;
    if let Some(tint) = job.placement.tint {
        m.base_color = tint;
        m = m.sanitized();
    }
    let base = (m.base_color * m.base_weight).to_linear_srgb();
    let e = m.emission.to_linear_srgb().map(|v| v / SCENE_UNITS_PER_NIT);
    let n = if sh.normal_changed { tangent_normal(job, &pt.n_object, t, w, sh.normal) } else { Vec3::Z };
    [
        base[0],
        base[1],
        base[2],
        m.opacity,
        m.specular_roughness,
        m.base_metalness,
        e[0],
        e[1],
        e[2],
        m.coat_weight,
        m.coat_roughness,
        m.transmission_weight,
        n.x,
        n.y,
        n.z,
    ]
}

fn blank() -> [f32; CH] {
    let mut b = [0.0; CH];
    b[3] = 1.0;
    b[14] = 1.0;
    b
}

fn footprint(job: &BakeJob, size: u32, t: usize) -> f32 {
    let Some(p) = job.surface.triangle(t) else { return 0.0 };
    let xf = &job.placement.transform;
    let w = p.map(|q| xf.point(q));
    let world = 0.5 * (w[1] - w[0]).cross(w[2] - w[0]).length();
    let l = &job.layout;
    let c = &l.indices[t * 3..t * 3 + 3];
    let Some(uv) = c.iter().map(|&v| l.uvs.get(v as usize).copied()).collect::<Option<Vec<_>>>() else { return 0.0 };
    let texels = 0.5 * (uv[1] - uv[0]).perp_dot(uv[2] - uv[0]).abs() * (size as f32 * size as f32);
    if texels > 0.0 && world.is_finite() {
        (world / texels).sqrt()
    } else {
        0.0
    }
}

fn tangent_normal(job: &BakeJob, n_object: &Vec3, t: usize, w: [f32; 3], n_world: Vec3) -> Vec3 {
    let Some(n) = to_object_normal(&job.placement.transform, n_world) else { return Vec3::Z };
    let c = &job.layout.indices[t * 3..t * 3 + 3];
    let fr = |v: u32| job.frame.get(v as usize).copied().unwrap_or(Vec4::new(0.0, 0.0, 0.0, 1.0));
    let tg = fr(c[0]) * w[0] + fr(c[1]) * w[1] + fr(c[2]) * w[2];
    let raw = Vec3::new(tg.x, tg.y, tg.z);
    let nn = *n_object;
    let tt = unit(raw - nn * nn.dot(raw)).unwrap_or_else(|| orthonormal_basis(nn).0);
    let bb = nn.cross(tt) * if tg.w < 0.0 { -1.0 } else { 1.0 };
    unit(Vec3::new(n.dot(tt), n.dot(bb), n.dot(nn))).unwrap_or(Vec3::Z)
}

/// Bakes a material program over a layout: every texel a triangle touches is shaded at the surface point under it (the
/// nearest point of the triangle for texels beyond its edge), as the CPU tracer shades a hit there with a footprint of
/// one texel; then the covered area grows by `padding` texels (each new texel the mean of its covered neighbours) and
/// the rest takes the covered mean. The work is split into fixed row ranges, so the result does not depend on the
/// thread count.
pub fn bake(job: &BakeJob, opts: &BakeOptions) -> Baked {
    let size = opts.size.clamp(MIN_SIZE, MAX_SIZE);
    let cov = cover(&job.layout.uvs, &job.layout.indices, size);
    let jobs: Vec<usize> = (0..cov.tri.len()).filter(|&i| cov.tri[i] != NONE).collect();
    let threads = if opts.threads == 0 { std::thread::available_parallelism().map_or(1, |n| n.get()) } else { opts.threads }.max(1);
    let chunk = jobs.len().div_ceil(threads).max(1);
    let mut values: Vec<[f32; CH]> = Vec::with_capacity(jobs.len());
    std::thread::scope(|sc| {
        let handles: Vec<_> = jobs
            .chunks(chunk)
            .map(|part| {
                let cov = &cov;
                sc.spawn(move || part.iter().map(|&i| texel(job, size, cov.tri[i] as usize, cov.bary[i])).collect::<Vec<_>>())
            })
            .collect();
        for h in handles {
            values.extend(h.join().unwrap_or_default());
        }
    });
    let n = cov.tri.len();
    let mut texels = vec![[0.0f32; CH]; n];
    let mut filled = vec![false; n];
    let (mut lo, mut hi, mut sum) = ([f32::INFINITY; CH], [f32::NEG_INFINITY; CH], [0.0f64; CH]);
    for (&i, v) in jobs.iter().zip(&values) {
        texels[i] = *v;
        filled[i] = true;
        for k in 0..CH {
            lo[k] = lo[k].min(v[k]);
            hi[k] = hi[k].max(v[k]);
            sum[k] += v[k] as f64;
        }
    }
    let covered = values.len();
    let mean: [f32; CH] = if covered > 0 { core::array::from_fn(|k| (sum[k] / covered as f64) as f32) } else { blank() };
    if covered == 0 {
        lo = mean;
        hi = mean;
    }
    dilate(&mut texels, &mut filled, size as usize, opts.padding);
    for (t, f) in texels.iter_mut().zip(&filled) {
        if !*f {
            *t = mean;
        }
    }
    Baked { size, covered, texels, lo, hi, mean }
}

fn dilate(texels: &mut [[f32; CH]], filled: &mut [bool], size: usize, rings: u32) {
    let mut front: Vec<usize> = Vec::new();
    for _ in 0..rings {
        front.clear();
        for y in 0..size {
            for x in 0..size {
                let i = y * size + x;
                if filled[i] {
                    continue;
                }
                let any = (y.saturating_sub(1)..(y + 2).min(size)).any(|yy| (x.saturating_sub(1)..(x + 2).min(size)).any(|xx| filled[yy * size + xx]));
                if any {
                    front.push(i);
                }
            }
        }
        if front.is_empty() {
            break;
        }
        let grown: Vec<[f32; CH]> = front
            .iter()
            .map(|&i| {
                let (x, y) = (i % size, i / size);
                let mut acc = [0.0f32; CH];
                let mut k = 0.0f32;
                for yy in y.saturating_sub(1)..(y + 2).min(size) {
                    for xx in x.saturating_sub(1)..(x + 2).min(size) {
                        let j = yy * size + xx;
                        if filled[j] {
                            for (a, v) in acc.iter_mut().zip(&texels[j]) {
                                *a += *v;
                            }
                            k += 1.0;
                        }
                    }
                }
                acc.map(|a| a / k)
            })
            .collect();
        for (&i, v) in front.iter().zip(grown) {
            texels[i] = v;
            filled[i] = true;
        }
    }
}
