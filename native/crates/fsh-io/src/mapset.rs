//! PBR texture sets: a folder or ZIP of maps whose file names say their roles, read into one material (0.12.0).

use crate::error::{IoError, Result};
use crate::mtlx::{clamp_params, MapBinding, MapSource, MaterialDraft};
use crate::zip::{is_zip, Zip};
use fsh_scene::fsh_materials::ColourSpace;
use fsh_scene::{Channel, CoordSpace, MapProjection, MaterialInput, SurfaceParams, TextureRole, TextureSlot, UvTransform};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

/// Picture extensions considered maps.
pub const IMAGE_EXTENSIONS: [&str; 11] = ["png", "jpg", "jpeg", "exr", "hdr", "tif", "tiff", "tga", "bmp", "webp", "psd"];

const DECODED: [&str; 5] = ["png", "jpg", "jpeg", "exr", "hdr"];

/// Largest ZIP archive scanned.
pub const MAX_ARCHIVE_BYTES: u64 = 4 << 30;

/// Largest map read out of an archive.
pub const MAX_MEMBER_BYTES: u64 = 256 << 20;

/// What a map of a set holds, from the last role word of its file name.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum MapRole {
    /// basecolor, base_color, albedo, diffuse, diff, col, color.
    BaseColour,
    /// roughness, rough.
    Roughness,
    /// gloss, glossiness, smoothness: inverted to roughness.
    Glossiness,
    /// metallic, metalness, metal.
    Metalness,
    /// normal, nrm, nor, norm, with gl or dx.
    Normal,
    /// height, disp, displacement, bump.
    Height,
    /// ao, ambientocclusion, occlusion.
    Occlusion,
    /// opacity, alpha, mask.
    Opacity,
    /// emissive, emission.
    Emission,
    /// specular, spec.
    Specular,
    /// sheen.
    Sheen,
    /// coat, clearcoat.
    Coat,
    /// arm, orm: occlusion, roughness and metalness packed in red, green and blue.
    Packed,
}

impl MapRole {
    /// Short name for reports.
    pub fn name(self) -> &'static str {
        match self {
            MapRole::BaseColour => "base_colour",
            MapRole::Roughness => "roughness",
            MapRole::Glossiness => "glossiness",
            MapRole::Metalness => "metalness",
            MapRole::Normal => "normal",
            MapRole::Height => "height",
            MapRole::Occlusion => "occlusion",
            MapRole::Opacity => "opacity",
            MapRole::Emission => "emission",
            MapRole::Specular => "specular",
            MapRole::Sheen => "sheen",
            MapRole::Coat => "coat",
            MapRole::Packed => "occlusion_roughness_metalness",
        }
    }
}

const WORDS: &[(&str, MapRole)] = &[
    ("basecolor", MapRole::BaseColour),
    ("basecolour", MapRole::BaseColour),
    ("albedo", MapRole::BaseColour),
    ("diffuse", MapRole::BaseColour),
    ("diff", MapRole::BaseColour),
    ("col", MapRole::BaseColour),
    ("color", MapRole::BaseColour),
    ("colour", MapRole::BaseColour),
    ("roughness", MapRole::Roughness),
    ("rough", MapRole::Roughness),
    ("gloss", MapRole::Glossiness),
    ("glossiness", MapRole::Glossiness),
    ("smoothness", MapRole::Glossiness),
    ("metallic", MapRole::Metalness),
    ("metalness", MapRole::Metalness),
    ("metal", MapRole::Metalness),
    ("normal", MapRole::Normal),
    ("nrm", MapRole::Normal),
    ("nor", MapRole::Normal),
    ("norm", MapRole::Normal),
    ("height", MapRole::Height),
    ("disp", MapRole::Height),
    ("displacement", MapRole::Height),
    ("bump", MapRole::Height),
    ("ao", MapRole::Occlusion),
    ("ambientocclusion", MapRole::Occlusion),
    ("occlusion", MapRole::Occlusion),
    ("opacity", MapRole::Opacity),
    ("alpha", MapRole::Opacity),
    ("mask", MapRole::Opacity),
    ("emissive", MapRole::Emission),
    ("emission", MapRole::Emission),
    ("specular", MapRole::Specular),
    ("spec", MapRole::Specular),
    ("sheen", MapRole::Sheen),
    ("coat", MapRole::Coat),
    ("clearcoat", MapRole::Coat),
    ("arm", MapRole::Packed),
    ("orm", MapRole::Packed),
];

