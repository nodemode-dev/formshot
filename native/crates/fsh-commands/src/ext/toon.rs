//! Toon rendering on form3d's frg-toon (0.30.0): the stylised head as parts with a painted mouth and frg-look eyes,
//! flat ink materials, and outlines (silhouettes, creases, open edges, region borders) seen from the active camera,
//! kept as strand parts that both engines draw.

use super::look::{lin, parse, png_member, png_member_wh, srgb8, vec3_arg};
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, key_of};
use frg_look::eye::{eye_texture, iris_atlas, EyeLook, IrisBands};
use frg_toon::{generate, lift, HeadParams, OutlineParams, Region, Topology, View};
use fsh_core::{DocKey, NodeId, Rgb, Vec2, Vec3};
use fsh_scene::fibres::MAX_STRAND_SEGMENTS;
use fsh_scene::{ChangeLevel, Command, Mesh, MeshAdd, NodeKind, Outcome, Projection};
use serde_json::{json, Map, Value};
use std::sync::Arc;

/// Metadata key on an outline part: the id of the part it outlines.
pub const OUTLINE_OF: &str = "toon.outline_of";
/// Metadata key on a generated head's group.
pub const TOON_HEAD: &str = "toon.head";
/// Name of the shared outline material, reused by later runs.
pub const INK_NAME: &str = "Toon ink";
/// Luminance that makes an unlit toon colour read as itself at exposure 0 (radiance = colour).
pub const FLAT_NITS: f32 = 100.0;

fn head_schema() -> Value {
    json!({"type": "object", "properties": {
        "params": {"type": "object", "description": "form3d stylised head parameters (height_m, width, depth, jaw, chin_forward, cheek, forehead, crown, ears, neck_length, neck_radius, eyes, nose, mouth, rings, segments, paint_size); absent fields take its defaults. Lengths are in head heights except height_m"},
        "colour": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "Skin colour, linear sRGB"},
        "eyes": {"type": "object", "description": "A form3d eye look for both eyes"},
        "lit": {"type": "boolean", "default": false, "description": "Shade the head with the scene's light (matte) instead of flat, unlit toon colours"},
        "name": {"type": "string"},
        "position": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "Where the head's origin (the chin's height, centred) goes, metres"},
        "parent": {"type": "integer", "minimum": 1}
    }, "additionalProperties": false})
}

fn outline_schema() -> Value {
    json!({"type": "object", "properties": {
        "ids": {"type": "array", "items": {"type": "integer", "minimum": 1}, "description": "Outline the visible triangle parts under these nodes (every visible part when absent)"},
        "width": {"type": "number", "exclusiveMinimum": 0, "maximum": 1, "default": 0.0015, "description": "Line width in metres"},
        "colour": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "Ink colour, linear sRGB (near black by default)"},
        "crease_deg": {"type": "number", "minimum": 0, "maximum": 180, "default": 50, "description": "Draw edges whose faces meet at more than this angle"},
        "silhouettes": {"type": "boolean", "default": true},
        "creases": {"type": "boolean", "default": true},
        "boundaries": {"type": "boolean", "default": true, "description": "Open edges of the mesh"},
        "borders": {"type": "boolean", "default": true, "description": "Where two materials of one part meet (not used yet: one material per part)"},
        "clear": {"type": "boolean", "default": false, "description": "Only remove the outlines of these parts"}
    }, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "toon.head",
        description: "Add a stylised (toon) head from form3d's generator as one step: a group with the skin and neck part, wearing a flat toon colour with the painted mouth, and the two eyeballs, wearing form3d's eye texture, set in almond openings. Unlit by default (it ignores the scene's light, as drawn characters do); lit makes it matte. Answers the group and part ids.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: head_schema,
    },
    ExtCommand {
        name: "toon.outlines",
        description: "Draw ink outlines on parts as seen from the active camera with form3d's outline extraction (silhouettes, creases, open edges), as strand parts under each part that both engines render. One step; running it again replaces the parts' outlines, so run it after moving the camera. clear only removes them.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: outline_schema,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "toon.head" => Some(head(engine, st, args)),
        "toon.outlines" => Some(outlines(engine, st, args)),
        _ => None,
    }
}

