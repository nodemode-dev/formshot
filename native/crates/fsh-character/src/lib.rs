//! Characters for FormShot's scenes, built from form3d's data packs and posed on the CPU into still meshes and
//! strands. Nothing here touches the document: `fsh-commands`' `character` group writes what this answers. A pack is
//! read only from the folder it was installed in; nothing is downloaded here.

mod body;
mod ellie;
mod garment;
mod hair;
mod layer;
mod look;
mod marks;
#[allow(dead_code, clippy::all)]
mod settle;

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex, PoisonError};

use form3d_export::rigged::influences;
use frg_core::Mesh;
use glam::{Mat4, Quat, Vec3};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};

pub use body::IDLES;
pub use frg_body::CORRECTIVES_WARNING;
pub use look::{eye_look, record, DETAILS};

/// Finished characters held at rest.
const HELD: usize = 3;

pub(crate) fn read(path: &Path) -> Result<Vec<u8>, String> {
    std::fs::read(path).map_err(|e| format!("{} could not be read ({e}); install that character pack again", path.display()))
}

/// The folders the data packs are installed in, by pack name (`basemeshes`, `bodies`, `ellie`, `groom`, `looks`,
/// `poses`).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Packs(pub BTreeMap<String, PathBuf>);

impl Packs {
    pub fn need(&self, name: &str) -> Result<&Path, String> {
        self.0.get(name).map(PathBuf::as_path).ok_or_else(|| format!("the character pack {name} is not installed; the Characters window downloads it when you ask"))
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Source {
    Meshes,
    Bodies,
    Ellie,
}

pub struct Base {
    pub id: &'static str,
    pub name: &'static str,
    pub source: Source,
    file: &'static str,
    motion: &'static str,
}

/// The characters on offer, the default first.
pub const BASES: &[Base] = &[
    Base { id: "blender-female", name: "Realistic female", source: Source::Meshes, file: "body-female-realistic", motion: "body-female-realistic" },
    Base { id: "blender-male", name: "Realistic male", source: Source::Meshes, file: "body-male-realistic", motion: "body-male-realistic" },
    Base { id: "stylized-female", name: "Stylized female", source: Source::Meshes, file: "body-female-stylized", motion: "body-female-stylized" },
    Base { id: "stylized-male", name: "Stylized male", source: Source::Meshes, file: "body-male-stylized", motion: "body-male-stylized" },
    Base { id: "mhr", name: "Momentum Human Rig", source: Source::Bodies, file: "mhr-lod1", motion: "mhr" },
    Base { id: "mpfb2", name: "MakeHuman (MPFB2)", source: Source::Bodies, file: "mpfb2", motion: "mpfb" },
    Base { id: "ellie", name: "Ellie", source: Source::Ellie, file: "ellie", motion: "" },
    Base { id: "ellie-short-hair", name: "Ellie, short hair", source: Source::Ellie, file: "ellie_short_hair", motion: "" },
];

pub fn base(id: &str) -> Result<&'static Base, String> {
    BASES.iter().find(|b| b.id == id).ok_or_else(|| format!("there is no character called {id}; there are {}", BASES.iter().map(|b| b.id).collect::<Vec<_>>().join(", ")))
}

impl Base {
    /// The packs this character needs, the one that holds it first.
    pub fn packs(&self) -> &'static [&'static str] {
        match self.source {
            Source::Meshes => &["basemeshes", "groom", "poses"],
            Source::Bodies => &["bodies", "groom", "poses"],
            Source::Ellie => &["ellie"],
        }
    }

    pub fn has_expressions(&self) -> bool {
        self.id == "mhr"
    }
}

/// Everything a character is made from, kept with it in the project so it can be changed later.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Recipe {
    pub base: String,
    pub level: u32,
    pub sliders: BTreeMap<String, f32>,
    pub pose: String,
    pub hand: String,
    pub hands: String,
    pub face: String,
    pub amount: f32,
    pub mirrored: bool,
    pub clip: String,
    pub time: f32,
    pub play: bool,
    pub skin: String,
    pub skin_values: BTreeMap<String, f32>,
    pub detail: String,
    pub eyes: String,
    pub hair: String,
    pub hair_colour: String,
    pub hair_values: BTreeMap<String, f32>,
    pub hair_density: f32,
    pub brows: String,
    pub lashes: String,
    /// Garments worn; every garment offered for the body when absent.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub wear: Option<Vec<String>>,
}

