use crate::compile::{base_inputs, compile_material, TextureTable};
use crate::document::Document;
use crate::lighting::snapshot::{ies_applies, ies_axes, RenderIes, RenderIesScale, RenderLighting};
use crate::lighting::{edge_mean_disc, edge_mean_rect, spread_exponent, spread_flux_factor, IesIntensity};
use crate::material::SurfaceParams;
use crate::mesh::Mesh;
use crate::motion::CameraMotion;
use crate::node::{CapMode, CutawayShape, Light, LightColour, LightShape, NodeKind, PowerUnit, RayVisibility};
use crate::settings::{Environment, Ground, ImageStyle, Projection, RenderSettings};
use crate::settings::{ApertureShape, FisheyeCrop, FisheyeMapping};
use fsh_core::math::PI;
use fsh_core::{Aabb, MaterialId, MaterialKey, MeshId, MeshKey, NodeId, Rgb, TextureKey, Transform, Vec3};
use fsh_materials::{ColourSpace, Program};
use std::collections::BTreeMap;
use std::sync::Arc;

/// Scene-linear units per nit: emission values in the snapshot are photometric values times this (1 unit = 100 nits).
pub const SCENE_UNITS_PER_NIT: f32 = 0.01;

/// One placed mesh.
#[derive(Clone, Debug, PartialEq)]
pub struct Instance {
    /// Index into `RenderSnapshot::meshes`.
    pub mesh: MeshId,
    /// Index into `RenderSnapshot::materials`.
    pub material: MaterialId,
    /// Object-to-world transform.
    pub transform: Transform,
    /// True when the transform flips handedness (flip triangle winding for facing tests).
    pub flips_winding: bool,
    /// Ray visibility bits (`RayVisibility::CAMERA` and friends), ancestors included.
    pub rays: u8,
    /// Per-part colour, if set.
    pub tint: Option<Rgb>,
    /// World bounds (over the whole motion when the instance moves).
    pub bounds: Aabb,
    /// Source node, for picking.
    pub node: NodeId,
    /// Object-to-world transforms evenly spaced over the open shutter (first at its opening, last at its closing);
    /// empty when the instance stands still. `transform` is the one at the shutter's middle.
    pub motion: Vec<Transform>,
}

/// One material, by value.
#[derive(Clone, Debug, PartialEq)]
pub struct RenderMaterial {
    /// Document key (`MaterialKey::NONE` for the default material).
    pub key: MaterialKey,
    /// Display name.
    pub name: String,
    /// Surface parameters.
    pub params: SurfaceParams,
    /// Compiled program; constant (`is_constant()`) for materials without slots or a varying graph.
    pub program: Arc<Program>,
}

/// An image a program samples; programs name it by its index in `RenderSnapshot::textures`.
#[derive(Clone, Debug, PartialEq)]
pub struct RenderTexture {
    /// Document texture it came from (the first, when several share the image).
    pub key: TextureKey,
    /// File path, or `fshot:textures/...` for an image embedded in the project.
    pub path: String,
    /// How texel values are interpreted.
    pub colour_space: ColourSpace,
    /// Some user wants trilinear filtering, so build the mip pyramid.
    pub mipmaps: bool,
}

/// A light's world-space geometry.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum RenderLightShape {
    /// Parallelogram `centre +- u/2 +- v/2`; `normal` is the emitting side.
    Rect { centre: Vec3, u: Vec3, v: Vec3, normal: Vec3, area: f32 },
    /// Ellipse `centre + cos(t) u + sin(t) v`; `normal` is the emitting side.
    Disc { centre: Vec3, u: Vec3, v: Vec3, normal: Vec3, area: f32 },
    /// Point (radius 0) or sphere.
    Sphere { centre: Vec3, radius: f32 },
    /// Spot cone with smooth falloff between `cos_inner` and `cos_outer`.
    Spot { position: Vec3, direction: Vec3, radius: f32, cos_inner: f32, cos_outer: f32 },
    /// Distant light; `direction` is where the light travels.
    Sun { direction: Vec3, cos_half_angle: f32 },
}

