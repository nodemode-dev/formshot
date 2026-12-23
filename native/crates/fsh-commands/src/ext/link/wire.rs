//! Reading a `link.sync` request: every field checked and every buffer decoded before the document is touched.

use super::super::matimport::check_keys;
use super::look::{self, Image, Look, SentTexture};
use crate::error::{EngineError, Result};
use fsh_core::{DocKey, Mat4, Rgb, TextureKey, Vec2, Vec3};
use fsh_io::RawMaterial;
use fsh_scene::{MaterialInput, Mesh, SurfaceParams, TextureSlot};
use serde_json::{json, Map, Value};
use std::collections::{BTreeMap, BTreeSet};

pub(super) const MAX_KEY: usize = 512;
const MAX_NAME: usize = 1024;
const RESERVED: [&str; 2] = ["link.", "source."];

/// A material sent with an object: its name and the look it builds (protocol 1 fields alone build the look they
/// always did).
pub(super) struct SentMaterial {
    pub name: String,
    pub look: Look,
}

/// How a sync treats materials of parts that already exist: `First` (FormShot owns them after first arrival) or
/// `Client` (the link keeps writing them until the person edits one in FormShot).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub(super) enum Policy {
    #[default]
    First,
    Client,
}

impl Policy {
    pub(super) fn name(self) -> &'static str {
        match self {
            Policy::First => "first",
            Policy::Client => "client",
        }
    }

    pub(super) fn parse(v: &Value, what: &str) -> Result<Policy> {
        match v.as_str() {
            Some("first") => Ok(Policy::First),
            Some("client") => Ok(Policy::Client),
            _ => Err(bad(format!("{what} is \"first\" or \"client\""))),
        }
    }
}

/// One object of a sync.
pub(super) struct Upsert {
    pub key: String,
    pub name: Option<String>,
    pub parent: Option<Option<String>>,
    pub matrix: Option<Mat4>,
    pub mesh: Option<Mesh>,
    pub material: Option<SentMaterial>,
    pub metadata: BTreeMap<String, String>,
    pub motion: Option<SentMotion>,
}

/// An object's motion: a joint of a clip sent in the same sync, laid from `start` for `cycles` plays.
pub(super) struct SentMotion {
    pub clip: String,
    pub joint: usize,
    pub start: f32,
    pub cycles: u32,
    pub in_place: bool,
}

pub(super) struct SyncRequest {
    pub source: String,
    pub label: String,
    pub txn: u64,
    pub complete: bool,
    pub policy: Option<Policy>,
    pub upserts: Vec<Upsert>,
    pub deletes: Vec<String>,
    /// Seconds: the placements sent are also keyed at this time (streamed motion).
    pub time: Option<f32>,
    /// F3CLIP clips by name, for upserts' `motion`.
    pub clips: BTreeMap<String, frg_motion::Clip>,
}

fn bad(msg: impl Into<String>) -> EngineError {
    EngineError::args(msg.into())
}

pub(super) fn source_of(args: &Value, command: &str) -> Result<String> {
    match args.get("source") {
        Some(Value::String(s)) if !s.trim().is_empty() && s.len() <= MAX_KEY => Ok(s.clone()),
        Some(Value::String(_)) => Err(bad(format!("{command}: source must be a non-empty text of at most {MAX_KEY} bytes"))),
        Some(_) => Err(bad(format!("{command}: source must be a text"))),
        None => Err(bad(format!("{command} needs source"))),
    }
}

fn object<'a>(v: &'a Value, what: &str) -> Result<&'a Map<String, Value>> {
    v.as_object().ok_or_else(|| bad(format!("{what} must be an object")))
}

fn text(v: &Value, what: &str, max: usize) -> Result<String> {
    match v.as_str() {
        Some(s) if s.len() <= max => Ok(s.to_string()),
        Some(_) => Err(bad(format!("{what} is longer than {max} bytes"))),
        None => Err(bad(format!("{what} must be a text"))),
    }
}

fn key(v: &Value, what: &str) -> Result<String> {
    let k = text(v, what, MAX_KEY)?;
    if k.is_empty() {
        return Err(bad(format!("{what} must not be empty")));
    }
    Ok(k)
}

