//! The render farm's commands: workers, the token and batches sent to other machines (0.14.0). Native only;
//! in the browser build the group is empty.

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

#[cfg(not(target_arch = "wasm32"))]
use fsh_scene::ChangeLevel;

#[cfg(not(target_arch = "wasm32"))]
pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "farm.workers",
        description: "The render farm's workers kept on this machine: {workers: [{address, name, version, state (connecting, ready, busy, unreachable, refused), cores, slots, devices, jobs (ids rendering now), error}]}. An unreachable worker is tried again after 1, 2, 4 and up to 30 seconds; refused most often means another farm token.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: schema::none,
    },
    ExtCommand {
        name: "farm.add_worker",
        description: "Add a worker by host or host:port (port 7740 when absent) to the farm settings of this machine and start connecting to it with the farm token. Answers the worker and the list.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: schema::address,
    },
    ExtCommand {
        name: "farm.remove_worker",
        description: "Remove a worker from the farm settings of this machine; its running jobs go back to the queue. Answers whether it was there and the list.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: schema::address,
    },
    ExtCommand {
        name: "farm.token",
        description: "The farm token every machine of one farm shares: status, create (refused when one exists unless replace), import from a file another machine exported, or export to a new file (0600) for another machine. Answers {exists, path, fingerprint (8 hex digits to compare machines), problem}; the token itself is never answered.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: schema::token,
    },
    ExtCommand {
        name: "farm.submit",
        description: "Render the open document on the farm's workers: saves it to a temporary project, packs it with the files it references, and queues one job per shot, per valid configuration, per frame of a range, or the current view (all but a range at the time shown), named from the name template with the command line's tokens {name} {shot} {config} {frame}. Pictures arrive in folder through part files. Answers the batch id and its status (poll farm.status).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: schema::submit,
    },
    ExtCommand {
        name: "farm.status",
        description: "A batch's status, or every batch of this session: {id, label, state (running, done, failed, cancelled), folder, total, done, failed, cancelled, jobs: [{id, name, state (queued, sending, rendering, done, failed, cancelled), worker, progress, attempts, file, error, seconds}]}. A job whose worker drops is queued again, up to 3 tries.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: schema::status,
    },
    ExtCommand {
        name: "farm.cancel",
        description: "Cancel a batch: queued jobs are dropped and running ones stopped on their workers; pictures already written stay, and no part file is left under a picture's name. Answers whether it was running and its status.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: schema::cancel,
    },
];

#[cfg(not(target_arch = "wasm32"))]
pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "farm.workers" => run::workers(args),
        "farm.add_worker" => run::add_worker(args),
        "farm.remove_worker" => run::remove_worker(args),
        "farm.token" => run::token(args),
        "farm.submit" => run::submit(engine, st, args),
        "farm.status" => run::status(args),
        "farm.cancel" => run::cancel(args),
        _ => return None,
    })
}