/// A light in world space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RenderLight {
    /// Geometry.
    pub shape: RenderLightShape,
    /// Scene-linear emission: radiance for rect and disc, intensity for sphere and spot, irradiance for sun.
    pub emission: Rgb,
    /// Emitter visible to camera rays.
    pub camera: bool,
    /// Contributes diffuse light.
    pub diffuse: bool,
    /// Appears in glossy reflections.
    pub specular: bool,
    /// Casts shadows.
    pub shadows: bool,
    /// Area light emits from both faces.
    pub two_sided: bool,
    /// Source node.
    pub node: NodeId,
    /// Rect and disc: exponent n of the `cos^n` spread profile (0 is Lambertian); 0 for other shapes.
    pub spread_exponent: f32,
    /// Rect and disc: edge softness 0..1 (`lighting::edge_weight_rect`, `edge_weight_disc`); 0 for other shapes.
    pub edge_softness: f32,
    /// Point and spot: the IES profile shaping the intensity.
    pub ies: Option<RenderIes>,
    /// Index into `RenderSnapshot::lighting.links`; `None` lights every instance and lets every instance cast.
    pub links: Option<u32>,
    /// Colour temperature of a Kelvin light (clamped to 1667..25000 K, the range `Rgb::from_kelvin` follows), so
    /// spectral rendering emits that blackbody; `None` for a light given an RGB colour. `emission` holds the colour.
    pub kelvin: Option<f32>,
}

/// A cutaway in world space.
#[derive(Clone, Debug, PartialEq)]
pub struct RenderCutaway {
    /// Volume-to-world transform.
    pub transform: Transform,
    /// Shape in volume space.
    pub shape: CutawayShape,
    /// Cap.
    pub cap: CapMode,
    /// Instance indices it cuts; empty means all.
    pub instances: Vec<u32>,
    /// Source node.
    pub node: NodeId,
    /// Removes the outside of the shape instead of its inside.
    pub invert: bool,
}

impl RenderCutaway {
    /// True when the cut removes something from instance `instance`.
    pub fn cuts(&self, instance: u32) -> bool {
        self.instances.is_empty() || self.instances.binary_search(&instance).is_ok()
    }
}

/// The active camera, resolved.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RenderCamera {
    /// Camera-to-world; the camera looks down local -Z with +Y up.
    pub to_world: Transform,
    /// Eye position.
    pub position: Vec3,
    /// Unit view direction.
    pub forward: Vec3,
    /// Unit up of the image.
    pub up: Vec3,
    /// Unit right of the image.
    pub right: Vec3,
    /// Projection.
    pub projection: Projection,
    /// Vertical field of view in radians (perspective).
    pub vertical_fov: f32,
    /// Image width over height.
    pub aspect: f32,
    /// Focal length in metres.
    pub focal_length: f32,
    /// Sensor width in metres.
    pub sensor_width: f32,
    /// Sensor height in metres.
    pub sensor_height: f32,
    /// Thin-lens aperture radius in metres (0 is a pinhole).
    pub aperture_radius: f32,
    /// Focus distance in metres.
    pub focus_distance: f32,
    /// View height in metres (orthographic).
    pub ortho_height: f32,
    /// Sensor shift as fractions of its width and height (shifted perspective).
    pub shift_x: f32,
    /// See `shift_x`.
    pub shift_y: f32,
    /// Fisheye mapping.
    pub fisheye_mapping: FisheyeMapping,
    /// Fisheye field of view across the image circle in radians.
    pub fisheye_fov: f32,
    /// Fisheye crop.
    pub fisheye_crop: FisheyeCrop,
    /// Blade count of the aperture polygon; 0 is a round aperture.
    pub aperture_blades: u32,
    /// Aperture polygon rotation in radians.
    pub aperture_rotation: f32,
    /// Lens opening height over width.
    pub anamorphic_squeeze: f32,
    /// Eye and orientation keyed over the open shutter; still (no keys) unless the camera moves. The fields above
    /// are the camera at the shutter's middle.
    pub motion: CameraMotion,
}

