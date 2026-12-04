//! FormShot core: f32 maths, ACEScg colour, typed ids, length units and the deterministic sampler.

#[macro_use]
mod macros;

pub mod color;
pub mod error;
pub mod ids;
pub mod math;
pub mod motion;
pub mod sampler;
pub mod sampling;
pub mod units;

pub use color::{srgb_decode, srgb_encode, Rgb};
pub use error::{CoreError, Result};
pub use ids::{
    DocKey, InstanceId, KeyGen, LightId, MaterialId, MaterialKey, MeshId, MeshKey, NodeId, RenderId, TextureId,
    TextureKey,
};
pub use math::{
    clamp, lerp, offset_ray_origin, orthonormal_basis, safe_sqrt, saturate, Aabb, Frame, Mat4, Quat, Ray,
    Transform, Vec2, Vec3, Vec4,
};
pub use motion::{MotionPath, Pose};
pub use sampler::{hash_combine, hash_u32, hash_u64, sample_1d, sample_2d, Pcg32, PixelSampler};
pub use units::LengthUnit;

/// Engine version string.
pub const ENGINE_VERSION: &str = env!("CARGO_PKG_VERSION");
