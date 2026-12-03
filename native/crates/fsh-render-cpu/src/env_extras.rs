use fsh_core::{Rgb, Vec3};
use fsh_scene::lighting::eval::pins_radiance;

use crate::integrator::Ctx;

impl Ctx<'_> {
    /// True when misses need more than the plain environment lookup.
    pub(crate) fn env_extras(&self) -> bool {
        !self.lighting.pins.is_empty()
    }

    /// Lighting radiance of a ray from `o` along unit `d` that leaves the scene: the environment plus every pin.
    pub(crate) fn env_radiance(&self, _o: Vec3, d: Vec3) -> Rgb {
        let base = self.env.eval(d);
        if self.lighting.pins.is_empty() {
            base
        } else {
            base + pins_radiance(&self.lighting.pins, d, false)
        }
    }

    /// What a ray of the camera chain (the primary ray when `from_camera`, else after delta bounces only) sees
    /// when it leaves the scene in environment or transparent mode: the environment plus the pins (only
    /// camera-visible pins for the primary ray).
    pub(crate) fn seen_environment(&self, _o: Vec3, d: Vec3, from_camera: bool) -> Rgb {
        let base = self.env.eval(d);
        if self.lighting.pins.is_empty() {
            base
        } else {
            base + pins_radiance(&self.lighting.pins, d, from_camera)
        }
    }
}
