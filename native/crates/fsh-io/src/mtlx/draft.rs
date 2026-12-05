use fsh_scene::fsh_materials::ColourSpace;
use fsh_scene::{Channel, MapProjection, MaterialInput, SurfaceParams, TextureRole, TextureSlot};
use serde_json::{json, Value};
use std::path::PathBuf;

/// Where a map's pixels are: a file, or a member of a ZIP archive.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum MapSource {
    /// An image file (absolute when the reader could make it so).
    File(PathBuf),
    /// A member of a ZIP archive.
    Member {
        /// The archive.
        archive: PathBuf,
        /// The member's path inside it.
        member: String,
    },
}

impl MapSource {
    /// The file or member name without folders.
    pub fn file_name(&self) -> String {
        let full = match self {
            MapSource::File(p) => p.to_string_lossy().into_owned(),
            MapSource::Member { member, .. } => member.clone(),
        };
        full.rsplit(['/', '\\']).next().unwrap_or(&full).to_string()
    }

    /// The path for reports: the file, or `archive!member`.
    pub fn display(&self) -> String {
        match self {
            MapSource::File(p) => p.to_string_lossy().into_owned(),
            MapSource::Member { archive, member } => format!("{}!{member}", archive.to_string_lossy()),
        }
    }

    /// True when the file exists (members were listed by the archive, so they count as present).
    pub fn exists(&self) -> bool {
        match self {
            MapSource::File(p) => p.is_file(),
            MapSource::Member { archive, .. } => archive.is_file(),
        }
    }

    /// Lower-case extension of the file or member.
    pub fn extension(&self) -> String {
        let name = self.file_name();
        name.rsplit_once('.').map(|(_, e)| e.to_ascii_lowercase()).unwrap_or_default()
    }
}

/// One image driving one material input (or kept with the material when `input` is `None`, as occlusion is).
#[derive(Clone, Debug, PartialEq)]
pub struct MapBinding {
    /// The input driven; `None` keeps the image with the material without driving anything.
    pub input: Option<MaterialInput>,
    /// Where the pixels are.
    pub source: MapSource,
    /// The file name as the source wrote it.
    pub file: String,
    /// The document texture role.
    pub role: TextureRole,
    /// How the image's values are read.
    pub colour_space: ColourSpace,
    /// Projection, transform, channel, range, inversion, factor, strength and filtering; `texture` is filled in
    /// when the material is added to a document.
    pub slot: TextureSlot,
}

impl MapBinding {
    /// The binding as JSON for probes.
    pub fn to_json(&self) -> Value {
        let s = &self.slot;
        json!({
            "input": self.input.map(MaterialInput::name),
            "file": self.file,
            "path": self.source.display(),
            "exists": self.source.exists(),
            "role": role_name(self.role),
            "colour_space": colour_space_name(self.colour_space),
            "channel": channel_name(s.channel),
            "projection": projection_name(&s.projection),
            "scale": s.transform.scale,
            "offset": s.transform.offset,
            "rotation": s.transform.rotation,
            "invert": s.invert,
            "range": s.range,
            "multiply": s.multiply,
            "strength": s.strength,
            "flip_y": s.flip_y,
        })
    }
}

/// A material ready to be added to a document, read from a MaterialX document or a texture set: parameters by
/// OpenPBR name (FormShot's `SurfaceParams`), the images that drive inputs, and what could not be carried over.
#[derive(Clone, Debug, PartialEq)]
pub struct MaterialDraft {
    /// Material name.
    pub name: String,
    /// The source's surface model (open_pbr_surface, standard_surface, UsdPreviewSurface, gltf_pbr) or
    /// `texture_set`.
    pub model: String,
    /// FormShot material type id.
    pub type_id: String,
    /// Surface parameters, colours in ACEScg.
    pub params: SurfaceParams,
    /// OpenPBR parameter names the source set (by value or by image).
    pub given: Vec<String>,
    /// Images, in input order.
    pub maps: Vec<MapBinding>,
    /// What was approximated, dropped or not found.
    pub warnings: Vec<String>,
}

impl MaterialDraft {
    /// The draft as JSON for probes: name, model, type, the given parameters with their values, maps, warnings.
    pub fn to_json(&self) -> Value {
        let all = serde_json::to_value(self.params).unwrap_or(Value::Null);
        let params: serde_json::Map<String, Value> =
            self.given.iter().filter_map(|k| all.get(k).map(|v| (k.clone(), v.clone()))).collect();
        json!({
            "name": self.name,
            "model": self.model,
            "type": self.type_id,
            "params": params,
            "maps": self.maps.iter().map(MapBinding::to_json).collect::<Vec<_>>(),
            "warnings": self.warnings,
        })
    }

    /// Notes a parameter name as given by the source, once.
    pub fn give(&mut self, name: &str) {
        if !self.given.iter().any(|g| g == name) {
            self.given.push(name.to_string());
        }
    }
}

/// FormShot's type for finished parameters, by the rule the model importers use: mostly transmissive is glass,
/// mostly metallic is metal, anything else generic.
pub fn type_for(p: &SurfaceParams) -> &'static str {
    if p.transmission_weight > 0.5 {
        "glass"
    } else if p.base_metalness > 0.5 {
        "metal"
    } else {
        "generic"
    }
}

/// The document's name for a texture role.
pub fn role_name(role: TextureRole) -> &'static str {
    crate::family::role_name(role)
}