fn number(v: &Value, what: &str) -> Result<f32> {
    let x = v.as_f64().ok_or_else(|| bad(format!("{what} must be a number")))?;
    let f = x as f32;
    if !f.is_finite() {
        return Err(bad(format!("{what} must be a finite number")));
    }
    Ok(f)
}

fn unit(v: &Value, what: &str) -> Result<f32> {
    let f = number(v, what)?;
    if !(0.0..=1.0).contains(&f) {
        return Err(bad(format!("{what} must be between 0 and 1, not {f}")));
    }
    Ok(f)
}

pub(super) fn triple(v: &Value, what: &str) -> Result<[f32; 3]> {
    let a = v.as_array().filter(|a| a.len() == 3).ok_or_else(|| bad(format!("{what} must be an array of 3 numbers")))?;
    Ok([number(&a[0], what)?, number(&a[1], what)?, number(&a[2], what)?])
}

fn matrix(v: &Value, what: &str) -> Result<Mat4> {
    let a = v.as_array().filter(|a| a.len() == 16).ok_or_else(|| bad(format!("{what} must be an array of 16 numbers, column-major")))?;
    let mut m = [0.0f32; 16];
    for (i, x) in a.iter().enumerate() {
        m[i] = number(x, what)?;
    }
    let mat = Mat4::from_cols_array(&m);
    if mat.m[3] != [0.0, 0.0, 0.0, 1.0] {
        return Err(bad(format!("{what} is not an affine placement (its last row must be 0, 0, 0, 1)")));
    }
    if fsh_scene::Trs::from_matrix(&mat).is_err() {
        return Err(bad(format!("{what} is singular (a scale of zero flattens the object)")));
    }
    Ok(mat)
}

const B64_BAD: u8 = 255;

fn b64_table() -> [u8; 256] {
    let mut t = [B64_BAD; 256];
    for (i, c) in b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".iter().enumerate() {
        t[*c as usize] = i as u8;
    }
    t
}

/// Strict standard base64 with padding; any other character, a wrong length or misplaced padding is refused.
pub(crate) fn decode_base64(s: &str, what: &str) -> Result<Vec<u8>> {
    let b = s.as_bytes();
    if !b.len().is_multiple_of(4) {
        return Err(bad(format!("{what} is not base64: its length {} is not a multiple of 4", b.len())));
    }
    let pad = b.iter().rev().take_while(|c| **c == b'=').count();
    if pad > 2 {
        return Err(bad(format!("{what} is not base64: too much padding")));
    }
    let t = b64_table();
    let mut out = Vec::with_capacity(b.len() / 4 * 3);
    let body = &b[..b.len() - pad];
    let (whole, rest) = body.as_chunks::<4>();
    for c in whole {
        let (a, x, y, z) = (t[c[0] as usize], t[c[1] as usize], t[c[2] as usize], t[c[3] as usize]);
        if a > 63 || x > 63 || y > 63 || z > 63 {
            return Err(bad(format!("{what} is not base64: it holds a character outside the base64 alphabet")));
        }
        let n = (a as u32) << 18 | (x as u32) << 12 | (y as u32) << 6 | z as u32;
        out.extend_from_slice(&[(n >> 16) as u8, (n >> 8) as u8, n as u8]);
    }
    if !rest.is_empty() {
        let mut n = 0u32;
        for (i, c) in rest.iter().enumerate() {
            let v = t[*c as usize];
            if v > 63 {
                return Err(bad(format!("{what} is not base64: it holds a character outside the base64 alphabet")));
            }
            n |= (v as u32) << (18 - 6 * i);
        }
        out.push((n >> 16) as u8);
        if rest.len() == 3 {
            out.push((n >> 8) as u8);
        }
    }
    Ok(out)
}

