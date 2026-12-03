use fsh_core::{PixelSampler, Rgb, Vec2};
use fsh_materials::medium::{subsurface_medium, transmission_medium, MediumCoefficients};
use fsh_scene::{RenderSnapshot, SurfaceParams};

/// First sampler dimension of medium draws (distance, channel, closure choice, walk directions): far into the PCG
/// range, past the catcher's dimensions, so paths that never meet a medium draw exactly what they drew before.
pub(crate) const MEDIA_DIM_BASE: u32 = 1 << 20;
/// Most media one path can be inside at once; deeper entries are dropped.
pub(crate) const MAX_STACK: usize = 8;
/// Default cap on the scattering events of one subsurface walk.
pub(crate) const DEFAULT_WALK_STEPS: u32 = 256;
/// Index of refraction within which a transmissive boundary counts as index-matched (no refraction, no Fresnel).
const NULL_IOR: f32 = 1e-3;

/// Subsurface scattering of a part: its medium and the mix weight against the diffuse base.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub(crate) struct Subsurface {
    pub coefficients: MediumCoefficients,
    pub weight: f32,
}

/// What a part's material says about the space it encloses.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub(crate) struct Medium {
    /// Closed transmissive solid (transmission on, not thin-walled): light refracts into an interior.
    pub solid: bool,
    /// Nested-dielectric priority; 0 keeps the part out of nesting.
    pub priority: u32,
    /// Index of refraction of the interior.
    pub ior: f32,
    /// Absorbing or scattering interior (transmission depth above 0).
    pub interior: Option<MediumCoefficients>,
    /// Subsurface random walk (subsurface weight above 0, not thin-walled).
    pub subsurface: Option<Subsurface>,
    /// Fully transmissive, index-matched, uncoated boundary: shadow rays from inside a medium pass it.
    pub null_boundary: bool,
}

impl Medium {
    /// From a material's surface parameters.
    pub(crate) fn of(p: &SurfaceParams) -> Self {
        let solid = p.transmission_weight > 0.0 && !p.geometry_thin_walled;
        let interior = if solid {
            transmission_medium(p.transmission_color, p.transmission_depth, p.transmission_scatter, p.transmission_scatter_anisotropy)
        } else {
            None
        };
        let subsurface = (p.subsurface_weight > 0.0 && !p.geometry_thin_walled).then(|| Subsurface {
            coefficients: subsurface_medium(p.subsurface_color, p.subsurface_radius, p.subsurface_radius_scale, p.subsurface_scatter_anisotropy),
            weight: p.subsurface_weight.clamp(0.0, 1.0),
        });
        let null_boundary = solid
            && p.transmission_weight >= 1.0
            && (p.specular_ior - 1.0).abs() < NULL_IOR
            && p.coat_weight <= 0.0
            && p.geometry_opacity >= 1.0;
        Self {
            solid,
            priority: if solid { p.medium_priority } else { 0 },
            ior: if p.specular_ior.is_finite() { p.specular_ior.clamp(1.0, 4.0) } else { 1.0 },
            interior,
            subsurface,
            null_boundary,
        }
    }

    /// True when the part takes part in nesting.
    pub(crate) fn nests(&self) -> bool {
        self.solid && self.priority > 0
    }

    /// True when crossing the part's boundary changes what the path is inside.
    pub(crate) fn tracked(&self) -> bool {
        self.interior.is_some() || self.nests()
    }
}

/// The medium of snapshot instance `idx` (its material, or the default material).
pub(crate) fn instance_medium(snap: &RenderSnapshot, idx: usize) -> Medium {
    let Some(inst) = snap.instances.get(idx) else { return Medium::default() };
    snap.materials
        .get(inst.material.index())
        .or_else(|| snap.materials.get(snap.default_material.index()))
        .map_or(Medium::default(), |m| Medium::of(&m.params))
}

#[derive(Clone, Copy, Debug, Default, PartialEq)]
struct Entry {
    instance: u32,
    priority: u32,
    order: u32,
    ior: f32,
    coefficients: Option<MediumCoefficients>,
    walk: bool,
}

impl Entry {
    fn rank(&self) -> (bool, u32, u32) {
        (self.walk, self.priority, self.order)
    }
}

/// The media a path is inside, after Schmidt and Budge, Simple Nested Dielectrics in Ray Traced Images (2002):
/// the entry of highest priority (ties: the one entered last) owns the space; a subsurface walk is above all.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub(crate) struct MediumStack {
    items: [Entry; MAX_STACK],
    len: usize,
    next: u32,
}

impl MediumStack {
    /// True when the path is inside nothing.
    pub(crate) fn is_empty(&self) -> bool {
        self.len == 0
    }

    fn entries(&self) -> &[Entry] {
        &self.items[..self.len]
    }

    fn top_excluding(&self, instance: Option<u32>) -> Option<&Entry> {
        self.entries().iter().filter(|e| Some(e.instance) != instance).max_by_key(|e| e.rank())
    }

    fn push(&mut self, e: Entry) {
        if self.len == MAX_STACK {
            self.items.copy_within(1.., 0);
            self.len -= 1;
        }
        self.items[self.len] = Entry { order: self.next, ..e };
        self.next = self.next.wrapping_add(1);
        self.len += 1;
    }

    /// Removes the newest entry of `instance`; false when the path was not inside it.
    pub(crate) fn remove(&mut self, instance: u32) -> bool {
        let Some(k) = (0..self.len).rev().find(|&k| self.items[k].instance == instance) else { return false };
        self.items.copy_within(k + 1..self.len, k);
        self.len -= 1;
        true
    }

