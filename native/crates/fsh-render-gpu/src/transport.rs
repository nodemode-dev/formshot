//! The transport block: the last block of `tables`, present only when the snapshot needs it. It holds the motion keys
//! of moving instances and of a moving camera (motion blur) and, in spectral mode, the spectral tables
//! (`crate::spectral`), found through `Frame::transport`.
//!
//! ```text
//! T + 0   header, 4 floats: [version 1, instance map offset, camera keys offset, spectral offset] (offsets relative
//!         to T, 0 when absent)
//! instance map: one float per GPU instance, the offset of its keys (0 for a still instance)
//! instance keys: [count, then count poses of 16 floats: translation (3), rotation quaternion (4), stretch (9, rows)]
//! camera keys: [count, then count keys of 8 floats: eye (3), 0, rotation quaternion (4)]
//! ```
//!
//! Keys are evenly spaced over the open shutter, as the snapshot carries them; poses are `fsh_core::Pose` of each key,
//! so the kernel interpolates exactly what the CPU's `MotionPath` interpolates.

use fsh_core::{MotionPath, Pose};
use fsh_scene::{CameraMotion, RenderSnapshot};

use crate::layout::{Light, NONE};

/// Version word of the transport block.
pub const TRANSPORT_VERSION: f32 = 1.0;
/// Floats of the transport block header.
pub const TRANSPORT_HEADER: usize = 4;
/// Floats of one instance motion key (a pose).
pub const POSE_FLOATS: usize = 16;
/// Floats of one camera motion key.
pub const CAMERA_KEY_FLOATS: usize = 8;

/// Where the transport block sits in `tables` and what it holds.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TransportBlock {
    /// Float offset of the block in `tables`, `NONE` without one.
    pub offset: u32,
    /// Some instance moves within the shutter.
    pub instances: bool,
    /// The camera's motion as uploaded.
    pub camera: CameraMotion,
    /// Spectral rendering is on.
    pub spectral: bool,
}

impl Default for TransportBlock {
    fn default() -> Self {
        Self { offset: NONE, instances: false, camera: CameraMotion::default(), spectral: false }
    }
}

impl TransportBlock {
    /// True when parts or the camera move within the shutter.
    pub fn moves(&self) -> bool {
        self.instances || !self.camera.is_still()
    }
}

/// True when snapshot instance `id` carries a motion the CPU tracer interpolates (two keys or more).
pub fn instance_moves(snap: &RenderSnapshot, id: u32) -> bool {
    snap.instances.get(id as usize).is_some_and(|i| MotionPath::new(&i.motion).is_some())
}

fn push_pose(out: &mut Vec<f32>, p: &Pose) {
    let (t, q) = (p.translation, p.rotation);
    out.extend_from_slice(&[t.x, t.y, t.z, q.x, q.y, q.z, q.w]);
    for row in &p.stretch {
        out.extend_from_slice(row);
    }
}

/// Appends the transport block of `snap` (instances in GPU order `ids`, the camera's motion `camera`, the light
/// records `lights`) to `tables`; appends nothing and answers an absent block when nothing needs it.
pub fn append(snap: &RenderSnapshot, ids: &[u32], camera: &CameraMotion, lights: &[Light], tables: &mut Vec<f32>) -> TransportBlock {
    let instances = ids.iter().any(|&id| instance_moves(snap, id));
    let spectral = snap.render.transport.spectral.enabled;
    if !instances && camera.is_still() && !spectral {
        return TransportBlock { camera: *camera, ..TransportBlock::default() };
    }
    let mut block = vec![0.0f32; TRANSPORT_HEADER];
    block[0] = TRANSPORT_VERSION;
    if instances {
        let map = block.len();
        block[1] = map as f32;
        block.resize(map + ids.len(), 0.0);
        for (k, &id) in ids.iter().enumerate() {
            if !instance_moves(snap, id) {
                continue;
            }
            let keys = &snap.instances[id as usize].motion;
            block[map + k] = block.len() as f32;
            block.push(keys.len() as f32);
            for key in keys {
                push_pose(&mut block, &Pose::from_transform(key));
            }
        }
    }
    if !camera.is_still() {
        block[2] = block.len() as f32;
        block.push(camera.keys().len() as f32);
        for k in camera.keys() {
            let (p, q) = (k.position, k.rotation);
            block.extend_from_slice(&[p.x, p.y, p.z, 0.0, q.x, q.y, q.z, q.w]);
        }
    }
    if spectral {
        block[3] = crate::spectral::append(snap, ids, lights, &mut block) as f32;
    }
    let offset = tables.len() as u32;
    tables.extend(block);
    TransportBlock { offset, instances, camera: *camera, spectral }
}