fn floats(v: &Value, what: &str, per: usize) -> Result<Vec<f32>> {
    let s = v.as_str().ok_or_else(|| bad(format!("{what} must be a base64 text")))?;
    let bytes = decode_base64(s, what)?;
    let stride = 4 * per;
    if !bytes.len().is_multiple_of(stride) {
        return Err(bad(format!("{what} holds {} bytes, which is not a whole number of {per}-float items ({stride} bytes each)", bytes.len())));
    }
    let out: Vec<f32> = bytes.as_chunks::<4>().0.iter().map(|c| f32::from_le_bytes(*c)).collect();
    if let Some(i) = out.iter().position(|x| !x.is_finite()) {
        return Err(bad(format!("{what} holds a value that is not finite (float {i})")));
    }
    Ok(out)
}

fn mesh(v: &Value, key: &str, name: &str) -> Result<Mesh> {
    let what = format!("upsert {key:?} mesh");
    let o = object(v, &what)?;
    check_keys(v, &["positions", "normals", "uvs", "indices"]).map_err(|e| bad(format!("{what}: {e}")))?;
    let pos = floats(o.get("positions").ok_or_else(|| bad(format!("{what} needs positions")))?, &format!("{what} positions"), 3)?;
    let n = pos.len() / 3;
    let positions: Vec<Vec3> = pos.as_chunks::<3>().0.iter().map(|c| Vec3::new(c[0], c[1], c[2])).collect();
    let normals: Vec<Vec3> = match o.get("normals") {
        None | Some(Value::Null) => Vec::new(),
        Some(x) => {
            let f = floats(x, &format!("{what} normals"), 3)?;
            if f.len() / 3 != n {
                return Err(bad(format!("{what} normals has {} entries for {n} positions", f.len() / 3)));
            }
            f.as_chunks::<3>().0.iter().map(|c| Vec3::new(c[0], c[1], c[2])).collect()
        }
    };
    let uvs: Vec<Vec<Vec2>> = match o.get("uvs") {
        None | Some(Value::Null) => Vec::new(),
        Some(x) => {
            let f = floats(x, &format!("{what} uvs"), 2)?;
            if f.len() / 2 != n {
                return Err(bad(format!("{what} uvs has {} entries for {n} positions", f.len() / 2)));
            }
            vec![f.as_chunks::<2>().0.iter().map(|c| Vec2::new(c[0], 1.0 - c[1])).collect()]
        }
    };
    let indices: Vec<u32> = match o.get("indices") {
        None | Some(Value::Null) => {
            if !n.is_multiple_of(3) {
                return Err(bad(format!("{what} has no indices, so it is a triangle soup, but its {n} positions are not a multiple of 3")));
            }
            let count = u32::try_from(n).map_err(|_| bad(format!("{what} has too many positions")))?;
            (0..count).collect()
        }
        Some(x) => {
            let s = x.as_str().ok_or_else(|| bad(format!("{what} indices must be a base64 text")))?;
            let bytes = decode_base64(s, &format!("{what} indices"))?;
            if !bytes.len().is_multiple_of(12) {
                return Err(bad(format!("{what} indices holds {} bytes, which is not a whole number of triangles (12 bytes each)", bytes.len())));
            }
            let idx: Vec<u32> = bytes.as_chunks::<4>().0.iter().map(|c| u32::from_le_bytes(*c)).collect();
            if let Some((i, v)) = idx.iter().enumerate().find(|(_, v)| **v as usize >= n) {
                return Err(bad(format!("{what} index {i} is {v}, past the last of its {n} positions")));
            }
            idx
        }
    };
    let mut m = Mesh::new(name, positions, indices).map_err(|e| bad(format!("{what}: {e}")))?;
    m.normals = normals;
    m.uvs = uvs;
    m.validate().map_err(|e| bad(format!("{what}: {e}")))?;
    Ok(m)
}