const NORMAL_SIDE: &[(&str, bool)] = &[("gl", false), ("opengl", false), ("dx", true), ("directx", true)];

struct Token {
    start: usize,
    text: String,
}

fn tokens(stem: &str) -> Vec<Token> {
    let mut out: Vec<Token> = Vec::new();
    let mut cur: Option<(usize, String)> = None;
    let mut prev: Option<char> = None;
    for (i, c) in stem.char_indices() {
        if matches!(c, '_' | '-' | '.' | ' ' | '+' | ',') {
            if let Some((s, t)) = cur.take() {
                out.push(Token { start: s, text: t });
            }
            prev = None;
            continue;
        }
        if c.is_uppercase() && prev.is_some_and(|p| p.is_lowercase()) {
            if let Some((s, t)) = cur.take() {
                out.push(Token { start: s, text: t });
            }
        }
        match cur.as_mut() {
            Some((_, t)) => t.extend(c.to_lowercase()),
            None => cur = Some((i, c.to_lowercase().collect())),
        }
        prev = Some(c);
    }
    if let Some((s, t)) = cur {
        out.push(Token { start: s, text: t });
    }
    out
}

fn all_digits(s: &str) -> bool {
    !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit())
}

/// Resolution, format and variant tokens a role word may be followed by (1k, 2K, 4096px, png, 16bit, lq, var2).
fn ignored(t: &str) -> bool {
    t.strip_suffix('k').is_some_and(all_digits)
        || t.strip_suffix("px").is_some_and(all_digits)
        || t.strip_suffix("bit").is_some_and(|n| n.is_empty() || all_digits(n))
        || t.strip_prefix("var").is_some_and(|n| n.is_empty() || all_digits(n))
        || all_digits(t)
        || matches!(t, "jpg" | "jpeg" | "png" | "exr" | "tif" | "tiff" | "tga" | "webp" | "8b" | "16b" | "32b" | "lq" | "hq" | "sq" | "lowres" | "hires")
}

fn word(s: &str) -> Option<MapRole> {
    WORDS.iter().find(|(w, _)| *w == s).map(|(_, r)| *r)
}

/// The role of a map from its file stem: the last role word, ignoring resolution and variant tokens after it.
/// Answers the role, whether a normal map is DirectX (green down), and where the set's prefix ends.
pub fn classify(stem: &str) -> Option<(MapRole, bool, usize)> {
    let t = tokens(stem);
    let mut n = t.len();
    while n > 0 && ignored(&t[n - 1].text) {
        n -= 1;
    }
    if n == 0 {
        return None;
    }
    let last = n - 1;
    let joined = |k: usize, end: usize| t[k..end].iter().map(|x| x.text.as_str()).collect::<String>();
    if let Some(&(_, dx)) = NORMAL_SIDE.iter().find(|(s, _)| *s == t[last].text) {
        for k in last.saturating_sub(2)..last {
            if word(&joined(k, last)) == Some(MapRole::Normal) {
                return Some((MapRole::Normal, dx, t[k].start));
            }
        }
    }
    for k in last.saturating_sub(2)..=last {
        if let Some(role) = word(&joined(k, n)) {
            return Some((role, false, t[k].start));
        }
        let j = joined(k, n);
        for (side, dx) in NORMAL_SIDE {
            if j.strip_suffix(side).and_then(word) == Some(MapRole::Normal) {
                return Some((MapRole::Normal, *dx, t[k].start));
            }
        }
    }
    None
}

/// A readable set name from a file name prefix: its words without resolution and format tokens.
pub fn set_label(prefix: &str) -> String {
    let words: Vec<&str> = prefix
        .split(['_', '-', '.', ' ', '+', ','])
        .filter(|w| !w.is_empty() && !ignored(&w.to_ascii_lowercase()))
        .collect();
    words.join(" ")
}

