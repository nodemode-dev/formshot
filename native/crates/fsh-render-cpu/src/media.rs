use fsh_accel::{Hit, Intersector, Scene};
use fsh_core::math::{INV_PI, ONE_MINUS_EPSILON};
use fsh_core::sampling::cosine_hemisphere;
use fsh_core::{Frame, PixelSampler, Ray, Rgb, Vec2, Vec3};
use fsh_materials::medium::{subsurface_medium, transmission_medium, MediumCoefficients};
use fsh_materials::phase::sample_henyey_greenstein;
use fsh_materials::{Bsdf, BsdfSample, LobeFlags, Optics, Program, ShadingFrame, SurfaceInputs};
use fsh_scene::{RenderSnapshot, SurfaceParams};

use crate::geometry::M_TRANSMISSION;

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
    pub radius: f32,
    pub g: f32,
    pub driven: bool,
}

impl Subsurface {
    /// The walk at one shading point: unchanged unless the material's program drives a subsurface field, else the
    /// weight, colour and radius scale the point evaluated to (the coefficients from `at` in spectral mode).
    pub(crate) fn at_point(&self, i: &SurfaceInputs, at: impl FnOnce(Rgb, f32, Rgb, f32) -> MediumCoefficients) -> Self {
        if !self.driven {
            return *self;
        }
        Self { coefficients: at(i.subsurface_color, self.radius, i.subsurface_radius_scale, self.g), weight: i.subsurface_weight, ..*self }
    }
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
            radius: p.subsurface_radius,
            g: p.subsurface_scatter_anisotropy,
            driven: false,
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