pub(super) struct Group {
    level: ChangeLevel,
    created: Vec<u64>,
}

impl Group {
    pub(super) fn run(&mut self, st: &mut State, name: &str, args: Value) -> Result<Outcome> {
        let out = st.editor.dispatch(name, args)?;
        st.note(&out);
        self.level = self.level.max(out.level);
        Ok(out)
    }

    pub(super) fn exec(&mut self, st: &mut State, cmd: Command) -> Result<Outcome> {
        let out = st.editor.execute(cmd)?;
        st.note(&out);
        self.level = self.level.max(out.level);
        Ok(out)
    }

    pub(super) fn made(&mut self, id: u64) {
        self.created.push(id);
    }

    pub(super) fn first(out: &Outcome) -> Result<u64> {
        out.created.first().copied().ok_or_else(|| EngineError::state(format!("{} made nothing", out.name)))
    }
}

pub(super) fn in_group(engine: &Engine, st: &mut State, name: &str, label: &str, embedded: bool, body: impl FnOnce(&mut State, &mut Group) -> Result<()>) -> Result<Value> {
    st.editor.begin_group(label);
    st.note_begin(label);
    let mut g = Group { level: ChangeLevel::None, created: Vec::new() };
    if let Err(e) = body(st, &mut g) {
        if let Ok(back) = st.editor.abandon_group() {
            st.note(&back);
        }
        return Err(e);
    }
    st.editor.end_group()?;
    st.note_end();
    st.journal_embedded(embedded);
    let out = Outcome { name: name.into(), level: g.level, created: g.created.clone(), merged: false, command: None };
    Ok(engine.changed(st, &out, false))
}

fn rgb(c: Rgb) -> Value {
    json!([c.r, c.g, c.b])
}

fn head_params(args: &Value) -> Result<HeadParams> {
    let mut base = serde_json::to_value(HeadParams::default()).map_err(|e| EngineError::state(e.to_string()))?;
    if let (Some(Value::Object(over)), Value::Object(b)) = (args.get("params"), &mut base) {
        merge(b, over);
    }
    let p: HeadParams = parse(&base, "params")?;
    if !(0.05..=1.0).contains(&p.height_m) {
        return Err(EngineError::args("params.height_m must be 0.05 to 1 metre (an adult's head is about 0.23)"));
    }
    if p.rings > 512 || p.segments > 512 || p.paint_size[0] > 4096 || p.paint_size[1] > 4096 {
        return Err(EngineError::args("params.rings and segments are at most 512 and paint_size at most 4096"));
    }
    Ok(p)
}

fn merge(base: &mut Map<String, Value>, over: &Map<String, Value>) {
    for (k, v) in over {
        match (base.get_mut(k), v) {
            (Some(Value::Object(b)), Value::Object(o)) => merge(b, o),
            _ => {
                base.insert(k.clone(), v.clone());
            }
        }
    }
}

fn part_mesh(name: &str, src: &frg_toon::ToonMesh, keep: impl Fn(Region) -> bool) -> Option<Mesh> {
    let mut map = vec![u32::MAX; src.positions.len()];
    let mut m = Mesh::default();
    m.name = name.into();
    let mut uvs = Vec::new();
    for (t, tri) in src.indices.chunks(3).enumerate() {
        if tri.len() < 3 || !src.regions.get(t).is_some_and(|r| keep(*r)) {
            continue;
        }
        for &i in tri {
            let i = i as usize;
            if map[i] == u32::MAX {
                map[i] = m.positions.len() as u32;
                let p = src.positions[i];
                m.positions.push(Vec3::new(p[0], p[1], p[2]));
                let n = src.normals.get(i).copied().unwrap_or([0.0, 1.0, 0.0]);
                m.normals.push(Vec3::new(n[0], n[1], n[2]));
                let uv = src.uvs.get(i).copied().unwrap_or([0.0, 0.0]);
                uvs.push(Vec2::new(uv[0], 1.0 - uv[1]));
            }
            m.indices.push(map[i]);
        }
    }
    m.uvs = vec![uvs];
    (!m.indices.is_empty()).then_some(m)
}