/// Strands (hair, fur) as a strand mesh: `positions` float32 x, y, z per point, `counts` uint32 points per strand,
/// `radii` float32 per point (metres), optional `colours` float32 linear r, g, b per point and `uvs` float32 u, v per
/// point (the strand's root uv, v pointing down).
fn curves(v: &Value, key: &str, name: &str) -> Result<Mesh> {
    let what = format!("upsert {key:?} curves");
    let o = object(v, &what)?;
    check_keys(v, &["positions", "counts", "radii", "colours", "uvs"]).map_err(|e| bad(format!("{what}: {e}")))?;
    let need = |k: &str| o.get(k).filter(|x| !x.is_null()).ok_or_else(|| bad(format!("{what} needs {k}")));
    let pos = floats(need("positions")?, &format!("{what} positions"), 3)?;
    let n = pos.len() / 3;
    let counts_text = need("counts")?.as_str().ok_or_else(|| bad(format!("{what} counts must be a base64 text")))?;
    let counts_bytes = decode_base64(counts_text, &format!("{what} counts"))?;
    if !counts_bytes.len().is_multiple_of(4) {
        return Err(bad(format!("{what} counts holds {} bytes, which is not a whole number of uint32 values", counts_bytes.len())));
    }
    let counts: Vec<u32> = counts_bytes.as_chunks::<4>().0.iter().map(|c| u32::from_le_bytes(*c)).collect();
    let radii = floats(need("radii")?, &format!("{what} radii"), 1)?;
    let points: Vec<Vec3> = pos.as_chunks::<3>().0.iter().map(|c| Vec3::new(c[0], c[1], c[2])).collect();
    let mut m = Mesh::strands(name, points, counts, radii).map_err(|e| bad(format!("{what}: {e}")))?;
    if let Some(x) = o.get("colours").filter(|x| !x.is_null()) {
        let f = floats(x, &format!("{what} colours"), 3)?;
        if f.len() / 3 != n {
            return Err(bad(format!("{what} colours has {} entries for {n} points", f.len() / 3)));
        }
        m.colours = f.as_chunks::<3>().0.iter().map(|c| fsh_core::Vec4::new(c[0], c[1], c[2], 1.0)).collect();
    }
    if let Some(x) = o.get("uvs").filter(|x| !x.is_null()) {
        let f = floats(x, &format!("{what} uvs"), 2)?;
        if f.len() / 2 != n {
            return Err(bad(format!("{what} uvs has {} entries for {n} points", f.len() / 2)));
        }
        m.uvs = vec![f.as_chunks::<2>().0.iter().map(|c| Vec2::new(c[0], 1.0 - c[1])).collect()];
    }
    m.validate().map_err(|e| bad(format!("{what}: {e}")))?;
    Ok(m)
}

const V2_KEYS: [&str; 4] = ["type", "preset", "surface", "textures"];
const COLOUR_FIELDS: [&str; 9] = [
    "base_color",
    "specular_color",
    "transmission_color",
    "subsurface_color",
    "coat_color",
    "fuzz_color",
    "emission_color",
    "fibre_color",
    "transmission_scatter",
];
const TEXTURE_KEYS: [&str; 10] = ["path", "data", "colour_space", "uv_set", "channel", "multiply", "strength", "flip_y", "scale", "offset"];

fn surface(v: &Value, what: &str, params: SurfaceParams) -> Result<SurfaceParams> {
    let o = object(v, what)?;
    let mut base = serde_json::to_value(params).map_err(|e| bad(e.to_string()))?;
    for (k, x) in o {
        if !SurfaceParams::is_field(k) {
            return Err(bad(format!("{what}: {k:?} is not a surface parameter (material.types lists them)")));
        }
        let x = if COLOUR_FIELDS.contains(&k.as_str()) {
            let c = triple(x, &format!("{what} {k}"))?;
            if c.iter().any(|v| *v < 0.0) {
                return Err(bad(format!("{what} {k} must not be negative (linear RGB)")));
            }
            let a = Rgb::from_linear_srgb(c);
            let top = if k == "transmission_scatter" { f32::MAX } else { 1.0 };
            json!([a.r.clamp(0.0, top), a.g.clamp(0.0, top), a.b.clamp(0.0, top)])
        } else {
            x.clone()
        };
        if let Value::Object(b) = &mut base {
            b.insert(k.clone(), x);
        }
    }
    let p: SurfaceParams = serde_json::from_value(base).map_err(|e| bad(format!("{what}: {e}")))?;
    p.validate().map_err(|e| bad(format!("{what}: {e}")))?;
    Ok(p)
}