impl RenderCamera {
    /// Camera-space direction (x right, y up, looking down -z), not normalised, through the image point (`sx`, `sy`)
    /// in -1..1 (right, up) of a picture of width over height `aspect`, as the pinhole of the projection sees it;
    /// `None` outside a circular fisheye's image. Orthographic answers the view axis.
    pub fn image_direction(&self, sx: f32, sy: f32, aspect: f32) -> Option<Vec3> {
        let tan_x = (self.sensor_width.max(1.0e-5) / (2.0 * self.focal_length.max(1.0e-5))).min(1.0e4);
        let tan_y = tan_x / aspect;
        match self.projection {
            Projection::Orthographic => Some(Vec3::new(0.0, 0.0, -1.0)),
            Projection::Perspective => Some(Vec3::new(sx * tan_x, sy * tan_y, -1.0)),
            Projection::ShiftedPerspective => {
                Some(Vec3::new((sx + 2.0 * self.shift_x) * tan_x, (sy + 2.0 * self.shift_y) * tan_y, -1.0))
            }
            Projection::Fisheye => {
                let px = sx * aspect;
                let py = sy;
                let r = (px * px + py * py).sqrt();
                let edge = match self.fisheye_crop {
                    FisheyeCrop::Circular => 1.0,
                    FisheyeCrop::FullFrame => (aspect * aspect + 1.0).sqrt(),
                };
                let rho = r / edge;
                if rho > 1.0 && self.fisheye_crop == FisheyeCrop::Circular {
                    return None;
                }
                let half = 0.5 * self.fisheye_fov;
                let theta = match self.fisheye_mapping {
                    FisheyeMapping::Equidistant => rho * half,
                    FisheyeMapping::Equisolid => 2.0 * (rho * (0.5 * half).sin()).clamp(-1.0, 1.0).asin(),
                };
                if r < 1.0e-7 {
                    return Some(Vec3::new(0.0, 0.0, -1.0));
                }
                let s = theta.sin() / r;
                Some(Vec3::new(px * s, py * s, -theta.cos()))
            }
            Projection::Equirectangular => {
                let lon = sx * std::f32::consts::PI;
                let lat = sy * std::f32::consts::FRAC_PI_2;
                Some(Vec3::new(lat.cos() * lon.sin(), lat.sin(), -lat.cos() * lon.cos()))
            }
            Projection::Cylindrical => {
                let lon = sx * std::f32::consts::PI;
                Some(Vec3::new(lon.sin(), sy * tan_y, -lon.cos()))
            }
        }
    }

    /// Inverse of `image_direction`: the image point (`sx`, `sy`) in -1..1 (right, up; it may lie outside the image)
    /// where the world point `p` appears in a picture of `aspect`, or `None` when the projection cannot show it
    /// (behind a perspective camera, outside a fisheye's field of view, on the axis of a cylinder).
    pub fn image_point(&self, p: Vec3, aspect: f32) -> Option<(f32, f32)> {
        let rel = p - self.position;
        let d = Vec3::new(rel.dot(self.right), rel.dot(self.up), -rel.dot(self.forward));
        let tan_x = (self.sensor_width.max(1.0e-5) / (2.0 * self.focal_length.max(1.0e-5))).min(1.0e4);
        let tan_y = tan_x / aspect;
        let (sx, sy) = match self.projection {
            Projection::Orthographic => {
                let half_h = self.ortho_height.max(1.0e-6) * 0.5;
                (d.x / (half_h * aspect), d.y / half_h)
            }
            Projection::Perspective | Projection::ShiftedPerspective => {
                if d.z >= 0.0 {
                    return None;
                }
                let (bx, by) = (d.x / (-d.z * tan_x), d.y / (-d.z * tan_y));
                if self.projection == Projection::ShiftedPerspective {
                    (bx - 2.0 * self.shift_x, by - 2.0 * self.shift_y)
                } else {
                    (bx, by)
                }
            }
            Projection::Fisheye => {
                let n = d.try_normalize()?;
                let theta = (-n.z).clamp(-1.0, 1.0).acos();
                let half = 0.5 * self.fisheye_fov;
                if theta > half {
                    return None;
                }
                let rho = match self.fisheye_mapping {
                    FisheyeMapping::Equidistant => theta / half.max(1.0e-6),
                    FisheyeMapping::Equisolid => (0.5 * theta).sin() / (0.5 * half).sin().max(1.0e-6),
                };
                let edge = match self.fisheye_crop {
                    FisheyeCrop::Circular => 1.0,
                    FisheyeCrop::FullFrame => (aspect * aspect + 1.0).sqrt(),
                };
                let phi = n.y.atan2(n.x);
                (rho * edge * phi.cos() / aspect, rho * edge * phi.sin())
            }
            Projection::Equirectangular => {
                let n = d.try_normalize()?;
                (n.x.atan2(-n.z) / PI, n.y.clamp(-1.0, 1.0).asin() / (0.5 * PI))
            }
            Projection::Cylindrical => {
                let flat = (d.x * d.x + d.z * d.z).sqrt();
                if flat < 1.0e-9 {
                    return None;
                }
                (d.x.atan2(-d.z) / PI, d.y / (flat * tan_y))
            }
        };
        (sx.is_finite() && sy.is_finite()).then_some((sx, sy))
    }
}

