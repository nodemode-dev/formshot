//! Command groups added from 0.5.0 on, one module each, so each group is written without touching the others.
//! A module lists its commands in `COMMANDS` and answers them in `dispatch`, returning `None` for any other name.

use crate::engine::{Engine, State};
use crate::error::Result;
use fsh_scene::ChangeLevel;
use serde_json::Value;

pub(crate) mod anim;
pub(crate) mod cad;
mod camera;
pub(crate) mod configurator;
pub(crate) mod denoise;
mod graph;
mod handoff;
mod image;
pub(crate) mod import;
mod library;
pub(crate) mod lighting;
mod materials;
pub(crate) mod measure;
pub(crate) mod output;
pub(crate) mod shots;
pub(crate) mod templates;
pub(crate) mod transport;
mod uv;
pub(crate) mod variants;
pub(crate) mod video;

/// One command of a group: catalogue fields and a function giving its argument schema.
pub(crate) struct ExtCommand {
    pub name: &'static str,
    pub description: &'static str,
    pub level: ChangeLevel,
    pub mutates: bool,
    pub read_only: bool,
    pub schema: fn() -> Value,
}

/// Every group's commands, in catalogue order.
pub(crate) fn commands() -> impl Iterator<Item = &'static ExtCommand> {
    import::COMMANDS
        .iter()
        .chain(cad::COMMANDS.iter())
        .chain(handoff::COMMANDS.iter())
        .chain(materials::COMMANDS.iter())
        .chain(library::COMMANDS.iter())
        .chain(lighting::COMMANDS.iter())
        .chain(camera::COMMANDS.iter())
        .chain(image::COMMANDS.iter())
        .chain(output::COMMANDS.iter())
        .chain(denoise::COMMANDS.iter())
        .chain(shots::COMMANDS.iter())
        .chain(variants::COMMANDS.iter())
        .chain(configurator::COMMANDS.iter())
        .chain(templates::COMMANDS.iter())
        .chain(measure::COMMANDS.iter())
        .chain(anim::COMMANDS.iter())
        .chain(video::COMMANDS.iter())
        .chain(transport::COMMANDS.iter())
        .chain(graph::COMMANDS.iter())
        .chain(uv::COMMANDS.iter())
}

/// Answers `name` when one of the groups owns it.
pub(crate) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    if let Some(r) = import::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = cad::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = handoff::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = materials::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = library::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = lighting::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = camera::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = image::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = output::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = denoise::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = shots::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = variants::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = configurator::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = templates::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = measure::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = anim::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = video::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = transport::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = graph::dispatch(engine, st, name, args) {
        return Some(r);
    }
    uv::dispatch(engine, st, name, args)
}
