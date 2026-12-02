enable wgpu_ray_query;

#include "bindings.wgsl"

@group(2) @binding(0) var tlas: acceleration_structure;