    /// Records crossing the boundary of `instance`: entering pushes it, leaving removes it.
    pub(crate) fn cross(&mut self, instance: u32, m: &Medium, entering: bool) {
        if entering {
            self.push(Entry { instance, priority: m.priority, order: 0, ior: m.ior, coefficients: m.interior, walk: false });
        } else {
            self.remove(instance);
        }
    }

    /// Starts a subsurface walk inside `instance`.
    pub(crate) fn enter_walk(&mut self, instance: u32, c: MediumCoefficients) {
        self.push(Entry { instance, priority: u32::MAX, order: 0, ior: 1.0, coefficients: Some(c), walk: true });
    }

    /// The walk the path is in, if the owning entry is one.
    pub(crate) fn walk(&self) -> Option<(u32, MediumCoefficients)> {
        self.top_excluding(None).filter(|e| e.walk).and_then(|e| e.coefficients.map(|c| (e.instance, c)))
    }

    /// Coefficients of the medium that owns the space the path is in (none for vacuum or air).
    pub(crate) fn current(&self) -> Option<MediumCoefficients> {
        self.top_excluding(None).and_then(|e| e.coefficients).filter(|c| !c.is_vacuum())
    }

    /// True when a surface of `instance` at `priority` lies inside a medium of higher priority, so it is not a real
    /// interface and the path passes it unchanged.
    pub(crate) fn is_false_hit(&self, instance: u32, priority: u32) -> bool {
        self.top_excluding(Some(instance)).is_some_and(|e| !e.walk && e.priority > priority)
    }

    /// Index of refraction on the far side of a nesting part's surface: the highest-priority nesting medium other
    /// than the part itself, or `None` (air).
    pub(crate) fn exterior_ior(&self, instance: u32) -> Option<f32> {
        self.entries()
            .iter()
            .filter(|e| e.instance != instance && e.priority > 0 && !e.walk)
            .max_by_key(|e| e.rank())
            .map(|e| e.ior)
    }
}

/// Per-path medium state: the stack, the medium draw counter and whether the next surface ends a subsurface walk.
#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct PathMedia {
    pub stack: MediumStack,
    draws: u32,
    pub exiting: bool,
    pub skips: u32,
    /// The last vertex with light sampling was a scattering event in a medium, whose shadow rays pass index-matched
    /// boundaries: a delta crossing of such a boundary keeps that vertex's MIS pdf.
    pub scattered: bool,
}

impl PathMedia {
    /// The next medium draw of this sample.
    pub(crate) fn draw(&mut self, sp: &PixelSampler) -> f32 {
        let d = MEDIA_DIM_BASE.wrapping_add(self.draws);
        self.draws = self.draws.wrapping_add(1);
        sp.get_1d(d)
    }

    /// The next two medium draws.
    pub(crate) fn draw2(&mut self, sp: &PixelSampler) -> Vec2 {
        let x = self.draw(sp);
        Vec2::new(x, self.draw(sp))
    }
}

/// Exact transmittance over `distance` in each channel.
pub(crate) fn transmittance(c: &MediumCoefficients, distance: f32) -> Rgb {
    c.sigma_t().map(|s| if s > 0.0 { (-s * distance).exp() } else { 1.0 })
}

/// What happened along one segment inside a medium.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) enum Segment {
    /// The segment reached its end; multiply the throughput by the weight.
    Pass(Rgb),
    /// The path scatters `distance` along the segment; multiply the throughput by the weight.
    Scatter { distance: f32, weight: Rgb },
}

/// Channel probabilities proportional to the path throughput (uniform when it carries nothing usable).
fn channel_probabilities(throughput: Rgb) -> [f32; 3] {
    let a = throughput.non_negative();
    let s = a.r + a.g + a.b;
    if s > 0.0 && s.is_finite() {
        [a.r / s, a.g / s, a.b / s]
    } else {
        [1.0 / 3.0; 3]
    }
}

/// Samples a free-flight distance along a segment of `length` in a homogeneous medium. A medium that only absorbs
/// is attenuated exactly and draws nothing. Otherwise one channel, picked in proportion to the throughput, draws an
/// exponential distance and the weight divides by the mixture pdf over the three channels (single-sample spectral
/// MIS, the balance heuristic over channels, as in Wilkie et al. 2014 and Miller, Georgiev and Jarosz 2019).
pub(crate) fn sample_segment(c: &MediumCoefficients, length: f32, throughput: Rgb, media: &mut PathMedia, sp: &PixelSampler) -> Segment {
    if !c.scatters() {
        return Segment::Pass(transmittance(c, length));
    }
    let st = c.sigma_t();
    let p = channel_probabilities(throughput);
    let u = media.draw(sp);
    let ud = media.draw(sp);
    let k = if u < p[0] {
        0
    } else if u < p[0] + p[1] {
        1
    } else {
        2
    };
    let distance = if st[k] > 0.0 { -(1.0 - ud).max(f32::MIN_POSITIVE).ln() / st[k] } else { f32::INFINITY };
    if distance < length {
        let tr = transmittance(c, distance);
        let pdf = p[0] * st.r * tr.r + p[1] * st.g * tr.g + p[2] * st.b * tr.b;
        if !(pdf > 0.0 && pdf.is_finite()) {
            return Segment::Pass(Rgb::BLACK);
        }
        Segment::Scatter { distance, weight: tr * c.sigma_s * (1.0 / pdf) }
    } else {
        let tr = transmittance(c, length);
        let pdf = p[0] * tr.r + p[1] * tr.g + p[2] * tr.b;
        Segment::Pass(if pdf > 0.0 && pdf.is_finite() { tr * (1.0 / pdf) } else { Rgb::BLACK })
    }
}
