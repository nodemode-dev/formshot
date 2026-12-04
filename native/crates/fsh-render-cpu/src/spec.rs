//! The integrator's exact data for ports: sampler dimension use, fixed constants, and plain-data copies of the
//! environment, light and camera tables a renderer builds.

use fsh_core::sampler::{
    BOUNCE_BSDF, BOUNCE_LIGHT, BOUNCE_LIGHT_SELECT, BOUNCE_LOBE, BOUNCE_ROULETTE, BOUNCE_SPARE, DIM_LENS, DIM_PIXEL, DIM_TIME, DIM_WAVELENGTH, SOBOL_DIMENSIONS,
};

use fsh_core::math::{dir_from_equirect_uv, equirect_uv_from_dir, PI};
use fsh_core::{Vec2, Vec3};
use fsh_scene::{FisheyeCrop, FisheyeMapping, Projection};

pub use crate::emissive::EmissiveTriangle;

/// First sampler dimension of the shadow-catcher probe (the PCG range, past the Sobol dimensions).
pub const CATCHER_DIM_BASE: u32 = SOBOL_DIMENSIONS;
/// Catcher dimensions per path vertex: +0 lamp or emitter choice (1D), +1 position on it (2D), +3 unused.
pub const CATCHER_DIMS_PER_VERTEX: u32 = 4;
/// Most opacity pass-throughs on one path before it is ended.
pub const MAX_PASS_THROUGH: u32 = 64;
/// Ceiling on the Russian-roulette survival probability.
pub const ROULETTE_MAX_Q: f32 = 0.95;
/// Clamp on the environment's selection share when any lamp or emitter has weight.
pub const ENV_SHARE_MIN: f32 = 0.2;
/// See `ENV_SHARE_MIN`.
pub const ENV_SHARE_MAX: f32 = 0.8;
/// Size of the tabulated procedural sky and studio environments.
pub const ENV_TABLE_SIZE: (u32, u32) = (1024, 512);
/// Size of the tabulated uniform-colour environment.
pub const UNIFORM_ENV_TABLE_SIZE: (u32, u32) = (64, 32);

/// Catcher dimension `offset` at path vertex `vertex`.
#[inline]
pub const fn catcher_dim(vertex: u32, offset: u32) -> u32 {
    CATCHER_DIM_BASE + vertex * CATCHER_DIMS_PER_VERTEX + offset
}

/// Where a draw's dimension comes from.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DimSource {
    /// A fixed dimension of every sample.
    Fixed(u32),
    /// `fsh_core::sampler::bounce_dim(vertex, offset)`.
    Bounce(u32),
    /// `catcher_dim(vertex, offset)`.
    Catcher(u32),
}

/// One random draw of the integrator.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Draw {
    /// What it decides.
    pub name: &'static str,
    /// Its first dimension.
    pub source: DimSource,
    /// 1 for `get_1d`, 2 for `get_2d` (dimensions d and d + 1).
    pub width: u32,
    /// When the integrator takes it.
    pub when: &'static str,
}

