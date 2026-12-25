//! Command groups added from 0.5.0 on, one module each, so each group is written without touching the others.
//! A module lists its commands in `COMMANDS` and answers them in `dispatch`, returning `None` for any other name.

use crate::engine::{Engine, State};
use crate::error::Result;
use fsh_scene::ChangeLevel;
use serde_json::Value;

pub(crate) mod anim;
pub(crate) mod cad;
mod camera;
pub(crate) mod character;
pub(crate) mod configurator;
pub(crate) mod denoise;
mod exchange;
mod farm;
mod graph;
mod guide;
mod handoff;
mod hdri;
mod image;
pub(crate) mod import;
mod library;
pub(crate) mod lightgroup;
pub(crate) mod lighting;
mod link;
mod look;
mod motion;
mod toon;
mod materials;
mod matimport;
pub(crate) mod measure;
pub(crate) mod output;
pub(crate) mod shots;
mod spin;
pub(crate) mod templates;
pub(crate) mod transport;
mod uv;
pub(crate) mod variants;
pub(crate) mod video;
mod web;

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
        .chain(hdri::COMMANDS.iter())
        .chain(camera::COMMANDS.iter())
        .chain(image::COMMANDS.iter())
        .chain(output::COMMANDS.iter())
        .chain(denoise::COMMANDS.iter())
        .chain(shots::COMMANDS.iter())
        .chain(lightgroup::COMMANDS.iter())
        .chain(variants::COMMANDS.iter())
        .chain(configurator::COMMANDS.iter())
        .chain(templates::COMMANDS.iter())
        .chain(measure::COMMANDS.iter())
        .chain(anim::COMMANDS.iter())
        .chain(video::COMMANDS.iter())
        .chain(transport::COMMANDS.iter())
        .chain(graph::COMMANDS.iter())
        .chain(uv::COMMANDS.iter())
        .chain(exchange::COMMANDS.iter())
        .chain(web::COMMANDS.iter())
        .chain(spin::COMMANDS.iter())
        .chain(matimport::COMMANDS.iter())
        .chain(guide::COMMANDS.iter())
        .chain(link::COMMANDS.iter())
        .chain(look::COMMANDS.iter())
        .chain(toon::COMMANDS.iter())
        .chain(motion::COMMANDS.iter())
        .chain(character::COMMANDS.iter())
        .chain(farm::COMMANDS.iter())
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
    if let Some(r) = hdri::dispatch(engine, st, name, args) {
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
    if let Some(r) = lightgroup::dispatch(engine, st, name, args) {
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
    if let Some(r) = uv::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = exchange::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = web::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = spin::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = matimport::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = guide::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = link::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = look::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = toon::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = motion::dispatch(engine, st, name, args) {
        return Some(r);
    }
    if let Some(r) = character::dispatch(engine, st, name, args) {
        return Some(r);
    }
    farm::dispatch(engine, st, name, args)
}
