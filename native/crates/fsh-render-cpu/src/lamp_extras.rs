//! Spread, edge softness, IES profiles and light and shadow links of the lamps (the lighting seams, sections 1.1 to
//! 1.4), shared with the GPU engine so both weigh and shape lamps the same way.

use std::sync::Arc;

use fsh_core::math::PI;
use fsh_core::Vec3;
use fsh_scene::lighting::eval::{disc_profile, rect_profile};
use fsh_scene::lighting::{edge_mean_disc, edge_mean_rect, spread_flux_factor, IesTable, RenderIes, RenderIesScale, RenderLightLinks};
use fsh_scene::RenderLight;

/// The lighting fields of one snapshot light; all neutral for documents that use none of them.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct LampExtras {
    /// Exponent n of the `cos^n` spread (rect and disc).
    pub spread_exponent: f32,
    /// Edge softness 0..1 (rect and disc).
    pub edge_softness: f32,
    /// IES profile (point, sphere and spot).
    pub ies: Option<RenderIes>,
    /// Index of the light's link set.
    pub links: Option<u32>,
}

impl LampExtras {
    /// The fields of a snapshot light.
    pub fn of(l: &RenderLight) -> Self {
        Self { spread_exponent: l.spread_exponent, edge_softness: l.edge_softness, ies: l.ies, links: l.links }
    }

    /// True when spread or softness shape the radiance of an area lamp.
    pub fn shaped(&self) -> bool {
        self.spread_exponent != 0.0 || self.edge_softness != 0.0
    }

    /// `W(s, t) cos^n` of a rect lamp at `s, t` in -1..1 toward `cos_theta` from its emitting face.
    pub fn rect_factor(&self, s: f32, t: f32, cos_theta: f32) -> f32 {
        rect_profile(s, t, cos_theta, self.spread_exponent, self.edge_softness)
    }

    /// `W(r) cos^n` of a disc lamp at normalised radius `r`.
    pub fn disc_factor(&self, r: f32, cos_theta: f32) -> f32 {
        disc_profile(r, cos_theta, self.spread_exponent, self.edge_softness)
    }

    /// Multiplier on the selection importance of a rect (`rect`) or disc lamp, `F(n) M(e) / pi`: the flux of the shaped
    /// lamp over the flux of a Lambertian one with the same peak radiance; exactly 1 when unshaped.
    pub fn area_weight(&self, rect: bool) -> f32 {
        if !self.shaped() {
            return 1.0;
        }
        let m = if rect { edge_mean_rect(self.edge_softness) } else { edge_mean_disc(self.edge_softness) };
        spread_flux_factor(self.spread_exponent) * m / PI
    }
}

/// The factor `I = emission * D * scale` uses: 1 for Peak, `1 / flux_per_peak` for Flux, `peak_candela` for File.
pub fn ies_scale(scale: RenderIesScale, table: &IesTable) -> f32 {
    match scale {
        RenderIesScale::Peak => 1.0,
        RenderIesScale::Flux => 1.0 / table.flux_per_peak.max(1.0e-12),
        RenderIesScale::File => table.peak_candela,
    }
}

/// Mean of `D * scale` over the sphere, `scale * flux_per_peak / (4 pi)`: the IES lamp's selection importance over a
/// plain lamp's of the same emission.
pub fn ies_mean(ies: &RenderIes, table: &IesTable) -> f32 {
    ies_scale(ies.scale, table) * table.flux_per_peak / (4.0 * PI)
}

/// IES tables and link sets that lamps index into.
#[derive(Clone, Debug)]
pub struct LampTables {
    ies: Vec<Arc<IesTable>>,
    links: Vec<RenderLightLinks>,
    uniform: IesTable,
}

impl Default for LampTables {
    fn default() -> Self {
        Self::new(Vec::new(), Vec::new())
    }
}

impl LampTables {
    /// Tables in `RenderLighting::ies` order and link sets in `RenderLighting::links` order.
    pub fn new(ies: Vec<Arc<IesTable>>, links: Vec<RenderLightLinks>) -> Self {
        Self { ies, links, uniform: IesTable::uniform() }
    }

    /// The table of a profile, `IesTable::uniform()` when it was not supplied.
    pub fn table(&self, profile: u32) -> &IesTable {
        self.ies.get(profile as usize).map_or(&self.uniform, |t| t.as_ref())
    }

    /// `D * scale` of an IES lamp toward the unit world direction `w` leaving it.
    pub fn ies_factor(&self, ies: &RenderIes, w: Vec3) -> f32 {
        ies.factor(self.table(ies.profile), w)
    }

    /// True when a lamp with link set `links` lights snapshot instance `instance`.
    pub fn lights(&self, links: Option<u32>, instance: u32) -> bool {
        links.and_then(|i| self.links.get(i as usize)).is_none_or(|s| s.lights(instance as usize))
    }

    /// True when snapshot instance `instance` may block the shadow rays of a lamp with link set `links`.
    pub fn casts(&self, links: Option<u32>, instance: u32) -> bool {
        links.and_then(|i| self.links.get(i as usize)).is_none_or(|s| s.casts(instance as usize))
    }

    /// True when a lamp with link set `links` limits which instances cast its shadows.
    pub fn shadow_linked(&self, links: Option<u32>) -> bool {
        links.and_then(|i| self.links.get(i as usize)).is_some_and(|s| s.casts.is_some())
    }
}