fn flat_material(g: &mut Group, st: &mut State, name: &str, colour: [f32; 3], map: &str, lit: bool) -> Result<u64> {
    let (type_id, values, input) = if lit {
        ("generic", json!({"base_color": rgb(lin(colour)), "specular_roughness": 0.6, "specular_weight": 0.3}), "base_color")
    } else {
        (
            "emissive",
            json!({"base_color": [0.0, 0.0, 0.0], "base_weight": 0.0, "specular_weight": 0.0, "emission_luminance": FLAT_NITS, "emission_color": rgb(lin(colour))}),
            "emission_color",
        )
    };
    let key = Group::first(&g.run(st, "material.create", json!({"type": type_id, "name": name}))?)?;
    g.run(st, "material.set_params", json!({"key": key, "values": values}))?;
    g.run(st, "material.set_slot", json!({"key": key, "input": input, "slot": {"colour_space": "srgb", "wrap": "clamp"}, "path": map}))?;
    Ok(key)
}

fn head(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let p = head_params(args)?;
    let colour: [f32; 3] = match args.get("colour").filter(|v| !v.is_null()) {
        Some(v) => parse(v, "colour")?,
        None => [0.93, 0.74, 0.62],
    };
    let look: EyeLook = match args.get("eyes").filter(|v| !v.is_null()) {
        Some(v) => parse(v, "eyes")?,
        None => EyeLook::default(),
    }
    .clamped();
    let lit = get_bool(args, "lit").unwrap_or(false);
    let name = args.get("name").and_then(Value::as_str).filter(|s| !s.trim().is_empty()).unwrap_or("Toon head").to_string();
    let parent = args.get("parent").and_then(key_of);
    let position = vec3_arg(args, "position")?.unwrap_or(Vec3::ZERO);
    let h = generate(&p);
    let skin = part_mesh("Toon skin", &h.mesh, |r| r != Region::Eye).ok_or_else(|| EngineError::state("the head has no skin"))?;
    let eyes = part_mesh("Toon eyes", &h.mesh, |r| r == Region::Eye);
    let paint = &h.mouth_paint;
    let mut skin_px = Vec::with_capacity(paint.width * paint.height * 4);
    let base = colour.map(srgb8);
    for px in paint.rgba.chunks(4) {
        let a = f32::from(px[3]) / 255.0;
        for c in 0..3 {
            skin_px.push((f32::from(base[c]) * (1.0 - a) + f32::from(px[c]) * a + 0.5) as u8);
        }
        skin_px.push(255);
    }
    let (skin_map, n1) = png_member_wh(st, &skin_px, paint.width, paint.height)?;
    let size = 512usize;
    let atlas = iris_atlas(&IrisBands::new(look.seed, look.iris.pattern, size, size / 4), &look.iris);
    let tex = eye_texture(&look, &atlas, size);
    let mut eye_px = Vec::with_capacity(size * size * 4);
    for c in tex.data.chunks(tex.channels.max(1)) {
        eye_px.extend_from_slice(&[srgb8(c[0]), srgb8(*c.get(1).unwrap_or(&c[0])), srgb8(*c.get(2).unwrap_or(&c[0])), 255]);
    }
    let (eye_map, n2) = png_member(st, &eye_px, tex.width)?;
    in_group(engine, st, "toon.head", "Toon head", n1 || n2, |st, g| {
        let mut gargs = json!({"name": name, "transform": {"translation": [position.x, position.y, position.z], "rotation": [0, 0, 0, 1], "scale": [1, 1, 1]}});
        if let Some(pid) = parent {
            gargs["parent"] = json!(pid);
        }
        let group = Group::first(&g.run(st, "scene.add_group", gargs)?)?;
        g.created.push(group);
        g.run(st, "scene.set_metadata", json!({"id": group, "key": TOON_HEAD, "value": "1"}))?;
        let skin_mat = flat_material(g, st, &format!("{name} skin"), colour, &skin_map, lit)?;
        let sk = Group::first(&g.exec(st, Command::MeshAdd(MeshAdd { key: None, mesh: Arc::new(skin) }))?)?;
        let skin_part = Group::first(&g.run(st, "scene.add_part", json!({"name": "Skin", "mesh": sk, "material": skin_mat, "parent": group}))?)?;
        g.created.push(skin_part);
        if let Some(eyes) = eyes {
            let eye_mat = flat_material(g, st, &format!("{name} eyes"), [1.0, 1.0, 1.0], &eye_map, lit)?;
            let ek = Group::first(&g.exec(st, Command::MeshAdd(MeshAdd { key: None, mesh: Arc::new(eyes) }))?)?;
            let eye_part = Group::first(&g.run(st, "scene.add_part", json!({"name": "Eyes", "mesh": ek, "material": eye_mat, "parent": group}))?)?;
            g.created.push(eye_part);
        }
        if !lit {
            g.run(st, "scene.set_ray_visibility", json!({"ids": [group], "rays": {"camera": true, "shadow": true, "diffuse": false, "glossy": false, "transmission": false}}))?;
        }
        Ok(())
    })
}

