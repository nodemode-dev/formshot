//! Characters with motion (0.31.0): form3d's F3CLIP skeletal clips (frg-motion) played on document nodes. Each bound
//! node follows its joint's motion relative to the clip's first frame, baked into translation and rotation tracks
//! with `anim.set_track`, so both tracers, motion blur, the timeline and every export see ordinary keyed animation.
//! The live link binds its parts through the same bake (`link.sync` upserts with `motion`).

use super::lighting::file_bytes;
use super::link::wire::decode_base64;
use super::toon::{in_group, Group};
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_str, key_of};
use frg_motion::{Clip, Playback};
use fsh_core::{DocKey, Mat4, NodeId, Quat, Vec3};
use fsh_scene::animation::commands::MAX_TRACK_KEYS;
use fsh_scene::{ChangeLevel, Document, NodeKind, Trs};
use serde_json::{json, Value};
use std::collections::BTreeMap;

/// Largest clip file read, bytes.
pub const MAX_CLIP_BYTES: u64 = 64 << 20;
/// Most cycles one bake plays.
pub const MAX_CYCLES: u32 = 1000;

fn clip_props() -> Value {
    json!({
        "clip": {"type": "string", "description": "An F3CLIP clip (form3d's skeletal clip format) as standard base64; or give path"},
        "path": {"type": "string", "description": "An .f3clip file (relative paths start at the document's folder); or give clip"}
    })
}

fn info_schema() -> Value {
    json!({"type": "object", "properties": clip_props(), "additionalProperties": false})
}

fn apply_schema() -> Value {
    let mut p = clip_props();
    let o = p.as_object_mut().expect("object");
    o.insert("bindings".into(), json!({"type": "array", "description": "Which node follows which joint; when absent, every node under root whose name is a joint's name (ignoring case)", "items": {
        "type": "object",
        "properties": {"node": {"anyOf": [{"type": "integer", "minimum": 1}, {"type": "string"}]}, "joint": {"type": "string", "description": "Joint name in the clip (anim.clip_info lists them)"}},
        "required": ["node", "joint"], "additionalProperties": false
    }}));
    o.insert("root".into(), json!({"anyOf": [{"type": "integer", "minimum": 1}, {"type": "string"}], "description": "Without bindings, match joint names only under this node (the whole scene when absent)"}));
    o.insert("space".into(), json!({"anyOf": [{"type": "integer", "minimum": 1}, {"type": "string"}], "description": "The node whose frame is the clip's space (Y up, Z forward, metres); the world when absent"}));
    o.insert("start".into(), json!({"type": "number", "default": 0, "description": "Seconds on the timeline where the clip's first frame lands"}));
    o.insert("cycles".into(), json!({"type": "integer", "minimum": 1, "maximum": MAX_CYCLES, "default": 1, "description": "Times the clip plays in a row (a looping clip carries its travel on)"}));
    o.insert("in_place".into(), json!({"type": "boolean", "default": false, "description": "Remove the root's horizontal travel"}));
    json!({"type": "object", "properties": p, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "anim.clip_info",
        description: "Read an F3CLIP skeletal clip (form3d's motion format) without changing anything: its name, frame rate, frames, duration, whether it loops, its root motion and travel, and its joints with their parents.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: info_schema,
    },
    ExtCommand {
        name: "anim.apply_clip",
        description: "Play an F3CLIP skeletal clip on nodes as one step: each bound node (a part per bone, or a group) follows its joint's motion relative to the clip's first frame, keyed as translation and rotation tracks from start, cycles times; a node under another bound node follows its joint relative to that node. The timeline grows to hold the clip. Replaces earlier translation and rotation keys of those nodes.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: apply_schema,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "anim.clip_info" => Some(info(st, args)),
        "anim.apply_clip" => Some(apply(engine, st, args)),
        _ => None,
    }
}

/// Reads and checks clip bytes.
pub(crate) fn read_clip(bytes: &[u8], what: &str) -> Result<Clip> {
    let clip = Clip::from_bytes(bytes).map_err(|e| EngineError::args(format!("{what}: {e}")))?;
    clip.check().map_err(|e| EngineError::args(format!("{what}: {e}")))?;
    Ok(clip)
}

fn clip_arg(st: &State, args: &Value) -> Result<Clip> {
    match (get_str(args, "clip"), get_str(args, "path")) {
        (Some(_), Some(_)) => Err(EngineError::args("give clip or path, not both")),
        (Some(b), None) => {
            let bytes = decode_base64(b.trim(), "clip")?;
            if bytes.len() as u64 > MAX_CLIP_BYTES {
                return Err(EngineError::args(format!("clip is larger than {} MiB", MAX_CLIP_BYTES >> 20)));
            }
            read_clip(&bytes, "clip")
        }
        (None, Some(p)) => read_clip(&file_bytes(st, p, MAX_CLIP_BYTES)?, p),
        (None, None) => Err(EngineError::args("give clip (base64) or path")),
    }
}

fn info(st: &State, args: &Value) -> Result<Value> {
    let clip = clip_arg(st, args)?;
    let s = &clip.skeleton;
    let joints: Vec<Value> = (0..s.len()).map(|j| json!({"name": s.names[j], "parent": s.parents[j].map(|p| s.names[p].clone())})).collect();
    let travel = clip.travel();
    Ok(json!({
        "name": clip.name,
        "fps": clip.fps,
        "frames": clip.frames,
        "duration": clip.duration(),
        "looping": clip.looping,
        "root_motion": clip.root_motion.as_str(),
        "root": s.names[clip.root()],
        "travel": [travel.x, travel.y, travel.z],
        "joints": joints,
        "animated_joints": clip.rotations.len(),
    }))
}

/// One node following one joint.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct Binding {
    pub node: NodeId,
    pub joint: usize,
}

