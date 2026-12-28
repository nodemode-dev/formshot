use fsh_accel::{Hit, Intersector};
use fsh_core::sampler::{bounce_dim, BOUNCE_BSDF, BOUNCE_LIGHT, BOUNCE_LIGHT_SELECT, BOUNCE_LOBE, BOUNCE_ROULETTE, BOUNCE_SPARE, DIM_LENS, DIM_PIXEL, DIM_WAVELENGTH};
use fsh_core::sampling::{cosine_hemisphere, power_heuristic};
use fsh_core::{Frame, PixelSampler, Ray, Rgb, Vec2, Vec3};
use fsh_materials::{dispersion_channel, Bsdf, LobeFlags, ShadingFrame, SurfaceInputs, TextureSet};
use fsh_materials::phase::{henyey_greenstein, sample_henyey_greenstein};
use fsh_scene::lighting::RenderLighting;
use fsh_scene::BackgroundMode;

use crate::camera::{CameraModel, PixelFilter};
use crate::caustics::{CausticPath, Class, PhotonMap};
use crate::env::EnvMap;
use crate::film::{AO_DIM, NO_INSTANCE};
use crate::geometry::{Geometry, M_CAMERA, M_DIFFUSE, M_GLOSSY, M_SHADOW, M_TRANSMISSION};
use crate::lights::{LightChoice, LightSet};
use crate::media::{sample_segment, transmittance, walk, Closure, MediumStack, PathMedia, Segment, DEFAULT_WALK_STEPS};
use crate::spec::{catcher_dim, MAX_PASS_THROUGH, ROULETTE_MAX_Q};
use crate::spectral::{SpectralScene, Wavelengths};

#[derive(Clone, Copy, Debug)]
struct LightSample {
    wi: Vec3,
    radiance: Rgb,
    pdf: f32,
    delta: bool,
    target: Option<Vec3>,
    shadows: bool,
    lamp: Option<usize>,
}

/// Most surfaces a shadow-linked shadow ray passes through before it counts as blocked.
const MAX_LINK_LAYERS: u32 = 64;

/// Path tracing controls.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct IntegratorSettings {
    /// Most reflection bounces (diffuse and glossy).
    pub max_bounces: u32,
    /// Most transmission events; glass counts only against this limit.
    pub max_transmission_bounces: u32,
    /// Path vertex from which Russian roulette runs.
    pub roulette_start: u32,
    /// Ceiling on the summed RGB of one indirect contribution, raised by roulette scale-up; 0 turns it off.
    pub indirect_clamp: f32,
    /// Lowest specular and coat roughness after the first diffuse bounce; 0 turns it off.
    pub roughness_floor: f32,
    /// Pixel reconstruction filter.
    pub pixel_filter: PixelFilter,
    /// Sampler seed.
    pub seed: u32,
    /// Samples emissive triangles as lights (with MIS against BSDF sampling); off leaves them to BSDF sampling.
    pub emissive_lights: bool,
    /// Most scattering events of one subsurface random walk; a walk that needs more ends the path.
    pub max_subsurface_steps: u32,
}

impl Default for IntegratorSettings {
    fn default() -> Self {
        Self {
            max_bounces: 8,
            max_transmission_bounces: 12,
            roulette_start: 3,
            indirect_clamp: 10.0,
            roughness_floor: 0.3,
            pixel_filter: PixelFilter::default(),
            seed: 0,
            emissive_lights: true,
            max_subsurface_steps: DEFAULT_WALK_STEPS,
        }
    }
}

#[derive(Clone, Copy, Debug)]
pub(crate) struct GroundCtx {
    pub height: f32,
    pub reflection: f32,
    pub inputs: SurfaceInputs,
}

pub(crate) struct Ctx<'a> {
    pub geo: &'a Geometry,
    pub lights: &'a LightSet,
    pub env: &'a EnvMap,
    pub cam: &'a CameraModel,
    pub settings: &'a IntegratorSettings,
    pub ground: Option<GroundCtx>,
    pub background: BackgroundMode,
    pub background_colour: Rgb,
    pub textures: &'a TextureSet,
    pub lighting: &'a RenderLighting,
    pub film: Vec2,
    pub output: Vec2,
    pub spectral: Option<&'a SpectralScene>,
    pub caustics: Option<&'a PhotonMap>,
}

/// Smallest |cos| between the ray and the geometric normal used to stretch the footprint at grazing hits.
const CONE_MIN_COS: f32 = 0.05;

/// Spread added to the ray cone by a bounce: `2 alpha` with `alpha = r^2`, r = 1 for diffuse lobes, the specular
/// roughness for glossy ones, 0 for delta lobes.
fn cone_widening(flags: LobeFlags, inputs: &SurfaceInputs) -> f32 {
    if flags.is_specular() {
        0.0
    } else if flags.contains(LobeFlags::DIFFUSE) {
        2.0
    } else {
        let r = inputs.specular_roughness.clamp(0.0, 1.0);
        2.0 * r * r
    }
}

/// Height above the geometric horizon a bent normal's mirror direction is lifted to.
const NORMAL_CLAMP_LIFT: f32 = 0.01;

