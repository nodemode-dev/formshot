//! Characters in the scene (0.33.0): the bodies, Ellie and the loose base meshes of form3d's data packs, added and
//! changed through `fsh-character`. Native only; in the browser build the group is empty.

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use serde_json::Value;

#[cfg(not(target_arch = "wasm32"))]
mod run;
#[cfg(not(target_arch = "wasm32"))]
mod schema;

#[cfg(target_arch = "wasm32")]
pub(super) static COMMANDS: &[ExtCommand] = &[];

#[cfg(target_arch = "wasm32")]
pub(super) fn dispatch(_engine: &Engine, _st: &mut State, _name: &str, _args: &Value) -> Option<Result<Value>> {
    None
}

#[cfg(target_arch = "wasm32")]
pub(crate) fn install() {}

#[cfg(not(target_arch = "wasm32"))]
pub(crate) fn install() {
    fsh_scene::animation::install_deformer(run::playing);
}

#[cfg(not(target_arch = "wasm32"))]
use fsh_scene::ChangeLevel;

#[cfg(not(target_arch = "wasm32"))]
pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "character.list",
        description: "The characters FormShot offers, the default first, with the data packs each needs and whether they are installed; the skin, hair and eye looks and their sliders; the hair, brow and lash styles; the body sliders; the base mesh library (heads with their shapes, skull, skeleton, hands, feet, eyes, jaws); and, for base, its poses by category and its clips. Packs are downloaded only when the person asks for them in the Characters window.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: schema::list,
    },
    ExtCommand {
        name: "character.add",
        description: "Add a character as one group: skin with its pigment and scattering, drawn eyes, teeth where the base has them, brows, lashes and hair as strands, posed from the pose library. Ellie arrives with her own textures, clothes and clips. Everything is one undo step, and the group keeps its recipe, so character.update can change it later.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: schema::add,
    },
    ExtCommand {
        name: "character.update",
        description: "Change a character made with character.add: another pose, look, hairstyle or slider value. Fields left out stay as they are, null puts one back to its default. Parts keep their materials unless what changed is their look. One undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: schema::update,
    },
    ExtCommand {
        name: "character.add_model",
        description: "Add one entry of the base mesh library (character.list names them) as a group: a head with its shape keys, a skull, the skeleton, a hand, foot, eye or jaw, or a body as authored, at a level of detail. Shapes marked child are heads on their own.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: schema::model,
    },
];

#[cfg(not(target_arch = "wasm32"))]
pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "character.list" => Some(run::list(args)),
        "character.add" => Some(run::add(engine, st, args)),
        "character.update" => Some(run::update(engine, st, args)),
        "character.add_model" => Some(run::add_model(engine, st, args)),
        _ => None,
    }
}