/// How a clip is laid on the timeline.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Lay {
    pub start: f32,
    pub cycles: u32,
    pub in_place: bool,
    /// World placement of the clip's space.
    pub space: Mat4,
}

/// A bake: the `anim.set_track` arguments, two per node, and the last key's time.
pub(crate) struct Baked {
    pub tracks: Vec<Value>,
    pub end: f32,
    pub keys: usize,
}

fn v3(v: glam::Vec3) -> Vec3 {
    let a = v.to_array();
    Vec3::new(a[0], a[1], a[2])
}

fn q4(q: glam::Quat) -> Quat {
    let a = q.to_array();
    Quat::new(a[0], a[1], a[2], a[3]).normalize()
}

fn inv(m: &Mat4, what: &str) -> Result<Mat4> {
    m.inverse().ok_or_else(|| EngineError::state(format!("{what} has a singular placement, so it cannot follow a clip")))
}

/// Bakes a clip onto bound nodes. Joint motion is taken relative to the clip's first frame and carried into the
/// document through `space`: a node's world placement at time t is `S J(t) J(0)^-1 S^-1 W0`, with W0 its placement
/// now. Its parent's placement at t follows the nearest bound ancestor (or stays as it is), and the local placement
/// keyed is the parent's inverse times that.
pub(crate) fn bake(doc: &Document, clip: &Clip, binds: &[Binding], lay: &Lay) -> Result<Baked> {
    if binds.is_empty() {
        return Err(EngineError::args("no node is bound to a joint of the clip"));
    }
    if !(1..=MAX_CYCLES).contains(&lay.cycles) {
        return Err(EngineError::args(format!("cycles is 1 to {MAX_CYCLES}")));
    }
    if !lay.start.is_finite() {
        return Err(EngineError::args("start must be a finite number of seconds"));
    }
    let mut seen = BTreeMap::new();
    for b in binds {
        if b.joint >= clip.skeleton.len() {
            return Err(EngineError::args(format!("joint {} is outside the clip's skeleton", b.joint)));
        }
        if let Some(j) = seen.insert(b.node, b.joint) {
            return Err(EngineError::args(format!("node {} is bound twice (to {} and {})", b.node.raw(), clip.skeleton.names[j], clip.skeleton.names[b.joint])));
        }
        doc.get_node(b.node).map_err(EngineError::from)?;
    }
    let steps = if clip.looping { clip.frames } else { clip.frames - 1 };
    let samples = steps * lay.cycles as usize + 1;
    let keys = samples * binds.len() * 2;
    if samples > MAX_TRACK_KEYS {
        return Err(EngineError::args(format!("{samples} keys per node is more than a track holds ({MAX_TRACK_KEYS}); play fewer cycles")));
    }
    let dt = 1.0 / clip.fps;
    let play = Playback { wrap: lay.cycles > 1, in_place: lay.in_place };
    let space_inv = inv(&lay.space, "the clip's space")?;

    let first = clip.sample(0.0, play);
    let (r0, p0) = clip.skeleton.world(&first.rotations, &first.translations);
    let joint0_inv: Vec<Mat4> = binds.iter().map(|b| inv(&Mat4::from_trs(v3(p0[b.joint]), q4(r0[b.joint]), Vec3::ONE), "a joint")).collect::<Result<_>>()?;
    let w0: Vec<Mat4> = binds.iter().map(|b| doc.world_transform(b.node).map(|t| t.m).map_err(EngineError::from)).collect::<Result<_>>()?;
    let index: BTreeMap<NodeId, usize> = binds.iter().enumerate().map(|(i, b)| (b.node, i)).collect();
    // For each binding: its parent's placement now, and the nearest bound ancestor with the fixed step from that
    // ancestor's placement to the parent's.
    let mut parents: Vec<(Mat4, Option<(usize, Mat4)>)> = Vec::with_capacity(binds.len());
    for b in binds {
        let node = doc.get_node(b.node).map_err(EngineError::from)?;
        let p_now = match node.parent {
            Some(p) => doc.world_transform(p).map_err(EngineError::from)?.m,
            None => Mat4::IDENTITY,
        };
        let mut up = node.parent;
        let mut found = None;
        while let Some(a) = up {
            if let Some(&i) = index.get(&a) {
                found = Some((i, inv(&w0[i], "a bound node")? * p_now));
                break;
            }
            up = doc.node(a).and_then(|n| n.parent);
        }
        parents.push((p_now, found));
    }

    let mut trans: Vec<Vec<Value>> = vec![Vec::with_capacity(samples); binds.len()];
    let mut rots: Vec<Vec<Value>> = vec![Vec::with_capacity(samples); binds.len()];
    let mut last_q: Vec<Option<Quat>> = vec![None; binds.len()];
    let mut world = vec![Mat4::IDENTITY; binds.len()];
    for k in 0..samples {
        let t = k as f32 * dt;
        let pose = clip.sample(t, play);
        let (r, p) = clip.skeleton.world(&pose.rotations, &pose.translations);
        for (i, b) in binds.iter().enumerate() {
            let j = Mat4::from_trs(v3(p[b.joint]), q4(r[b.joint]), Vec3::ONE);
            world[i] = lay.space * j * joint0_inv[i] * space_inv * w0[i];
        }
        for i in 0..binds.len() {
            let parent = match parents[i] {
                (_, Some((a, step))) => world[a] * step,
                (p_now, None) => p_now,
            };
            let local = inv(&parent, "a bound node's parent")? * world[i];
            let trs = Trs::from_matrix(&local).map_err(|_| EngineError::state("a bound node's placement became singular"))?;
            let mut q = trs.rotation.normalize();
            if let Some(prev) = last_q[i] {
                if prev.dot(q) < 0.0 {
                    q = Quat::new(-q.x, -q.y, -q.z, -q.w);
                }
            }
            last_q[i] = Some(q);
            let time = lay.start + t;
            trans[i].push(json!({"time": time, "value": [trs.translation.x, trs.translation.y, trs.translation.z], "interpolation": "linear"}));
            rots[i].push(json!({"time": time, "value": [q.x, q.y, q.z, q.w], "interpolation": "linear"}));
        }
    }
    let mut tracks = Vec::with_capacity(binds.len() * 2);
    for (i, b) in binds.iter().enumerate() {
        let node = b.node.raw();
        tracks.push(json!({"target": {"kind": "transform", "node": node, "field": "translation"}, "keys": std::mem::take(&mut trans[i])}));
        tracks.push(json!({"target": {"kind": "transform", "node": node, "field": "rotation"}, "keys": std::mem::take(&mut rots[i])}));
    }
    Ok(Baked { tracks, end: lay.start + (samples - 1) as f32 * dt, keys })
}

