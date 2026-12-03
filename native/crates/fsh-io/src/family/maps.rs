use fsh_scene::TextureRole;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

/// Picture extensions FormSurface writes maps in.
pub const MAP_EXTENSIONS: [&str; 8] = ["png", "tif", "tiff", "exr", "hdr", "jpg", "jpeg", "psd"];

const SRGB: &str = "srgb";
const LINEAR: &str = "linear";

struct Known {
    name: &'static str,
    source: &'static str,
    role: TextureRole,
    colour: bool,
}

const fn k(name: &'static str, source: &'static str, role: TextureRole, colour: bool) -> Known {
    Known { name, source, role, colour }
}

use TextureRole::{BaseColour, Bump, Emission, Metalness, Normal, OcclusionRoughnessMetalness as Orm, Opacity, Other, Roughness};

const KNOWN: &[Known] = &[
    k("basecolor", "basecolor", BaseColour, true),
    k("baseColor", "basecolor", BaseColour, true),
    k("BaseColor", "basecolor", BaseColour, true),
    k("BaseMap", "basecolor", BaseColour, true),
    k("albedo", "basecolor", BaseColour, true),
    k("diffuseColor", "basecolor", BaseColour, true),
    k("Albedo", "diffuse", BaseColour, true),
    k("Diffuse", "diffuse", BaseColour, true),
    k("roughness", "roughness", Roughness, false),
    k("Roughness", "roughness", Roughness, false),
    k("SpecularRoughness", "roughness", Roughness, false),
    k("metallic", "metallic", Metalness, false),
    k("Metallic", "metallic", Metalness, false),
    k("Metalness", "metallic", Metalness, false),
    k("height", "height", Bump, false),
    k("Height", "height", Bump, false),
    k("displacement", "height", Bump, false),
    k("normal", "normal_gl", Normal, false),
    k("Normal", "normal_gl", Normal, false),
    k("occlusionRoughnessMetallic", "ao_roughness_metallic", Orm, false),
    k("OcclusionRoughnessMetallic", "ao_roughness_metallic", Orm, false),
    k("orm", "ao_roughness_metallic", Orm, false),
    k("opacity", "opacity", Opacity, false),
    k("emissive", "emissive", Emission, true),
    k("Emissive", "emissive", Emission, true),
    k("ambient_occlusion", "ao", Other, false),
    k("occlusion", "ao", Other, false),
    k("Occlusion", "ao", Other, false),
    k("AO", "ao", Other, false),
    k("ambient_occlusion_high", "ao_high", Other, false),
    k("height_high", "height_high", Other, false),
    k("MaskMap", "metallic_ao_smoothness", Other, false),
    k("MetallicSmoothness", "metallic_smoothness", Other, false),
    k("SpecularSmoothness", "specular_smoothness", Other, true),
    k("Specular", "specular", Other, true),
    k("Glossiness", "smoothness", Other, false),
    k("curvature", "curvature", Other, false),
    k("thickness", "thickness", Other, false),
    k("position", "position", Other, false),
    k("world_normal", "world_normal", Other, false),
    k("bent_normal", "bent_normal", Other, false),
    k("normal_baked", "normal_baked", Other, false),
    k("id", "id", Other, false),
];

/// One map file of a map set, with what it drives.
#[derive(Clone, Debug, PartialEq)]
pub struct MapRef {
    /// Absolute path.
    pub path: PathBuf,
    /// File name.
    pub file: String,
    /// The map's name as written in the file name ("basecolor", "BaseColor", "OcclusionRoughnessMetallic").
    pub map: String,
    /// What FormSurface packed into it: basecolor, diffuse, roughness, metallic, height, normal_gl, normal_dx,
    /// ao_roughness_metallic, metallic_ao_smoothness, ao, opacity, emissive, or the map's own name.
    pub source: String,
    /// The texture slot role in FormShot's document.
    pub role: TextureRole,
    /// "srgb" for colour maps in 8 and 16 bit files, "linear" for data maps and float files.
    pub colour_space: &'static str,
    /// UV set (FormSurface paints UV0; its uv_channel 1 export is not told apart by the files).
    pub uv_set: u32,
    /// Texture set (material) name; empty when the folder holds one set.
    pub texture_set: String,
    /// UDIM tile, for tiled sets.
    pub udim: Option<u32>,
    /// File extension, lower case.
    pub format: String,
}

impl MapRef {
    /// The map as JSON.
    pub fn to_json(&self) -> Value {
        json!({
            "path": self.path.to_string_lossy(), "file": self.file, "map": self.map, "source": self.source,
            "role": role_name(self.role), "colour_space": self.colour_space, "uv_set": self.uv_set,
            "texture_set": self.texture_set, "udim": self.udim, "format": self.format,
        })
    }
}

/// The document's name for a texture role.
pub fn role_name(role: TextureRole) -> &'static str {
    match role {
        BaseColour => "base_colour",
        Roughness => "roughness",
        Metalness => "metalness",
        Normal => "normal",
        Bump => "bump",
        Opacity => "opacity",
        Emission => "emission",
        Orm => "occlusion_roughness_metalness",
        Other => "other",
    }
}