/// Every draw in the order the integrator takes them; values never depend on order (the sampler is a pure
/// function of pixel, sample, dimension and seed), but a port that follows it matches branch for branch.
pub const DRAW_ORDER: &[Draw] = &[
    Draw { name: "pixel filter offset", source: DimSource::Fixed(DIM_PIXEL), width: 2, when: "every sample" },
    Draw { name: "lens position", source: DimSource::Fixed(DIM_LENS), width: 2, when: "every sample; used when aperture > 0" },
    Draw { name: "shutter time", source: DimSource::Fixed(DIM_TIME), width: 1, when: "every sample of a scene with motion keys; every ray of the path carries it" },
    Draw { name: "catcher environment direction", source: DimSource::Bounce(BOUNCE_LIGHT), width: 2, when: "catcher hit" },
    Draw { name: "catcher lamp or emitter choice", source: DimSource::Catcher(0), width: 1, when: "catcher hit with any lamp or emitter" },
    Draw { name: "catcher lamp or emitter position", source: DimSource::Catcher(1), width: 2, when: "catcher hit, after a choice" },
    Draw { name: "catcher mirror lobe", source: DimSource::Bounce(BOUNCE_LOBE), width: 1, when: "catcher hit with reflection > 0" },
    Draw { name: "catcher mirror direction", source: DimSource::Bounce(BOUNCE_BSDF), width: 2, when: "catcher hit with reflection > 0" },
    Draw { name: "opacity pass-through", source: DimSource::Bounce(BOUNCE_SPARE), width: 1, when: "surface hit with opacity < 1" },
    Draw { name: "dispersion channel", source: DimSource::Fixed(DIM_WAVELENGTH), width: 1, when: "surface hit on a dispersive, transmissive, not thin-walled material; floor(3u) is the path's channel" },
    Draw { name: "light choice", source: DimSource::Bounce(BOUNCE_LIGHT_SELECT), width: 1, when: "surface hit, BSDF not delta-only" },
    Draw { name: "position on the light", source: DimSource::Bounce(BOUNCE_LIGHT), width: 2, when: "after a light choice" },
    Draw { name: "BSDF lobe", source: DimSource::Bounce(BOUNCE_LOBE), width: 1, when: "surface hit below the bounce limit" },
    Draw { name: "BSDF direction", source: DimSource::Bounce(BOUNCE_BSDF), width: 2, when: "surface hit below the bounce limit" },
    Draw { name: "Russian roulette", source: DimSource::Bounce(BOUNCE_ROULETTE), width: 1, when: "after a BSDF sample once bounces + transmissions >= roulette_start" },
];

/// A plain copy of the environment's sampling table.
#[derive(Clone, Debug, PartialEq)]
pub struct EnvTable {
    /// Columns (u).
    pub width: u32,
    /// Rows (v, row 0 at the zenith).
    pub height: u32,
    /// Row-major radiance before `scale`, ACEScg.
    pub pixels: Vec<[f32; 3]>,
    /// Row-major luminance times sin(theta at the row centre), the unnormalised density.
    pub func: Vec<f32>,
    /// Per row, `width + 1` running sums of `func / width` starting at 0.
    pub conditional: Vec<f32>,
    /// `height + 1` running sums of each row's total divided by `height`, starting at 0.
    pub marginal: Vec<f32>,
    /// `marginal[height]`.
    pub total: f32,
    /// Brightness multiplier applied on lookup.
    pub scale: f32,
    /// cos and sin of the rotation about +Y (world to local: x' = c x - s z, z' = s x + c z).
    pub rotation_cos: f32,
    /// See `rotation_cos`.
    pub rotation_sin: f32,
    /// The environment's weight in light selection (irradiance estimate, scale included).
    pub power: f32,
}

/// Inverts a running-sum table (`cdf[0] = 0`, non-decreasing) at `target`: the first segment `k` whose upper end
/// exceeds `target` (clamped to the table, skipping empty segments forward) and the fraction within it, clamped to
/// [0, 0.999999], or 0.5 for an empty segment.
pub fn invert_cdf(cdf: &[f32], target: f32) -> (usize, f32) {
    let n = cdf.len().saturating_sub(1);
    if n == 0 {
        return (0, 0.5);
    }
    let mut k = cdf.partition_point(|&c| c <= target).clamp(1, n) - 1;
    while k + 1 < n && (cdf[k + 1].is_nan() || cdf[k].is_nan() || cdf[k + 1] <= cdf[k]) {
        k += 1;
    }
    let span = cdf[k + 1] - cdf[k];
    let f = if span > 0.0 { ((target - cdf[k]) / span).clamp(0.0, 0.999_999) } else { 0.5 };
    (k, f)
}

