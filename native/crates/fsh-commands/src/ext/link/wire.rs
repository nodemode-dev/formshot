//! Reading a `link.sync` request: every field checked and every buffer decoded before the document is touched.

use super::super::matimport::check_keys;
use crate::error::{EngineError, Result};
use fsh_core::{Mat4, Vec2, Vec3};
use fsh_io::RawMaterial;
use fsh_scene::Mesh;
use serde_json::{Map, Value};
use std::collections::{BTreeMap, BTreeSet};

pub(super) const MAX_KEY: usize = 512;
const MAX_NAME: usize = 1024;
const RESERVED: [&str; 2] = ["link.", "source."];

/// A material sent with an object, used when the part first arrives.
pub(super) struct SentMaterial {
    pub name: String,
    pub raw: RawMaterial,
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
}

pub(super) struct SyncRequest {
    pub source: String,
    pub label: String,
    pub txn: u64,
    pub complete: bool,
    pub upserts: Vec<Upsert>,
    pub deletes: Vec<String>,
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
pub(super) fn decode_base64(s: &str, what: &str) -> Result<Vec<u8>> {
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

fn material(v: &Value, key: &str) -> Result<SentMaterial> {
    let what = format!("upsert {key:?} material");
    let o = object(v, &what)?;
    check_keys(v, &["name", "base_color", "metallic", "roughness", "opacity", "emission"]).map_err(|e| bad(format!("{what}: {e}")))?;
    let name = key_like(o.get("name"), &format!("{what} name"))?;
    let base = triple(o.get("base_color").ok_or_else(|| bad(format!("{what} needs base_color")))?, &format!("{what} base_color"))?;
    if base.iter().any(|c| !(0.0..=1.0).contains(c)) {
        return Err(bad(format!("{what} base_color components must be between 0 and 1 (linear)")));
    }
    let mut raw = RawMaterial { name: name.clone(), base_colour: base, ..RawMaterial::default() };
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
    Ok(SentMaterial { name, raw })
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

fn upsert(v: &Value, i: usize) -> Result<Upsert> {
    let o = object(v, &format!("upserts[{i}]"))?;
    let key = key(o.get("key").ok_or_else(|| bad(format!("upserts[{i}] needs key")))?, &format!("upserts[{i}] key"))?;
    check_keys(v, &["key", "name", "parent", "matrix", "mesh", "material", "metadata"]).map_err(|e| bad(format!("upsert {key:?}: {e}")))?;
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
    let mesh = match o.get("mesh") {
        None | Some(Value::Null) => None,
        Some(x) => Some(mesh(x, &key, &shown)?),
    };
    let material = match o.get("material") {
        None | Some(Value::Null) => None,
        Some(x) => Some(material(x, &key)?),
    };
    let metadata = match o.get("metadata") {
        None | Some(Value::Null) => BTreeMap::new(),
        Some(x) => metadata(x, &key)?,
    };
    Ok(Upsert { key, name, parent, matrix, mesh, material, metadata })
}

/// Reads and checks a whole `link.sync` request.
pub(super) fn parse_sync(args: &Value) -> Result<SyncRequest> {
    check_keys(args, &["source", "label", "txn", "complete", "upserts", "deletes"]).map_err(|e| bad(format!("link.sync: {e}")))?;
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
    let upserts = match args.get("upserts") {
        None | Some(Value::Null) => Vec::new(),
        Some(Value::Array(a)) => a.iter().enumerate().map(|(i, v)| upsert(v, i)).collect::<Result<Vec<_>>>()?,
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
    Ok(SyncRequest { source, label, txn, complete, upserts, deletes })
}