fn pair(v: &Value, what: &str) -> Result<[f32; 2]> {
    let a = v.as_array().filter(|a| a.len() == 2).ok_or_else(|| bad(format!("{what} must be an array of 2 numbers")))?;
    Ok([number(&a[0], what)?, number(&a[1], what)?])
}

fn texture(input_name: &str, v: &Value, what: &str) -> Result<SentTexture> {
    let what = format!("{what} {input_name}");
    let input = MaterialInput::parse(input_name)
        .filter(|i| i.slottable())
        .ok_or_else(|| bad(format!("{what}: no texture slot drives {input_name:?} (material.set_slot lists the inputs)")))?;
    let o = object(v, &what)?;
    check_keys(v, &TEXTURE_KEYS).map_err(|e| bad(format!("{what}: {e}")))?;
    let image = match (o.get("path").filter(|x| !x.is_null()), o.get("data").filter(|x| !x.is_null())) {
        (Some(p), None) => Image::Path(text(p, &format!("{what} path"), 4096).and_then(|p| if p.is_empty() { Err(bad(format!("{what} path is empty"))) } else { Ok(p) })?),
        (None, Some(d)) => {
            let s = d.as_str().ok_or_else(|| bad(format!("{what} data must be a base64 text")))?;
            if s.len() / 4 * 3 > fsh_format::MAX_EMBED_TEXTURE_BYTES {
                return Err(bad(format!("{what} data is larger than {} bytes", fsh_format::MAX_EMBED_TEXTURE_BYTES)));
            }
            let bytes = decode_base64(s, &format!("{what} data"))?;
            if fsh_io::detect_image("", &bytes).is_none() {
                return Err(bad(format!("{what} data is not a PNG, JPEG, HDR or EXR picture")));
            }
            Image::Data(bytes)
        }
        (Some(_), Some(_)) => return Err(bad(format!("{what}: give path or data, not both"))),
        (None, None) => return Err(bad(format!("{what} needs path or data"))),
    };
    let mut slot = TextureSlot::for_input(input, TextureKey::NONE);
    let mut patch = Map::new();
    for k in ["colour_space", "channel", "multiply", "strength", "flip_y"] {
        if let Some(x) = o.get(k).filter(|x| !x.is_null()) {
            patch.insert(k.to_string(), x.clone());
        }
    }
    if let Some(x) = o.get("uv_set").filter(|x| !x.is_null()) {
        patch.insert("projection".into(), json!({"kind": "uv", "set": x}));
    }
    let mut xf = Map::new();
    for k in ["scale", "offset"] {
        if let Some(x) = o.get(k).filter(|x| !x.is_null()) {
            xf.insert(k.to_string(), json!(pair(x, &format!("{what} {k}"))?));
        }
    }
    if !xf.is_empty() {
        patch.insert("transform".into(), Value::Object(xf));
    }
    if !patch.is_empty() {
        let mut base = serde_json::to_value(&slot).map_err(|e| bad(e.to_string()))?;
        if let Value::Object(b) = &mut base {
            b.extend(patch);
        }
        slot = serde_json::from_value(base).map_err(|e| bad(format!("{what}: {e}")))?;
    }
    TextureSlot { texture: TextureKey::from_raw(1), ..slot.clone() }.validate(input).map_err(|e| bad(format!("{what}: {e}")))?;
    Ok(SentTexture { input, slot, image })
}

