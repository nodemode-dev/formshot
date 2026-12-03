use super::{env_to_world, Backplate, BackgroundImage, BackplateFit, LightLinks, PinShape};
use crate::document::Document;
use crate::node::{Light, LightShape};
use crate::snapshot::{Instance, RenderLight, RenderTexture, SCENE_UNITS_PER_NIT};
use fsh_core::{NodeId, Rgb, TextureKey, Transform, Vec3};
use fsh_materials::ColourSpace;
use std::collections::BTreeSet;

/// How an IES lamp's `emission` turns into intensity: `I = emission * D * scale` (section 1.3 of the lighting seams).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RenderIesScale {
    /// `emission` is the peak intensity: scale 1.
    Peak,
    /// `emission` is the total flux: scale `1 / flux_per_peak`.
    Flux,
    /// `emission` multiplies the file's own candela: scale `peak_candela`.
    File,
}

/// The IES profile of a point or spot lamp.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RenderIes {
    /// Index into `RenderLighting::ies`.
    pub profile: u32,
    /// How `emission` is scaled.
    pub scale: RenderIesScale,
    /// Turn of the profile about the axis, radians.
    pub rotation: f32,
    /// World unit vector of the light's local +X (photometric C = 0).
    pub x: Vec3,
    /// World unit vector of the light's local +Y (C = 90 degrees).
    pub y: Vec3,
    /// World unit vector of the light's local +Z; the light emits along `-z` (gamma = 0).
    pub z: Vec3,
}

/// An IES file the renderers need, by its texture's path.
#[derive(Clone, Debug, PartialEq)]
pub struct RenderIesProfile {
    /// Document texture it came from (the first, when several share the file).
    pub key: TextureKey,
    /// File path, or `fshot:textures/...` for a file embedded in the project.
    pub path: String,
}

/// A set of snapshot instances: bit `i % 32` of word `i / 32` is instance `i`.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct InstanceMask {
    /// `ceil(instance count / 32)` words.
    pub words: Vec<u32>,
}

impl InstanceMask {
    /// True when instance `i` is in the set.
    pub fn contains(&self, i: usize) -> bool {
        self.words.get(i / 32).is_some_and(|w| w >> (i % 32) & 1 == 1)
    }
}

/// Resolved linking of one light; `None` stands for every instance.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct RenderLightLinks {
    /// Instances the light lights.
    pub lit: Option<InstanceMask>,
    /// Instances whose geometry blocks the light's shadow rays.
    pub casts: Option<InstanceMask>,
}

/// An enabled environment pin in world space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RenderPin {
    /// Unit direction toward the pin's centre.
    pub direction: Vec3,
    /// Unit tangent (width axis), roll applied.
    pub tangent: Vec3,
    /// Unit bitangent (height axis), roll applied.
    pub bitangent: Vec3,
    /// Round (true) or rectangular.
    pub disc: bool,
    /// Half the angular width (disc: half the diameter), radians.
    pub half_width: f32,
    /// Half the angular height (disc: half the diameter), radians.
    pub half_height: f32,
    /// Fade share 0..1.
    pub softness: f32,
    /// Scene-linear radiance inside the outline.
    pub radiance: Rgb,
    /// Seen by camera rays.
    pub camera: bool,
}

/// The finite dome in world space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RenderDome {
    /// Centre of the dome sphere, on the ground under the origin.
    pub centre: Vec3,
    /// Radius.
    pub radius: f32,
    /// Projection centre.
    pub projection: Vec3,
    /// The lower half is a flat floor at the centre's height.
    pub ground: bool,
}

/// The enabled backplate.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RenderBackplate {
    /// Index into `RenderSnapshot::textures`.
    pub texture: u32,
    /// Placement.
    pub fit: BackplateFit,
    /// Multiplier.
    pub intensity: f32,
}

