use crate::engine::{Engine, State};
use crate::error::Result;
use crate::ext::import::textures::{embed, journal_textures, keep};
use fsh_core::{DocKey, MaterialKey, TextureKey};
use fsh_io::mapset::member_bytes;
use fsh_io::mtlx::{colour_space_name, MapSource, MaterialDraft};
use fsh_io::{RawScene, RawTexture, Watch};
use fsh_scene::{ChangeLevel, Command, Import, ImportMaterial, ImportPayload, ImportTexture, Material, MapProjection, Outcome, TextureRef, TextureSlot};
use serde_json::{json, Value};
use std::collections::BTreeMap;

fn uv_set_of(slot: &TextureSlot) -> u32 {
    match slot.projection {
        MapProjection::Uv { set } => set,
        _ => 0,
    }
}

/// Drafts made ready to import: the materials and their textures as one import payload (keys from the document's
/// next key), a summary per material, what happened to every image, and the image bytes to keep in the project.
pub(crate) struct Prepared {
    pub payload: ImportPayload,
    pub summaries: Vec<Value>,
    pub textures: Value,
    pub members: BTreeMap<String, Vec<u8>>,
    pub warnings: Vec<String>,
}

/// Adds the drafts as document materials with their textures (images kept in the project the way imports keep
/// theirs), as one undo step labelled `label`. Answers the change with the new keys, each material's slots and
/// warnings, and what happened to every image.
pub(super) fn add(engine: &Engine, st: &mut State, drafts: Vec<MaterialDraft>, label: &str, warnings: Vec<String>) -> Result<Value> {
    let Prepared { payload, mut summaries, textures: textures_json, mut members, warnings } = prepare(st, drafts, label, warnings);
    let new_textures = keep(st, &mut members);
    st.editor.begin_group(label);
    st.note_begin(label);
    let out = match st.editor.execute(Command::Import(Import { parent: None, payload })) {
        Ok(out) => {
            st.note(&out);
            st.editor.end_group()?;
            st.note_end();
            out
        }
        Err(e) => {
            if let Ok(back) = st.editor.abandon_group() {
                st.note(&back);
            }
            return Err(e.into());
        }
    };
    if new_textures {
        journal_textures(st);
    }
    let keys: Vec<u64> = match &out.command {
        Some(Command::Import(imp)) => imp.payload.materials.iter().map(|m| m.key.raw()).collect(),
        _ => Vec::new(),
    };
    for (s, k) in summaries.iter_mut().zip(&keys) {
        s["key"] = json!(k);
    }
    let mut reply = engine.changed(st, &Outcome { level: ChangeLevel::Full, ..out }, false);
    let mut all = reply.get("warnings").and_then(Value::as_array).cloned().unwrap_or_default();
    all.extend(warnings.into_iter().map(Value::from));
    reply["keys"] = json!(keys);
    reply["materials"] = json!(summaries);
    reply["warnings"] = Value::Array(all);
    reply["textures"] = textures_json;
    Ok(reply)
}

/// Turns drafts into an import payload with their textures, keyed from the document's next key; nothing changes yet.
pub(crate) fn prepare(st: &State, drafts: Vec<MaterialDraft>, label: &str, mut warnings: Vec<String>) -> Prepared {
    let mut raw = RawScene::named(label);
    let mut index: BTreeMap<(MapSource, &'static str), usize> = BTreeMap::new();
    let mut texture_of: Vec<Vec<Option<usize>>> = Vec::with_capacity(drafts.len());
    for d in &drafts {
        let mut row = Vec::with_capacity(d.maps.len());
        for m in &d.maps {
            let cs = colour_space_name(m.colour_space);
            let key = (m.source.clone(), cs);
            if let Some(&i) = index.get(&key) {
                row.push(Some(i));
                continue;
            }
            let uri = match &m.source {
                MapSource::File(p) => p.to_string_lossy().into_owned(),
                MapSource::Member { archive, member } => match index.iter().find(|((s, _), _)| s == &m.source).map(|(_, &i)| raw.textures[i].uri.clone()) {
                    Some(u) => u,
                    None => match member_bytes(archive, member) {
                        Ok(bytes) => raw.add_image(member.clone(), bytes),
                        Err(e) => {
                            warnings.push(format!("{}: {member} could not be read ({e}); its slot was left out", d.name));
                            row.push(None);
                            continue;
                        }
                    },
                },
            };
            raw.textures.push(RawTexture { uri, role: m.role, uv_set: uv_set_of(&m.slot), colour_space: cs });
            index.insert(key, raw.textures.len() - 1);
            row.push(Some(raw.textures.len() - 1));
        }
        texture_of.push(row);
    }
    let mut embeds = embed(&mut raw, None, &Watch::new());
    warnings.extend(embeds.warnings.iter().cloned());
    for m in &embeds.missing {
        let name = m.get("name").and_then(Value::as_str).unwrap_or("an image");
        let path = m.get("path").and_then(Value::as_str).unwrap_or("");
        warnings.push(format!("{name}: not found at {path}; its slot shows the input's value until the file is there"));
    }

    let doc = st.editor.document();
    let mut next = doc.next_key().max(1);
    let mut alloc = || {
        let k = next;
        next += 1;
        k
    };
    let mut payload = ImportPayload::default();
    let mut tex_key: Vec<Option<TextureKey>> = vec![None; raw.textures.len()];
    for (i, t) in raw.textures.iter().enumerate() {
        if t.uri.trim().is_empty() {
            continue;
        }
        let key = TextureKey::from_raw(alloc());
        tex_key[i] = Some(key);
        payload.textures.push(ImportTexture {
            key,
            texture: TextureRef { path: t.uri.clone(), role: t.role, uv_set: t.uv_set, colour_space: Some(t.colour_space.to_string()) },
        });
    }
    let mut summaries = Vec::with_capacity(drafts.len());
    for (d, row) in drafts.iter().zip(&texture_of) {
        let mut material = Material::new(d.name.clone(), d.type_id.clone(), d.params);
        let mut notes = d.warnings.clone();
        for (m, t) in d.maps.iter().zip(row) {
            let Some(key) = t.and_then(|t| tex_key[t]) else {
                if t.is_some() {
                    notes.push(format!("{}: the image could not be kept; its slot was left out", m.file));
                }
                continue;
            };
            if !material.textures.contains(&key) {
                material.textures.push(key);
            }
            let Some(input) = m.input else { continue };
            if material.slots.contains_key(&input) {
                notes.push(format!("{}: {} already has an image; this one was left out", m.file, input.name()));
                continue;
            }
            let slot = TextureSlot { texture: key, ..m.slot.clone() };
            match slot.validate(input) {
                Ok(()) => {
                    material.slots.insert(input, slot);
                }
                Err(e) => notes.push(format!("{}: {e}; its slot was left out", m.file)),
            }
        }
        if let Err(e) = material.validate() {
            notes.push(format!("parameters out of range were reset to the defaults ({e})"));
            material.params = fsh_scene::SurfaceParams::default();
        }
        let key = MaterialKey::from_raw(alloc());
        summaries.push(json!({
            "name": d.name,
            "model": d.model,
            "type": d.type_id,
            "slots": material.slots.keys().map(|i| i.name()).collect::<Vec<_>>(),
            "warnings": notes,
        }));
        payload.materials.push(ImportMaterial { key, material });
    }

    let textures = embeds.json();
    Prepared { payload, summaries, textures, members: std::mem::take(&mut embeds.members), warnings }
}
