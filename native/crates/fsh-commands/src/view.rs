use crate::error::{EngineError, Result};
use crate::util::{key_of, num, vec3_json};
use fsh_accel::{Instance as Placed, Intersector, MeshBvh, Scene, MASK_ALL};
use fsh_core::{Aabb, DocKey, NodeId, Ray, Vec3};
use fsh_scene::{Document, Mesh, Projection, RenderCamera, RenderSnapshot};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;

/// Mesh BVHs for picking, kept while their mesh `Arc` is unchanged.
#[derive(Default)]
pub(crate) struct PickCache {
    meshes: BTreeMap<u64, (Arc<Mesh>, Arc<MeshBvh>)>,
}

fn accel_error(e: fsh_accel::AccelError) -> EngineError {
    EngineError::Render { code: "pick_failed", message: format!("picking could not build its scene: {e}") }
}

impl PickCache {
    fn scene(&mut self, snap: &RenderSnapshot) -> Result<Scene> {
        let mut kept = BTreeMap::new();
        let mut placed = Vec::with_capacity(snap.instances.len());
        for (i, inst) in snap.instances.iter().enumerate() {
            let (Some(mesh), Some(key)) = (snap.meshes.get(inst.mesh.index()), snap.mesh_keys.get(inst.mesh.index())) else {
                continue;
            };
            let bvh = match kept.get(&key.raw()).or_else(|| self.meshes.get(&key.raw())) {
                Some((m, b)) if Arc::ptr_eq(m, mesh) => Arc::clone(b),
                _ => Arc::new(MeshBvh::build(&mesh.positions, &mesh.indices).map_err(accel_error)?),
            };
            kept.insert(key.raw(), (Arc::clone(mesh), Arc::clone(&bvh)));
            placed.push(Placed::new(bvh, inst.transform, i as u32, MASK_ALL).map_err(accel_error)?);
        }
        self.meshes = kept;
        Scene::new(placed).map_err(accel_error)
    }
}

/// The primary ray through viewport position (`x`, `y`) in pixels from the top-left, for a `width` by `height`
/// viewport, as the CPU tracer builds it (pinhole, no lens sample); `None` outside a circular fisheye's image.
pub(crate) fn camera_ray(cam: &RenderCamera, x: f32, y: f32, width: f32, height: f32) -> Option<Ray> {
    let aspect = width / height;
    let sx = 2.0 * x / width - 1.0;
    let sy = 1.0 - 2.0 * y / height;
    match cam.projection {
        Projection::Orthographic => {
            let half_h = cam.ortho_height.max(1.0e-6) * 0.5;
            let o = cam.position + cam.right * (sx * half_h * aspect) + cam.up * (sy * half_h);
            Some(Ray::new(o, cam.forward))
        }
        Projection::Perspective => {
            let tan_x = (cam.sensor_width.max(1.0e-5) / (2.0 * cam.focal_length.max(1.0e-5))).min(1.0e4);
            let tan_y = tan_x / aspect;
            let d = (cam.right * (sx * tan_x) + cam.up * (sy * tan_y) + cam.forward).normalize();
            Some(Ray::new(cam.position, d))
        }
        _ => {
            let d = cam.image_direction(sx, sy, aspect)?;
            Some(Ray::new(cam.position, (cam.right * d.x + cam.up * d.y - cam.forward * d.z).normalize()))
        }
    }
}

/// Closest visible part under a viewport pixel: `{node, distance, point, normal, locked}`, `node` null on a miss.
pub(crate) fn pick(doc: &Document, snap: &RenderSnapshot, cache: &mut PickCache, x: f32, y: f32, width: f32, height: f32) -> Result<Value> {
    if !(width >= 1.0 && height >= 1.0 && x.is_finite() && y.is_finite()) {
        return Err(EngineError::args("view.pick needs x, y and a viewport width and height of at least 1"));
    }
    let scene = cache.scene(snap)?;
    let miss = json!({"node": null, "distance": null, "point": null, "normal": null, "locked": false});
    let Some(ray) = camera_ray(&snap.camera, x, y, width, height) else { return Ok(miss) };
    let Some(hit) = scene.closest_hit(&ray, MASK_ALL) else { return Ok(miss) };
    let Some(inst) = snap.instances.get(hit.instance as usize) else { return Ok(miss) };
    let point: Vec3 = scene.hit_point(&hit, &ray);
    let normal = if hit.ng.dot(ray.direction) > 0.0 { -hit.ng } else { hit.ng };
    Ok(json!({
        "node": inst.node.raw().to_string(),
        "distance": num(hit.t * ray.direction.length()),
        "point": vec3_json(point),
        "normal": vec3_json(normal),
        "locked": doc.is_locked(inst.node),
    }))
}