/// Immutable render view of a document; everything a path tracer needs, in world space.
#[derive(Clone, Debug, PartialEq)]
pub struct RenderSnapshot {
    /// Meshes used by instances (shared with the document, so identity survives re-flattening).
    pub meshes: Vec<Arc<Mesh>>,
    /// Document key of each mesh.
    pub mesh_keys: Vec<MeshKey>,
    /// Visible instances.
    pub instances: Vec<Instance>,
    /// Every document material in key order, then the default material.
    pub materials: Vec<RenderMaterial>,
    /// Index of the default material (parts without one).
    pub default_material: MaterialId,
    /// Images the programs sample, deduplicated by (path, colour space).
    pub textures: Vec<RenderTexture>,
    /// Lights that are on.
    pub lights: Vec<RenderLight>,
    /// Enabled, visible cutaways.
    pub cutaways: Vec<RenderCutaway>,
    /// Environment.
    pub environment: Environment,
    /// Ground.
    pub ground: Ground,
    /// Active camera.
    pub camera: RenderCamera,
    /// Output settings.
    pub render: RenderSettings,
    /// Document name of each instance's part, in instance order; filled only when the Cryptomatte object pass is asked for.
    pub part_names: Vec<String>,
    /// Image development.
    pub image: ImageStyle,
    /// World bounds of all instances.
    pub bounds: Aabb,
    /// IES profiles, link sets, pins, the dome, the backplate and the background image.
    pub lighting: RenderLighting,
    /// Fibres grown on instances whose material asks for them, in instance order; empty when none do.
    pub fibres: Vec<crate::fibres::RenderFibres>,
}

const _: fn() = || {
    fn send_sync<T: Send + Sync>() {}
    send_sync::<RenderSnapshot>();
};

impl RenderSnapshot {
    /// Total triangle count over instances.
    pub fn triangle_count(&self) -> usize {
        self.instances.iter().map(|i| self.meshes.get(i.mesh.index()).map_or(0, |m| m.triangle_count())).sum()
    }

    /// Node that produced an instance.
    pub fn instance_node(&self, instance: usize) -> Option<NodeId> {
        self.instances.get(instance).map(|i| i.node)
    }
}

pub(crate) fn camera(doc: &Document) -> RenderCamera {
    let c = doc.active_camera();
    let r = doc.render_settings();
    let aspect = r.aspect();
    let to_world = Transform::look_at(c.position, c.target, c.up).unwrap_or_else(|_| Transform::translate(c.position));
    let forward = to_world.vector(Vec3::new(0.0, 0.0, -1.0)).normalize_or(Vec3::new(0.0, 0.0, -1.0));
    let up = to_world.vector(Vec3::Y).normalize_or(Vec3::Y);
    let right = to_world.vector(Vec3::X).normalize_or(Vec3::X);
    RenderCamera {
        to_world,
        position: c.position,
        forward,
        up,
        right,
        projection: c.projection,
        vertical_fov: c.vertical_fov(aspect),
        aspect,
        focal_length: c.focal_length_mm * 0.001,
        sensor_width: c.sensor_width_mm * 0.001,
        sensor_height: c.sensor_width_mm * 0.001 / aspect,
        aperture_radius: c.aperture_radius(),
        focus_distance: c.focus().max(1.0e-4),
        ortho_height: c.ortho_height,
        shift_x: c.shift_x,
        shift_y: c.shift_y,
        fisheye_mapping: c.fisheye_mapping,
        fisheye_fov: c.fisheye_fov_deg.to_radians(),
        fisheye_crop: c.fisheye_crop,
        aperture_blades: if c.aperture_shape == ApertureShape::Bladed { c.aperture_blades } else { 0 },
        aperture_rotation: c.aperture_rotation_deg.to_radians(),
        anamorphic_squeeze: c.anamorphic_squeeze,
        motion: CameraMotion::default(),
    }
}

