//! Final renders: the queue, passes and image files (0.8.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use fsh_scene::{ChangeLevel, PassClass, PassKind, Passes};
use serde_json::{json, Value};

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "render.passes",
    description: "The render passes the engine can write beside the beauty (name, class, channels, whether it is scene-linear, how it is sampled, description), which of them the document asks for, and the occlusion distance. Ask for passes with render.set_settings values.passes (a list of pass names or the group names all, light, data, id and cryptomatte).",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: no_args,
}];

fn class_name(c: PassClass) -> &'static str {
    match c {
        PassClass::Light => "light",
        PassClass::Data => "data",
        PassClass::Id => "id",
        PassClass::Cryptomatte => "cryptomatte",
    }
}

fn sampling(k: PassKind) -> &'static str {
    match k {
        PassKind::Depth | PassKind::Position | PassKind::Roughness | PassKind::Uv | PassKind::ObjectId | PassKind::MaterialId => "first sample",
        PassKind::Normal | PassKind::Albedo => "mean over samples that hit",
        PassKind::SampleCount => "count",
        PassKind::CryptoObject | PassKind::CryptoMaterial => "coverage over every sample",
        _ => "mean over samples",
    }
}

fn passes_json(st: &State) -> Value {
    let rs = st.editor.document().render_settings();
    let list: Vec<Value> = PassKind::ALL
        .iter()
        .map(|k| {
            json!({
                "name": k.name(),
                "class": class_name(k.class()),
                "channels": k.channels(),
                "scene_linear": matches!(k.class(), PassClass::Light | PassClass::Data),
                "sampling": sampling(*k),
                "description": k.description(),
                "asked": rs.passes.contains(*k),
            })
        })
        .collect();
    json!({
        "passes": list,
        "asked": rs.passes.iter().map(|k| k.name()).collect::<Vec<_>>(),
        "ao_distance": rs.ao_distance,
        "light_sum": PassKind::LIGHT.iter().map(|k| k.name()).collect::<Vec<_>>(),
        "groups": Passes::GROUPS.iter().map(|g| (g.to_string(), json!(Passes::group(g).map(|p| p.iter().map(|k| k.name()).collect::<Vec<_>>())))).collect::<serde_json::Map<_, _>>(),
        "cryptomatte": {"version": "1.2", "hash": "MurmurHash3_32", "conversion": "uint32_to_float32", "ranks": 6, "layers": ["CryptoObject", "CryptoMaterial"]},
    })
}

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, _args: &Value) -> Option<Result<Value>> {
    match name {
        "render.passes" => Some(Ok(passes_json(st))),
        _ => None,
    }
}
