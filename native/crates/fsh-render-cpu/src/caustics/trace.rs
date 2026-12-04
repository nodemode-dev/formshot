use fsh_accel::Intersector;
use fsh_core::sampler::{bounce_dim, BOUNCE_BSDF, BOUNCE_LIGHT, BOUNCE_LIGHT_SELECT, BOUNCE_LOBE, BOUNCE_ROULETTE, BOUNCE_SPARE, DIM_WAVELENGTH};
use fsh_core::{PixelSampler, Ray, Rgb, Vec3};
use fsh_materials::{dispersion_channel, Bsdf, LobeFlags, ShadingFrame};

use super::{Class, Photon, Target, PHOTON_SALT};
use crate::geometry::{M_GLOSSY, M_TRANSMISSION};
use crate::integrator::Ctx;
use crate::lights::LightChoice;
use crate::media::{transmittance, PathMedia};
use crate::spec::{MAX_PASS_THROUGH, ROULETTE_MAX_Q};

impl Ctx<'_> {
    /// Traces photon `index` of photon pass `pass` (`photons` emitted in the pass) and pushes it to `out` where it
    /// first reaches a diffuse surface after one or more specular bounces. It draws from its own sampler (pass and
    /// index), so the stored photons depend on neither the thread count nor the order photons are traced in.
    pub(crate) fn trace_photon(&self, target: &Target, pass: u32, index: u32, photons: u32, out: &mut Vec<Photon>, rays: &mut u64) {
        let s = self.settings;
        let sp = PixelSampler::new(pass, index, s.seed ^ PHOTON_SALT);
        let time = self.path_time(&sp);
        let wl = self.wavelengths(&sp);
        let Some((choice, psel)) = self.lights.pick(sp.get_1d(bounce_dim(0, BOUNCE_LIGHT_SELECT))) else { return };
        if psel.is_nan() || psel <= 0.0 {
            return;
        }
        let u_sel = sp.get_1d(bounce_dim(0, BOUNCE_LOBE));
        let Some(e) = self.emit(choice, target, sp.get_2d(bounce_dim(0, BOUNCE_LIGHT)), u_sel, sp.get_2d(bounce_dim(0, BOUNCE_BSDF))) else { return };
        let mut power = self.spectral_light(wl.as_ref(), choice, e.power) / (psel * photons.max(1) as f32);
        let mut ray = e.ray.at_time(time);
        let mut mask = M_GLOSSY | M_TRANSMISSION;
        let mut media = PathMedia::default();
        let mut bounces = 0u32;
        let mut skips = 0u32;
        let mut hero = false;
        let mut kept = 1.0f32;
        let most = s.max_bounces + s.max_transmission_bounces;
        let mut vertex = 1u32;
        loop {
            *rays += 1;
            let Some(hit) = self.geo.scene.closest_hit(&ray, mask) else { return };
            if let Some(c) = media.stack.current() {
                power *= transmittance(&c, hit.t * ray.direction.length());
            }
            let Some(surf) = self.geo.surface(&hit, ray.time) else { return };
            let (h, fibre) = self.geo.scene.fibre_root(hit);
            let Some(inst) = self.geo.instances.get(h.instance_id as usize) else { return };
            let inst = self.geo.cap_instance(&h).unwrap_or(inst);
            let dir = ray.direction.normalize();
            let wo = -dir;
            if bounces == 0 {
                if let LightChoice::Lamp(i) = choice {
                    if !self.lights.lights_instance(i, h.instance_id) {
                        return;
                    }
                }
            }
            if inst.medium.nests() && media.stack.is_false_hit(h.instance_id, inst.medium.priority) {
                media.stack.cross(h.instance_id, &inst.medium, dir.dot(surf.ng) < 0.0);
                skips += 1;
                if skips > MAX_PASS_THROUGH {
                    return;
                }
                ray = Ray::spawn(surf.p, surf.ng, dir).at_time(time);
                vertex += 1;
                continue;
            }
            let shaded = inst
                .program
                .as_ref()
                .and_then(|_| self.geo.shade_at(h.instance_id, h.prim, h.u, h.v, surf.p, surf.ng, surf.ns, 0.0, self.textures, Some(ray.time)));
            let (mut inputs, eta, ns) = match shaded {
                Some(sh) => (sh.inputs, sh.eta, sh.ns),
                None => (inst.inputs, inst.eta, surf.ns),
            };
            let ns = self.round_edges(&sp, vertex, &h, &surf, ns, ray.time, rays).unwrap_or(ns);
            if inputs.opacity < 1.0 && sp.get_1d(bounce_dim(vertex, BOUNCE_SPARE)) >= inputs.opacity {
                skips += 1;
                if skips > MAX_PASS_THROUGH {
                    return;
                }
                ray = Ray::spawn(surf.p, surf.ng, dir).at_time(time);
                vertex += 1;
                continue;
            }
            match Class::of(&inputs, inst, fibre.is_some(), false) {
                Class::Specular => {}
                Class::Diffuse => {
                    if bounces > 0 {
                        let power = match &wl {
                            Some(w) => w.film(power),
                            None => power,
                        };
                        if power.is_finite() && !power.is_black() {
                            out.push(Photon { p: surf.p, ng: surf.ng, wi: wo, power });
                        }
                    }
                    return;
                }
                Class::Neither => return,
            }
            let frame = ShadingFrame { shading_normal: ns, geometric_normal: surf.ng, tangent: Vec3::ZERO };
            let mut eta = eta;
            let mut channel = None;
            if let Some(w) = &wl {
                self.spectral_inputs(w, h.instance_id, &mut inputs);
            }
            if inst.optics.is_dispersive() && inputs.transmission_weight > 0.0 && !inputs.thin_walled {
                if let Some(w) = &wl {
                    inputs.specular_ior = inst.optics.wavelength_ior(inputs.specular_ior, w.lambda[0]).clamp(1.0, 4.0);
                    channel = Some(0);
                } else {
                    let c = dispersion_channel(sp.get_1d(DIM_WAVELENGTH));
                    inputs.specular_ior = inst.optics.channel_ior(inputs.specular_ior, c).clamp(1.0, 4.0);
                    channel = Some(c);
                }
                eta = inputs.specular_ior;
            }
            if inst.medium.interior.is_some() {
                inputs.transmission_color = Rgb::WHITE;
            }
            if let Some(n) = inst.medium.nests().then(|| media.stack.exterior_ior(h.instance_id)).flatten() {
                eta /= n;
            }
            let bsdf = Bsdf::new_optics(&inputs, &inst.optics, &frame, eta);
            let Some(bs) = bsdf.sample(wo, sp.get_1d(bounce_dim(vertex, BOUNCE_LOBE)), sp.get_2d(bounce_dim(vertex, BOUNCE_BSDF))) else { return };
            if bs.flags.contains(LobeFlags::DIFFUSE) {
                return;
            }
            let is_trans = bs.flags.contains(LobeFlags::TRANSMISSION);
            if is_trans && inst.medium.tracked() {
                media.stack.cross(h.instance_id, &inst.medium, wo.dot(surf.ng) > 0.0);
            }
            let mut w = bs.weight;
            if is_trans && bs.eta.is_finite() && bs.eta > 0.0 {
                w *= bs.eta * bs.eta;
            }
            if let Some(c) = channel.filter(|_| is_trans && !hero) {
                let mut one = Rgb::BLACK;
                one[c] = 3.0;
                w *= one;
                hero = true;
            }
            power *= w;
            if !power.is_finite() || power.is_black() {
                return;
            }
            bounces += 1;
            if bounces > most {
                return;
            }
            if bounces >= s.roulette_start {
                kept *= w.max_element();
                let q = kept.min(ROULETTE_MAX_Q);
                if q.is_nan() || q <= 0.0 || sp.get_1d(bounce_dim(vertex, BOUNCE_ROULETTE)) >= q {
                    return;
                }
                power /= q;
                kept /= q;
            }
            mask = if is_trans { M_TRANSMISSION } else { M_GLOSSY };
            ray = Ray::spawn(surf.p, surf.ng, bs.wi).at_time(time);
            vertex += 1;
        }
    }
}
