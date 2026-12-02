//! Material types, textures and graphs (0.6.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{base64, get_u32, key_of};
use fsh_core::MaterialKey;
use fsh_scene::fsh_materials::{NoTextures, Program};
use fsh_scene::{
    bake_preview, compile_material, graph_kinds_json, types_json, ChangeLevel, Material, MaterialInput, RenderTexture,
    TextureTable, PREVIEW_MAX, PREVIEW_MIN,
};
use serde_json::{json, Value};

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn material_arg() -> Value {
    json!({"type": "object", "properties": {
        "key": {"type": "integer", "minimum": 1, "description": "Material (alias: material)"},
        "material": {"type": "integer", "minimum": 1, "description": "Same as key"}
    }, "additionalProperties": false})
}

fn preview_args() -> Value {
    let mut s = material_arg();
    s["properties"]["size"] = json!({"type": "integer", "minimum": PREVIEW_MIN, "maximum": PREVIEW_MAX, "default": 128, "description": "Map width and height in pixels"});
    s
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "material.types",
        description: "The material types (id, name, category, default parameters, the parameters each page shows with ranges and units, preset graph) and the measured metal colours.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "material.node_kinds",
        description: "Material graph node kinds with their input and output sockets, defaults and settings, and the material inputs slots and graph outputs may drive.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "material.program",
        description: "A material's compiled program: whether it is constant, the instructions, constants, outputs, textures it samples and its encoded size.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: material_arg,
    },
    ExtCommand {
        name: "material.preview_maps",
        description: "Small base colour, roughness, metalness and normal maps of a material baked in uv space by the CPU interpreter (base64 PNG), for the window's raster material view.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: preview_args,
    },
    ExtCommand {
        name: "material.get",
        description: "One material's full JSON (name, type, params, texture keys, slots, graph, labels), the document's texture references by key, and a summary of its compiled program.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: material_arg,
    },
    ExtCommand {
        name: "material.labels",
        description: "A material's labels in print order, each with its image path and pixel size (null when unknown), for the window's label list.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: material_arg,
    },
];

fn image_size(path: &std::path::Path) -> Option<[u32; 2]> {
    use std::io::Read;
    let mut head = Vec::new();
    std::fs::File::open(path).ok()?.take(512 * 1024).read_to_end(&mut head).ok()?;
    let be16 = |i: usize| head.get(i..i + 2).map(|b| u16::from_be_bytes([b[0], b[1]]) as u32);
    let be32 = |i: usize| head.get(i..i + 4).map(|b| u32::from_be_bytes([b[0], b[1], b[2], b[3]]));
    if head.starts_with(&[0x89, b'P', b'N', b'G']) {
        return Some([be32(16)?, be32(20)?]);
    }
    if !head.starts_with(&[0xff, 0xd8]) {
        return None;
    }
    let mut i = 2;
    while i + 9 < head.len() && head[i] == 0xff {
        let marker = head[i + 1];
        if (0xc0..=0xcf).contains(&marker) && !matches!(marker, 0xc4 | 0xc8 | 0xcc) {
            return Some([be16(i + 7)?, be16(i + 5)?]);
        }
        i += 2 + be16(i + 2)? as usize;
    }
    None
}

fn labels(st: &State, args: &Value) -> Result<Value> {
    let (key, m) = material(st, args)?;
    let doc = st.editor.document();
    let dir = st.path.as_deref().and_then(std::path::Path::parent);
    let list: Vec<Value> = m
        .labels
        .iter()
        .map(|l| {
            let mut v = serde_json::to_value(l).unwrap_or(Value::Null);
            let path = l.texture.and_then(|t| doc.textures().get(&t)).map(|t| t.path.clone());
            let size = path.as_deref().and_then(|p| {
                let p = std::path::Path::new(p);
                image_size(p).or_else(|| dir.and_then(|d| image_size(&d.join(p))))
            });
            v["path"] = json!(path);
            v["image_size"] = json!(size);
            v
        })
        .collect();
    Ok(json!({"key": key.raw(), "labels": list}))
}

fn material<'a>(st: &'a State, args: &Value) -> Result<(MaterialKey, &'a Material)> {
    let raw = args
        .get("key")
        .or_else(|| args.get("material"))
        .and_then(key_of)
        .ok_or_else(|| EngineError::args("needs key (a material key)"))?;
    let key = MaterialKey(raw);
    let m = st.editor.document().material(key).ok_or_else(|| EngineError::args(format!("no material with key {raw}")))?;
    Ok((key, m))
}

fn textures_json(list: &[RenderTexture]) -> Value {
    Value::Array(
        list.iter()
            .enumerate()
            .map(|(i, t)| json!({"index": i, "key": t.key.raw(), "path": t.path, "colour_space": t.colour_space, "mipmaps": t.mipmaps}))
            .collect(),
    )
}