fn outline_targets(st: &State, ids: Option<&Vec<Value>>) -> Result<Vec<NodeId>> {
    let doc = st.editor.document();
    let roots: Vec<NodeId> = match ids {
        Some(list) => list.iter().map(|v| key_of(v).map(NodeId::from_raw).ok_or_else(|| EngineError::args("ids must be node ids"))).collect::<Result<_>>()?,
        None => doc.nodes().keys().copied().collect(),
    };
    let mut out = Vec::new();
    for r in roots {
        if doc.node(r).is_none() {
            return Err(EngineError::args(format!("no node with id {}", r.raw())));
        }
        for id in doc.subtree(r) {
            let Some(n) = doc.node(id) else { continue };
            let NodeKind::Part { mesh, .. } = n.kind else { continue };
            if n.metadata.contains_key(OUTLINE_OF) || !doc.is_visible(id) || out.contains(&id) {
                continue;
            }
            if doc.mesh(mesh).is_some_and(|m| m.triangle_count() > 0) {
                out.push(id);
            }
        }
    }
    out.sort_unstable();
    Ok(out)
}

fn strands(lines: &[frg_toon::Line], radius: f32) -> Option<Mesh> {
    let mut m = Mesh::default();
    m.name = "Outline".into();
    let cap = MAX_STRAND_SEGMENTS as usize + 1;
    for l in lines {
        let mut pts: Vec<Vec3> = l.points.iter().map(|p| Vec3::new(p[0], p[1], p[2])).collect();
        if l.closed && pts.len() > 2 {
            pts.push(pts[0]);
        }
        let mut start = 0usize;
        while start + 1 < pts.len() {
            let end = (start + cap).min(pts.len());
            let piece = &pts[start..end];
            if piece.len() >= 2 {
                m.strands.push(piece.len() as u32);
                m.positions.extend_from_slice(piece);
                m.radii.extend(std::iter::repeat_n(radius, piece.len()));
            }
            start = end - 1;
        }
    }
    (!m.strands.is_empty()).then_some(m)
}