    /// `self` for a material whose varying program changes its subsurface fields: the walk is kept (or started at
    /// weight 0 when only a map gives it weight) and read per shading point.
    pub(crate) fn driven_by(mut self, p: &SurfaceParams, program: &Program) -> Self {
        if program.is_constant() || p.geometry_thin_walled {
            return self;
        }
        let b = &program.base;
        let k = crate::geometry::surface_inputs(p, None);
        let folded = b.subsurface_weight != k.subsurface_weight
            || b.subsurface_color != k.subsurface_color
            || b.subsurface_radius_scale != k.subsurface_radius_scale;
        if !(program.drives_subsurface() || folded) {
            return self;
        }
        let s = self.subsurface.get_or_insert(Subsurface {
            coefficients: subsurface_medium(b.subsurface_color, p.subsurface_radius, b.subsurface_radius_scale, p.subsurface_scatter_anisotropy),
            weight: 0.0,
            radius: p.subsurface_radius,
            g: p.subsurface_scatter_anisotropy,
            driven: true,
        });
        s.driven = true;
        self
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
        .map_or(Medium::default(), |m| Medium::of(&m.params).driven_by(&m.params, &m.program))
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

/// Channel probabilities: half uniform, half proportional to the path throughput (all uniform when it carries
/// nothing usable). The uniform half keeps every channel's pdf at least a sixth of its own, which bounds the
/// weights of channels the throughput has left behind.
fn channel_probabilities(throughput: Rgb) -> [f32; 3] {
    let a = throughput.non_negative();
    let s = a.r + a.g + a.b;
    if s > 0.0 && s.is_finite() {
        let u = 1.0 / 6.0;
        [u + 0.5 * a.r / s, u + 0.5 * a.g / s, u + 0.5 * a.b / s]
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

/// A walk whose strongest channel carries less than this share of what it carried at its entry plays roulette.
const WALK_ROULETTE: f32 = 0.2;

fn max3(v: Rgb) -> f32 {
    v.r.max(v.g).max(v.b)
}

/// The channels of one subsurface walk. One channel, picked at the entry, draws every flight of the walk; `share` is
/// each channel's part of the mixture density of the whole path so far and `gain` the path's value over that mixture
/// (the balance heuristic over channels, taken over the walk instead of over each segment: Veach 1995, Wilkie et al.
/// 2014). A channel's gain never passes one over its pick probability, however long the walk, so walks whose channels
/// travel different distances do not break up into coloured speckles.
struct Flight {
    channel: usize,
    share: Rgb,
    gain: Rgb,
}

impl Flight {
    fn start(throughput: Rgb, u: f32) -> Self {
        let p = channel_probabilities(throughput);
        let channel = if u < p[0] {
            0
        } else if u < p[0] + p[1] {
            1
        } else {
            2
        };
        Self { channel, share: Rgb::new(p[0], p[1], p[2]), gain: Rgb::splat(1.0) }
    }

    fn distance(&self, st: Rgb, u: f32) -> f32 {
        let s = [st.r, st.g, st.b][self.channel];
        if s > 0.0 {
            -(1.0 - u).max(f32::MIN_POSITIVE).ln() / s
        } else {
            f32::INFINITY
        }
    }

    /// Carries the walk along `distance`, into a scattering event or through to the segment's end; false when no
    /// channel can have made it.
    fn advance(&mut self, c: &MediumCoefficients, distance: f32, scatters: bool) -> bool {
        let tr = transmittance(c, distance);
        let (value, density) = if scatters { (tr * c.sigma_s, tr * c.sigma_t()) } else { (tr, tr) };
        let part = self.share * density;
        let sum = part.r + part.g + part.b;
        if !(sum > 0.0 && sum.is_finite()) {
            return false;
        }
        self.share = part * (1.0 / sum);
        self.gain *= value * (1.0 / sum);
        true
    }
}

/// What scatters light at a surface point: the layered BSDF or a fibre's, the BSDF's subsurface variant, or the exit
/// of a walk.
#[derive(Clone, Copy, Debug)]
pub(crate) enum Closure {
    /// The material's BSDF, or the fibre's at a fibre hit, unchanged.
    Surface(fsh_materials::Scatter),
    /// The subsurface closure: the BSDF without its diffuse lobe, and an entry into the part carrying the energy the
    /// diffuse lobe of a white base would reflect, chosen with probability `p_in`.
    Subsurface { spec: Bsdf, entry: Rgb, p_in: f32, ng: Vec3, coefficients: MediumCoefficients },
    /// Light leaving a walk: a white Lambertian lobe about the outward normal `n` (the path's own direction ignored).
    Exit { bsdf: Bsdf, n: Vec3 },
}

fn build(inputs: &SurfaceInputs, optics: &Optics, frame: &ShadingFrame, eta: f32) -> Bsdf {
    if optics.has_film() {
        Bsdf::new_optics(inputs, optics, frame, eta)
    } else {
        Bsdf::new(inputs, frame, eta)
    }
}

impl Closure {
    /// The subsurface closure of a dielectric base at `wo` (base_metalness is not part of it).
    pub(crate) fn subsurface(inputs: &SurfaceInputs, optics: &Optics, frame: &ShadingFrame, eta: f32, wo: Vec3, sss: &Subsurface) -> Self {
        let dielectric = SurfaceInputs { base_metalness: 0.0, ..*inputs };
        let spec = build(&SurfaceInputs { base_weight: 0.0, ..dielectric }, optics, frame, eta);
        let white = build(&SurfaceInputs { base_weight: 1.0, base_color: Rgb::WHITE, ..dielectric }, optics, frame, eta);
        let a_spec = spec.albedo(wo);
        let entry = (white.albedo(wo) - a_spec).non_negative();
        let (le, ls) = (entry.luminance(), a_spec.luminance());
        let p_in = if le > 0.0 && (le + ls).is_finite() { le / (le + ls) } else { 0.0 };
        let ng = frame.geometric_normal.normalize_or(Vec3::Z);
        Self::Subsurface { spec, entry, p_in, ng: if ng.dot(wo) < 0.0 { -ng } else { ng }, coefficients: sss.coefficients }
    }

    /// The exit of a walk through a surface whose outward normal is `n`.
    pub(crate) fn exit(n: Vec3) -> Self {
        let inputs = SurfaceInputs {
            base_color: Rgb::WHITE,
            base_metalness: 0.0,
            base_diffuse_roughness: 0.0,
            specular_weight: 0.0,
            transmission_weight: 0.0,
            coat_weight: 0.0,
            fuzz_weight: 0.0,
            emission: Rgb::BLACK,
            opacity: 1.0,
            thin_walled: false,
            ..SurfaceInputs::default()
        };
        let frame = ShadingFrame { shading_normal: n, geometric_normal: n, tangent: Vec3::ZERO };
        Self::Exit { bsdf: Bsdf::new(&inputs, &frame, 1.0), n }
    }

    /// True when every lobe that light sampling could reach is a delta lobe.
    pub(crate) fn is_delta_only(&self) -> bool {
        match self {
            Self::Surface(b) => b.is_delta_only(),
            Self::Subsurface { spec, .. } => spec.is_delta_only(),
            Self::Exit { .. } => false,
        }
    }

    /// Emitted radiance toward `wo`.
    pub(crate) fn emission(&self, wo: Vec3) -> Rgb {
        match self {
            Self::Surface(b) => b.emission(wo),
            Self::Subsurface { spec, .. } => spec.emission(wo),
            Self::Exit { .. } => Rgb::BLACK,
        }
    }

    /// Directional albedo toward `wo`, for denoiser guides (the entry counts as white).
    pub(crate) fn albedo(&self, wo: Vec3) -> Rgb {
        match self {
            Self::Surface(b) => b.albedo(wo),
            Self::Subsurface { spec, entry, .. } => spec.albedo(wo) + *entry,
            Self::Exit { bsdf, n } => bsdf.albedo(*n),
        }
    }

    /// Value times cosine and pdf at `wi` over the lobes light sampling can reach.
    pub(crate) fn eval(&self, wo: Vec3, wi: Vec3) -> (Rgb, f32) {
        match self {
            Self::Surface(b) => b.eval(wo, wi),
            Self::Subsurface { spec, p_in, .. } => {
                let (f, pdf) = spec.eval(wo, wi);
                (f, pdf * (1.0 - p_in))
            }
            Self::Exit { bsdf, n } => bsdf.eval(*n, wi),
        }
    }

    /// Samples a direction; the subsurface closure enters the part with probability `p_in` (a cosine-distributed
    /// direction into it, flagged diffuse transmission) and otherwise samples the remaining lobes.
    pub(crate) fn sample(&self, wo: Vec3, u_lobe: f32, u: Vec2) -> Option<BsdfSample> {
        match self {
            Self::Surface(b) => b.sample(wo, u_lobe, u),
            Self::Subsurface { spec, entry, p_in, ng, .. } => {
                let p_in = *p_in;
                if u_lobe < p_in {
                    let local = cosine_hemisphere(u);
                    let wi = -Frame::from_normal(*ng).to_world(local).normalize_or(*ng);
                    let pdf = p_in * local.z * INV_PI;
                    if pdf.is_nan() || pdf <= 0.0 {
                        return None;
                    }
                    let weight = *entry * (1.0 / p_in);
                    return Some(BsdfSample { wi, value: weight * pdf, weight, pdf, flags: LobeFlags::DIFFUSE | LobeFlags::TRANSMISSION, eta: 1.0 });
                }
                let ur = ((u_lobe - p_in) / (1.0 - p_in)).clamp(0.0, ONE_MINUS_EPSILON);
                let mut s = spec.sample(wo, ur, u)?;
                s.weight *= 1.0 / (1.0 - p_in);
                s.pdf *= 1.0 - p_in;
                Some(s)
            }
            Self::Exit { bsdf, n } => bsdf.sample(*n, u_lobe, u),
        }
    }

    /// The walk's medium when `bs` is this closure's entry into the part.
    pub(crate) fn subsurface_entry(&self, bs: &BsdfSample) -> Option<MediumCoefficients> {
        match self {
            Self::Subsurface { coefficients, .. } if bs.flags == LobeFlags::DIFFUSE | LobeFlags::TRANSMISSION => Some(*coefficients),
            _ => None,
        }
    }
}

/// A random walk inside a subsurface medium from `ray` (whose closest hit is `first`): flights and
/// Henyey-Greenstein turns, updating the path throughput `t`, until the walk reaches a surface, which it returns
/// with the last segment. Absorption is carried as weight, and a walk that has lost most of it plays roulette. `None`
/// when the walk escapes, loses the roulette or takes more than `max_steps` scattering events (the path ends there:
/// what it carried is dropped).
#[allow(clippy::too_many_arguments)]
pub(crate) fn walk(
    scene: &Scene,
    ray: Ray,
    first: Option<Hit>,
    c: &MediumCoefficients,
    t: &mut Rgb,
    media: &mut PathMedia,
    sp: &PixelSampler,
    max_steps: u32,
    rays: &mut u64,
) -> Option<(Hit, Ray)> {
    let mut r = ray;
    let mut hit = first;
    let entry = *t;
    let whole = max3(entry);
    let st = c.sigma_t();
    let mut flight = Flight::start(entry, media.draw(sp));
    for _ in 0..=max_steps {
        let len = hit.map_or(f32::INFINITY, |h| h.t) * r.direction.length();
        let distance = flight.distance(st, media.draw(sp));
        let scatters = distance < len;
        if !flight.advance(c, distance.min(len), scatters) {
            return None;
        }
        *t = entry * flight.gain;
        if !t.is_finite() || t.is_black() {
            return None;
        }
        if !scatters {
            return hit.map(|h| (h, r));
        }
        let left = max3(*t) / whole;
        if left < WALK_ROULETTE {
            let keep = left / WALK_ROULETTE;
            if media.draw(sp) >= keep {
                return None;
            }
            flight.gain *= 1.0 / keep;
            *t = entry * flight.gain;
        }
        let d = r.direction.normalize();
        let ps = sample_henyey_greenstein(d, c.g, media.draw2(sp));
        r = Ray::new(r.origin + d * distance, ps.wi).at_time(r.time);
        *rays += 1;
        hit = scene.closest_hit(&r, M_TRANSMISSION);
    }
    None
}