/// The enabled background image.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RenderBackgroundImage {
    /// Index into `RenderSnapshot::textures`.
    pub texture: u32,
    /// World turn about +Y (environment rotation plus the image's own), radians.
    pub rotation: f32,
    /// Multiplier.
    pub intensity: f32,
    /// Also seen by pure-specular chains from the camera.
    pub reflections: bool,
}

/// Lighting data beyond the lamps; `Default` (all empty) for documents that use none of it.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct RenderLighting {
    /// IES files to load, deduplicated by path; `RenderIes::profile` indexes this.
    pub ies: Vec<RenderIesProfile>,
    /// Link sets; `RenderLight::links` indexes this.
    pub links: Vec<RenderLightLinks>,
    /// Enabled pins in document order.
    pub pins: Vec<RenderPin>,
    /// The finite dome.
    pub dome: Option<RenderDome>,
    /// The backplate, when enabled and its texture exists.
    pub backplate: Option<RenderBackplate>,
    /// The background image, when enabled and its texture exists.
    pub background_image: Option<RenderBackgroundImage>,
}

/// World axes of a light for its IES profile.
pub(crate) fn ies_axes(world: &Transform) -> (Vec3, Vec3, Vec3) {
    let z = world.vector(Vec3::Z).normalize_or(Vec3::Z);
    let x0 = world.vector(Vec3::X);
    let x = (x0 - z * x0.dot(z)).normalize_or(fsh_core::math::orthonormal_basis(z).0);
    let y = z.cross(x).normalize_or(Vec3::Y);
    (x, y, z)
}

/// True when a light's IES profile applies: a point or spot light whose texture the document holds.
pub(crate) fn ies_applies(doc: &Document, l: &Light) -> bool {
    matches!(l.shape, LightShape::Point { .. } | LightShape::Spot { .. })
        && l.ies.is_some_and(|r| doc.textures().contains_key(&r.texture))
}

fn subtree_set(doc: &Document, ids: &[NodeId]) -> BTreeSet<NodeId> {
    ids.iter().flat_map(|id| doc.subtree(*id)).collect()
}

fn mask(instances: &[Instance], take: impl Fn(NodeId) -> bool) -> InstanceMask {
    let mut words = vec![0u32; instances.len().div_ceil(32)];
    for (i, inst) in instances.iter().enumerate() {
        if take(inst.node) {
            words[i / 32] |= 1 << (i % 32);
        }
    }
    InstanceMask { words }
}

fn side(doc: &Document, instances: &[Instance], include: &[NodeId], exclude: &[NodeId]) -> Option<InstanceMask> {
    if include.is_empty() && exclude.is_empty() {
        return None;
    }
    let inc = subtree_set(doc, include);
    let exc = subtree_set(doc, exclude);
    Some(mask(instances, |n| (include.is_empty() || inc.contains(&n)) && !exc.contains(&n)))
}

/// Instance masks of one light's links.
pub fn resolve_links(doc: &Document, instances: &[Instance], links: &LightLinks) -> RenderLightLinks {
    RenderLightLinks {
        lit: side(doc, instances, &links.include, &links.exclude),
        casts: side(doc, instances, &links.shadow_include, &links.shadow_exclude),
    }
}

fn picture_space(doc: &Document, key: TextureKey) -> ColourSpace {
    let t = &doc.textures()[&key];
    if let Some(cs) = t.colour_space.as_deref().and_then(ColourSpace::parse) {
        return cs;
    }
    let p = t.path.to_ascii_lowercase();
    if p.ends_with(".hdr") || p.ends_with(".exr") {
        ColourSpace::Linear
    } else {
        ColourSpace::Srgb
    }
}

fn picture(doc: &Document, textures: &mut Vec<RenderTexture>, key: TextureKey) -> Option<u32> {
    let path = &doc.textures().get(&key)?.path;
    let cs = picture_space(doc, key);
    if let Some(i) = textures.iter().position(|r| r.path == *path && r.colour_space == cs) {
        return Some(i as u32);
    }
    textures.push(RenderTexture { key, path: path.clone(), colour_space: cs, mipmaps: false });
    Some(textures.len() as u32 - 1)
}