fn program_json(p: &Program) -> Value {
    let rgb = |c: fsh_core::Rgb| json!([c.r, c.g, c.b]);
    let b = &p.base;
    json!({
        "constant": p.is_constant(),
        "instructions": p.code.len(),
        "registers": p.registers,
        "needs": p.needs,
        "constants": p.consts,
        "outputs": p.outputs.iter().map(|o| json!({"field": o.field.name(), "register": o.reg})).collect::<Vec<_>>(),
        "encoded_words": if p.is_constant() { 0 } else { p.encode().len() },
        "disassembly": p.disassemble(),
        "base": {
            "base_weight": b.base_weight, "base_color": rgb(b.base_color), "base_metalness": b.base_metalness,
            "base_diffuse_roughness": b.base_diffuse_roughness, "specular_weight": b.specular_weight,
            "specular_color": rgb(b.specular_color), "specular_roughness": b.specular_roughness, "specular_ior": b.specular_ior,
            "specular_anisotropy": b.specular_anisotropy, "transmission_weight": b.transmission_weight,
            "transmission_color": rgb(b.transmission_color), "coat_weight": b.coat_weight, "coat_color": rgb(b.coat_color),
            "coat_roughness": b.coat_roughness, "coat_ior": b.coat_ior, "fuzz_weight": b.fuzz_weight,
            "fuzz_color": rgb(b.fuzz_color), "fuzz_roughness": b.fuzz_roughness, "emission": rgb(b.emission),
            "opacity": b.opacity, "thin_walled": b.thin_walled,
        },
    })
}

fn get(st: &State, args: &Value) -> Result<Value> {
    let (key, m) = material(st, args)?;
    let doc = st.editor.document();
    let textures: serde_json::Map<String, Value> = doc
        .textures()
        .iter()
        .map(|(k, t)| (k.raw().to_string(), serde_json::to_value(t).unwrap_or(Value::Null)))
        .collect();
    let mut table = TextureTable::new(doc.textures());
    let program = match compile_material(m, &mut table) {
        Ok(p) => json!({
            "ok": true,
            "constant": p.is_constant(),
            "instructions": p.code.len(),
            "registers": p.registers,
            "needs": p.needs,
            "outputs": p.outputs.iter().map(|o| o.field.name()).collect::<Vec<_>>(),
            "textures": table.list.iter().map(|t| t.key.raw()).collect::<Vec<_>>(),
            "encoded_words": if p.is_constant() { 0 } else { p.encode().len() },
        }),
        Err(e) => json!({"ok": false, "error": e.to_string()}),
    };
    Ok(json!({
        "key": key.raw(),
        "material": serde_json::to_value(m).map_err(|e| EngineError::state(e.to_string()))?,
        "used_textures": m.texture_keys().iter().map(|k| k.raw()).collect::<Vec<_>>(),
        "textures": textures,
        "program": program,
    }))
}

fn png(size: u32, rgba: &[u8]) -> Result<String> {
    Ok(base64(&fsh_io::write_png_rgba8(size, size, rgba)?))
}

fn preview(st: &mut State, args: &Value) -> Result<Value> {
    let (key, m) = material(st, args)?;
    let m = m.clone();
    let size = get_u32(args, "size")?.unwrap_or(128).clamp(PREVIEW_MIN, PREVIEW_MAX);
    let list = {
        let mut table = TextureTable::new(st.editor.document().textures());
        compile_material(&m, &mut table)?;
        table.list
    };
    let set = crate::textures::lookup(st, &list);
    let sampler: &dyn fsh_scene::fsh_materials::TextureSampler = if list.is_empty() { &NoTextures } else { &set };
    let maps = bake_preview(&m, st.editor.document().textures(), size, sampler)?;
    let b = &maps.program.base;
    let lin = b.base_color.to_linear_srgb();
    Ok(json!({
        "key": key.raw(),
        "size": maps.size,
        "constant": maps.constant,
        "values": {"base_color": lin, "roughness": b.specular_roughness, "metalness": b.base_metalness, "opacity": b.opacity},
        "maps": {
            "base_color": png(maps.size, &maps.base_color)?,
            "roughness": png(maps.size, &maps.roughness)?,
            "metalness": png(maps.size, &maps.metalness)?,
            "normal": png(maps.size, &maps.normal)?,
        },
        "textures": textures_json(&maps.textures),
    }))
}

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "material.types" => Ok(types_json()),
        "material.node_kinds" => Ok(json!({
            "kinds": graph_kinds_json(),
            "inputs": MaterialInput::ALL.iter().map(|i| json!({"name": i.name(), "colour": i.is_colour(), "slot": i.slottable(), "graph": *i != MaterialInput::Bump})).collect::<Vec<_>>(),
        })),
        "material.program" => material(st, args).and_then(|(key, m)| {
            let mut table = TextureTable::new(st.editor.document().textures());
            let p = compile_material(m, &mut table)?;
            let mut v = program_json(&p);
            v["key"] = json!(key.raw());
            v["textures"] = textures_json(&table.list);
            Ok(v)
        }),
        "material.preview_maps" => preview(st, args),
        "material.labels" => labels(st, args),
        "material.get" => get(st, args),
        _ => return None,
    })
}
