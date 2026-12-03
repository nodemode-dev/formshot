use crate::Quality;

/// The 3-tap kernel (B-spline of order 1).
pub(crate) const KERNEL3: [f32; 3] = [0.25, 0.5, 0.25];
/// The 5-tap kernel (cubic B-spline, as in Dammertz et al.).
pub(crate) const KERNEL5: [f32; 5] = [1.0 / 16.0, 0.25, 0.375, 0.25, 1.0 / 16.0];

/// Smallest albedo a channel is divided by.
pub(crate) const ALBEDO_FLOOR: f32 = 0.03;
/// Added to the luminance spread so a noise-free pixel still accepts identical neighbours.
pub(crate) const EPS_LUM: f32 = 1.0e-4;
/// Relative depth tolerance added to the depth plane test.
pub(crate) const EPS_DEPTH: f32 = 1.0e-3;
/// Short side from which High runs five levels instead of four.
pub(crate) const HIGH_FIFTH_LEVEL_SIDE: u32 = 720;
/// Normal length above which a pixel counts as a surface.
pub(crate) const SURFACE_NORMAL: f32 = 0.5;

/// max(n_i . n_j, 0) raised to 2^7 = 128 is the normal weight (seven squarings).
#[inline]
pub(crate) fn normal_weight(a: [f32; 3], b: [f32; 3]) -> f32 {
    let d = (a[0] * b[0] + a[1] * b[1] + a[2] * b[2]).max(0.0);
    let d = d * d;
    let d = d * d;
    let d = d * d;
    let d = d * d;
    let d = d * d;
    let d = d * d;
    d * d
}

/// Edge-stopping exponents above this give weights under 1e-13 and the tap is skipped.
pub(crate) const MAX_EXPONENT: f32 = 30.0;

/// exp(-x) for x >= 0 from fixed operations (no libm), so every platform and the GPU port get the same weights:
/// t = x log2(e), 2^-t = 2^-floor(t) * exp(-frac(t) ln 2), the second factor a degree-7 Taylor polynomial in Horner
/// form (relative error under 2e-6). Returns 0 for x >= 87 and for NaN.
#[inline]
pub(crate) fn exp_neg(x: f32) -> f32 {
    if x.is_nan() || x >= 87.0 {
        return 0.0;
    }
    let x = x.max(0.0);
    let t = x * core::f32::consts::LOG2_E;
    let i = t as i32;
    let v = -((t - i as f32) * core::f32::consts::LN_2);
    let p = 1.0 + v * (1.0 + v * (0.5 + v * (1.0 / 6.0 + v * (1.0 / 24.0 + v * (1.0 / 120.0 + v * (1.0 / 720.0 + v * (1.0 / 5040.0)))))));
    p * f32::from_bits(((127 - i) as u32) << 23)
}

/// Everything a quality level decides.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Params {
    /// 5 x 5 taps per level when true, 3 x 3 otherwise.
    pub wide: bool,
    /// A-trous levels; level k spaces its taps 2^k pixels apart.
    pub levels: u32,
    /// Luminance edge-stopping: neighbours further than `sigma_l` standard deviations fade out.
    pub sigma_l: f32,
    /// Albedo edge-stopping scale (sum of absolute channel differences).
    pub sigma_a: f32,
    /// Depth edge-stopping scale, in units of the local depth gradient.
    pub sigma_z: f32,
    /// Half width of the window the variance is estimated over when the film gives none.
    pub var_radius: usize,
    /// A pixel brighter than `firefly` times its brightest 8-neighbour is scaled down to that; 0 turns it off.
    pub firefly: f32,
    /// The final guided pass restores residual whose z-score rises from `refine_lo` (nothing) to `refine_hi` (all);
    /// equal values turn it off.
    pub refine_lo: f32,
    /// See `refine_lo`.
    pub refine_hi: f32,
    /// The film's depth guide is used when given.
    pub use_depth: bool,
}

impl Params {
    /// The parameters of a quality for a `width` x `height` picture: High adds a fifth level when the short side is at
    /// least `HIGH_FIFTH_LEVEL_SIDE` pixels, so its footprint grows with the picture.
    pub(crate) fn of(q: Quality, width: u32, height: u32) -> Self {
        let wide_picture = width.min(height) >= HIGH_FIFTH_LEVEL_SIDE;
        match q {
            Quality::Fast => Params {
                wide: false,
                levels: 3,
                sigma_l: 4.0,
                sigma_a: 0.5,
                sigma_z: 2.0,
                var_radius: 1,
                firefly: 0.0,
                refine_lo: 0.0,
                refine_hi: 0.0,
                use_depth: false,
            },
            Quality::Balanced => Params {
                wide: true,
                levels: 4,
                sigma_l: 4.0,
                sigma_a: 0.5,
                sigma_z: 2.0,
                var_radius: 2,
                firefly: 2.0,
                refine_lo: 2.0,
                refine_hi: 4.0,
                use_depth: true,
            },
            Quality::High => Params {
                wide: true,
                levels: if wide_picture { 5 } else { 4 },
                sigma_l: 4.0,
                sigma_a: 0.5,
                sigma_z: 2.0,
                var_radius: 3,
                firefly: 2.0,
                refine_lo: 2.0,
                refine_hi: 4.0,
                use_depth: true,
            },
        }
    }

    pub(crate) fn kernel(&self) -> &'static [f32] {
        if self.wide {
            &KERNEL5
        } else {
            &KERNEL3
        }
    }
}
