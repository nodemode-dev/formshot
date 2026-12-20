//! Link protocol 2: the whole look a client sends for a material (type or preset, surface parameters, textures),
//! how it is written into the document, and the signature that tells whether the link or the person wrote last.

use super::super::import::textures::keep;
use super::super::library::preset::GraphMode;
use super::super::library::store;
use crate::engine::State;
use crate::error::{EngineError, Result};
use crate::textures::texture_location;
use fsh_core::MaterialKey;
use fsh_scene::{material_type, Document, Material, MaterialGraph, MaterialInput, Outcome, SurfaceParams, TextureSlot};
use serde_json::{json, Map, Value};
use std::path::PathBuf;

/// Where a sent image comes from.
pub(super) enum Image {
    Path(String),
    Data(Vec<u8>),
}

/// One texture slot a client sends.
pub(super) struct SentTexture {
    pub input: MaterialInput,
    pub slot: TextureSlot,
    pub image: Image,
}

/// A material as the client wants it: type, parameters, the preset's graph and the textures.
pub(super) struct Look {
    pub type_id: String,
    pub params: SurfaceParams,
    pub graph: Option<Box<MaterialGraph>>,
    pub textures: Vec<SentTexture>,
}

/// A look whose images are the paths the document keeps (`fshot:` members when kept in the project).
pub(super) struct Resolved {
    pub type_id: String,
    pub params: SurfaceParams,
    pub graph: Option<Box<MaterialGraph>>,
    pub slots: Vec<(MaterialInput, TextureSlot, String)>,
}

/// The material a preset id builds, as `library.apply` makes it.
pub(super) fn preset_material(id: &str) -> std::result::Result<Material, String> {
    store::find(id)?.material(GraphMode::Type)
}

/// The starting point of a look: the preset, else the type's defaults.
pub(super) fn start(preset: Option<&str>, type_id: Option<&str>, what: &str) -> Result<(String, SurfaceParams, Option<Box<MaterialGraph>>)> {
    match (preset, type_id) {
        (Some(_), Some(_)) => Err(EngineError::args(format!("{what}: give preset or type, not both"))),
        (Some(id), None) => {
            let m = preset_material(id).map_err(|e| EngineError::args(format!("{what} preset: {e}")))?;
            Ok((m.type_id, m.params, m.graph))
        }
        (None, Some(t)) => {
            let ty = material_type(t).ok_or_else(|| EngineError::args(format!("{what} type: no material type {t:?} (material.types lists them)")))?;
            Ok((ty.id.to_string(), ty.params, ty.graph.clone().map(Box::new)))
        }
        (None, None) => Ok(("generic".to_string(), SurfaceParams::default(), None)),
    }
}

fn base(st: &State) -> Option<PathBuf> {
    st.path.as_deref().and_then(std::path::Path::parent).map(std::path::Path::to_path_buf)
}

fn member_of(bytes: &[u8]) -> Option<String> {
    let ext = match fsh_io::detect_image("", bytes)? {
        fsh_io::ImageFormat::Png => "png",
        fsh_io::ImageFormat::Jpeg => "jpg",
        fsh_io::ImageFormat::Hdr => "hdr",
        fsh_io::ImageFormat::Exr => "exr",
    };
    fsh_format::texture_member(bytes, ext)
}

/// Keeps every sent image in the project (a file that is missing, too large or not a picture keeps its path, and the
/// render reports it) and answers the look with document paths, and whether a member new to the project was kept.
pub(super) fn resolve(st: &mut State, look: &Look) -> (Resolved, bool) {
    let mut members = std::collections::BTreeMap::new();
    let b = base(st);
    let mut slots = Vec::with_capacity(look.textures.len());
    for t in &look.textures {
        let path = match &t.image {
            Image::Data(bytes) => member_of(bytes).map(|m| {
                members.insert(m.clone(), bytes.clone());
                format!("{}{m}", fsh_format::EMBED_SCHEME)
            }),
            Image::Path(p) => {
                let at = texture_location(p, b.as_deref());
                let fits = std::fs::metadata(&at).is_ok_and(|m| m.is_file() && m.len() <= fsh_format::MAX_EMBED_TEXTURE_BYTES as u64);
                fits.then(|| std::fs::read(&at).ok()).flatten().and_then(|bytes| {
                    member_of(&bytes).map(|m| {
                        members.insert(m.clone(), bytes);
                        format!("{}{m}", fsh_format::EMBED_SCHEME)
                    })
                })
            }
        };
        let path = path.unwrap_or_else(|| match &t.image {
            Image::Path(p) => p.clone(),
            Image::Data(_) => String::new(),
        });
        if !path.is_empty() {
            slots.push((t.input, t.slot.clone(), path));
        }
    }
    let added = keep(st, &mut members);
    (Resolved { type_id: look.type_id.clone(), params: look.params, graph: look.graph.clone(), slots }, added)
}