impl EnvTable {
    fn is_black(&self) -> bool {
        self.total.is_nan() || self.total <= 0.0 || self.scale <= 0.0
    }

    fn to_local(&self, d: Vec3) -> Vec3 {
        let (c, s) = (self.rotation_cos, self.rotation_sin);
        Vec3::new(c * d.x - s * d.z, d.y, s * d.x + c * d.z)
    }

    fn to_world(&self, d: Vec3) -> Vec3 {
        let (c, s) = (self.rotation_cos, self.rotation_sin);
        Vec3::new(c * d.x + s * d.z, d.y, -s * d.x + c * d.z)
    }

    /// The renderer's environment sampling on this table: unit world direction and solid-angle pdf (before the
    /// light-selection probability). Row from `u.y`, column from `u.x`, both by `invert_cdf`; the pdf is
    /// func / total / (2 pi^2 sin theta) of the chosen texel, refused when sin theta <= 1e-6 or func <= 0.
    pub fn sample(&self, u: Vec2) -> Option<(Vec3, f32)> {
        if self.is_black() {
            return None;
        }
        let (w, h) = (self.width as usize, self.height as usize);
        let (j, dv) = invert_cdf(&self.marginal, u.y * self.total);
        let row = &self.conditional[j * (w + 1)..(j + 1) * (w + 1)];
        let (i, du) = invert_cdf(row, u.x * row[w]);
        let local = dir_from_equirect_uv(Vec2::new((i as f32 + du) / w as f32, (j as f32 + dv) / h as f32));
        let st = (1.0 - local.y * local.y).max(0.0).sqrt();
        let f = self.func[j * w + i];
        if st <= 1.0e-6 || f.is_nan() || f <= 0.0 {
            return None;
        }
        Some((self.to_world(local).normalize(), f / self.total / (2.0 * PI * PI * st)))
    }

    /// Solid-angle pdf with which `sample` yields world direction `d` (texel of `d`, nearest, no filtering).
    pub fn pdf(&self, d: Vec3) -> f32 {
        if self.is_black() {
            return 0.0;
        }
        let l = self.to_local(d);
        let uv = equirect_uv_from_dir(l);
        let st = (1.0 - l.y * l.y).max(0.0).sqrt();
        if st <= 1.0e-6 {
            return 0.0;
        }
        let (w, h) = (self.width as usize, self.height as usize);
        let i = ((uv.x * w as f32) as usize).min(w - 1);
        let j = ((uv.y * h as f32) as usize).min(h - 1);
        self.func[j * w + i] / self.total / (2.0 * PI * PI * st)
    }
}

/// Kind codes of `LampRecord`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u32)]
pub enum LampKind {
    /// Rectangle: `position` centre, `u` and `v` full edge vectors, `normal`, `params[0]` area.
    Rect = 0,
    /// Disc: `position` centre, `u` and `v` radius vectors, `normal`, `params[0]` area.
    Disc = 1,
    /// Point: `position`.
    Point = 2,
    /// Sphere: `position` centre, `params[0]` radius.
    Sphere = 3,
    /// Spot: `position`, `normal` the beam direction, `params[0]` cos inner, `params[1]` cos outer.
    Spot = 4,
    /// Distant delta light: `normal` toward the light.
    Directional = 5,
    /// Distant disc: `normal` toward the light, `params[0]` cos of the half angle, `u` and `v` the frame tangents,
    /// `params[1]` the squared sine of the half angle when the disc is limb-darkened (`sun_limb`, the
    /// physical sky's sun; the GPU record's `cos_inner`), 0 for a uniform disc.
    Sun = 6,
}

/// Lamp flag bits.
pub mod lamp_flags {
    /// Seen by camera rays.
    pub const CAMERA: u32 = 1;
    /// Seen along pure-specular chains from the camera.
    pub const SPECULAR: u32 = 2;
    /// Lights surfaces (next-event estimation and indirect hits).
    pub const LIGHTS_SURFACES: u32 = 4;
    /// Casts shadows (a shadow ray is traced).
    pub const SHADOWS: u32 = 8;
    /// Emits from both faces (rect and disc).
    pub const TWO_SIDED: u32 = 16;
}

