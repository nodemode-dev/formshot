//! Motion blur on the CPU: the shutter time of a camera path, and moving instances placed at a time.
//!
//! A path takes one time in [0, 1) across the open shutter from its own sampler dimension (`DIM_TIME`), and every
//! ray of the path carries it. Moving instances are placed at that time; lights, the environment and the ground do
//! not move within a shutter. A scene without motion keys never draws the time, so it renders as before.

use fsh_core::sampler::DIM_TIME;
use fsh_core::{PixelSampler, Transform};

use crate::geometry::InstanceData;
use crate::integrator::Ctx;

impl InstanceData {
    /// The object-to-world transform at shutter time `time`; the still transform without a time or motion.
    pub(crate) fn placed(&self, time: Option<f32>) -> Transform {
        match (time, &self.motion) {
            (Some(t), Some(m)) => m.at(t),
            _ => self.transform,
        }
    }

    /// The motion keys this instance was built with; empty when still.
    pub(crate) fn motion_keys(&self) -> &[Transform] {
        self.motion.as_ref().map_or(&[], |m| m.keys())
    }
}

impl Ctx<'_> {
    /// The shutter time of the path of sample `sp`: its `DIM_TIME` draw when a part or the camera moves, else 0
    /// without a draw. A pure function of the sample, so every ray of the path (and each helper that only holds the
    /// sampler) finds the same time.
    #[inline]
    pub(crate) fn path_time(&self, sp: &PixelSampler) -> f32 {
        if self.geo.moving || self.cam.moves() {
            sp.get_1d(DIM_TIME)
        } else {
            0.0
        }
    }
}
