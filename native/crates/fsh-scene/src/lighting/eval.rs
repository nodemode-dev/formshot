//! Reference evaluation of the lighting contract on snapshot data: the formulas of LIGHTING_SEAMS.md as code, so the
//! CPU tracer can call them and the GPU port can be checked against them value for value.

use super::snapshot::{RenderBackplate, RenderDome, RenderIes, RenderIesScale, RenderLightLinks, RenderPin};
use super::{edge_weight_disc, edge_weight_rect, BackplateFit, IesTable};
use fsh_core::math::smoothstep;
use fsh_core::{Rgb, Vec3};

impl RenderPin {
    /// Weight 0..1 of the pin toward the unit world direction `w`: its outline with the softness ramp.
    pub fn weight(&self, w: Vec3) -> f32 {
        let c = w.dot(self.direction);
        if c <= 0.0 {
            return 0.0;
        }
        let ramp = |half: f32, dist: f32| {
            if dist < 0.0 {
                0.0
            } else if self.softness <= 0.0 {
                1.0
            } else {
                smoothstep(0.0, self.softness * half, dist)
            }
        };
        if self.disc {
            let a = c.clamp(-1.0, 1.0).acos();
            ramp(self.half_width, self.half_width - a)
        } else {
            let x = w.dot(self.tangent).atan2(c);
            let y = w.dot(self.bitangent).atan2(c);
            ramp(self.half_width, self.half_width - x.abs()) * ramp(self.half_height, self.half_height - y.abs())
        }
    }

    /// Radiance of the pin toward `w`.
    pub fn eval(&self, w: Vec3) -> Rgb {
        let k = self.weight(w);
        if k > 0.0 {
            self.radiance * k
        } else {
            Rgb::BLACK
        }
    }
}

/// Sum of the pins' radiance toward `w`; for the camera's primary miss (`camera`) pins hidden from the camera are left
/// out.
pub fn pins_radiance(pins: &[RenderPin], w: Vec3, camera: bool) -> Rgb {
    let mut sum = Rgb::BLACK;
    for p in pins {
        if camera && !p.camera {
            continue;
        }
        sum = sum + p.eval(w);
    }
    sum
}

impl RenderDome {
    /// The direction the environment is looked up in for a ray from `o` along the unit direction `w` that leaves the
    /// scene: through the flat floor or the dome sphere seen from the projection centre, or `w` itself from outside.
    pub fn lookup(&self, o: Vec3, w: Vec3) -> Vec3 {
        let rel = o - self.centre;
        if rel.dot(rel) > self.radius * self.radius || (self.ground && o.y < self.centre.y) {
            return w;
        }
        if self.ground && w.y < 0.0 {
            let t = (self.centre.y - o.y) / w.y;
            let x = o + w * t;
            let (dx, dz) = (x.x - self.centre.x, x.z - self.centre.z);
            if dx * dx + dz * dz <= self.radius * self.radius {
                return (x - self.projection).normalize_or(w);
            }
        }
        let b = rel.dot(w);
        let c = rel.dot(rel) - self.radius * self.radius;
        let t = -b + (b * b - c).max(0.0).sqrt();
        (o + w * t - self.projection).normalize_or(w)
    }
}

impl RenderBackplate {
    /// Picture position (0..1, x right, y down from the top-left texel as stored) seen at film position `(fx, fy)`
    /// (0..1, y down) of a `film_w` by `film_h` film, for a picture of `iw` by `ih` texels; `None` where a `fit`
    /// picture does not cover the film.
    pub fn picture_position(&self, fx: f32, fy: f32, film_w: f32, film_h: f32, iw: f32, ih: f32) -> Option<(f32, f32)> {
        backplate_position(self.fit, fx, fy, film_w, film_h, iw, ih)
    }
}

/// [`RenderBackplate::picture_position`] for a fit mode.
pub fn backplate_position(fit: BackplateFit, fx: f32, fy: f32, film_w: f32, film_h: f32, iw: f32, ih: f32) -> Option<(f32, f32)> {
    if !(iw > 0.0 && ih > 0.0 && film_w > 0.0 && film_h > 0.0) {
        return None;
    }
    let sc = match fit {
        BackplateFit::Stretch => return Some((fx, fy)),
        BackplateFit::Fill => (film_w / iw).max(film_h / ih),
        BackplateFit::Fit => (film_w / iw).min(film_h / ih),
    };
    let x = (fx * film_w - (film_w - iw * sc) * 0.5) / (iw * sc);
    let y = (fy * film_h - (film_h - ih * sc) * 0.5) / (ih * sc);
    ((0.0..=1.0).contains(&x) && (0.0..=1.0).contains(&y)).then_some((x, y))
}

/// Radiance factor of a rect light at `s, t` in -1..1 toward a direction `cos_theta` from its emitting normal:
/// `W(s, t) * cos^n` (`emission` times this is the radiance).
pub fn rect_profile(s: f32, t: f32, cos_theta: f32, spread_exponent: f32, edge_softness: f32) -> f32 {
    if cos_theta <= 0.0 {
        return 0.0;
    }
    edge_weight_rect(s, t, edge_softness) * spread_factor(cos_theta, spread_exponent)
}

/// Radiance factor of a disc light at normalised radius `r` toward `cos_theta`: `W(r) * cos^n`.
pub fn disc_profile(r: f32, cos_theta: f32, spread_exponent: f32, edge_softness: f32) -> f32 {
    if cos_theta <= 0.0 {
        return 0.0;
    }
    edge_weight_disc(r, edge_softness) * spread_factor(cos_theta, spread_exponent)
}

/// `cos^n`, exactly 1 for n = 0.
pub fn spread_factor(cos_theta: f32, n: f32) -> f32 {
    if n == 0.0 {
        1.0
    } else {
        cos_theta.max(0.0).powf(n)
    }
}

impl RenderIes {
    /// `D * scale` toward the unit world direction `w` leaving the light (`emission` times this, times the spot cone,
    /// is the intensity).
    pub fn factor(&self, table: &IesTable, w: Vec3) -> f32 {
        let local = Vec3::new(w.dot(self.x), w.dot(self.y), w.dot(self.z));
        let scale = match self.scale {
            RenderIesScale::Peak => 1.0,
            RenderIesScale::Flux => 1.0 / table.flux_per_peak.max(1.0e-12),
            RenderIesScale::File => table.peak_candela,
        };
        table.relative_local(local, self.rotation) * scale
    }
}

impl RenderLightLinks {
    /// True when the light lights snapshot instance `i`.
    pub fn lights(&self, i: usize) -> bool {
        self.lit.as_ref().is_none_or(|m| m.contains(i))
    }

    /// True when snapshot instance `i` blocks the light's shadow rays (before the instance's and light's own flags).
    pub fn casts(&self, i: usize) -> bool {
        self.casts.as_ref().is_none_or(|m| m.contains(i))
    }
}