/// One map chosen for a set.
#[derive(Clone, Debug, PartialEq)]
pub struct SetMap {
    /// Where the pixels are.
    pub source: MapSource,
    /// File name (members: the path inside the archive).
    pub file: String,
    /// Role from the file name.
    pub role: MapRole,
    /// A DirectX normal map (green down).
    pub directx: bool,
}

/// Maps sharing a file name prefix: one material.
#[derive(Clone, Debug, PartialEq)]
pub struct MapSet {
    /// Display name.
    pub name: String,
    /// Folder (inside the archive for members) and lower-case prefix the maps share.
    pub key: String,
    /// The maps used, one per role.
    pub maps: Vec<SetMap>,
    /// Maps not used and why: (file, reason).
    pub skipped: Vec<(String, String)>,
    /// Real-world width and height of one repeat, in metres.
    pub size: [f32; 2],
    /// Where the size came from: a JSON file, a file name token, or `default`.
    pub size_from: String,
}

impl MapSet {
    /// The set as JSON for probes.
    pub fn to_json(&self) -> Value {
        json!({
            "name": self.name,
            "key": self.key,
            "size_m": self.size,
            "size_from": self.size_from,
            "maps": self.maps.iter().map(|m| json!({
                "role": m.role.name(), "file": m.file, "path": m.source.display(), "directx": m.directx,
                "decoded": DECODED.contains(&m.source.extension().as_str()),
            })).collect::<Vec<_>>(),
            "skipped": self.skipped.iter().map(|(f, r)| json!({"file": f, "reason": r})).collect::<Vec<_>>(),
        })
    }

    fn has(&self, role: MapRole) -> bool {
        self.maps.iter().any(|m| m.role == role)
    }
}

/// What a folder, archive or map file holds.
#[derive(Clone, Debug, PartialEq)]
pub struct MapScan {
    /// The path scanned.
    pub path: PathBuf,
    /// folder, zip, or file (one map of a set in a folder).
    pub container: &'static str,
    /// Sets in key order.
    pub sets: Vec<MapSet>,
    /// Images whose names carry no role word.
    pub unmatched: Vec<String>,
    /// MaterialX documents beside the maps.
    pub materialx: Vec<String>,
    /// Notes.
    pub warnings: Vec<String>,
}

impl MapScan {
    /// The scan as JSON for probes.
    pub fn to_json(&self) -> Value {
        json!({
            "kind": "maps",
            "path": self.path.to_string_lossy(),
            "container": self.container,
            "sets": self.sets.iter().map(MapSet::to_json).collect::<Vec<_>>(),
            "unmatched": self.unmatched,
            "materialx": self.materialx,
            "warnings": self.warnings,
        })
    }
}

struct Found {
    source: MapSource,
    file: String,
    folder: String,
    stem: String,
}

fn ext_of(name: &str) -> String {
    name.rsplit_once('.').map(|(_, e)| e.to_ascii_lowercase()).unwrap_or_default()
}

fn stem_of(name: &str) -> String {
    let base = name.rsplit(['/', '\\']).next().unwrap_or(name);
    base.rsplit_once('.').map(|(s, _)| s.to_string()).unwrap_or_else(|| base.to_string())
}

fn parse_length(token: &str) -> Option<[f32; 2]> {
    let t = token.trim().to_ascii_lowercase().replace(' ', "");
    let (num, unit) = if let Some(n) = t.strip_suffix("mm") {
        (n, 0.001)
    } else if let Some(n) = t.strip_suffix("cm") {
        (n, 0.01)
    } else if let Some(n) = t.strip_suffix('m') {
        (n, 1.0)
    } else {
        return None;
    };
    let parts: Vec<f32> = num.split('x').map(|p| p.parse::<f32>().ok()).collect::<Option<Vec<_>>>()?;
    let s = match parts.as_slice() {
        [a] => [*a * unit, *a * unit],
        [a, b] => [*a * unit, *b * unit],
        _ => return None,
    };
    s.iter().all(|v| v.is_finite() && (0.001..=1000.0).contains(v)).then_some(s)
}