fn area_profile(l: &Light, nits: f32, disc: bool) -> (f32, f32, f32) {
    let n = spread_exponent(l.spread);
    let e = l.edge_softness.clamp(0.0, 1.0);
    if n == 0.0 && e == 0.0 {
        return (nits, 0.0, 0.0);
    }
    let mean = if disc { edge_mean_disc(e) } else { edge_mean_rect(e) };
    let nits = match l.unit {
        PowerUnit::Nit => nits,
        PowerUnit::Candela => nits / mean,
        PowerUnit::Lumen | PowerUnit::Lux => nits * PI / (spread_flux_factor(n) * mean),
    };
    (nits, n, e)
}

fn ies_amount(l: &Light, value: f32, r: f32) -> Option<(f32, RenderIesScale)> {
    let ies = l.ies?;
    let (amount, scale) = match (ies.intensity, l.unit) {
        (IesIntensity::File, _) => (1.0, RenderIesScale::File),
        (IesIntensity::Power, PowerUnit::Candela) => (value, RenderIesScale::Peak),
        (IesIntensity::Power, PowerUnit::Nit) if r > 0.0 => (value * PI * r * r, RenderIesScale::Peak),
        (IesIntensity::Power, PowerUnit::Nit) => (value, RenderIesScale::Peak),
        (IesIntensity::Power, PowerUnit::Lumen | PowerUnit::Lux) => (value, RenderIesScale::Flux),
    };
    Some((amount * ies.multiplier.max(0.0), scale))
}