fn material(v: &Value, key: &str) -> Result<SentMaterial> {
    let what = format!("upsert {key:?} material");
    let o = object(v, &what)?;
    check_keys(v, &["name", "base_color", "metallic", "roughness", "opacity", "emission", "type", "preset", "surface", "textures"])
        .map_err(|e| bad(format!("{what}: {e}")))?;
    let name = key_like(o.get("name"), &format!("{what} name"))?;
    let v2 = V2_KEYS.iter().any(|k| o.get(*k).is_some_and(|x| !x.is_null()));
    let base = match o.get("base_color").filter(|x| !x.is_null()) {
        Some(x) => Some(triple(x, &format!("{what} base_color"))?),
        None if v2 => None,
        None => return Err(bad(format!("{what} needs base_color"))),
    };
    if base.is_some_and(|b| b.iter().any(|c| !(0.0..=1.0).contains(c))) {
        return Err(bad(format!("{what} base_color components must be between 0 and 1 (linear)")));
    }
    let mut raw = RawMaterial { name: name.clone(), base_colour: base.unwrap_or([0.8; 3]), ..RawMaterial::default() };
    if let Some(x) = o.get("metallic").filter(|x| !x.is_null()) {
        raw.metallic = unit(x, &format!("{what} metallic"))?;
    }
    if let Some(x) = o.get("roughness").filter(|x| !x.is_null()) {
        raw.roughness = unit(x, &format!("{what} roughness"))?;
    }
    if let Some(x) = o.get("opacity").filter(|x| !x.is_null()) {
        raw.opacity = unit(x, &format!("{what} opacity"))?;
    }
    if let Some(x) = o.get("emission").filter(|x| !x.is_null()) {
        let e = triple(x, &format!("{what} emission"))?;
        if e.iter().any(|c| *c < 0.0) {
            return Err(bad(format!("{what} emission must not be negative")));
        }
        raw.emissive = e;
    }
    let sent = fsh_io::surface_params(&raw);
    if !v2 {
        let type_id = if raw.metallic > 0.5 { "metal" } else { "generic" };
        let look = Look { type_id: type_id.into(), params: sent, graph: None, textures: Vec::new() };
        return Ok(SentMaterial { name, look });
    }
    let opt_text = |k: &str| -> Result<Option<String>> {
        match o.get(k) {
            None | Some(Value::Null) => Ok(None),
            Some(x) => text(x, &format!("{what} {k}"), MAX_NAME).map(Some),
        }
    };
    let (type_id, mut params, graph) = look::start(opt_text("preset")?.as_deref(), opt_text("type")?.as_deref(), &what)?;
    if base.is_some() {
        params.base_color = sent.base_color;
    }
    if o.get("metallic").is_some_and(|x| !x.is_null()) {
        params.base_metalness = sent.base_metalness;
    }
    if o.get("roughness").is_some_and(|x| !x.is_null()) {
        params.specular_roughness = sent.specular_roughness;
    }
    if o.get("opacity").is_some_and(|x| !x.is_null()) {
        params.geometry_opacity = sent.geometry_opacity;
    }
    if o.get("emission").is_some_and(|x| !x.is_null()) {
        params.emission_color = sent.emission_color;
        params.emission_luminance = sent.emission_luminance;
    }
    if let Some(x) = o.get("surface").filter(|x| !x.is_null()) {
        params = surface(x, &format!("{what} surface"), params)?;
    }
    let mut textures = Vec::new();
    if let Some(x) = o.get("textures").filter(|x| !x.is_null()) {
        for (input, spec) in object(x, &format!("{what} textures"))? {
            textures.push(texture(input, spec, &format!("{what} textures"))?);
        }
    }
    Ok(SentMaterial { name, look: Look { type_id, params, graph, textures } })
}

fn key_like(v: Option<&Value>, what: &str) -> Result<String> {
    key(v.ok_or_else(|| bad(format!("{what} is missing")))?, what)
}

fn metadata(v: &Value, key: &str) -> Result<BTreeMap<String, String>> {
    let what = format!("upsert {key:?} metadata");
    let o = object(v, &what)?;
    let mut out = BTreeMap::new();
    for (k, v) in o {
        if k.is_empty() || k.len() > MAX_KEY {
            return Err(bad(format!("{what}: a key must be 1 to {MAX_KEY} bytes")));
        }
        if let Some(p) = RESERVED.iter().find(|p| k.starts_with(*p)) {
            return Err(bad(format!("{what}: {k:?} starts with {p:?}, which FormShot keeps for itself")));
        }
        let s = v.as_str().ok_or_else(|| bad(format!("{what}: the value of {k:?} must be a text")))?;
        out.insert(k.clone(), s.to_string());
    }
    Ok(out)
}