/// Runs a bake's tracks and grows the timeline to hold it, inside the caller's group.
pub(crate) fn write(st: &mut State, baked: Baked, mut run: impl FnMut(&mut State, &str, Value) -> Result<()>) -> Result<()> {
    let end = st.editor.document().data().animation.end;
    for t in baked.tracks {
        run(st, "anim.set_track", t)?;
    }
    if baked.end > end {
        run(st, "anim.set", json!({"end": baked.end}))?;
    }
    Ok(())
}

fn node_arg(st: &State, v: &Value, what: &str) -> Result<NodeId> {
    let id = key_of(v).map(NodeId::from_raw).ok_or_else(|| EngineError::args(format!("{what} must be a node id")))?;
    st.editor.document().get_node(id).map_err(EngineError::from)?;
    Ok(id)
}

fn bindings(st: &State, clip: &Clip, args: &Value) -> Result<Vec<Binding>> {
    let s = &clip.skeleton;
    if let Some(list) = args.get("bindings").filter(|v| !v.is_null()) {
        let list = list.as_array().ok_or_else(|| EngineError::args("bindings must be an array"))?;
        let mut out = Vec::with_capacity(list.len());
        for (i, b) in list.iter().enumerate() {
            let node = node_arg(st, b.get("node").unwrap_or(&Value::Null), &format!("bindings[{i}].node"))?;
            let name = b.get("joint").and_then(Value::as_str).ok_or_else(|| EngineError::args(format!("bindings[{i}] needs joint")))?;
            let joint = s.joint(name).ok_or_else(|| EngineError::args(format!("the clip has no joint {name:?} (anim.clip_info lists them)")))?;
            out.push(Binding { node, joint });
        }
        return Ok(out);
    }
    let doc = st.editor.document();
    let root = match args.get("root").filter(|v| !v.is_null()) {
        Some(v) => Some(node_arg(st, v, "root")?),
        None => None,
    };
    let mut out = Vec::new();
    for (id, n) in doc.nodes() {
        if root.is_some_and(|r| !doc.is_same_or_ancestor(r, *id)) || matches!(n.kind, NodeKind::Light { .. }) {
            continue;
        }
        if let Some(joint) = s.names.iter().position(|j| j.eq_ignore_ascii_case(n.name.trim())) {
            out.push(Binding { node: *id, joint });
        }
    }
    if out.is_empty() {
        let some: Vec<&str> = s.names.iter().take(8).map(String::as_str).collect();
        return Err(EngineError::args(format!("no node is named after a joint of the clip (its joints include {}); give bindings", some.join(", "))));
    }
    Ok(out)
}