fn light(world: &Transform, l: &Light, node: NodeId, with_ies: bool) -> Option<RenderLight> {
    let colour = l.colour.normalised();
    let value = l.power.max(0.0);
    let back = world.vector(Vec3::new(0.0, 0.0, -1.0));
    let dir = back.normalize_or(Vec3::new(0.0, -1.0, 0.0));
    let sides = if l.two_sided { 2.0 } else { 1.0 };
    let mean_scale = (world.vector(Vec3::X).length() + world.vector(Vec3::Y).length() + world.vector(Vec3::Z).length()) / 3.0;
    let mut spread_exponent = 0.0;
    let mut edge_softness = 0.0;
    let mut ies_scale = None;
    let (shape, amount) = match l.shape {
        LightShape::AreaRect { width, height } => {
            let u = world.vector(Vec3::X * width);
            let v = world.vector(Vec3::Y * height);
            let area = u.cross(v).length();
            let nits = area_nits(l.unit, value, area * sides);
            let (nits, n, e) = area_profile(l, nits, false);
            (spread_exponent, edge_softness) = (n, e);
            (RenderLightShape::Rect { centre: world.point(Vec3::ZERO), u, v, normal: dir, area }, nits)
        }
        LightShape::AreaDisc { radius } => {
            let u = world.vector(Vec3::X * radius);
            let v = world.vector(Vec3::Y * radius);
            let area = PI * u.cross(v).length();
            let nits = area_nits(l.unit, value, area * sides);
            let (nits, n, e) = area_profile(l, nits, true);
            (spread_exponent, edge_softness) = (n, e);
            (RenderLightShape::Disc { centre: world.point(Vec3::ZERO), u, v, normal: dir, area }, nits)
        }
        LightShape::Point { radius } => {
            let r = radius * mean_scale;
            let cd = match l.unit {
                PowerUnit::Candela => value,
                PowerUnit::Nit if r > 0.0 => value * PI * r * r,
                PowerUnit::Nit => value,
                PowerUnit::Lumen | PowerUnit::Lux => value / (4.0 * PI),
            };
            let cd = match with_ies.then(|| ies_amount(l, value, r)).flatten() {
                Some((amount, scale)) => {
                    ies_scale = Some(scale);
                    amount
                }
                None => cd,
            };
            (RenderLightShape::Sphere { centre: world.point(Vec3::ZERO), radius: r }, cd)
        }
        LightShape::Spot { radius, cone_angle, blend } => {
            let r = radius * mean_scale;
            let half = cone_angle * 0.5;
            let cos_outer = half.cos();
            let cos_inner = (half * (1.0 - blend)).cos();
            let cd = match l.unit {
                PowerUnit::Candela => value,
                PowerUnit::Nit if r > 0.0 => value * PI * r * r,
                PowerUnit::Nit => value,
                PowerUnit::Lumen | PowerUnit::Lux => value / (2.0 * PI * (1.0 - cos_outer)).max(1.0e-6),
            };
            let cd = match with_ies.then(|| ies_amount(l, value, r)).flatten() {
                Some((amount, scale)) => {
                    ies_scale = Some(scale);
                    amount
                }
                None => cd,
            };
            (RenderLightShape::Spot { position: world.point(Vec3::ZERO), direction: dir, radius: r, cos_inner, cos_outer }, cd)
        }
        LightShape::Sun { angular_diameter } => {
            let half = angular_diameter * 0.5;
            let lux = match l.unit {
                PowerUnit::Nit => value * 2.0 * PI * (1.0 - half.cos()),
                _ => value,
            };
            (RenderLightShape::Sun { direction: dir, cos_half_angle: half.cos() }, lux)
        }
    };
    if !amount.is_finite() || amount <= 0.0 || colour.is_black() {
        return None;
    }
    let ies = ies_scale.zip(l.ies).map(|(scale, r)| {
        let (x, y, z) = ies_axes(world);
        RenderIes { profile: 0, scale, rotation: r.rotation, x, y, z }
    });
    Some(RenderLight {
        shape,
        emission: colour * (amount * SCENE_UNITS_PER_NIT),
        camera: l.camera,
        diffuse: l.diffuse,
        specular: l.specular,
        shadows: l.shadows,
        two_sided: l.two_sided,
        node,
        spread_exponent,
        edge_softness,
        ies,
        links: None,
        kelvin: match l.colour {
            LightColour::Kelvin { kelvin } => Some(kelvin.clamp(1667.0, 25000.0)),
            LightColour::Rgb { .. } => None,
        },
    })
}

fn area_nits(unit: PowerUnit, value: f32, emitting_area: f32) -> f32 {
    if emitting_area <= 0.0 {
        return 0.0;
    }
    match unit {
        PowerUnit::Nit => value,
        PowerUnit::Candela => value / emitting_area,
        PowerUnit::Lumen | PowerUnit::Lux => value / (PI * emitting_area),
    }
}

type PartItem = (MeshKey, Option<MaterialKey>, Transform, u8, Option<Rgb>, NodeId);