fn motion(v: &Value, key: &str, clips: &BTreeMap<String, frg_motion::Clip>) -> Result<SentMotion> {
    let what = format!("upsert {key:?} motion");
    object(v, &what)?;
    check_keys(v, &["clip", "joint", "start", "cycles", "in_place"]).map_err(|e| bad(format!("{what}: {e}")))?;
    let clip = text(v.get("clip").unwrap_or(&Value::Null), &format!("{what} clip"), MAX_KEY)?;
    let c = clips.get(&clip).ok_or_else(|| bad(format!("{what} names the clip {clip:?}, which this sync does not send in clips")))?;
    let name = text(v.get("joint").unwrap_or(&Value::Null), &format!("{what} joint"), MAX_NAME)?;
    let joint = c.skeleton.joint(&name).ok_or_else(|| bad(format!("{what}: the clip {clip:?} has no joint {name:?}")))?;
    let start = match v.get("start") {
        None | Some(Value::Null) => 0.0,
        Some(x) => number(x, &format!("{what} start"))?,
    };
    let cycles = match v.get("cycles") {
        None | Some(Value::Null) => 1,
        Some(x) => x
            .as_u64()
            .filter(|n| (1..=super::super::motion::MAX_CYCLES as u64).contains(n))
            .ok_or_else(|| bad(format!("{what} cycles is a whole number from 1 to {}", super::super::motion::MAX_CYCLES)))? as u32,
    };
    let in_place = match v.get("in_place") {
        None | Some(Value::Null) => false,
        Some(Value::Bool(b)) => *b,
        Some(_) => return Err(bad(format!("{what} in_place must be true or false"))),
    };
    Ok(SentMotion { clip, joint, start, cycles, in_place })
}

fn clips(v: Option<&Value>) -> Result<BTreeMap<String, frg_motion::Clip>> {
    let mut out = BTreeMap::new();
    let Some(v) = v.filter(|v| !v.is_null()) else { return Ok(out) };
    for (name, data) in object(v, "link.sync clips")? {
        if name.is_empty() || name.len() > MAX_KEY {
            return Err(bad("link.sync clips names must be 1 to 512 bytes"));
        }
        let what = format!("link.sync clip {name:?}");
        let s = data.as_str().ok_or_else(|| bad(format!("{what} must be base64 text")))?;
        let bytes = decode_base64(s.trim(), &what)?;
        if bytes.len() as u64 > super::super::motion::MAX_CLIP_BYTES {
            return Err(bad(format!("{what} is larger than {} MiB", super::super::motion::MAX_CLIP_BYTES >> 20)));
        }
        out.insert(name.clone(), super::super::motion::read_clip(&bytes, &what)?);
    }
    Ok(out)
}

fn upsert(v: &Value, i: usize, clips: &BTreeMap<String, frg_motion::Clip>) -> Result<Upsert> {
    let o = object(v, &format!("upserts[{i}]"))?;
    let key = key(o.get("key").ok_or_else(|| bad(format!("upserts[{i}] needs key")))?, &format!("upserts[{i}] key"))?;
    check_keys(v, &["key", "name", "parent", "matrix", "mesh", "curves", "material", "metadata", "motion"]).map_err(|e| bad(format!("upsert {key:?}: {e}")))?;
    if o.get("mesh").is_some_and(|x| !x.is_null()) && o.get("curves").is_some_and(|x| !x.is_null()) {
        return Err(bad(format!("upsert {key:?}: give mesh or curves, not both")));
    }
    let name = match o.get("name") {
        None | Some(Value::Null) => None,
        Some(x) => Some(text(x, &format!("upsert {key:?} name"), MAX_NAME)?),
    };
    let parent = match o.get("parent") {
        None => None,
        Some(Value::Null) => Some(None),
        Some(x) => Some(Some(self::key(x, &format!("upsert {key:?} parent"))?)),
    };
    if parent.as_ref().and_then(|p| p.as_deref()) == Some(key.as_str()) {
        return Err(bad(format!("upsert {key:?} names itself as its parent")));
    }
    let matrix = match o.get("matrix") {
        None | Some(Value::Null) => None,
        Some(x) => Some(matrix(x, &format!("upsert {key:?} matrix"))?),
    };
    let shown = name.clone().filter(|n| !n.is_empty()).unwrap_or_else(|| key.clone());
    let mesh = match (o.get("mesh"), o.get("curves")) {
        (Some(x), _) if !x.is_null() => Some(mesh(x, &key, &shown)?),
        (_, Some(x)) if !x.is_null() => Some(curves(x, &key, &shown)?),
        _ => None,
    };
    let material = match o.get("material") {
        None | Some(Value::Null) => None,
        Some(x) => Some(material(x, &key)?),
    };
    let metadata = match o.get("metadata") {
        None | Some(Value::Null) => BTreeMap::new(),
        Some(x) => metadata(x, &key)?,
    };
    let motion = match o.get("motion") {
        None | Some(Value::Null) => None,
        Some(x) => Some(motion(x, &key, clips)?),
    };
    Ok(Upsert { key, name, parent, matrix, mesh, material, metadata, motion })
}