fn size_from_value(v: &Value, unit: f32) -> Option<[f32; 2]> {
    let s = match v {
        Value::Number(n) => {
            let x = n.as_f64()? as f32 * unit;
            [x, x]
        }
        Value::Array(a) if !a.is_empty() => {
            let x = a[0].as_f64()? as f32 * unit;
            let y = a.get(1).and_then(Value::as_f64).map(|y| y as f32 * unit).unwrap_or(x);
            [x, y]
        }
        Value::String(s) => return parse_length(s).or_else(|| s.trim().parse::<f32>().ok().map(|x| [x * unit, x * unit])),
        _ => return None,
    };
    s.iter().all(|v| v.is_finite() && (0.001..=1000.0).contains(v)).then_some(s)
}

/// A size a JSON file declares: `dimensions` in millimetres (as Poly Haven's asset information gives it), or a
/// real-world or physical size in metres.
fn json_size(bytes: &[u8]) -> Option<[f32; 2]> {
    let v: Value = serde_json::from_slice(bytes).ok()?;
    if let Some(s) = v.get("dimensions").and_then(|d| size_from_value(d, 0.001)) {
        return Some(s);
    }
    for k in ["real_world_size", "realWorldSize", "physical_size", "physicalSize", "size_m"] {
        if let Some(s) = v.get(k).and_then(|d| size_from_value(d, 1.0)) {
            return Some(s);
        }
    }
    None
}

fn rank(f: &Found, role: MapRole, dx: bool) -> (bool, bool, String) {
    let decodable = DECODED.contains(&ext_of(&f.file).as_str());
    (!decodable, role == MapRole::Normal && dx, f.file.clone())
}

fn group(found: Vec<Found>, jsons: &[(String, String, Option<[f32; 2]>)], container_name: &str) -> (Vec<MapSet>, Vec<String>) {
    let mut groups: BTreeMap<String, (String, String, Vec<(Found, MapRole, bool)>)> = BTreeMap::new();
    let mut unmatched = Vec::new();
    for f in found {
        let Some((role, dx, end)) = classify(&f.stem) else {
            unmatched.push(f.file.clone());
            continue;
        };
        let prefix = f.stem[..end].trim_end_matches(['_', '-', '.', ' ', '+', ',']).to_string();
        let key = format!("{}{}", f.folder, prefix.to_lowercase());
        let entry = groups.entry(key).or_insert_with(|| (prefix.clone(), f.folder.clone(), Vec::new()));
        entry.2.push((f, role, dx));
    }
    let mut sets = Vec::new();
    for (key, (prefix, folder, mut list)) in groups {
        list.sort_by(|a, b| (a.1, rank(&a.0, a.1, a.2)).cmp(&(b.1, rank(&b.0, b.1, b.2))));
        let mut maps: Vec<SetMap> = Vec::new();
        let mut skipped = Vec::new();
        for (f, role, dx) in list {
            if let Some(kept) = maps.iter().find(|m| m.role == role) {
                skipped.push((f.file.clone(), format!("{} already gives the {} map", kept.file, role.name())));
            } else {
                maps.push(SetMap { source: f.source, file: f.file, role, directx: dx });
            }
        }
        let folder_name = folder.trim_end_matches(['/', '\\']).rsplit(['/', '\\']).next().unwrap_or("").to_string();
        let label = set_label(&prefix);
        let name = if !label.is_empty() {
            label
        } else if !folder_name.is_empty() {
            set_label(&folder_name)
        } else {
            set_label(container_name)
        };
        let lower = prefix.to_lowercase();
        let in_folder: Vec<&(String, String, Option<[f32; 2]>)> = jsons.iter().filter(|j| j.0 == folder).collect();
        let from_json = in_folder
            .iter()
            .find(|j| {
                let s = j.1.to_lowercase();
                !s.is_empty() && !lower.is_empty() && (lower.starts_with(&s) || s.starts_with(&lower))
            })
            .or(if in_folder.len() == 1 { in_folder.first() } else { None })
            .and_then(|j| j.2.map(|s| (s, format!("{}.json", j.1))));
        let from_name = || {
            tokens(&prefix)
                .iter()
                .chain(tokens(&folder_name).iter())
                .chain(tokens(container_name).iter())
                .find_map(|t| parse_length(&t.text).map(|s| (s, format!("the name token {}", t.text))))
        };
        let (size, size_from) = from_json.or_else(from_name).unwrap_or(([1.0, 1.0], "default".to_string()));
        sets.push(MapSet { name, key, maps, skipped, size, size_from });
    }
    (sets, unmatched)
}