/// The colour space name a document texture reference carries.
pub fn colour_space_name(c: ColourSpace) -> &'static str {
    match c {
        ColourSpace::Srgb => "srgb",
        ColourSpace::Linear => "linear",
        ColourSpace::Acescg => "acescg",
        ColourSpace::Data => "data",
    }
}

fn channel_name(c: Channel) -> &'static str {
    match c {
        Channel::Rgb => "rgb",
        Channel::R => "r",
        Channel::G => "g",
        Channel::B => "b",
        Channel::A => "a",
        Channel::Luminance => "luminance",
    }
}

fn projection_name(p: &MapProjection) -> &'static str {
    match p {
        MapProjection::Uv { .. } => "uv",
        MapProjection::Box { .. } => "triplanar",
        MapProjection::Planar => "planar",
        MapProjection::Cylindrical => "cylindrical",
        MapProjection::Spherical => "spherical",
    }
}

/// Clamps every parameter into the range `SurfaceParams::validate` accepts (non-finite values take the default).
pub fn clamp_params(p: &mut SurfaceParams) {
    let d = SurfaceParams::default();
    let f = |v: f32, lo: f32, hi: f32, def: f32| if v.is_finite() { v.clamp(lo, hi) } else { def };
    let c = |v: fsh_core::Rgb, hi: f32, def: fsh_core::Rgb| {
        if v.r.is_finite() && v.g.is_finite() && v.b.is_finite() {
            fsh_core::Rgb::new(v.r.clamp(0.0, hi), v.g.clamp(0.0, hi), v.b.clamp(0.0, hi))
        } else {
            def
        }
    };
    p.base_weight = f(p.base_weight, 0.0, 1.0, d.base_weight);
    p.base_metalness = f(p.base_metalness, 0.0, 1.0, d.base_metalness);
    p.base_diffuse_roughness = f(p.base_diffuse_roughness, 0.0, 1.0, d.base_diffuse_roughness);
    p.specular_weight = f(p.specular_weight, 0.0, 1.0, d.specular_weight);
    p.specular_roughness = f(p.specular_roughness, 0.0, 1.0, d.specular_roughness);
    p.specular_roughness_anisotropy = f(p.specular_roughness_anisotropy, 0.0, 1.0, d.specular_roughness_anisotropy);
    p.transmission_weight = f(p.transmission_weight, 0.0, 1.0, d.transmission_weight);
    p.transmission_dispersion_scale = f(p.transmission_dispersion_scale, 0.0, 1.0, d.transmission_dispersion_scale);
    p.subsurface_weight = f(p.subsurface_weight, 0.0, 1.0, d.subsurface_weight);
    p.coat_weight = f(p.coat_weight, 0.0, 1.0, d.coat_weight);
    p.coat_roughness = f(p.coat_roughness, 0.0, 1.0, d.coat_roughness);
    p.coat_darkening = f(p.coat_darkening, 0.0, 1.0, d.coat_darkening);
    p.fuzz_weight = f(p.fuzz_weight, 0.0, 1.0, d.fuzz_weight);
    p.fuzz_roughness = f(p.fuzz_roughness, 0.0, 1.0, d.fuzz_roughness);
    p.thin_film_weight = f(p.thin_film_weight, 0.0, 1.0, d.thin_film_weight);
    p.geometry_opacity = f(p.geometry_opacity, 0.0, 1.0, d.geometry_opacity);
    p.specular_ior = f(p.specular_ior, 1.0, 4.0, d.specular_ior);
    p.coat_ior = f(p.coat_ior, 1.0, 3.0, d.coat_ior);
    p.thin_film_ior = f(p.thin_film_ior, 1.0, 3.0, d.thin_film_ior);
    p.thin_film_thickness = f(p.thin_film_thickness, 0.0, 10.0, d.thin_film_thickness);
    p.transmission_dispersion_abbe_number = f(p.transmission_dispersion_abbe_number, 1.0, 200.0, d.transmission_dispersion_abbe_number);
    p.transmission_depth = f(p.transmission_depth, 0.0, f32::MAX, d.transmission_depth);
    p.subsurface_radius = f(p.subsurface_radius, 0.0, f32::MAX, d.subsurface_radius);
    p.emission_luminance = f(p.emission_luminance, 0.0, f32::MAX, d.emission_luminance);
    p.transmission_scatter_anisotropy = f(p.transmission_scatter_anisotropy, -1.0, 1.0, 0.0);
    p.subsurface_scatter_anisotropy = f(p.subsurface_scatter_anisotropy, -1.0, 1.0, 0.0);
    p.base_color = c(p.base_color, 1.0, d.base_color);
    p.specular_color = c(p.specular_color, 1.0, d.specular_color);
    p.transmission_color = c(p.transmission_color, 1.0, d.transmission_color);
    p.subsurface_color = c(p.subsurface_color, 1.0, d.subsurface_color);
    p.subsurface_radius_scale = c(p.subsurface_radius_scale, 1.0e3, d.subsurface_radius_scale);
    p.coat_color = c(p.coat_color, 1.0, d.coat_color);
    p.fuzz_color = c(p.fuzz_color, 1.0, d.fuzz_color);
    p.emission_color = c(p.emission_color, 1.0e3, d.emission_color);
    p.transmission_scatter = c(p.transmission_scatter, 1.0e3, d.transmission_scatter);
}