fn outlines(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let targets = outline_targets(st, args.get("ids").and_then(Value::as_array))?;
    let width = args.get("width").and_then(Value::as_f64).unwrap_or(0.0015) as f32;
    if !(width > 0.0 && width <= 1.0) {
        return Err(EngineError::args("width must be above 0 and at most 1 metre"));
    }
    let colour: [f32; 3] = match args.get("colour").filter(|v| !v.is_null()) {
        Some(v) => parse(v, "colour")?,
        None => [0.015, 0.012, 0.012],
    };
    let flag = |k: &str| get_bool(args, k).unwrap_or(true);
    let params = OutlineParams {
        crease_deg: args.get("crease_deg").and_then(Value::as_f64).unwrap_or(50.0).clamp(0.0, 180.0) as f32,
        silhouettes: flag("silhouettes"),
        creases: flag("creases"),
        boundaries: flag("boundaries"),
        borders: flag("borders"),
        visible_side_only: true,
    };
    let clear = get_bool(args, "clear").unwrap_or(false);
    let doc = st.editor.document();
    let cam = doc.active_camera().clone();
    let old: Vec<u64> = doc
        .nodes()
        .iter()
        .filter(|(_, n)| n.metadata.get(OUTLINE_OF).and_then(|v| v.parse::<u64>().ok()).is_some_and(|o| targets.iter().any(|t| t.raw() == o)))
        .map(|(id, _)| id.raw())
        .collect();
    let mut made: Vec<(NodeId, Mesh)> = Vec::new();
    let mut segments = 0usize;
    if !clear {
        for &id in &targets {
            let (Some(n), Ok(world)) = (doc.node(id), doc.world_transform(id)) else { continue };
            let NodeKind::Part { mesh, .. } = n.kind else { continue };
            let Some(m) = doc.mesh(mesh) else { continue };
            let view = match cam.projection {
                Projection::Orthographic => {
                    let d = world.inv.transform_vector(cam.target - cam.position).normalize_or(Vec3::new(0.0, 0.0, -1.0));
                    View::Orthographic { direction: d.to_array() }
                }
                _ => View::Perspective { eye: world.inv.transform_point(cam.position).to_array() },
            };
            let scale = ((world.vector(Vec3::X).length() + world.vector(Vec3::Y).length() + world.vector(Vec3::Z).length()) / 3.0).max(1.0e-9);
            let positions: Vec<[f32; 3]> = m.positions.iter().map(|p| p.to_array()).collect();
            let topo = Topology::new(&positions, &m.indices, None);
            let mut lines = topo.extract(&positions, &view, &params);
            lift(&mut lines, &view, width / scale);
            if let Some(s) = strands(&lines, 0.5 * width / scale) {
                segments += s.positions.len().saturating_sub(s.strands.len());
                made.push((id, s));
            }
        }
    }
    let ink = doc.materials().iter().find(|(_, m)| m.name == INK_NAME).map(|(k, _)| k.raw());
    let count = made.len();
    let mut reply = in_group(engine, st, "toon.outlines", if clear { "Clear outlines" } else { "Outlines" }, false, |st, g| {
        if !old.is_empty() {
            g.run(st, "scene.remove", json!({"ids": old}))?;
        }
        if made.is_empty() {
            return Ok(());
        }
        let ink = match ink {
            Some(k) => k,
            None => Group::first(&g.run(st, "material.create", json!({"type": "generic", "name": INK_NAME}))?)?,
        };
        let c = rgb(lin(colour));
        g.run(st, "material.set_params", json!({"key": ink, "values": {"base_color": c, "fibre_own_color": true, "fibre_color": c, "fibre_roughness": 0.9, "fibre_radial_roughness": 1.0}}))?;
        let mut parts = Vec::new();
        for (target, mesh) in made {
            let key = Group::first(&g.exec(st, Command::MeshAdd(MeshAdd { key: None, mesh: Arc::new(mesh) }))?)?;
            let part = Group::first(&g.run(st, "scene.add_part", json!({"name": "Outline", "mesh": key, "material": ink, "parent": target.raw()}))?)?;
            g.run(st, "scene.set_metadata", json!({"id": part, "key": OUTLINE_OF, "value": target.raw().to_string()}))?;
            parts.push(part);
        }
        g.run(st, "scene.set_ray_visibility", json!({"ids": parts.clone(), "rays": {"camera": true, "shadow": false, "diffuse": false, "glossy": false, "transmission": false}}))?;
        g.created.extend(parts);
        Ok(())
    })?;
    reply["outlined"] = json!(count);
    reply["removed"] = json!(old.len());
    reply["segments"] = json!(segments);
    Ok(reply)
}