/// Finds the map sets in a folder, a ZIP archive, or the folder of one map (then only that map's set).
pub fn scan(path: &Path) -> Result<MapScan> {
    let meta = std::fs::metadata(path)?;
    if meta.is_dir() {
        return scan_folder(path, None);
    }
    let mut head = vec![0u8; 8];
    let n = std::io::Read::read(&mut std::fs::File::open(path)?, &mut head)?;
    head.truncate(n);
    if is_zip(&head) {
        return scan_zip(path, meta.len());
    }
    let ext = ext_of(&path.to_string_lossy());
    if IMAGE_EXTENSIONS.contains(&ext.as_str()) {
        let folder = path.canonicalize()?.parent().map(Path::to_path_buf).ok_or_else(|| IoError::Io("the map has no folder".into()))?;
        return scan_folder(&folder, Some(path));
    }
    Err(IoError::UnknownFormat(format!("{} is not a folder, a ZIP archive or a map image", path.display())))
}

fn scan_folder(folder: &Path, only: Option<&Path>) -> Result<MapScan> {
    let folder = folder.canonicalize()?;
    let mut files: Vec<PathBuf> = std::fs::read_dir(&folder)?.filter_map(|e| e.ok().map(|e| e.path())).filter(|p| p.is_file()).collect();
    files.sort();
    let mut found = Vec::new();
    let mut jsons = Vec::new();
    let mut materialx = Vec::new();
    for p in files {
        let Some(file) = p.file_name().and_then(|n| n.to_str()).map(str::to_string) else { continue };
        let ext = ext_of(&file);
        if IMAGE_EXTENSIONS.contains(&ext.as_str()) {
            found.push(Found { stem: stem_of(&file), source: MapSource::File(p), file, folder: String::new() });
        } else if ext == "json" && p.metadata().is_ok_and(|m| m.len() <= 1 << 20) {
            let size = std::fs::read(&p).ok().and_then(|b| json_size(&b));
            jsons.push((String::new(), stem_of(&file), size));
        } else if ext == "mtlx" {
            materialx.push(p.to_string_lossy().into_owned());
        }
    }
    let name = folder.file_name().and_then(|n| n.to_str()).unwrap_or("").to_string();
    let (mut sets, unmatched) = group(found, &jsons, &name);
    let mut container = "folder";
    let mut warnings = Vec::new();
    if let Some(one) = only {
        let one = one.canonicalize()?;
        sets.retain(|s| s.maps.iter().any(|m| m.source == MapSource::File(one.clone())) || s.skipped.iter().any(|(f, _)| one.ends_with(f)));
        if sets.is_empty() {
            warnings.push(format!("{}: its name carries no role word FormShot knows", one.display()));
        }
        container = "file";
    }
    Ok(MapScan { path: folder, container, sets, unmatched, materialx, warnings })
}

