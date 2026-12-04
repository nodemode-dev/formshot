//! Photon passes of the renderer (a child module of renderer.rs, kept beside the other caustics files).

use std::sync::atomic::{AtomicBool, Ordering};

use fsh_scene::transport::Caustics;
use rayon::prelude::*;

use super::{PassReport, Renderer};
use crate::caustics::{auto_radius, pass_radius, Photon, PhotonMap, Target, PHOTON_CHUNK};

/// The photon map of the current sample pass, and whether a caustic pass is running.
#[derive(Debug, Default)]
pub(super) struct PhotonPasses {
    map: Option<PhotonMap>,
    busy: bool,
}

impl PhotonPasses {
    /// The map camera paths gather from, while a caustic pass runs.
    pub(super) fn map(&self) -> Option<&PhotonMap> {
        self.map.as_ref().filter(|_| self.busy)
    }
}

impl Renderer {
    /// With caustics on, runs `samples` rounds of one photon pass and one sample per pixel and reports them as one
    /// pass; `None` (the caller renders as before) with caustics off, and while the film is scaled down for
    /// interaction, so a moving camera is not held up by photon passes (the picture is the path tracer's alone
    /// until the film is back at full size, which resets accumulation).
    pub(super) fn caustic_pass(&mut self, samples: u32, cancel: &AtomicBool) -> Option<PassReport> {
        let cfg = self.snapshot.render.transport.caustics;
        if !cfg.enabled() || self.caustics.busy || samples == 0 || self.scale < 1.0 {
            return None;
        }
        self.caustics.busy = true;
        let mut report = PassReport { samples, complete: true, rays: 0, seconds: 0.0 };
        for _ in 0..samples {
            if cancel.load(Ordering::Relaxed) {
                report.complete = false;
                break;
            }
            let start = (self.clock)();
            let traced = self.photon_pass(self.stats.passes + 1, &cfg, cancel);
            let seconds = ((self.clock)() - start).max(0.0);
            let rays = traced.unwrap_or(0);
            self.stats.rays += rays;
            self.stats.seconds += seconds;
            report.rays += rays;
            report.seconds += seconds;
            if traced.is_none() {
                report.complete = false;
                break;
            }
            let r = self.render_pass(1, cancel);
            report.rays += r.rays;
            report.seconds += r.seconds;
            if !r.complete {
                report.complete = false;
                break;
            }
        }
        self.caustics.map = None;
        self.caustics.busy = false;
        Some(report)
    }

    /// Traces the photons of photon pass `pass` (1 after a reset) on the renderer's threads and builds its map with
    /// that pass's radius; the rays traced, or `None` when `cancel` was set (chunks not started by then are skipped
    /// and no map is kept).
    fn photon_pass(&mut self, pass: u32, cfg: &Caustics, cancel: &AtomicBool) -> Option<u64> {
        self.caustics.map = None;
        let Some(target) = Target::of(&self.geometry) else {
            self.stats.photon_passes += 1;
            return Some(0);
        };
        let n = cfg.photons.max(1);
        let output = (self.width, self.height);
        let ctx = Self::ctx(&self.snapshot, &self.geometry, &self.lights, &self.env, &self.camera, &self.settings, &self.textures, output, self.spectral.as_ref(), None);
        let one = |c: u32| -> (Vec<Photon>, u64) {
            let mut out = Vec::new();
            let mut rays = 0u64;
            if cancel.load(Ordering::Relaxed) {
                return (out, rays);
            }
            let lo = c * PHOTON_CHUNK;
            for i in lo..(lo + PHOTON_CHUNK).min(n) {
                ctx.trace_photon(&target, pass, i, n, &mut out, &mut rays);
            }
            (out, rays)
        };
        let chunks = n.div_ceil(PHOTON_CHUNK);
        let parts: Vec<(Vec<Photon>, u64)> =
            self.exec.run(|par| if par { (0..chunks).into_par_iter().map(one).collect() } else { (0..chunks).map(one).collect() });
        let rays = parts.iter().map(|p| p.1).sum();
        if cancel.load(Ordering::Relaxed) {
            self.stats.rays += rays;
            return None;
        }
        let total = parts.iter().map(|p| p.0.len()).sum();
        let mut photons = Vec::with_capacity(total);
        for (p, _) in parts {
            photons.extend(p);
        }
        let r1 = if cfg.radius > 0.0 { cfg.radius } else { auto_radius(target.radius, n) };
        self.stats.photon_passes += 1;
        self.stats.photons += total as u64;
        self.caustics.map = Some(PhotonMap::build(photons, pass_radius(r1, cfg.shrink, pass)));
        Some(rays)
    }
}