fn pins(doc: &Document) -> Vec<RenderPin> {
    let env = doc.environment();
    let mut out = Vec::new();
    for p in env.pins.iter().filter(|p| p.enabled) {
        let d = match p.direction {
            super::PinDirection::LatLong { .. } => env_to_world(p.unit_direction(), env.rotation),
            super::PinDirection::World { .. } => p.unit_direction(),
        }
        .normalize_or(Vec3::Y);
        let t = if d.cross(Vec3::Y).length() < 1.0e-6 { Vec3::X } else { Vec3::Y.cross(d).normalize_or(Vec3::X) };
        let b = d.cross(t).normalize_or(Vec3::Z);
        let (sr, cr) = p.roll.sin_cos();
        let (hw, hh, disc) = match p.shape {
            PinShape::Disc { diameter } => (diameter * 0.5, diameter * 0.5, true),
            PinShape::Rect { width, height } => (width * 0.5, height * 0.5, false),
        };
        let radiance = p.colour.normalised() * (p.intensity.max(0.0) * SCENE_UNITS_PER_NIT);
        out.push(RenderPin {
            direction: d,
            tangent: t * cr + b * sr,
            bitangent: b * cr - t * sr,
            disc,
            half_width: hw,
            half_height: hh,
            softness: p.softness.clamp(0.0, 1.0),
            radiance,
            camera: p.camera,
        });
    }
    out
}

fn backplate(doc: &Document, textures: &mut Vec<RenderTexture>, b: &Backplate) -> Option<RenderBackplate> {
    if !b.enabled {
        return None;
    }
    let texture = picture(doc, textures, b.texture)?;
    Some(RenderBackplate { texture, fit: b.fit, intensity: b.intensity })
}

fn background(doc: &Document, textures: &mut Vec<RenderTexture>, b: &BackgroundImage) -> Option<RenderBackgroundImage> {
    if !b.enabled {
        return None;
    }
    let texture = picture(doc, textures, b.texture)?;
    let rotation = doc.environment().rotation + b.rotation;
    Some(RenderBackgroundImage { texture, rotation, intensity: b.intensity, reflections: b.reflections })
}

/// Fills IES profile indices and link sets of the flattened lamps (`docs[i]` is the light behind `lights[i]`), and
/// resolves pins, the dome, the backplate and the background image; pictures are appended to `textures`.
pub(crate) fn build(
    doc: &Document,
    lights: &mut [RenderLight],
    docs: &[Light],
    instances: &[Instance],
    textures: &mut Vec<RenderTexture>,
) -> RenderLighting {
    let mut out = RenderLighting::default();
    for (rl, l) in lights.iter_mut().zip(docs) {
        if let (Some(ies), Some(r)) = (rl.ies.as_mut(), l.ies) {
            let path = &doc.textures()[&r.texture].path;
            ies.profile = match out.ies.iter().position(|p| p.path == *path) {
                Some(i) => i as u32,
                None => {
                    out.ies.push(RenderIesProfile { key: r.texture, path: path.clone() });
                    out.ies.len() as u32 - 1
                }
            };
        }
        if !l.links.is_empty() {
            out.links.push(resolve_links(doc, instances, &l.links));
            rl.links = Some(out.links.len() as u32 - 1);
        }
    }
    out.pins = pins(doc);
    let env = doc.environment();
    out.dome = env.dome.map(|d| {
        let centre = Vec3::new(0.0, doc.ground().height, 0.0);
        RenderDome { centre, radius: d.radius, projection: centre + Vec3::new(0.0, d.height, 0.0), ground: d.ground }
    });
    out.backplate = env.backplate.as_ref().and_then(|b| backplate(doc, textures, b));
    out.background_image = env.background_image.as_ref().and_then(|b| background(doc, textures, b));
    out
}