fn scan_zip(path: &Path, len: u64) -> Result<MapScan> {
    if len > MAX_ARCHIVE_BYTES {
        return Err(IoError::Unsupported(format!("{} is larger than 4 GiB", path.display())));
    }
    let full = path.canonicalize()?;
    let bytes = std::fs::read(&full)?;
    let zip = Zip::open(&bytes)?;
    let mut found = Vec::new();
    let mut jsons = Vec::new();
    let mut materialx = Vec::new();
    let mut warnings = Vec::new();
    let mut names: Vec<&crate::zip::Entry> = zip.entries.iter().collect();
    names.sort_by(|a, b| a.name.cmp(&b.name));
    for e in names {
        let name = e.name.replace('\\', "/");
        if name.ends_with('/') || name.starts_with("__MACOSX/") || name.split('/').any(|c| c.starts_with('.') || c == "..") {
            continue;
        }
        let (folder, file) = match name.rsplit_once('/') {
            Some((d, f)) => (format!("{d}/"), f.to_string()),
            None => (String::new(), name.clone()),
        };
        let ext = ext_of(&file);
        if IMAGE_EXTENSIONS.contains(&ext.as_str()) {
            found.push(Found { stem: stem_of(&file), source: MapSource::Member { archive: full.clone(), member: e.name.clone() }, file: name, folder });
        } else if ext == "json" && e.size <= 1 << 20 {
            let size = match zip.read(e, 1 << 20) {
                Ok(b) => json_size(&b),
                Err(err) => {
                    warnings.push(format!("{name}: {err}"));
                    None
                }
            };
            jsons.push((folder, stem_of(&file), size));
        } else if ext == "mtlx" {
            materialx.push(name);
        }
    }
    let stem = stem_of(&full.to_string_lossy());
    let (sets, unmatched) = group(found, &jsons, &stem);
    Ok(MapScan { path: full, container: "zip", sets, unmatched, materialx, warnings })
}

/// The bytes of one archive member (at most 256 MiB).
pub fn member_bytes(archive: &Path, member: &str) -> Result<Vec<u8>> {
    let bytes = std::fs::read(archive)?;
    let zip = Zip::open(&bytes)?;
    let e = zip.find(member).ok_or_else(|| IoError::MissingSibling(format!("{member} is not in {}", archive.display())))?;
    zip.read(e, MAX_MEMBER_BYTES)
}

/// How a set's maps are placed on a part.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
pub enum Projection {
    /// Three axis planes in object space at the set's real-world size.
    #[default]
    Triplanar,
    /// The part's first uv set, one repeat per uv unit.
    Uv,
}

impl Projection {
    /// Parses triplanar (also box) or uv.
    pub fn parse(s: &str) -> Option<Projection> {
        match s.trim().to_ascii_lowercase().as_str() {
            "triplanar" | "box" => Some(Projection::Triplanar),
            "uv" => Some(Projection::Uv),
            _ => None,
        }
    }
}

/// Bump height and displacement depth of a set, in metres per unit of map value per metre of repeat.
pub const RELIEF_PER_METRE: f32 = 0.01;

