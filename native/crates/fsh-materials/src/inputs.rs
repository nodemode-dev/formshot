use fsh_core::{Rgb, Vec3};

/// Evaluated parameters of the layered surface at one shading point (names follow OpenPBR Surface).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SurfaceInputs {
    /// Base layer weight, 0..1 (default 1).
    pub base_weight: f32,
    /// Base albedo, ACEScg (default 0.8 grey).
    pub base_color: Rgb,
    /// Metal fraction of the base, 0..1 (default 0).
    pub base_metalness: f32,
    /// Oren-Nayar roughness of the diffuse base, 0..1 (default 0).
    pub base_diffuse_roughness: f32,
    /// Specular weight, 0..1 (default 1); scales dielectric reflectance through an effective ior.
    pub specular_weight: f32,
    /// Specular tint: dielectric reflection colour and metal edge (F82) tint (default white).
    pub specular_color: Rgb,
    /// Specular roughness, 0..1, alpha = roughness squared (default 0.3).
    pub specular_roughness: f32,
    /// Index of refraction of the base dielectric (default 1.5).
    pub specular_ior: f32,
    /// Specular anisotropy, 0..1, stretched along the frame tangent (default 0).
    pub specular_anisotropy: f32,
    /// Transmission fraction of the dielectric base, 0..1 (default 0).
    pub transmission_weight: f32,
    /// Transmission tint applied once per crossing into the surface (default white).
    pub transmission_color: Rgb,
    /// Clear coat weight, 0..1 (default 0).
    pub coat_weight: f32,
    /// Coat tint applied to light that passes the coat (default white).
    pub coat_color: Rgb,
    /// Coat roughness, 0..1 (default 0).
    pub coat_roughness: f32,
    /// Coat index of refraction (default 1.6).
    pub coat_ior: f32,
    /// Fuzz (sheen) weight, 0..1 (default 0).
    pub fuzz_weight: f32,
    /// Fuzz colour (default white).
    pub fuzz_color: Rgb,
    /// Fuzz roughness, 0..1 (default 0.5).
    pub fuzz_roughness: f32,
    /// Subsurface mix weight against the diffuse base, 0..1 (default 0); read where a subsurface walk can start.
    pub subsurface_weight: f32,
    /// Subsurface colour, the albedo the walk is inverted from (default 0.8 grey).
    pub subsurface_color: Rgb,
    /// Per-channel scale of the subsurface radius, 0..1000 (default 1, 0.5, 0.25).
    pub subsurface_radius_scale: Rgb,
    /// Emitted radiance, ACEScg, W per m2 per sr per unit (default black).
    pub emission: Rgb,
    /// Geometric opacity, 0..1, handled by the renderer as stochastic pass-through (default 1).
    pub opacity: f32,
    /// Thin-walled surface: no interior, transmission passes straight through (default false).
    pub thin_walled: bool,
}

impl Default for SurfaceInputs {
    fn default() -> Self {
        Self {
            base_weight: 1.0,
            base_color: Rgb::gray(0.8),
            base_metalness: 0.0,
            base_diffuse_roughness: 0.0,
            specular_weight: 1.0,
            specular_color: Rgb::WHITE,
            specular_roughness: 0.3,
            specular_ior: 1.5,
            specular_anisotropy: 0.0,
            transmission_weight: 0.0,
            transmission_color: Rgb::WHITE,
            coat_weight: 0.0,
            coat_color: Rgb::WHITE,
            coat_roughness: 0.0,
            coat_ior: 1.6,
            fuzz_weight: 0.0,
            fuzz_color: Rgb::WHITE,
            fuzz_roughness: 0.5,
            subsurface_weight: 0.0,
            subsurface_color: Rgb::gray(0.8),
            subsurface_radius_scale: Rgb::new(1.0, 0.5, 0.25),
            emission: Rgb::BLACK,
            opacity: 1.0,
            thin_walled: false,
        }
    }
}

fn unit(v: f32, d: f32) -> f32 {
    if v.is_finite() {
        v.clamp(0.0, 1.0)
    } else {
        d
    }
}

fn ior(v: f32, d: f32) -> f32 {
    if v.is_finite() && v > 0.0 {
        v.clamp(1.0, 4.0)
    } else {
        d
    }
}

fn col(c: Rgb, d: Rgb) -> Rgb {
    let v = Vec3::new(c.r, c.g, c.b);
    if v.is_finite() {
        c.clamp(0.0, 1.0)
    } else {
        d
    }
}

fn scale(c: Rgb, d: Rgb) -> Rgb {
    let v = Vec3::new(c.r, c.g, c.b);
    if v.is_finite() {
        c.clamp(0.0, 1.0e3)
    } else {
        d
    }
}

impl SurfaceInputs {
    /// Copy with every field finite and clamped to its valid range (non-finite values fall back to defaults).
    pub fn sanitized(&self) -> Self {
        let d = Self::default();
        let e = self.emission;
        Self {
            base_weight: unit(self.base_weight, d.base_weight),
            base_color: col(self.base_color, d.base_color),
            base_metalness: unit(self.base_metalness, d.base_metalness),
            base_diffuse_roughness: unit(self.base_diffuse_roughness, d.base_diffuse_roughness),
            specular_weight: if self.specular_weight.is_finite() { self.specular_weight.clamp(0.0, 1.0) } else { 1.0 },
            specular_color: col(self.specular_color, d.specular_color),
            specular_roughness: unit(self.specular_roughness, d.specular_roughness),
            specular_ior: ior(self.specular_ior, d.specular_ior),
            specular_anisotropy: unit(self.specular_anisotropy, d.specular_anisotropy),
            transmission_weight: unit(self.transmission_weight, d.transmission_weight),
            transmission_color: col(self.transmission_color, d.transmission_color),
            coat_weight: unit(self.coat_weight, d.coat_weight),
            coat_color: col(self.coat_color, d.coat_color),
            coat_roughness: unit(self.coat_roughness, d.coat_roughness),
            coat_ior: ior(self.coat_ior, d.coat_ior),
            fuzz_weight: unit(self.fuzz_weight, d.fuzz_weight),
            fuzz_color: col(self.fuzz_color, d.fuzz_color),
            fuzz_roughness: unit(self.fuzz_roughness, d.fuzz_roughness),
            subsurface_weight: unit(self.subsurface_weight, d.subsurface_weight),
            subsurface_color: col(self.subsurface_color, d.subsurface_color),
            subsurface_radius_scale: scale(self.subsurface_radius_scale, d.subsurface_radius_scale),
            emission: if e.is_finite() { e.non_negative() } else { Rgb::BLACK },
            opacity: unit(self.opacity, d.opacity),
            thin_walled: self.thin_walled,
        }
    }
}