impl Default for Recipe {
    fn default() -> Self {
        Recipe {
            base: BASES[0].id.into(),
            level: 1,
            sliders: BTreeMap::new(),
            pose: String::new(),
            hand: String::new(),
            hands: "both".into(),
            face: String::new(),
            amount: 1.0,
            mirrored: false,
            clip: String::new(),
            time: 0.0,
            play: false,
            skin: "light".into(),
            skin_values: BTreeMap::new(),
            detail: String::new(),
            eyes: "brown".into(),
            hair: "long_layers".into(),
            hair_colour: "brown".into(),
            hair_values: BTreeMap::new(),
            hair_density: 0.35,
            brows: "natural".into(),
            lashes: "natural".into(),
            wear: None,
        }
    }
}

impl Recipe {
    pub fn check(&self) -> Result<&'static Base, String> {
        let b = base(&self.base)?;
        if self.level > 3 {
            return Err("level is 0 to 3".into());
        }
        if !(0.01..=1.0).contains(&self.hair_density) {
            return Err("hair_density is 0.01 to 1".into());
        }
        if !(self.amount.is_finite() && self.time.is_finite()) {
            return Err("amount and time must be finite numbers".into());
        }
        if !self.detail.is_empty() && !DETAILS.iter().any(|d| d.0 == self.detail) {
            return Err(format!("there is no skin detail {}; the details are {}", self.detail, DETAILS.iter().map(|d| d.0).collect::<Vec<_>>().join(", ")));
        }
        if b.source == Source::Ellie && !(self.sliders.is_empty() && self.pose.is_empty() && self.hand.is_empty() && self.face.is_empty()) {
            return Err("Ellie has no sliders and takes no library poses; her own clips hold the same poses (character.list names them)".into());
        }
        Ok(b)
    }

    /// The recipe with everything a pose changes taken out: characters that share it share one build.
    fn still(&self) -> Recipe {
        let d = Recipe::default();
        Recipe { pose: d.pose, hand: d.hand, hands: d.hands, face: d.face, amount: d.amount, mirrored: d.mirrored, clip: d.clip, time: d.time, play: d.play, detail: d.detail, eyes: d.eyes, ..self.clone() }
    }
}

/// A slider of the skin or the hair, 0 to 100.
pub struct Dial {
    pub id: &'static str,
    pub name: &'static str,
    pub low: &'static str,
    pub high: &'static str,
    pub default: f32,
}