fn is_map_file(path: &Path) -> bool {
    path.is_file()
        && path
            .extension()
            .and_then(|e| e.to_str())
            .is_some_and(|e| MAP_EXTENSIONS.iter().any(|m| e.eq_ignore_ascii_case(m)))
}

fn split_udim(name: &str) -> (&str, Option<u32>) {
    if let Some((rest, tile)) = name.rsplit_once('.') {
        if tile.len() == 4 && tile.bytes().all(|b| b.is_ascii_digit()) {
            if let Ok(n) = tile.parse::<u32>() {
                if (1001..=1999).contains(&n) {
                    return (rest, Some(n));
                }
            }
        }
    }
    (name, None)
}

fn known_for(rest: &str) -> Option<(&'static Known, String)> {
    let mut order: Vec<&Known> = KNOWN.iter().collect();
    order.sort_by_key(|k| std::cmp::Reverse(k.name.len()));
    let pick = |exact: bool| {
        order.iter().copied().find_map(|k| {
            let same = |a: &str, b: &str| if exact { a == b } else { a.eq_ignore_ascii_case(b) };
            if same(rest, k.name) {
                return Some((k, String::new()));
            }
            let cut = rest.len().checked_sub(k.name.len() + 1)?;
            let (head, tail) = (rest.get(..cut)?, rest.get(cut..)?);
            (tail.starts_with('_') && same(&tail[1..], k.name) && !head.is_empty()).then(|| (k, head.to_string()))
        })
    };
    pick(true).or_else(|| pick(false))
}

/// Cleans a material name the way FormSurface names a texture set's files (letters, digits, dash, underscore).
pub fn set_name(material: &str) -> String {
    material.chars().map(|c| if c.is_ascii_alphanumeric() || c == '-' || c == '_' { c } else { '_' }).collect()
}

/// Reads the maps in a FormSurface export folder: `<stem>_[<set>_]<map>[.<udim>].<ext>`. Files that name no known
/// map are skipped. The unreal template's `Normal` is DirectX (green down), every other normal OpenGL.
pub fn read_maps(folder: &Path, stem: &str) -> Vec<MapRef> {
    let Ok(dir) = std::fs::read_dir(folder) else { return Vec::new() };
    let mut files: Vec<PathBuf> = dir.filter_map(|e| e.ok().map(|e| e.path())).filter(|p| is_map_file(p)).collect();
    files.sort();
    let mut maps = Vec::new();
    for path in files {
        let Some(file) = path.file_name().and_then(|n| n.to_str()).map(str::to_string) else { continue };
        let ext = path.extension().and_then(|e| e.to_str()).unwrap_or("").to_ascii_lowercase();
        let base = &file[..file.len() - ext.len() - 1];
        let (base, udim) = split_udim(base);
        let prefix = format!("{stem}_");
        let rest = base.strip_prefix(prefix.as_str()).unwrap_or(base);
        let Some((known, texture_set)) = known_for(rest) else { continue };
        let float = matches!(ext.as_str(), "exr" | "hdr");
        let map = rest[rest.len() - known.name.len()..].to_string();
        maps.push(MapRef {
            path: path.canonicalize().unwrap_or(path.clone()),
            file,
            map,
            source: known.source.to_string(),
            role: known.role,
            colour_space: if known.colour && !float { SRGB } else { LINEAR },
            uv_set: 0,
            texture_set,
            udim,
            format: ext,
        });
    }
    let unreal = maps.iter().any(|m| m.map == "OcclusionRoughnessMetallic");
    for m in maps.iter_mut().filter(|m| m.map == "Normal" && unreal) {
        m.source = "normal_dx".into();
    }
    maps
}

/// The texture sets the maps name, in file order; one empty name when the folder holds a single set.
pub fn texture_sets(maps: &[MapRef]) -> Vec<String> {
    let mut sets: Vec<String> = Vec::new();
    for m in maps {
        if !sets.contains(&m.texture_set) {
            sets.push(m.texture_set.clone());
        }
    }
    sets
}

/// The template a set of map names matches, when it matches one of FormSurface's built-in templates.
pub fn template_of(maps: &[MapRef]) -> Option<&'static str> {
    let has = |n: &str| maps.iter().any(|m| m.map == n);
    Some(if has("OcclusionRoughnessMetallic") {
        "unreal"
    } else if has("occlusionRoughnessMetallic") {
        "gltf"
    } else if has("MaskMap") {
        "unity_hdrp"
    } else if has("MetallicSmoothness") {
        "unity_urp"
    } else if has("SpecularSmoothness") {
        "unity_standard_specular"
    } else if has("orm") {
        "godot"
    } else if has("diffuseColor") {
        "usd"
    } else if has("Glossiness") {
        "spec_gloss"
    } else if has("SpecularRoughness") {
        "arnold"
    } else if has("basecolor") {
        "pbr"
    } else if has("BaseColor") && has("AO") {
        "sketchfab"
    } else if has("BaseColor") {
        "blender"
    } else {
        return None;
    })
}