/// Resolves world transforms and inherited visibility into an immutable snapshot.
pub fn flatten(doc: &Document) -> Arc<RenderSnapshot> {
    let mut materials: Vec<RenderMaterial> = Vec::with_capacity(doc.materials().len() + 1);
    let mut material_index: BTreeMap<MaterialKey, MaterialId> = BTreeMap::new();
    let mut table = TextureTable::new(doc.textures());
    for (k, m) in doc.materials() {
        material_index.insert(*k, MaterialId::from_index(materials.len()));
        let program = compile_material(m, &mut table).unwrap_or_else(|_| Program::constant(base_inputs(&m.params)));
        materials.push(RenderMaterial { key: *k, name: m.name.clone(), params: m.params, program: Arc::new(program) });
    }
    let mut textures = table.list;
    let default_material = MaterialId::from_index(materials.len());
    let params = SurfaceParams::default();
    let program = Arc::new(Program::constant(base_inputs(&params)));
    materials.push(RenderMaterial { key: MaterialKey::NONE, name: "Default".into(), params, program });

    let mut parts: Vec<PartItem> = Vec::new();
    let mut lights = Vec::new();
    let mut light_docs: Vec<Light> = Vec::new();
    let mut cut_nodes = Vec::new();
    let mut stack: Vec<(NodeId, Transform, u8)> =
        doc.roots().iter().rev().map(|r| (*r, Transform::IDENTITY, RayVisibility::MASK_ALL)).collect();
    let mut guard = 0usize;
    while let Some((id, parent, mask)) = stack.pop() {
        guard += 1;
        if guard > doc.nodes().len() * 2 + 16 {
            break;
        }
        let Some(node) = doc.node(id) else { continue };
        if !node.visible {
            continue;
        }
        let local = node.transform.to_transform().unwrap_or(Transform::IDENTITY);
        let world = parent.compose(&local);
        let mask = mask & node.rays.to_mask();
        match &node.kind {
            NodeKind::Group => {}
            NodeKind::Part { mesh, material } => parts.push((*mesh, *material, world, mask, node.colour, id)),
            NodeKind::Light { light: l } => {
                if let Some(rl) = light(&world, l, id, ies_applies(doc, l)) {
                    lights.push(rl);
                    light_docs.push(l.clone());
                }
            }
            NodeKind::Cutaway { cutaway } => {
                if cutaway.enabled {
                    cut_nodes.push((id, world, cutaway.clone()));
                }
            }
        }
        stack.extend(node.children.iter().rev().map(|c| (*c, world, mask)));
    }

    let mut mesh_index: BTreeMap<MeshKey, MeshId> = BTreeMap::new();
    for (k, _, _, _, _, _) in &parts {
        if doc.mesh(*k).is_some_and(|m| m.triangle_count() > 0 || m.is_strands()) {
            mesh_index.insert(*k, MeshId::INVALID);
        }
    }
    let mut meshes = Vec::with_capacity(mesh_index.len());
    let mut mesh_keys = Vec::with_capacity(mesh_index.len());
    for (k, slot) in mesh_index.iter_mut() {
        if let Some(m) = doc.mesh(*k) {
            *slot = MeshId::from_index(meshes.len());
            meshes.push(Arc::clone(m));
            mesh_keys.push(*k);
        }
    }

    let mut instances = Vec::with_capacity(parts.len());
    let mut bounds = Aabb::EMPTY;
    let mut instance_of: BTreeMap<NodeId, u32> = BTreeMap::new();
    for (mk, mat, world, rays, tint, node) in parts {
        let Some(mesh) = mesh_index.get(&mk).copied() else { continue };
        let material = mat.and_then(|m| material_index.get(&m).copied()).unwrap_or(default_material);
        let b = world.aabb(&meshes[mesh.index()].bounds());
        bounds = bounds.union(&b);
        instance_of.insert(node, instances.len() as u32);
        instances.push(Instance {
            mesh,
            material,
            transform: world,
            flips_winding: world.swaps_handedness(),
            rays,
            tint,
            bounds: b,
            node,
            motion: Vec::new(),
        });
    }

    let mut cutaways = Vec::with_capacity(cut_nodes.len());
    for (node, transform, c) in cut_nodes {
        let mut affected = Vec::new();
        for t in &c.targets {
            for n in doc.subtree(*t) {
                if let Some(i) = instance_of.get(&n) {
                    affected.push(*i);
                }
            }
        }
        affected.sort_unstable();
        affected.dedup();
        if !c.targets.is_empty() && affected.is_empty() {
            continue;
        }
        cutaways.push(RenderCutaway { transform, shape: c.shape, cap: c.cap, instances: affected, node, invert: c.invert });
    }

    let lighting = crate::lighting::snapshot::build(doc, &mut lights, &light_docs, &instances, &mut textures);
    let part_names = if doc.render_settings().passes.contains(crate::settings::PassKind::CryptoObject) {
        instances.iter().map(|i| doc.node(i.node).map(|n| n.name.clone()).unwrap_or_default()).collect()
    } else {
        Vec::new()
    };
    let fibres = crate::fibres::build(&meshes, &instances, &materials, default_material.index());

    Arc::new(RenderSnapshot {
        meshes,
        mesh_keys,
        instances,
        materials,
        default_material,
        textures,
        lights,
        cutaways,
        environment: doc.environment().clone(),
        ground: *doc.ground(),
        camera: camera(doc),
        render: *doc.render_settings(),
        part_names,
        image: *doc.image_style(),
        bounds,
        lighting,
        fibres,
    })
}