/// Node ids from `args.nodes` (decimal strings or numbers); `None` when absent or empty. Unknown ids are refused.
pub(crate) fn node_list(doc: &Document, args: &Value) -> Result<Option<Vec<NodeId>>> {
    let Some(v) = args.get("nodes") else { return Ok(None) };
    let items: Vec<&Value> = match v {
        Value::Null => return Ok(None),
        Value::Array(a) => a.iter().collect(),
        other => vec![other],
    };
    let mut out = Vec::with_capacity(items.len());
    for item in items {
        let k = key_of(item).ok_or_else(|| EngineError::args("nodes must hold node ids"))?;
        let id = NodeId::from_raw(k);
        if doc.node(id).is_none() {
            return Err(EngineError::Scene { code: "unknown_node", message: format!("no node {k}") });
        }
        out.push(id);
    }
    Ok((!out.is_empty()).then_some(out))
}

/// World bounds of the visible parts under `nodes` (every visible part when `None`).
pub(crate) fn bounds(doc: &Document, snap: &RenderSnapshot, nodes: Option<&[NodeId]>) -> Result<Aabb> {
    let wanted: Option<BTreeSet<NodeId>> = nodes.map(|ns| ns.iter().flat_map(|n| doc.subtree(*n)).collect());
    let b = snap
        .instances
        .iter()
        .filter(|i| wanted.as_ref().is_none_or(|w| w.contains(&i.node)))
        .fold(Aabb::EMPTY, |acc, i| acc.union(&i.bounds));
    if b.is_empty() || !b.min.is_finite() || !b.max.is_finite() {
        return Err(EngineError::state("nothing visible there"));
    }
    Ok(b)
}

/// Radius of the sphere around a box.
pub(crate) fn radius(b: &Aabb) -> f32 {
    (b.diagonal().length() * 0.5).max(1.0e-3)
}

/// Camera values (`position`, `target`, and `ortho_height` for orthographic cameras) that put the bounding sphere
/// of `b` at `fill` of the shorter side of a viewport of `aspect`, keeping the camera's view direction.
pub(crate) fn frame_values(cam: &fsh_scene::Camera, b: &Aabb, fill: f32, aspect: f32) -> Value {
    let fill = fill.clamp(0.05, 1.0);
    let centre = b.centroid();
    let r = radius(b);
    let dir = (cam.position - cam.target).try_normalize().unwrap_or(Vec3::new(0.45, 0.35, 0.82).normalize());
    match cam.projection {
        Projection::Perspective | Projection::ShiftedPerspective => {
            let half = 0.5 * cam.horizontal_fov().min(cam.vertical_fov(aspect.max(1.0e-3)));
            let alpha = (fill * half.tan()).atan();
            let dist = r / alpha.sin().max(1.0e-4);
            json!({"position": vec3_json(centre + dir * dist), "target": vec3_json(centre)})
        }
        Projection::Fisheye | Projection::Equirectangular | Projection::Cylindrical => {
            let (h, v) = cam.coverage(aspect.max(1.0e-3)).unwrap_or((1.0, 1.0));
            let alpha = (fill * 0.5 * h.min(v)).clamp(1.0e-3, 75f32.to_radians());
            let dist = r / alpha.sin();
            json!({"position": vec3_json(centre + dir * dist), "target": vec3_json(centre)})
        }
        Projection::Orthographic => {
            let height = 2.0 * r / (fill * aspect.clamp(1.0e-3, 1.0));
            let dist = (cam.position - cam.target).length().max(3.0 * r);
            json!({"position": vec3_json(centre + dir * dist), "target": vec3_json(centre), "ortho_height": num(height)})
        }
    }
}

/// `{min, max, center, radius}` of a box.
pub(crate) fn bounds_json(b: &Aabb) -> Value {
    json!({"min": vec3_json(b.min), "max": vec3_json(b.max), "center": vec3_json(b.centroid()), "radius": num(radius(b))})
}