pub(crate) fn dialled<const N: usize>(dials: &[Dial], base: [f32; N], over: &BTreeMap<String, f32>, what: &str) -> Result<[f32; N], String> {
    if let Some(bad) = over.keys().find(|k| !dials.iter().any(|d| d.id == **k)) {
        return Err(format!("there is no {what} slider called {bad}; the sliders are {}", dials.iter().map(|d| d.id).collect::<Vec<_>>().join(", ")));
    }
    let mut out = base;
    for (v, d) in out.iter_mut().zip(dials) {
        *v = over.get(d.id).copied().filter(|x| x.is_finite()).unwrap_or(*v).clamp(0.0, 100.0) / 100.0;
    }
    Ok(out)
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Skin,
    Eye,
    Mouth,
    Cloth,
    Hair,
    Brows,
    Lashes,
    /// A surface of a finished model with its own materials.
    Model,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Paint {
    pub colour: [f32; 3],
    pub roughness: f32,
}

/// One surface or set of strands at rest. For strands `counts` holds the points per strand and `mesh` only their
/// points and weights. Colours are linear sRGB; uvs have v down.
pub struct Piece {
    pub kind: Kind,
    pub mesh: Mesh,
    pub counts: Vec<u32>,
    pub radii: Vec<f32>,
    pub colours: Option<Vec<[f32; 4]>>,
    pub paint: Paint,
    side: usize,
}

type Placed = (Vec<[f32; 3]>, Vec<[f32; 3]>);

impl Piece {
    pub(crate) fn new(kind: Kind, mesh: Mesh, paint: Paint) -> Piece {
        Piece { kind, mesh, counts: Vec::new(), radii: Vec::new(), colours: None, paint, side: 0 }
    }

    /// The piece's name in a character, stable over every pose.
    pub fn key(&self) -> &str {
        &self.mesh.name
    }

    /// Linear blend skinning of the morphed rest shape. `extra` moves rest vertices first, `gaze` (yaw, pitch in
    /// degrees) turns an eyeball about its centre.
    pub(crate) fn placed(&self, palette: &[Mat4], weights: &[f32], extra: &[Vec3], gaze: Option<[f32; 2]>) -> Placed {
        let m = &self.mesh;
        let mut positions: Vec<Vec3> = m.positions.iter().map(|p| Vec3::from(*p)).collect();
        let mut normals: Vec<Vec3> = m.normals.iter().map(|n| Vec3::from(*n)).collect();
        let mut reshaped = false;
        for (morph, w) in m.morphs.iter().zip(weights).filter(|(_, w)| w.abs() > 1e-4) {
            for (p, d) in positions.iter_mut().zip(&morph.positions) {
                *p += Vec3::from(*d) * *w;
            }
            for (n, d) in normals.iter_mut().zip(&morph.normals) {
                *n += Vec3::from(*d) * *w;
            }
            reshaped |= morph.normals.is_empty();
        }
        for (p, d) in positions.iter_mut().zip(extra) {
            *p += *d;
        }
        if (reshaped || !extra.is_empty()) && !m.indices.is_empty() {
            smooth(&m.positions, &positions, &m.indices, &mut normals);
        }
        if let Some([yaw, pitch]) = gaze {
            let (lo, hi) = positions.iter().fold((Vec3::MAX, Vec3::MIN), |(a, b), p| (a.min(*p), b.max(*p)));
            let (centre, turn) = (0.5 * (lo + hi), Quat::from_rotation_y(yaw.to_radians()) * Quat::from_rotation_x(-pitch.to_radians()));
            positions.iter_mut().for_each(|p| *p = centre + turn * (*p - centre));
            normals.iter_mut().for_each(|n| *n = turn * *n);
        }
        let mut out = (Vec::with_capacity(positions.len()), Vec::with_capacity(normals.len()));
        for (v, p) in positions.iter().enumerate() {
            let mut mixed = Mat4::ZERO;
            for (j, w) in influences(&m.skin, v) {
                mixed += palette[j as usize] * w;
            }
            out.0.push(mixed.transform_point3(*p).to_array());
            if let Some(n) = normals.get(v) {
                out.1.push(mixed.transform_vector3(*n).normalize_or(Vec3::Y).to_array());
            }
        }
        out
    }
}

/// Area-weighted normals of a reshaped mesh, shared across the texture seams of its rest shape.
fn smooth(rest: &[[f32; 3]], positions: &[Vec3], indices: &[u32], normals: &mut [Vec3]) {
    let key = |v: u32| rest[v as usize].map(|x| (x * 100_000.0).round() as i32);
    let mut sums: std::collections::HashMap<[i32; 3], Vec3> = std::collections::HashMap::new();
    for t in indices.as_chunks::<3>().0 {
        let [a, b, c] = t.map(|v| positions[v as usize]);
        let n = (b - a).cross(c - a);
        for v in t {
            *sums.entry(key(*v)).or_default() += n;
        }
    }
    for (v, n) in normals.iter_mut().enumerate() {
        if let Some(s) = sums.get(&key(v as u32)).and_then(|s| s.try_normalize()) {
            *n = s;
        }
    }
}

enum Made {
    Body(Box<body::Body>),
    Ellie(Box<ellie::Ellie>),
}

/// A character at rest, ready for any pose.
pub struct Figure {
    made: Made,
    packs: Packs,
}

static HOLD: Mutex<Vec<(String, Arc<Figure>)>> = Mutex::new(Vec::new());

/// The character of a recipe, built or taken from the few held.
pub fn figure(packs: &Packs, recipe: &Recipe) -> Result<Arc<Figure>, String> {
    let base = recipe.check()?;
    let still = if base.source == Source::Ellie { Recipe { base: recipe.base.clone(), ..Recipe::default() } } else { recipe.still() };
    let key = format!("{packs:?}{}", serde_json::to_string(&still).map_err(|e| e.to_string())?);
    let held = || HOLD.lock().unwrap_or_else(PoisonError::into_inner);
    if let Some((_, f)) = held().iter().find(|(k, _)| *k == key) {
        return Ok(f.clone());
    }
    let made = match base.source {
        Source::Ellie => Made::Ellie(Box::new(ellie::Ellie::open(packs.need("ellie")?, base.file)?)),
        _ => Made::Body(Box::new(body::Body::new(packs, base, &still)?)),
    };
    let f = Arc::new(Figure { made, packs: packs.clone() });
    let mut all = held();
    if all.len() >= HELD {
        all.remove(0);
    }
    all.push((key, f.clone()));
    Ok(f)
}

impl Figure {
    pub fn pieces(&self) -> &[Piece] {
        match &self.made {
            Made::Body(b) => &b.pieces,
            Made::Ellie(e) => &e.pieces,
        }
    }

    /// Positions and normals of every piece, in the pieces' order, at the recipe's pose or at `time` of its clip.
    pub fn place(&self, recipe: &Recipe, time: f32, correctives: bool) -> Result<Vec<Placed>, String> {
        match &self.made {
            Made::Body(b) => b.place(recipe, &self.packs, time, correctives),
            Made::Ellie(e) => {
                let clip = if recipe.clip.is_empty() { ellie::REST_CLIP } else { &recipe.clip };
                let (palette, weights) = e.at(clip, time, recipe.play)?;
                Ok(e.pieces.iter().zip(&weights).map(|(p, w)| p.placed(&palette, w, &[], None)).collect())
            }
        }
    }

    /// How many body triangles cut through each garment of a placed character: drawn ones, then undrawn ones.
    pub fn crossings(&self, placed: &[Placed]) -> Vec<(String, [usize; 2])> {
        match &self.made {
            Made::Body(b) => b.crossings(placed),
            Made::Ellie(_) => Vec::new(),
        }
    }

    /// A finished model's file standing as `placed`, for the importer; `None` for a body FormShot paints itself.
    pub fn file(&self, placed: &[Placed]) -> Option<Result<Vec<u8>, String>> {
        match &self.made {
            Made::Body(_) => None,
            Made::Ellie(e) => Some(e.still(placed)),
        }
    }

    pub fn info(&self) -> Value {
        match &self.made {
            Made::Body(b) => json!({"height_m": b.height_m, "age_years": b.age_years, "limited": b.limited, "expressions": b.has_expressions(), "correctives": b.has_correctives()}),
            Made::Ellie(e) => json!({"garments": e.garments, "clips": e.clip_rows, "credit": e.credit}),
        }
    }
}

fn dial_rows(dials: &[Dial]) -> Value {
    dials.iter().map(|d| json!({"id": d.id, "name": d.name, "low": d.low, "high": d.high, "min": 0, "max": 100, "default": d.default})).collect()
}

/// The skin presets, skin details, hair and eye colours, and the sliders over them.
pub fn looks() -> Value {
    let named = |ids: Vec<&'static str>, v: &[f32]| -> Value { ids.into_iter().zip(v.iter().map(|x| json!(x))).map(|(k, v)| (k.to_string(), v)).collect::<serde_json::Map<_, _>>().into() };
    json!({
        "skin": look::PRESETS.iter().map(|(id, name, v)| json!({"id": id, "name": name, "colour": look::shown(&v.map(|x| x / 100.0)), "values": named(look::DIALS.iter().map(|d| d.id).collect(), v)})).collect::<Vec<_>>(),
        "skin_sliders": dial_rows(look::DIALS),
        "details": look::DETAILS.iter().map(|(id, name, _)| json!({"id": id, "name": name})).collect::<Vec<_>>(),
        "hair_colours": hair::COLOURS.iter().map(|(id, name, v)| json!({"id": id, "name": name, "colour": hair::shown(v.map(|x| x / 100.0)), "values": named(hair::DIALS.iter().map(|d| d.id).collect(), v)})).collect::<Vec<_>>(),
        "hair_sliders": dial_rows(hair::DIALS),
        "eyes": look::EYES.iter().map(|(id, name, p, _, s)| json!({"id": id, "name": name, "colour": look::eye_shown(*p, *s)})).collect::<Vec<_>>(),
    })
}

/// The recipe's skin sliders, 0 to 1, for `record`.
pub fn skin_values(r: &Recipe) -> Result<[f32; 7], String> {
    look::values(&r.skin, &r.skin_values)
}

/// The body sliders of the bodies pack.
pub fn sliders(packs: &Packs) -> Result<Value, String> {
    let t = body::table(packs)?;
    Ok(json!({
        "groups": t.groups.iter().map(|g| json!({"id": g.id, "name": g.name})).collect::<Vec<_>>(),
        "sliders": t.sliders.iter().map(|s| json!({"id": s.id, "name": s.name, "group": s.group, "unit": s.unit, "min": s.to_display(s.min), "max": s.to_display(s.max), "default": s.to_display(s.default), "low": s.low, "high": s.high, "hint": s.hint})).collect::<Vec<_>>(),
    }))
}

/// The library poses a base takes, by category, with the credit the pack asks for.
pub fn poses(packs: &Packs, base: &Base) -> Result<Value, String> {
    let (rows, credit, licence) = body::pose_rows(packs, base)?;
    Ok(json!({"poses": rows.into_iter().map(|(id, name, category, here)| json!({"id": id, "name": name, "category": category, "supported": here})).collect::<Vec<_>>(), "credit": credit, "licence_url": licence}))
}

/// The garments that passed the collision gate on a base at these slider values, the pairs of them (over, under) that
/// passed it together, and what the character wears when nothing is said.
pub fn garments(packs: &Packs, base: &Base, sliders: &BTreeMap<String, f32>) -> Result<(garment::Offer, Vec<String>), String> {
    match packs.0.get("garments") {
        Some(folder) if base.source != Source::Ellie => {
            let offer = garment::offered(folder, base, sliders)?;
            let first = garment::outfit(&offer, None, base.name)?;
            Ok((offer, first))
        }
        _ => Ok(Default::default()),
    }
}

/// The styles of the groom pack: hair, brows and lashes.
pub fn styles(packs: &Packs) -> Result<Value, String> {
    let pack = packs.need("groom")?;
    let list = |folder: &str| -> Result<Vec<String>, String> {
        let mut out: Vec<String> = std::fs::read_dir(pack.join(folder))
            .map_err(|e| format!("the groom pack could not be read ({e}); install it again"))?
            .filter_map(|f| f.ok()?.file_name().to_str()?.strip_suffix(".fgroom").map(str::to_string))
            .collect();
        out.sort();
        Ok(out)
    };
    Ok(json!({"hair": list("hair")?, "brows": list("brows")?, "lashes": list("lashes")?}))
}

/// The base mesh pack's entries, bodies and loose parts alike.
pub fn models(packs: &Packs) -> Result<Value, String> {
    let pack = packs.need("basemeshes")?;
    let index = body::models(pack)?;
    Ok(index
        .entries
        .iter()
        .map(|e| {
            json!({
                "id": e.id, "name": e.name, "category": e.category.as_str(), "style": e.style.as_str(), "description": e.description, "authors": e.authors,
                "levels": e.levels, "vertices": e.vertices, "detail_vertices": e.detail_vertices, "height_m": e.height, "keys": e.keys, "depicts": e.depicts, "key_depicts": e.key_depicts,
                "thumbnail": pack.join(&e.thumbnail).to_string_lossy(),
            })
        })
        .collect())
}

/// One base mesh entry as triangle meshes; a base layer comes as meshes of its own with their colour.
pub fn model(packs: &Packs, id: &str, level: u32, keys: &BTreeMap<String, f32>) -> Result<Vec<body::ModelPart>, String> {
    body::model(packs.need("basemeshes")?, id, level, keys)
}
