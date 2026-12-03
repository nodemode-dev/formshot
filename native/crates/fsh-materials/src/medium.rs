use fsh_core::Rgb;

/// Shortest mean free path or depth used, in scene units (metres), so coefficients stay finite.
pub const MIN_PATH: f32 = 1e-6;
/// Lowest transmittance read from a colour, so its logarithm stays finite.
const MIN_TRANSMITTANCE: f32 = 1e-6;

/// Coefficients of a homogeneous medium per channel, in inverse scene units.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct MediumCoefficients {
    /// Absorption coefficient.
    pub sigma_a: Rgb,
    /// Scattering coefficient.
    pub sigma_s: Rgb,
    /// Henyey-Greenstein anisotropy, -1..1.
    pub g: f32,
}

impl MediumCoefficients {
    /// Extinction, absorption plus scattering.
    pub fn sigma_t(&self) -> Rgb {
        self.sigma_a + self.sigma_s
    }

    /// True when the medium scatters in some channel.
    pub fn scatters(&self) -> bool {
        self.sigma_s.max_element() > 0.0
    }

    /// True when light is attenuated at all.
    pub fn is_vacuum(&self) -> bool {
        self.sigma_t().max_element() <= 0.0
    }
}

fn finite_unit(v: f32, d: f32) -> f32 {
    if v.is_finite() {
        v.clamp(0.0, 1.0)
    } else {
        d
    }
}

/// The interior of a transmissive solid as OpenPBR defines it: extinction `-ln(T) / d` from the transmission colour
/// T reached at depth d, scattering `S / d` from the scatter colour S, absorption the difference shifted by grey
/// until no channel is negative. `None` when the depth is 0 (no medium: the colour tints the surface instead).
pub fn transmission_medium(colour: Rgb, depth: f32, scatter: Rgb, anisotropy: f32) -> Option<MediumCoefficients> {
    if !(depth.is_finite() && depth > 0.0) {
        return None;
    }
    let d = depth.max(MIN_PATH);
    let t = colour.map(|c| finite_unit(c, 1.0).max(MIN_TRANSMITTANCE));
    let sigma_t = t.map(|c| -c.ln() / d);
    let sigma_s = scatter.map(|s| if s.is_finite() { s.max(0.0) / d } else { 0.0 });
    let mut sigma_a = sigma_t - sigma_s;
    let low = sigma_a.min_element();
    if low < 0.0 {
        sigma_a -= Rgb::splat(low);
    }
    Some(MediumCoefficients { sigma_a: sigma_a.non_negative(), sigma_s, g: anisotropy.clamp(-1.0, 1.0) })
}

/// Single-scattering albedo that makes a semi-infinite medium of anisotropy `g` reflect `colour` after all multiple
/// scattering: OpenPBR's form of the van de Hulst inversion, `(1 - s^2) / (1 - g s^2)` with
/// `s = 4.09712 + 4.20863 C - sqrt(9.59217 + 41.6808 C + 17.7126 C^2)` (the fit of Chiang, Kutz and Burley 2016).
pub fn single_scattering_albedo(colour: f32, g: f32) -> f32 {
    let c = finite_unit(colour, 0.8);
    let s = 4.09712 + 4.20863 * c - (9.59217 + 41.6808 * c + 17.7126 * c * c).sqrt();
    let s2 = s * s;
    let g = g.clamp(-0.99, 0.99);
    ((1.0 - s2) / (1.0 - g * s2).max(1e-6)).clamp(0.0, 1.0)
}

/// The subsurface medium as OpenPBR defines it: extinction `1 / r` with the mean free path r the radius times its
/// per-channel scale, and the single-scattering albedo inverted from the subsurface colour.
pub fn subsurface_medium(colour: Rgb, radius: f32, scale: Rgb, anisotropy: f32) -> MediumCoefficients {
    let g = anisotropy.clamp(-1.0, 1.0);
    let r = if radius.is_finite() { radius.max(0.0) } else { 0.0 };
    let mfp = scale.map(|s| (r * if s.is_finite() { s.max(0.0) } else { 1.0 }).max(MIN_PATH));
    let sigma_t = mfp.map(|m| 1.0 / m);
    let albedo = colour.map(|c| single_scattering_albedo(c, g));
    let sigma_s = sigma_t * albedo;
    MediumCoefficients { sigma_a: (sigma_t - sigma_s).non_negative(), sigma_s, g }
}