/// A shading normal that a material program bent (normal or bump map), adjusted so the mirror direction of `wo` stays
/// above the geometric surface: when it would point below, it is lifted to just above the horizon and the normal
/// becomes the half vector of `wo` and that direction (normal clamping as in Keller et al., The Iray Light Transport
/// Simulation and Rendering System, 2017). Without it strongly tilted maps go black where reflections are rejected.
fn clamp_bent_normal(ns: Vec3, ng: Vec3, wo: Vec3) -> Vec3 {
    let ngf = if ng.dot(wo) < 0.0 { -ng } else { ng };
    let r = ns * (2.0 * wo.dot(ns)) - wo;
    let d = r.dot(ngf);
    if d >= NORMAL_CLAMP_LIFT {
        return ns;
    }
    let h = (wo + (r + ngf * (NORMAL_CLAMP_LIFT - d)).normalize()).normalize();
    if h.is_finite() {
        h
    } else {
        ns
    }
}

#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct SampleOut {
    pub radiance: Rgb,
    pub alpha: f32,
    pub albedo: Rgb,
    pub normal: Vec3,
    pub depth: f32,
    pub hit: bool,
}

const LP_DIFFUSE: u8 = 1;
const LP_SPECULAR: u8 = 2;
const LP_TRANSMISSION: u8 = 3;
const LP_CATCHER: u8 = 4;
const LP_EMISSION: usize = 5;
const LP_ENVIRONMENT: usize = 6;
const LP_CATCHER_SHADOW: usize = 7;

/// Pass values of one sample: light split by path class, and what the first scattering vertex saw.
#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct PassSample {
    pub light: [Rgb; 9],
    pub ao: f32,
    pub shadow: f32,
    pub depth: f32,
    pub roughness: f32,
    pub position: Vec3,
    pub instance: u32,
    pub verts: [u32; 3],
    pub bary: [f32; 2],
    pub ao_distance: f32,
    cls: u8,
    scat: u32,
    pending: Rgb,
}

impl PassSample {
    pub(crate) fn new(ao_distance: f32) -> Self {
        Self { ao: 1.0, ao_distance, ..Self::default() }
    }

    fn put(&mut self, pre: usize, extra: u32, c: Rgb) {
        let s = self.scat + extra;
        if s == 0 {
            self.light[pre] += c;
            return;
        }
        let direct = s == 1;
        match self.cls {
            LP_DIFFUSE => self.light[if direct { 0 } else { 1 }] += c,
            LP_SPECULAR => self.light[if direct { 2 } else { 3 }] += c,
            LP_TRANSMISSION => self.light[4] += c,
            LP_CATCHER => self.light[8] += c,
            _ => self.pending += c,
        }
    }

    fn scatter(&mut self, flags: Option<LobeFlags>) {
        if self.cls == 0 {
            self.cls = match flags {
                Some(f) if f.contains(LobeFlags::DIFFUSE) => LP_DIFFUSE,
                Some(f) if f.contains(LobeFlags::TRANSMISSION) => LP_TRANSMISSION,
                Some(_) => LP_SPECULAR,
                None => LP_DIFFUSE,
            };
            let p = std::mem::take(&mut self.pending);
            self.put(0, 1, p);
        }
        self.scat += 1;
    }

    fn scatter_catcher(&mut self) {
        if self.cls == 0 {
            self.cls = LP_CATCHER;
        }
        self.scat += 1;
    }
}