/// Reads and checks a whole `link.sync` request.
pub(super) fn parse_sync(args: &Value) -> Result<SyncRequest> {
    check_keys(args, &["source", "label", "txn", "complete", "upserts", "deletes", "material_policy", "time", "clips"]).map_err(|e| bad(format!("link.sync: {e}")))?;
    let time = match args.get("time") {
        None | Some(Value::Null) => None,
        Some(x) => Some(number(x, "link.sync time")?),
    };
    let clips = clips(args.get("clips"))?;
    let policy = match args.get("material_policy") {
        None | Some(Value::Null) => None,
        Some(x) => Some(Policy::parse(x, "link.sync material_policy")?),
    };
    let source = source_of(args, "link.sync")?;
    let label = match args.get("label") {
        None | Some(Value::Null) => String::new(),
        Some(x) => text(x, "link.sync label", MAX_NAME)?,
    };
    let txn = match args.get("txn") {
        Some(Value::Number(n)) => n.as_u64().ok_or_else(|| bad("link.sync txn must be a whole number of 0 or more"))?,
        Some(_) => return Err(bad("link.sync txn must be a whole number of 0 or more")),
        None => return Err(bad("link.sync needs txn")),
    };
    let complete = match args.get("complete") {
        None | Some(Value::Null) => false,
        Some(Value::Bool(b)) => *b,
        Some(_) => return Err(bad("link.sync complete must be true or false")),
    };
    let mut upserts = match args.get("upserts") {
        None | Some(Value::Null) => Vec::new(),
        Some(Value::Array(a)) => a.iter().enumerate().map(|(i, v)| upsert(v, i, &clips)).collect::<Result<Vec<_>>>()?,
        Some(_) => return Err(bad("link.sync upserts must be an array")),
    };
    let deletes = match args.get("deletes") {
        None | Some(Value::Null) => Vec::new(),
        Some(Value::Array(a)) => a.iter().enumerate().map(|(i, v)| key(v, &format!("deletes[{i}]"))).collect::<Result<Vec<_>>>()?,
        Some(_) => return Err(bad("link.sync deletes must be an array of keys")),
    };
    let mut seen = BTreeSet::new();
    for u in &upserts {
        if !seen.insert(u.key.as_str()) {
            return Err(bad(format!("key {:?} is sent twice in one sync", u.key)));
        }
    }
    if let Some(d) = deletes.iter().find(|d| seen.contains(d.as_str())) {
        return Err(bad(format!("key {d:?} is both sent and deleted in one sync")));
    }
    let parents: BTreeMap<&str, &str> = upserts.iter().filter_map(|u| u.parent.as_ref().and_then(|p| p.as_deref()).map(|p| (u.key.as_str(), p))).collect();
    for start in parents.keys() {
        let mut at = *start;
        let mut steps = 0;
        while let Some(p) = parents.get(at) {
            at = p;
            steps += 1;
            if at == *start || steps > parents.len() {
                return Err(bad(format!("the parents sent for {start:?} form a loop")));
            }
        }
    }
    super::layer::dress(&mut upserts)?;
    Ok(SyncRequest { source, label, txn, complete, policy, upserts, deletes, time, clips })
}