fn slot_json(slot: &TextureSlot, path: &str) -> Value {
    let mut v = serde_json::to_value(slot).unwrap_or(Value::Null);
    if let Value::Object(o) = &mut v {
        o.remove("texture");
        o.insert("image".into(), Value::String(path.to_string()));
    }
    v
}

fn canonical(type_id: &str, params: &SurfaceParams, graph: Option<&MaterialGraph>, slots: Map<String, Value>) -> String {
    let v = json!({
        "type_id": type_id,
        "params": serde_json::to_value(params).unwrap_or(Value::Null),
        "graph": graph.and_then(|g| serde_json::to_value(g).ok()).unwrap_or(Value::Null),
        "slots": Value::Object(slots),
    });
    fsh_format::sha256::sha256_hex(v.to_string().as_bytes(), 32)
}

/// The signature of a resolved look.
pub(super) fn signature(r: &Resolved) -> String {
    let slots = r.slots.iter().map(|(i, s, p)| (i.name().to_string(), slot_json(s, p))).collect();
    canonical(&r.type_id, &r.params, r.graph.as_deref(), slots)
}

/// The signature of a document material in the same form (labels are not part of it).
pub(super) fn current(doc: &Document, key: MaterialKey) -> Option<String> {
    let m = doc.material(key)?;
    let slots = m
        .slots
        .iter()
        .map(|(i, s)| {
            let path = doc.textures().get(&s.texture).map(|t| t.path.clone()).unwrap_or_default();
            (i.name().to_string(), slot_json(s, &path))
        })
        .collect();
    Some(canonical(&m.type_id, &m.params, m.graph.as_deref(), slots))
}

/// Writes a resolved look over the material `key` with ordinary material commands (type, parameters, graph, slots),
/// each only when it changes something.
pub(super) fn write(st: &mut State, key: MaterialKey, r: &Resolved, outs: &mut Vec<Outcome>) -> Result<()> {
    let mut run = |st: &mut State, name: &str, args: Value| -> Result<()> {
        let out = st.editor.dispatch(name, args)?;
        st.note(&out);
        outs.push(out);
        Ok(())
    };
    let k = key.raw();
    let Some(m) = st.editor.document().material(key).cloned() else { return Err(EngineError::state("a link material went missing")) };
    if m.type_id != r.type_id {
        run(st, "material.set_type", json!({"key": k, "type_id": r.type_id, "keep": true}))?;
    }
    if st.editor.document().material(key).map(|m| m.params) != Some(r.params) {
        run(st, "material.set_params", json!({"key": k, "values": serde_json::to_value(r.params).unwrap_or(Value::Null)}))?;
    }
    if st.editor.document().material(key).map(|m| m.graph.clone()) != Some(r.graph.clone()) {
        run(st, "material.set_graph", json!({"key": k, "graph": r.graph.as_deref().and_then(|g| serde_json::to_value(g).ok())}))?;
    }
    let doc = st.editor.document();
    let have: Vec<(MaterialInput, Value)> = doc
        .material(key)
        .map(|m| {
            m.slots
                .iter()
                .map(|(i, s)| (*i, slot_json(s, &doc.textures().get(&s.texture).map(|t| t.path.clone()).unwrap_or_default())))
                .collect()
        })
        .unwrap_or_default();
    for (input, _) in &have {
        if !r.slots.iter().any(|(i, _, _)| i == input) {
            run(st, "material.clear_slot", json!({"key": k, "input": input.name()}))?;
        }
    }
    for (input, slot, path) in &r.slots {
        let want = slot_json(slot, path);
        match have.iter().find(|(i, _)| i == input) {
            Some((_, v)) if *v == want => continue,
            Some(_) => run(st, "material.clear_slot", json!({"key": k, "input": input.name()}))?,
            None => {}
        }
        let mut s = serde_json::to_value(slot).unwrap_or(Value::Null);
        if let Value::Object(o) = &mut s {
            o.remove("texture");
        }
        run(st, "material.set_slot", json!({"key": k, "input": input.name(), "slot": s, "path": path}))?;
    }
    Ok(())
}