/// One lamp as plain data.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LampRecord {
    /// Shape.
    pub kind: LampKind,
    /// `lamp_flags` bits.
    pub flags: u32,
    /// Radiance (rect, disc, sphere, sun), intensity (point, spot) or irradiance (directional), ACEScg.
    pub emission: [f32; 3],
    /// Centre or position.
    pub position: [f32; 3],
    /// First edge or tangent.
    pub u: [f32; 3],
    /// Second edge or tangent.
    pub v: [f32; 3],
    /// Face normal, beam direction or direction toward the light.
    pub normal: [f32; 3],
    /// Shape parameters, see `LampKind`.
    pub params: [f32; 4],
}

/// The light-selection table as plain data.
#[derive(Clone, Debug, PartialEq)]
pub struct LightTable {
    /// Probability of choosing the environment (u < env_prob chooses it).
    pub env_prob: f32,
    /// Lamps in slot order.
    pub lamps: Vec<LampRecord>,
    /// Slot probabilities: one per lamp, then the emissive group; they sum to 1 - env_prob (or 0).
    pub slot_probs: Vec<f32>,
    /// Running sums of `slot_probs` starting at 0 (`slot_probs.len() + 1` entries).
    pub slot_cdf: Vec<f32>,
    /// Emissive triangles in table order.
    pub emissive: Vec<EmissiveTriangle>,
    /// Power-proportional probabilities of the triangles within the group (sum 1).
    pub emissive_pmf: Vec<f32>,
    /// Running sums of `emissive_pmf` starting at 0, last entry set to exactly 1.
    pub emissive_cdf: Vec<f32>,
    /// Per snapshot instance, the table index of its triangle 0, or u32::MAX when it is not an emitter;
    /// triangle `prim` of that instance is at `first + prim`.
    pub emissive_first: Vec<u32>,
}

/// The camera as plain data, for the film size in force.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct CameraTable {
    /// Eye position.
    pub position: [f32; 3],
    /// Unit right vector.
    pub right: [f32; 3],
    /// Unit up vector.
    pub up: [f32; 3],
    /// Unit view direction (the camera looks along it).
    pub forward: [f32; 3],
    /// True for orthographic.
    pub orthographic: bool,
    /// tan of half the horizontal field of view (sensor_width / (2 focal_length), at most 1e4).
    pub tan_x: f32,
    /// `tan_x / aspect` with the output aspect.
    pub tan_y: f32,
    /// Orthographic half extents.
    pub half_w: f32,
    /// See `half_w`.
    pub half_h: f32,
    /// Film size in pixels.
    pub film_width: f32,
    /// See `film_width`.
    pub film_height: f32,
    /// Thin-lens radius (0 is a pinhole).
    pub aperture_radius: f32,
    /// Distance of the plane in focus along the view axis.
    pub focus_distance: f32,
    /// Projection (`orthographic` above is `projection == Orthographic`).
    pub projection: Projection,
    /// Sensor shift as fractions of its width (shifted perspective).
    pub shift_x: f32,
    /// Sensor shift as fractions of its height.
    pub shift_y: f32,
    /// Fisheye mapping.
    pub fisheye_mapping: FisheyeMapping,
    /// Fisheye field of view across the image circle in radians.
    pub fisheye_fov: f32,
    /// Fisheye crop.
    pub fisheye_crop: FisheyeCrop,
    /// Blade count of the aperture polygon; 0 is a round aperture.
    pub aperture_blades: u32,
    /// Aperture polygon rotation in radians.
    pub aperture_rotation: f32,
    /// Lens opening height over width.
    pub anamorphic_squeeze: f32,
    /// Output width over height.
    pub aspect: f32,
}