impl Ctx<'_> {
    /// What the camera chain sees leaving the scene. `from_camera` is vertex 0 (the transparent rule, as before);
    /// `primary` is the camera ray itself, also after opacity pass-throughs (backplate, background image and the
    /// camera rule of pins).
    fn background(&self, o: Vec3, d: Vec3, from_camera: bool, primary: bool, film: Vec2) -> (Rgb, bool) {
        if primary && self.background != BackgroundMode::Transparent {
            if let Some(c) = self.backplate(film) {
                return (c, true);
            }
        }
        let c = match self.background {
            BackgroundMode::Environment => self.seen_environment(o, d, primary),
            BackgroundMode::Colour => self.background_colour,
            BackgroundMode::Transparent if from_camera => Rgb::BLACK,
            BackgroundMode::Transparent => self.seen_environment(o, d, false),
        };
        (c, false)
    }

    fn add(&self, l: &mut Rgb, c: Rgb, direct: bool, rr_scale: f32) -> Rgb {
        if !c.is_finite() {
            return Rgb::BLACK;
        }
        let mut c = c.non_negative();
        if !direct && self.settings.indirect_clamp > 0.0 {
            let ceiling = self.settings.indirect_clamp * rr_scale;
            let s = c.r + c.g + c.b;
            if s > ceiling {
                c *= ceiling / s;
            }
        }
        *l += c;
        c
    }

    fn ambient_occlusion(&self, sp: &PixelSampler, p: Vec3, n: Vec3, distance: f32, rays: &mut u64) -> f32 {
        if distance <= 0.0 {
            return 1.0;
        }
        let d =Frame::from_normal(n).to_world(cosine_hemisphere(sp.get_2d(AO_DIM)));
        let mut r = Ray::spawn(p, n, d).at_time(self.path_time(sp));
        r.tmax = distance;
        *rays += 1;
        if self.geo.scene.occluded(&r, M_SHADOW) {
            0.0
        } else {
            1.0
        }
    }

    fn sample_light(&self, choice: LightChoice, p: Vec3, u: Vec2) -> Option<LightSample> {
        match choice {
            LightChoice::Env => self.sample_env(p, u).map(|es| LightSample {
                wi: es.wi,
                radiance: es.radiance,
                pdf: es.pdf,
                delta: false,
                target: None,
                shadows: true,
                lamp: None,
            }),
            LightChoice::Lamp(i) => {
                let lamp = &self.lights.lamps[i];
                self.lights.sample_lamp(i, p, u).map(|ls| LightSample {
                    wi: ls.wi,
                    radiance: ls.radiance,
                    pdf: ls.pdf,
                    delta: ls.delta,
                    target: ls.target,
                    shadows: lamp.shadows,
                    lamp: Some(i),
                })
            }
            LightChoice::Emissive(k) => self.lights.emissive.sample(self.geo, self.textures, k, 1.0, p, u).map(|es| LightSample {
                wi: es.wi,
                radiance: es.radiance,
                pdf: es.pdf,
                delta: false,
                target: Some(es.target),
                shadows: true,
                lamp: None,
            }),
        }
    }

    /// Shadow test toward a light sample: any shadow-casting geometry blocks it, except for a lamp with a shadow link
    /// set, whose rays pass every instance outside its cast mask.
    fn blocked(&self, ray: &Ray, lamp: Option<usize>, rays: &mut u64) -> bool {
        let Some(i) = lamp.filter(|&i| self.lights.shadow_linked(i)) else {
            return self.geo.scene.occluded(ray, M_SHADOW);
        };
        let mut r = *ray;
        for _ in 0..MAX_LINK_LAYERS {
            let Some(h) = self.geo.scene.closest_hit(&r, M_SHADOW) else { return false };
            if self.lights.casts(i, h.instance_id) {
                return true;
            }
            *rays += 1;
            r.tmin = h.t;
        }
        true
    }

    fn catcher_ratio(&self, sp: &PixelSampler, vertex: u32, p: Vec3, rays: &mut u64) -> f32 {
        let up = Vec3::Y;
        let time = self.path_time(sp);
        let mut lit = 0.0f32;
        let mut total = 0.0f32;
        if let Some(es) = self.sample_env(p, sp.get_2d(bounce_dim(vertex, BOUNCE_LIGHT))) {
            let cos = es.wi.y;
            if cos > 0.0 && es.pdf > 0.0 {
                let c = es.radiance.luminance() * cos / es.pdf;
                if c.is_finite() && c > 0.0 {
                    total += c;
                    *rays += 1;
                    if !self.geo.scene.occluded(&Ray::spawn(p, up, es.wi).at_time(time), M_SHADOW) {
                        lit += c;
                    }
                }
            }
        }
        if let Some((choice, pl)) = self.lights.pick_lamp(sp.get_1d(catcher_dim(vertex, 0))) {
            if let Some(ls) = self.sample_light(choice, p, sp.get_2d(catcher_dim(vertex, 1))) {
                let cos = ls.wi.y;
                if cos > 0.0 && ls.pdf > 0.0 {
                    let c = ls.radiance.luminance() * cos / (ls.pdf * pl);
                    if c.is_finite() && c > 0.0 {
                        total += c;
                        let visible = if ls.shadows {
                            *rays += 1;
                            let r = match ls.target {
                                Some(q) => Ray::spawn_to(p, up, q),
                                None => Ray::spawn(p, up, ls.wi),
                            }
                            .at_time(time);
                            !self.blocked(&r, ls.lamp, rays)
                        } else {
                            true
                        };
                        if visible {
                            lit += c;
                        }
                    }
                }
            }
        }
        if total > 0.0 {
            (lit / total).clamp(0.0, 1.0)
        } else {
            1.0
        }
    }

    /// Instance index hit first by the pinhole ray through the pixel centre, or `NO_INSTANCE` (nothing, or the catcher nearer).
    pub(crate) fn centre_instance(&self, x: u32, y: u32, rays: &mut u64) -> u32 {
        let Some(ray) = self.cam.ray_at(x as f32 + 0.5, y as f32 + 0.5, Vec2::new(0.5, 0.5), 0.5) else { return NO_INSTANCE };
        *rays += 1;
        let Some(h) = self.geo.scene.closest_hit(&ray, M_CAMERA) else { return NO_INSTANCE };
        if let Some(g) = &self.ground {
            if ray.direction.y < 0.0 && ray.origin.y > g.height {
                let tg = (g.height - ray.origin.y) / ray.direction.y;
                if tg > ray.tmin && tg < h.t {
                    return NO_INSTANCE;
                }
            }
        }
        h.instance_id
    }

    pub(crate) fn sample(&self, x: u32, y: u32, pixel: u32, sample: u32, rays: &mut u64, mut aux: Option<&mut PassSample>) -> SampleOut {
        let s = self.settings;
        let sp = PixelSampler::new(pixel, sample, s.seed);
        let j = s.pixel_filter.offset(sp.get_2d(DIM_PIXEL));
        let time = self.path_time(&sp);
        let Some(mut ray) = self.cam.ray_at(x as f32 + 0.5 + j.x, y as f32 + 0.5 + j.y, sp.get_2d(DIM_LENS), time) else {
            return SampleOut::default();
        };
        let film_pos = Vec2::new((x as f32 + 0.5 + j.x) / self.film.x, (y as f32 + 0.5 + j.y) / self.film.y);
        let mut out = SampleOut::default();
        let mut l = Rgb::BLACK;
        let mut t = Rgb::WHITE;
        let mut mask = M_CAMERA;
        let mut vertex = 0u32;
        let mut bounces = 0u32;
        let mut trans = 0u32;
        let mut camera_chain = true;
        let mut primary = true;
        let mut direct = true;
        let mut arrive_direct = true;
        let mut prev_delta = true;
        let mut prev_pdf = 0.0f32;
        let mut rr_scale = 1.0f32;
        let mut eta_scale = 1.0f32;
        let mut regularize = false;
        let mut first = true;
        let mut passes = 0u32;
        let mut passed = 0.0f32;
        let mut pending: Option<Option<Hit>> = None;
        let (mut cone_width, mut cone_spread) = self.cam.pixel_cone();
        let mut hero = false;
        let mut origin: Option<u32> = None;
        let mut media = PathMedia::default();
        let mut cpath = CausticPath::default();
        let wl = self.wavelengths(&sp);

        loop {
            let hit = match pending.take() {
                Some(h) => h,
                None => {
                    *rays += 1;
                    self.geo.scene.closest_hit(&ray, mask)
                }
            };
            if media.exiting {
                media.exiting = false;
                if let Some((w, _)) = media.stack.walk() {
                    media.stack.remove(w);
                }
            }
            let hit = match media.stack.walk() {
                Some((_, c)) => match walk(&self.geo.scene, ray, hit, &c, &mut t, &mut media, &sp, s.max_subsurface_steps, rays) {
                    Some((h, r)) => {
                        ray = r;
                        media.exiting = true;
                        Some(h)
                    }
                    None => break,
                },
                None => hit,
            };
            let hit = match media.stack.current().filter(|_| !media.exiting) {
                Some(c) => {
                    let len = hit.map_or(f32::INFINITY, |h| h.t) * ray.direction.length();
                    match sample_segment(&c, len, t, &mut media, &sp) {
                        Segment::Pass(w) => {
                            t *= w;
                            if !t.is_finite() || t.is_black() {
                                break;
                            }
                            hit
                        }
                        Segment::Scatter { distance, weight } => {
                            t *= weight;
                            if !t.is_finite() || t.is_black() || bounces >= s.max_bounces {
                                break;
                            }
                            let d = ray.direction.normalize();
                            let p = ray.origin + d * distance;
                            let lit = self.medium_light(&sp, wl.as_ref(), &media.stack, p, d, c.g, vertex, ray.time, rays);
                            if !lit.is_black() {
                                let added = self.add(&mut l, t * lit, direct, rr_scale);
                                if let Some(a) = aux.as_deref_mut() {
                                    a.put(0, 1, added);
                                }
                            }
                            if let Some(a) = aux.as_deref_mut() {
                                a.scatter(Some(LobeFlags::DIFFUSE));
                            }
                            let ps = sample_henyey_greenstein(d, c.g, sp.get_2d(bounce_dim(vertex, BOUNCE_BSDF)));
                            bounces += 1;
                            arrive_direct = direct;
                            direct = false;
                            camera_chain = false;
                            primary = false;
                            prev_delta = false;
                            prev_pdf = ps.pdf;
                            media.scattered = true;
                            regularize = true;
                            cpath.reset();
                            origin = None;
                            mask = M_DIFFUSE;
                            cone_width += cone_spread * distance;
                            cone_spread += 2.0;
                            if bounces + trans >= s.roulette_start {
                                let q = (t.max_element() * eta_scale).min(ROULETTE_MAX_Q);
                                if q.is_nan() || q <= 0.0 || sp.get_1d(bounce_dim(vertex, BOUNCE_ROULETTE)) >= q {
                                    break;
                                }
                                t /= q;
                                rr_scale /= q;
                            }
                            ray = Ray::new(p, ps.wi).at_time(ray.time);
                            vertex += 1;
                            continue;
                        }
                    }
                }
                None => hit,
            };
            let t_geo = hit.map_or(f32::INFINITY, |h| h.t);
            let mut t_ground = f32::INFINITY;
            if camera_chain {
                if let Some(g) = &self.ground {
                    if ray.direction.y < 0.0 && ray.origin.y > g.height {
                        let tg = (g.height - ray.origin.y) / ray.direction.y;
                        if tg > ray.tmin && tg < t_geo {
                            t_ground = tg;
                        }
                    }
                }
            }
            let t_near = t_geo.min(t_ground);

            for (i, lamp) in self.lights.lamps.iter().enumerate() {
                let visible = if primary {
                    lamp.camera
                } else if camera_chain {
                    lamp.specular
                } else {
                    lamp.lights_surfaces
                };
                if !visible || origin.is_some_and(|o| !self.lights.lights_instance(i, o)) || cpath.drops_lamp(self.lights, i) {
                    continue;
                }
                if let Some((_, le, pdf_solid)) = self.lights.intersect_lamp(i, &ray, t_near) {
                    let le = self.spectral_lamp(wl.as_ref(), i, le);
                    let w = if prev_delta { 1.0 } else { power_heuristic(1.0, prev_pdf, 1.0, self.lights.lamp_prob(i) * pdf_solid) };
                    let c = self.add(&mut l, t * le * w, arrive_direct, rr_scale);
                    if let Some(a) = aux.as_deref_mut() {
                        a.put(LP_EMISSION, 0, c);
                    }
                }
            }

            if t_ground.is_finite() {
                let Some(g) = self.ground else { break };
                let p = ray.origin + ray.direction * t_ground;
                let p = Vec3::new(p.x, g.height, p.z);
                let d = ray.direction.normalize();
                let (b, _) = self.background(ray.origin, d, primary, primary, film_pos);
                let b = Self::spectral_emitted(wl.as_ref(), b);
                let f = self.catcher_ratio(&sp, vertex, p, rays);
                if first {
                    out.albedo = Rgb::WHITE;
                    out.normal = Vec3::Y;
                    out.depth = passed + t_ground * ray.direction.length();
                    out.hit = true;
                    if let Some(a) = aux.as_deref_mut() {
                        a.depth = out.depth;
                        a.position = p;
                        a.roughness = g.inputs.specular_roughness;
                        a.shadow = 1.0 - f;
                        a.ao = self.ambient_occlusion(&sp, p, Vec3::Y, a.ao_distance, rays);
                    }
                }
                if g.reflection > 0.0 {
                    let frame = ShadingFrame { shading_normal: Vec3::Y, geometric_normal: Vec3::Y, tangent: Vec3::ZERO };
                    let bsdf = Bsdf::new(&g.inputs, &frame, 1.5);
                    let bs = bsdf.sample(-d, sp.get_1d(bounce_dim(vertex, BOUNCE_LOBE)), sp.get_2d(bounce_dim(vertex, BOUNCE_BSDF)));
                    if let Some(bs) = bs {
                        let r2 = Ray::spawn(p, Vec3::Y, bs.wi).at_time(time);
                        *rays += 1;
                        let h2 = self.geo.scene.closest_hit(&r2, M_GLOSSY);
                        if h2.is_some() {
                            let c = self.add(&mut l, t * b * (f * (1.0 - g.reflection)), true, rr_scale);
                            if let Some(a) = aux.as_deref_mut() {
                                a.put(LP_CATCHER_SHADOW, 0, c);
                                a.scatter_catcher();
                            }
                            if first {
                                out.alpha = 1.0 - f * (1.0 - g.reflection);
                                first = false;
                            }
                            t = t * bs.weight * g.reflection;
                            cone_width += cone_spread * t_ground * ray.direction.length();
                            cone_spread += cone_widening(bs.flags, &g.inputs);
                            ray = r2;
                            pending = Some(h2);
                            origin = None;
                            camera_chain = false;
                            primary = false;
                            prev_delta = true;
                            arrive_direct = true;
                            direct = true;
                            mask = M_GLOSSY;
                            bounces += 1;
                            vertex += 1;
                            continue;
                        }
                    }
                }
                let c = self.add(&mut l, t * b * f, true, rr_scale);
                if let Some(a) = aux.as_deref_mut() {
                    a.put(LP_CATCHER_SHADOW, 0, c);
                }
                if first {
                    out.alpha = 1.0 - f;
                }
                break;
            }

            let Some(h) = hit else {
                if camera_chain {
                    let (b, plate) = self.background(ray.origin, ray.direction.normalize(), primary, primary, film_pos);
                    if plate && first {
                        out.alpha = 1.0;
                    }
                    let b = Self::spectral_emitted(wl.as_ref(), b);
                    let c = self.add(&mut l, t * b, true, rr_scale);
                    if let Some(a) = aux.as_deref_mut() {
                        a.put(LP_ENVIRONMENT, 0, c);
                    }
                } else if (!self.env.is_black() || self.env_extras()) && !cpath.drops_env(self.lights) {
                    let d = ray.direction.normalize();
                    let le = if self.env_extras() { self.env_radiance(ray.origin, d) } else { self.env.eval(d) };
                    let le = Self::spectral_emitted(wl.as_ref(), le);
                    let w = if prev_delta {
                        1.0
                    } else {
                        power_heuristic(1.0, prev_pdf, 1.0, self.lights.env_prob() * self.env.pdf(d))
                    };
                    let c = self.add(&mut l, t * le * w, arrive_direct, rr_scale);
                    if let Some(a) = aux.as_deref_mut() {
                        a.put(LP_ENVIRONMENT, 0, c);
                    }
                }
                break;
            };

            let Some(surf) = self.geo.surface(&h, ray.time) else { break };
            let (h, fibre) = self.geo.scene.fibre_root(h);
            let Some(inst) = self.geo.instances.get(h.instance_id as usize) else { break };
            let inst = self.geo.cap_instance(&h).unwrap_or(inst);
            let dir = ray.direction.normalize();
            let wo = -dir;
            let dist = h.t * ray.direction.length();
            if !media.exiting && inst.medium.nests() && media.stack.is_false_hit(h.instance_id, inst.medium.priority) {
                media.stack.cross(h.instance_id, &self.path_medium(wl.as_ref(), h.instance_id, &inst.medium), dir.dot(surf.ng) < 0.0);
                media.skips += 1;
                if media.skips > MAX_PASS_THROUGH {
                    break;
                }
                if first {
                    passed += dist;
                }
                ray = Ray::spawn(surf.p, surf.ng, dir).at_time(ray.time);
                vertex += 1;
                continue;
            }
            let shaded =inst.program.as_ref().and_then(|_| {
                let cos = surf.ng.dot(dir).abs().max(CONE_MIN_COS);
                let footprint = (cone_width + cone_spread * dist).abs() / cos;
                self.geo.shade_at(h.instance_id, h.prim, h.u, h.v, surf.p, surf.ng, surf.ns, footprint, self.textures, Some(ray.time))
            });
            let (mut inputs, eta, ns) = match shaded {
                Some(sh) if sh.ns != surf.ns => (sh.inputs, sh.eta, clamp_bent_normal(sh.ns, surf.ng, wo)),
                Some(sh) => (sh.inputs, sh.eta, sh.ns),
                None => (inst.inputs, inst.eta, surf.ns),
            };
            let ns = self.round_edges(&sp, vertex, &h, &surf, ns, ray.time, rays).map_or(ns, |n| clamp_bent_normal(n, surf.ng, wo));
            cone_width += cone_spread * dist;
            let caustic = self.caustics.map(|m| (m, Class::of(&inputs, inst, fibre.is_some(), media.exiting)));
            if regularize && s.roughness_floor > 0.0 {
                inputs.specular_roughness = inputs.specular_roughness.max(s.roughness_floor);
                inputs.coat_roughness = inputs.coat_roughness.max(s.roughness_floor);
            }
            if first {
                out.alpha = 1.0;
                out.hit = true;
                out.depth = passed + dist;
                out.normal = if ns.dot(wo) < 0.0 { -ns } else { ns };
            }
            if inputs.opacity < 1.0 {
                let u = sp.get_1d(bounce_dim(vertex, BOUNCE_SPARE));
                if u >= inputs.opacity {
                    passes += 1;
                    if passes > MAX_PASS_THROUGH {
                        break;
                    }
                    if first {
                        out.alpha = 0.0;
                        out.hit = false;
                        passed += dist;
                    }
                    ray = Ray::spawn(surf.p, surf.ng, dir).at_time(time);
                    vertex += 1;
                    continue;
                }
            }
            let frame = ShadingFrame { shading_normal: ns, geometric_normal: surf.ng, tangent: Vec3::ZERO };
            let mut eta = eta;
            let mut channel = None;
            let rgb_inputs = wl.map(|_| inputs);
            if let Some(w) = &wl {
                let solved = if self.geo.cap_instance(&h).is_some() { u32::MAX } else { h.instance_id };
                self.spectral_inputs(w, solved, &mut inputs);
            }
            if inst.optics.is_dispersive() && inputs.transmission_weight > 0.0 && !inputs.thin_walled {
                if let Some(w) = &wl {
                    inputs.specular_ior = inst.optics.wavelength_ior(inputs.specular_ior, w.lambda[0]).clamp(1.0, 4.0);
                    eta = inputs.specular_ior;
                    channel = Some(0);
                } else {
                    let c = dispersion_channel(sp.get_1d(DIM_WAVELENGTH));
                    inputs.specular_ior = inst.optics.channel_ior(inputs.specular_ior, c).clamp(1.0, 4.0);
                    eta = inputs.specular_ior;
                    channel = Some(c);
                }
            }
            if inst.medium.interior.is_some() {
                inputs.transmission_color = Rgb::WHITE;
            }
            if let Some(n) = inst.medium.nests().then(|| media.stack.exterior_ior(h.instance_id)).flatten() {
                eta /= n;
            }
            let bsdf = if inst.optics.has_film() {
                Bsdf::new_optics(&inputs, &inst.optics, &frame, eta)
            } else {
                Bsdf::new(&inputs, &frame, eta)
            };
            let bsdf = if media.exiting {
                media.exiting = false;
                if let Some((w, _)) = media.stack.walk() {
                    media.stack.remove(w);
                }
                Closure::exit(if dir.dot(surf.ng) > 0.0 { surf.ng } else { -surf.ng })
            } else if let Some(f) = fibre {
                Closure::Surface(fsh_materials::Scatter::Fibre(f.bsdf(&inputs)))
            } else {
                let walk = self.path_medium(wl.as_ref(), h.instance_id, &inst.medium).subsurface.map(|s| {
                    s.at_point(&inputs, |c, r, k, g| match &wl {
                        Some(w) => crate::spectral::walk_at(w, c, r, k, g),
                        None => fsh_materials::medium::subsurface_medium(c, r, k, g),
                    })
                });
                match walk.filter(|_| !inputs.thin_walled) {
                    Some(sss) if media.draw(&sp) < sss.weight => Closure::subsurface(&inputs, &inst.optics, &frame, eta, wo, &sss),
                    _ => Closure::Surface(fsh_materials::Scatter::Surface(bsdf)),
                }
            };
            let at_first = first;
            if first {
                out.albedo = match rgb_inputs {
                    Some(mut ri) => {
                        ri.specular_ior = inputs.specular_ior;
                        let b = if inst.optics.has_film() { Bsdf::new_optics(&ri, &inst.optics, &frame, eta) } else { Bsdf::new(&ri, &frame, eta) };
                        b.albedo(wo)
                    }
                    None => bsdf.albedo(wo),
                };
                first = false;
                if let Some(a) = aux.as_deref_mut() {
                    a.depth = passed + dist;
                    a.position = surf.p;
                    a.roughness = inputs.specular_roughness;
                    a.instance = h.instance_id + 1;
                    if let Some(m) = self.geo.meshes.get(inst.mesh) {
                        let b = h.prim as usize * 3;
                        if let Some(ix) = m.mesh.indices.get(b..b + 3) {
                            a.verts = [ix[0], ix[1], ix[2]];
                        }
                    }
                    a.bary = [h.u, h.v];
                    let n = if surf.ng.dot(wo) < 0.0 { -surf.ng } else { surf.ng };
                    a.ao = self.ambient_occlusion(&sp, surf.p, n, a.ao_distance, rays);
                }
            }
            let e = bsdf.emission(wo);
            if !e.is_black() && !cpath.drops_emissive(self.lights, h.instance_id, h.prim) {
                let w = match self.lights.emissive.index_of(h.instance_id, h.prim) {
                    Some(k) if !prev_delta => {
                        let dist = (surf.p - ray.origin).length();
                        power_heuristic(1.0, prev_pdf, 1.0, self.lights.emissive.pdf(k, self.lights.emissive_prob(), dist, dir))
                    }
                    _ => 1.0,
                };
                let c = self.add(&mut l, t * e * w, arrive_direct, rr_scale);
                if let Some(a) = aux.as_deref_mut() {
                    a.put(LP_EMISSION, 0, c);
                }
            }
            if bounces >= s.max_bounces {
                break;
            }

            if let Some((map, class)) = caustic {
                let rgb = rgb_inputs.map(|ri| SurfaceInputs { specular_ior: inputs.specular_ior, ..ri });
                let g = self.caustic_vertex(map, &mut cpath, class, surf.p, surf.ng, wo, &bsdf, rgb, inst, &frame, eta, wl.as_ref());
                if !g.is_black() {
                    let c = self.add(&mut l, t * g, direct, rr_scale);
                    if let Some(a) = aux.as_deref_mut() {
                        a.put(0, 1, c);
                    }
                }
            }

            if !bsdf.is_delta_only() && !cpath.drops() {
                let picked = self.lights.pick(sp.get_1d(bounce_dim(vertex, BOUNCE_LIGHT_SELECT)));
                let linked = |c: &(LightChoice, f32)| match c.0 {
                    LightChoice::Lamp(i) => self.lights.lights_instance(i, h.instance_id),
                    _ => true,
                };
                if let Some((choice, psel)) = picked.filter(linked) {
                    let u = sp.get_2d(bounce_dim(vertex, BOUNCE_LIGHT));
                    let sampled = self.sample_light(choice, surf.p, u).map(|ls| (ls.wi, ls.radiance, ls.pdf * psel, ls.delta, ls.target, ls.shadows, ls.lamp));
                    if let Some((wi, li, pdf_l, delta, target, shadows, lamp)) = sampled {
                        if pdf_l > 0.0 && !li.is_black() {
                            let li = self.spectral_light(wl.as_ref(), choice, li);
                            let (mut f, pdf_b) = bsdf.eval(wo, wi);
                            if let Some(c) = channel.filter(|_| !hero && wi.dot(surf.ng) * wo.dot(surf.ng) < 0.0) {
                                let mut one = Rgb::BLACK;
                                one[c] = 3.0;
                                f *= one;
                            }
                            if !f.is_black() {
                                let visible = if shadows {
                                    *rays += 1;
                                    let r = match target {
                                        Some(q) => Ray::spawn_to(surf.p, surf.ng, q),
                                        None => Ray::spawn(surf.p, surf.ng, wi),
                                    }
                                    .at_time(time);
                                    !self.blocked(&r, lamp, rays)
                                } else {
                                    true
                                };
                                if let Some(a) = aux.as_deref_mut().filter(|_| at_first) {
                                    a.shadow = if visible { 0.0 } else { 1.0 };
                                }
                                if visible {
                                    let w = if delta { 1.0 } else { power_heuristic(1.0, pdf_l, 1.0, pdf_b) };
                                    let c = self.add(&mut l, t * f * li * (w / pdf_l), direct, rr_scale);
                                    if let Some(a) = aux.as_deref_mut() {
                                        a.put(0, 1, c);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            let sampled = bsdf.sample(wo, sp.get_1d(bounce_dim(vertex, BOUNCE_LOBE)), sp.get_2d(bounce_dim(vertex, BOUNCE_BSDF)));
            if let Some(a) = aux.as_deref_mut() {
                a.scatter(sampled.map(|b| b.flags));
            }
            let Some(bs) = sampled else {
                break;
            };
            let is_trans = bs.flags.contains(LobeFlags::TRANSMISSION);
            let spec = bs.flags.is_specular();
            cpath.scattered(spec, bsdf.subsurface_entry(&bs).is_some());
            if let Some(c) = bsdf.subsurface_entry(&bs) {
                media.stack.enter_walk(h.instance_id, c);
            } else if is_trans && inst.medium.tracked() {
                media.stack.cross(h.instance_id, &self.path_medium(wl.as_ref(), h.instance_id, &inst.medium), wo.dot(surf.ng) > 0.0);
            }
            let keep_mis = (media.scattered && is_trans && spec && inst.medium.null_boundary).then_some((prev_delta, prev_pdf));
            media.scattered = keep_mis.is_some();
            if is_trans {
                trans += 1;
                if trans > s.max_transmission_bounces {
                    break;
                }
                if bs.eta.is_finite() && bs.eta > 0.0 {
                    eta_scale *= bs.eta * bs.eta;
                }
            } else {
                bounces += 1;
            }
            t *= bs.weight;
            if let Some(c) = channel.filter(|_| is_trans && !hero) {
                let mut one = Rgb::BLACK;
                one[c] = 3.0;
                t *= one;
                hero = true;
            }
            if !t.is_finite() || t.is_black() {
                break;
            }
            arrive_direct = direct;
            direct = direct && spec;
            camera_chain = camera_chain && spec;
            prev_delta = spec;
            prev_pdf = bs.pdf;
            if let Some((d, p)) = keep_mis {
                prev_delta = d;
                prev_pdf = p;
            }
            cone_spread += cone_widening(bs.flags, &inputs);
            if bs.flags.contains(LobeFlags::DIFFUSE) {
                regularize = true;
            }
            mask = if is_trans {
                M_TRANSMISSION
            } else if bs.flags.contains(LobeFlags::DIFFUSE) {
                M_DIFFUSE
            } else {
                M_GLOSSY
            };
            if bounces + trans >= s.roulette_start {
                let q = (t.max_element() * eta_scale).min(ROULETTE_MAX_Q);
                if q.is_nan() || q <= 0.0 || sp.get_1d(bounce_dim(vertex, BOUNCE_ROULETTE)) >= q {
                    break;
                }
                t /= q;
                rr_scale /= q;
            }
            ray = Ray::spawn(surf.p, surf.ng, bs.wi).at_time(time);
            origin = Some(h.instance_id);
            primary = false;
            vertex += 1;
        }

        if let Some(w) = &wl {
            l = w.film(l);
            if let Some(a) = aux {
                for c in a.light.iter_mut() {
                    *c = w.film(*c);
                }
            }
        }
        if l.is_finite() {
            out.radiance = l;
        }
        out
    }
}

impl Ctx<'_> {
    /// Light reaching a scattering point `p` inside a medium from one sampled light, for a path travelling along `d`:
    /// the light's radiance times the Henyey-Greenstein phase value and the transmittance to the light, MIS-weighted
    /// against phase sampling.
    #[allow(clippy::too_many_arguments)]
    fn medium_light(&self, sp: &PixelSampler, wl: Option<&Wavelengths>, stack: &MediumStack, p: Vec3, d: Vec3, g: f32, vertex: u32, time: f32, rays: &mut u64) -> Rgb {
        let Some((choice, psel)) = self.lights.pick(sp.get_1d(bounce_dim(vertex, BOUNCE_LIGHT_SELECT))) else { return Rgb::BLACK };
        let Some(mut ls) = self.sample_light(choice, p, sp.get_2d(bounce_dim(vertex, BOUNCE_LIGHT))) else { return Rgb::BLACK };
        ls.radiance = self.spectral_light(wl, choice, ls.radiance);
        let pdf_l = ls.pdf * psel;
        if !(pdf_l > 0.0 && pdf_l.is_finite()) || ls.radiance.is_black() {
            return Rgb::BLACK;
        }
        let phase = henyey_greenstein(d.dot(ls.wi), g);
        if phase.is_nan() || phase <= 0.0 {
            return Rgb::BLACK;
        }
        *rays += 1;
        let r = match ls.target {
            Some(q) => Ray::spawn_to(p, ls.wi, q),
            None => Ray::spawn(p, ls.wi, ls.wi),
        }
        .at_time(time);
        let tr = self.medium_shadow(wl, stack, r, ls.lamp, ls.shadows, rays);
        if tr.is_black() {
            return Rgb::BLACK;
        }
        let w = if ls.delta { 1.0 } else { power_heuristic(1.0, pdf_l, 1.0, phase) };
        ls.radiance * tr * (phase * w / pdf_l)
    }

    /// Transmittance of a shadow ray leaving a medium: attenuated by every medium it crosses, passing index-matched
    /// boundaries (updating a copy of the stack) and the instances a shadow-linked lamp does not cast from; any other
    /// surface, a refracting one included, blocks it.
    fn medium_shadow(&self, wl: Option<&Wavelengths>, stack: &MediumStack, ray: Ray, lamp: Option<usize>, shadows: bool, rays: &mut u64) -> Rgb {
        let mut stack = *stack;
        let mut r = ray;
        let mut tr = Rgb::WHITE;
        let linked = lamp.filter(|&i| self.lights.shadow_linked(i));
        let len = r.direction.length();
        for _ in 0..MAX_LINK_LAYERS {
            let h = self.geo.scene.closest_hit(&r, M_SHADOW);
            let end = h.map_or(r.tmax, |h| h.t);
            if let Some(c) = stack.current() {
                tr *= transmittance(&c, (end - r.tmin).max(0.0) * len);
            }
            let Some(h) = h else { return tr };
            let m = self.geo.instances.get(h.instance_id as usize).map(|i| i.medium).unwrap_or_default();
            if m.null_boundary {
                stack.cross(h.instance_id, &self.path_medium(wl, h.instance_id, &m), r.direction.dot(h.ng) < 0.0);
            } else if shadows && linked.is_none_or(|i| self.lights.casts(i, h.instance_id)) {
                return Rgb::BLACK;
            }
            if tr.is_black() {
                return tr;
            }
            *rays += 1;
            r.tmin = h.t;
        }
        Rgb::BLACK
    }
}