/// A set as a material draft: one slot per map, triplanar at the set's size or on uv set 0.
pub fn draft(set: &MapSet, projection: Projection, name: Option<&str>) -> MaterialDraft {
    let mut d = MaterialDraft {
        name: name.map(str::to_string).filter(|n| !n.trim().is_empty()).unwrap_or_else(|| set.name.clone()),
        model: "texture_set".into(),
        type_id: "generic".into(),
        params: SurfaceParams::default(),
        given: Vec::new(),
        maps: Vec::new(),
        warnings: Vec::new(),
    };
    let (proj, transform) = match projection {
        Projection::Triplanar => (
            MapProjection::Box { blend: 0.5 },
            UvTransform { scale: [1.0 / set.size[0], 1.0 / set.size[1]], space: CoordSpace::Object, ..UvTransform::default() },
        ),
        Projection::Uv => (MapProjection::Uv { set: 0 }, UvTransform::default()),
    };
    let relief = RELIEF_PER_METRE * 0.5 * (set.size[0] + set.size[1]);
    let float_file = |m: &SetMap| matches!(m.source.extension().as_str(), "exr" | "hdr");
    let add = |d: &mut MaterialDraft, input: Option<MaterialInput>, m: &SetMap, role: TextureRole, f: &dyn Fn(&mut TextureSlot)| {
        let colour = input.is_some_and(|i| i.is_colour());
        let cs = match (colour, float_file(m)) {
            (true, false) => ColourSpace::Srgb,
            (true, true) => ColourSpace::Linear,
            _ => ColourSpace::Data,
        };
        let mut slot = TextureSlot {
            projection: proj,
            transform,
            colour_space: Some(cs),
            channel: if colour || input == Some(MaterialInput::Normal) { Channel::Rgb } else { Channel::R },
            ..TextureSlot::default()
        };
        if let Some(i) = input {
            slot.strength = TextureSlot::for_input(i, fsh_core::TextureKey::NONE).strength;
            d.give(i.name());
        }
        f(&mut slot);
        d.maps.push(MapBinding { input, source: m.source.clone(), file: m.file.clone(), role, colour_space: cs, slot });
    };
    let has_normal = set.has(MapRole::Normal);
    for m in &set.maps {
        match m.role {
            MapRole::BaseColour => add(&mut d, Some(MaterialInput::BaseColor), m, TextureRole::BaseColour, &|_| {}),
            MapRole::Roughness => add(&mut d, Some(MaterialInput::SpecularRoughness), m, TextureRole::Roughness, &|_| {}),
            MapRole::Glossiness => {
                if set.has(MapRole::Roughness) {
                    d.warnings.push(format!("{}: not used, the roughness map is", m.file));
                } else {
                    add(&mut d, Some(MaterialInput::SpecularRoughness), m, TextureRole::Roughness, &|s| s.invert = true);
                }
            }
            MapRole::Metalness => add(&mut d, Some(MaterialInput::BaseMetalness), m, TextureRole::Metalness, &|_| {}),
            MapRole::Packed => {
                if !set.has(MapRole::Roughness) && !set.has(MapRole::Glossiness) {
                    add(&mut d, Some(MaterialInput::SpecularRoughness), m, TextureRole::OcclusionRoughnessMetalness, &|s| s.channel = Channel::G);
                }
                if !set.has(MapRole::Metalness) {
                    add(&mut d, Some(MaterialInput::BaseMetalness), m, TextureRole::OcclusionRoughnessMetalness, &|s| s.channel = Channel::B);
                }
                if set.has(MapRole::Roughness) && set.has(MapRole::Metalness) && set.has(MapRole::Occlusion) {
                    d.warnings.push(format!("{}: not used, the separate maps are", m.file));
                } else if !set.has(MapRole::Occlusion) {
                    add(&mut d, None, m, TextureRole::OcclusionRoughnessMetalness, &|_| {});
                }
            }
            MapRole::Normal => {
                let dx = m.directx;
                add(&mut d, Some(MaterialInput::Normal), m, TextureRole::Normal, &|s| s.flip_y = dx);
            }
            MapRole::Height => {
                if !has_normal {
                    add(&mut d, Some(MaterialInput::Bump), m, TextureRole::Bump, &|s| s.strength = relief);
                }
                add(&mut d, Some(MaterialInput::Displacement), m, TextureRole::Bump, &|s| s.strength = relief);
            }
            MapRole::Occlusion => add(&mut d, None, m, TextureRole::Other, &|_| {}),
            MapRole::Opacity => add(&mut d, Some(MaterialInput::GeometryOpacity), m, TextureRole::Opacity, &|_| {}),
            MapRole::Emission => {
                d.params.emission_luminance = crate::convert::EMISSIVE_NITS_PER_UNIT;
                d.params.emission_color = fsh_core::Rgb::WHITE;
                d.give("emission_luminance");
                add(&mut d, Some(MaterialInput::EmissionColor), m, TextureRole::Emission, &|_| {});
            }
            MapRole::Specular => add(&mut d, Some(MaterialInput::SpecularWeight), m, TextureRole::Other, &|s| s.range = [0.0, 2.0]),
            MapRole::Sheen => {
                d.warnings.push(format!("{}: kept with the material; a FormShot texture slot cannot drive sheen", m.file));
                add(&mut d, None, m, TextureRole::Other, &|_| {});
            }
            MapRole::Coat => {
                d.params.coat_weight = 1.0;
                add(&mut d, Some(MaterialInput::CoatWeight), m, TextureRole::Other, &|_| {});
            }
        }
    }
    for m in &set.maps {
        if !DECODED.contains(&m.source.extension().as_str()) {
            d.warnings.push(format!("{}: the engine does not decode {} images; the map will be skipped", m.file, m.source.extension()));
        }
    }
    clamp_params(&mut d.params);
    d
}
