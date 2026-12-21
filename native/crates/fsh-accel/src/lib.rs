//! FormShot acceleration: binned-SAH BVH over triangle meshes, a two-level instance scene (instances may move over a shutter, placed at each ray's time) and ray queries.

mod build;
mod curve;
mod error;
mod fibres;
mod gpu;
mod mesh;
mod scene;
mod tri;

pub use curve::{CurveBvh, CurveHit, CurveSegment, SegmentHit, MAX_LEAF_SEGMENTS};
pub use error::{AccelError, Result};
pub use fibres::{FibreHit, FibreLayer, FibreScene, FIBRE_PRIM};
pub use gpu::{
    gpu_mask24, GpuBvh, GpuCurves, GpuInstanceGeometry, GpuMeshRange, GpuNode, GpuTriangle, GPU_COUNT_MASK, GPU_INSTANCE_FLIP,
    GPU_INSTANCE_IN_TREE, GPU_MASK_SHIFT, GPU_NONE,
};
pub use mesh::{MeshBvh, MAX_LEAF_TRIANGLES};
pub use scene::{Hit, Instance, Intersector, Scene, MASK_ALL, MASK_CAMERA, MASK_SHADOW};
pub use tri::triangle_area;