fn apply(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let clip = clip_arg(st, args)?;
    let binds = bindings(st, &clip, args)?;
    let space = match args.get("space").filter(|v| !v.is_null()) {
        Some(v) => {
            let id = node_arg(st, v, "space")?;
            st.editor.document().world_transform(id).map_err(EngineError::from)?.m
        }
        None => Mat4::IDENTITY,
    };
    let start = args.get("start").and_then(Value::as_f64).unwrap_or(0.0) as f32;
    let cycles = match args.get("cycles").filter(|v| !v.is_null()) {
        Some(v) => v.as_u64().filter(|c| (1..=MAX_CYCLES as u64).contains(c)).ok_or_else(|| EngineError::args(format!("cycles is a whole number from 1 to {MAX_CYCLES}")))? as u32,
        None => 1,
    };
    let lay = Lay { start, cycles, in_place: get_bool(args, "in_place").unwrap_or(false), space };
    let baked = bake(st.editor.document(), &clip, &binds, &lay)?;
    let (end, keys) = (baked.end, baked.keys);
    let label = format!("Play clip {}", if clip.name.is_empty() { "motion" } else { clip.name.as_str() });
    let mut reply = in_group(engine, st, "anim.apply_clip", &label, false, |st, g: &mut Group| {
        write(st, baked, |st, name, a| g.run(st, name, a).map(|_| ()))
    })?;
    let s = &clip.skeleton;
    reply["bound"] = Value::Array(binds.iter().map(|b| json!({"node": b.node.raw().to_string(), "joint": s.names[b.joint]})).collect());
    reply["start"] = json!(start);
    reply["end"] = json!(end);
    reply["keys"] = json!(keys);
    Ok(reply)
}
