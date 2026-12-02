//! FormShot acceleration: binned-SAH BVH over triangle meshes, a two-level instance scene and ray queries.

mod build;
mod error;
mod mesh;
mod scene;
mod tri;

pub use error::{AccelError, Result};
pub use mesh::{MeshBvh, MAX_LEAF_TRIANGLES};
pub use scene::{Hit, Instance, Intersector, Scene, MASK_ALL, MASK_CAMERA, MASK_SHADOW};
pub use tri::triangle_area;
