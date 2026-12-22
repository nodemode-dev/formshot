//! Character looks on form3d's frg-look (0.28.0): skin from the spectral pigment model and its diffusion profile,
//! eye materials from the eye schema with the procedural iris, and makeup layers baked into a part's texture maps.

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_u32, key_of};
use frg_look::eye::{eye_texture, iris_atlas, EyeLook, IrisBands};
use frg_look::makeup::{composite, vertex_masks, FaceChart, FaceFrame, Layer, Surface};
use frg_look::{LookRecord, SkinLook};
use fsh_core::{DocKey, MaterialKey, NodeId, Rgb, Vec2, Vec3};
use fsh_scene::mesh_replace::MeshReplace;
use fsh_scene::{ChangeLevel, Command, Mesh, NodeKind, Outcome, SurfaceParams};
use std::sync::Arc;
use serde_json::{json, Value};

/// Most texels on a side of a baked eye or makeup map.
pub const MAX_LOOK_MAP: u32 = 4096;
/// Smallest side of a baked map.
pub const MIN_LOOK_MAP: u32 = 64;

fn skin_schema() -> Value {
    json!({"type": "object", "properties": {
        "key": {"type": "integer", "minimum": 1, "description": "Material to write (alias: material)"},
        "material": {"type": "integer", "minimum": 1, "description": "Same as key"},
        "pigment": {"type": "object", "description": "melanin 0..0.5, eumelanin share 0..1, epidermis_um 35..160, hemoglobin (blood volume) 0.001..0.1, oxygenation 0..1; absent fields take form3d's defaults",
            "properties": {"melanin": {"type": "number"}, "eumelanin": {"type": "number"}, "epidermis_um": {"type": "number"}, "hemoglobin": {"type": "number"}, "oxygenation": {"type": "number"}}},
        "albedo": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "An authored base colour (linear sRGB) carried to the pigment by its gain instead of the pigment's own colour"},
        "reference": {"type": "object", "description": "The pigment the authored albedo was made at (form3d's defaults when absent)"},
        "skin": {"type": "object", "description": "A whole form3d skin look (pigment, reference, albedo, compression, modifiers, specular, subsurface, detail); pigment, albedo and reference above override its fields"},
        "keep_type": {"type": "boolean", "default": false, "description": "Keep the material's type instead of making it Skin"},
        "dry_run": {"type": "boolean", "default": false, "description": "Answer the parameters without changing the material"}
    }, "additionalProperties": false})
}

fn eye_schema() -> Value {
    json!({"type": "object", "properties": {
        "eyeball": {"type": "integer", "minimum": 1, "description": "Material of the eyeball under the cornea: gets the sclera, its vessels, the iris and the pupil as a base colour map on the front-hemisphere projection (texture radius 0.5 is 90 degrees off axis)"},
        "cornea": {"type": "integer", "minimum": 1, "description": "Material of the clear cornea shell"},
        "look": {"type": "object", "description": "A form3d eye look (iris, pupil, cornea, sclera, seed); absent fields take its defaults"},
        "size": {"type": "integer", "minimum": MIN_LOOK_MAP, "maximum": MAX_LOOK_MAP, "default": 1024, "description": "Eye map side in pixels"},
        "eye_part": {"type": "integer", "minimum": 1, "description": "An eyeball part whose mesh gets uv set 0 on the front-hemisphere projection about its bounds' centre, so the map lands on a sphere made in FormShot (every part showing that mesh changes)"},
        "forward": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "default": [0, 0, 1], "description": "The eye's line of sight in the eye part's mesh coordinates"}
    }, "additionalProperties": false})
}

fn makeup_schema() -> Value {
    json!({"type": "object", "properties": {
        "part": {"type": "integer", "minimum": 1, "description": "The face part: a triangle mesh with a uv set"},
        "key": {"type": "integer", "minimum": 1, "description": "Material that receives the maps; the part's own material when absent"},
        "eye_left": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "Centre of the subject's left eye, in the part's mesh coordinates"},
        "eye_right": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "Centre of the subject's right eye, in the part's mesh coordinates"},
        "up": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "The face's up direction (0, 1, 0)"},
        "nose_tip": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3},
        "mouth": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "Mouth centre"},
        "mouth_corner": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3},
        "chin": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3},
        "layers": {"type": "array", "description": "In order, bottom first: {kind (foundation, concealer, blush, contour, highlight, bronzer, eyeshadow, eyeliner, brow_tint, lipstick, lip_gloss), color (linear sRGB), opacity 0..1, optional blend (normal or multiply), roughness, gloss}",
            "items": {"type": "object", "properties": {"kind": {"type": "string"}, "color": {"type": "array", "items": {"type": "number"}}, "opacity": {"type": "number"}, "blend": {"type": "string"}, "roughness": {"type": "number"}, "gloss": {"type": "number"}}, "required": ["kind"]}},
        "size": {"type": "integer", "minimum": MIN_LOOK_MAP, "maximum": MAX_LOOK_MAP, "default": 1024, "description": "Map side in pixels"},
        "uv_set": {"type": "integer", "minimum": 0, "default": 0}
    }, "required": ["part", "eye_left", "eye_right", "layers"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "material.skin_from_pigment",
        description: "Make a material skin from a pigment state (melanin, eumelanin share, epidermis thickness, blood volume, oxygenation) with form3d's spectral pigment model: base colour (or an authored albedo carried by the pigment's gain), subsurface colour, radius and per-channel scale from the diffusion profile, the broad skin lobe and the oil coat, and fuzz. One undo step; dry_run answers the values only.",
        level: ChangeLevel::Region,
        mutates: true,
        read_only: false,
        schema: skin_schema,
    },
    ExtCommand {
        name: "material.eye_from_look",
        description: "Dress an eye from a form3d eye look: the eyeball material gets a baked map of the sclera with its vessels, the procedural iris and the pupil, with the sclera's scattering; the cornea material becomes the clear shell (index 1.376). One undo step; the map is kept in the project.",
        level: ChangeLevel::Region,
        mutates: true,
        read_only: false,
        schema: eye_schema,
    },
    ExtCommand {
        name: "material.makeup",
        description: "Bake makeup layers (foundation, concealer, blush, contour, highlight, bronzer, eyeshadow, eyeliner, brow tint, lipstick, lip gloss) over a face part's material into base colour, roughness and coat (gloss) maps on its uv set. Masks sit on a face chart fitted from the eye centres and optional nose tip, mouth, mouth corner and chin given in the part's mesh coordinates. One undo step; the maps are kept in the project.",
        level: ChangeLevel::Region,
        mutates: true,
        read_only: false,
        schema: makeup_schema,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "material.skin_from_pigment" => Some(skin(engine, st, args)),
        "material.eye_from_look" => Some(eye(engine, st, args)),
        "material.makeup" => Some(makeup(engine, st, args)),
        _ => None,
    }
}

fn material_key(st: &State, args: &Value, field: &str) -> Result<Option<MaterialKey>> {
    let Some(v) = args.get(field).filter(|v| !v.is_null()) else { return Ok(None) };
    let k = key_of(v).map(MaterialKey::from_raw).ok_or_else(|| EngineError::args(format!("{field} must be a material key")))?;
    if st.editor.document().material(k).is_none() {
        return Err(EngineError::args(format!("no material with key {}", k.raw())));
    }
    Ok(Some(k))
}

pub(super) fn parse<T: serde::de::DeserializeOwned>(v: &Value, what: &str) -> Result<T> {
    serde_json::from_value(v.clone()).map_err(|e| EngineError::args(format!("{what}: {e}")))
}

pub(super) fn vec3_arg(args: &Value, k: &str) -> Result<Option<Vec3>> {
    let Some(v) = args.get(k).filter(|v| !v.is_null()) else { return Ok(None) };
    let a: [f32; 3] = parse(v, k)?;
    if a.iter().any(|x| !x.is_finite()) {
        return Err(EngineError::args(format!("{k} must hold finite numbers")));
    }
    Ok(Some(Vec3::new(a[0], a[1], a[2])))
}

fn map_size(args: &Value) -> Result<usize> {
    let s = get_u32(args, "size")?.unwrap_or(1024);
    if !(MIN_LOOK_MAP..=MAX_LOOK_MAP).contains(&s) {
        return Err(EngineError::args(format!("size must be {MIN_LOOK_MAP} to {MAX_LOOK_MAP}")));
    }
    Ok(s as usize)
}

/// Runs document commands as one history group and answers like a single command.
pub(super) fn grouped(engine: &Engine, st: &mut State, name: &str, label: &str, steps: Vec<(&str, Value)>, embedded: bool) -> Result<Value> {
    grouped_with(engine, st, name, label, Vec::new(), steps, embedded)
}

fn grouped_with(engine: &Engine, st: &mut State, name: &str, label: &str, first: Vec<Command>, steps: Vec<(&str, Value)>, embedded: bool) -> Result<Value> {
    st.editor.begin_group(label);
    st.note_begin(label);
    let mut level = ChangeLevel::None;
    let result = (|| -> Result<()> {
        for c in first {
            let out = st.editor.execute(c)?;
            st.note(&out);
            level = level.max(out.level);
        }
        for (n, a) in steps {
            let out = st.editor.dispatch(n, a)?;
            st.note(&out);
            level = level.max(out.level);
        }
        Ok(())
    })();
    if let Err(e) = result {
        if let Ok(back) = st.editor.abandon_group() {
            st.note(&back);
        }
        return Err(e);
    }
    st.editor.end_group()?;
    st.note_end();
    st.journal_embedded(embedded);
    Ok(engine.changed(st, &Outcome { name: name.into(), level, created: Vec::new(), merged: false, command: None }, false))
}

pub(super) fn lin(c: [f32; 3]) -> Rgb {
    Rgb::from_linear_srgb(c.map(|v| if v.is_finite() { v.max(0.0) } else { 0.0 }))
}

pub(super) fn skin_params(base: SurfaceParams, look: &LookRecord) -> SurfaceParams {
    let s = look.openpbr_skin();
    let mut p = base;
    p.base_weight = s.base_weight;
    p.base_color = lin(s.base_color);
    p.specular_weight = s.specular_weight;
    p.specular_ior = s.specular_ior;
    p.specular_roughness = s.specular_roughness;
    p.coat_weight = s.coat_weight;
    p.coat_roughness = s.coat_roughness;
    p.coat_ior = s.coat_ior;
    p.subsurface_weight = s.subsurface_weight;
    p.subsurface_color = lin(s.subsurface_color);
    p.subsurface_radius = (s.subsurface_radius * 1.0e-3).max(1.0e-6);
    p.subsurface_radius_scale = Rgb::new(s.subsurface_radius_scale[0], s.subsurface_radius_scale[1], s.subsurface_radius_scale[2]);
    p.subsurface_scatter_anisotropy = s.subsurface_scatter_anisotropy;
    p.fuzz_weight = s.fuzz_weight;
    p.fuzz_color = lin(s.fuzz_color);
    p.fuzz_roughness = s.fuzz_roughness;
    p
}

fn skin(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let key = match material_key(st, args, "key")? {
        Some(k) => k,
        None => material_key(st, args, "material")?.ok_or_else(|| EngineError::args("key must name a material"))?,
    };
    let mut look: SkinLook = match args.get("skin").filter(|v| !v.is_null()) {
        Some(v) => parse(v, "skin")?,
        None => SkinLook::default(),
    };
    if let Some(v) = args.get("pigment").filter(|v| !v.is_null()) {
        look.pigment = parse(v, "pigment")?;
    }
    if let Some(v) = args.get("reference").filter(|v| !v.is_null()) {
        look.reference = parse(v, "reference")?;
    }
    if let Some(v) = args.get("albedo").filter(|v| !v.is_null()) {
        look.albedo = Some(parse::<[f32; 3]>(v, "albedo")?);
    }
    look.pigment = look.pigment.clamped();
    look.reference = look.reference.clamped();
    let record = LookRecord { skin: look, ..LookRecord::default() };
    let doc = st.editor.document();
    let m = doc.material(key).ok_or_else(|| EngineError::args("the material went missing"))?;
    let params = skin_params(m.params, &record);
    let pbr = record.openpbr_skin();
    let answer = json!({
        "pigment": serde_json::to_value(record.skin.pigment).unwrap_or(Value::Null),
        "base_color_linear_srgb": pbr.base_color,
        "subsurface_color_linear_srgb": pbr.subsurface_color,
        "subsurface_radius_mm": pbr.subsurface_radius,
        "subsurface_radius_scale": pbr.subsurface_radius_scale,
        "specular_ior": pbr.specular_ior,
        "specular_roughness": pbr.specular_roughness,
        "coat_weight": pbr.coat_weight,
        "fuzz_weight": pbr.fuzz_weight,
    });
    if get_bool(args, "dry_run").unwrap_or(false) {
        return Ok(json!({"ok": true, "change": "none", "skin": answer}));
    }
    let mut steps = Vec::new();
    if !get_bool(args, "keep_type").unwrap_or(false) && m.type_id != "skin" {
        steps.push(("material.set_type", json!({"key": key.raw(), "type_id": "skin", "keep": true})));
    }
    steps.push(("material.set_params", json!({"key": key.raw(), "values": serde_json::to_value(params).unwrap_or(Value::Null)})));
    let mut reply = grouped(engine, st, "material.skin_from_pigment", "Skin from pigment", steps, false)?;
    reply["skin"] = answer;
    Ok(reply)
}

pub(super) fn png_member(st: &mut State, rgba: &[u8], size: usize) -> Result<(String, bool)> {
    png_member_wh(st, rgba, size, size)
}

pub(super) fn png_member_wh(st: &mut State, rgba: &[u8], width: usize, height: usize) -> Result<(String, bool)> {
    let bytes = fsh_io::write_png_rgba8(width as u32, height as u32, rgba).map_err(|e| EngineError::File(format!("could not encode a look map: {e}")))?;
    let member = fsh_format::texture_member(&bytes, "png").ok_or_else(|| EngineError::state("a look map has no project member name"))?;
    let new = !st.kept.textures.contains_key(&member);
    st.kept.textures.entry(member.clone()).or_insert(bytes);
    Ok((format!("{}{member}", fsh_format::EMBED_SCHEME), new))
}

pub(super) fn srgb8(v: f32) -> u8 {
    (fsh_core::color::srgb_encode(v.clamp(0.0, 1.0)) * 255.0 + 0.5) as u8
}

/// The whole eye (sclera, vessels, iris, pupil) drawn on the front-hemisphere projection, kept in the project.
pub(super) fn eye_map(st: &mut State, look: &EyeLook, size: usize) -> Result<(String, bool)> {
    let bands = IrisBands::new(look.seed, look.iris.pattern, size, (size / 4).max(16));
    let atlas = iris_atlas(&bands, &look.iris);
    let tex = eye_texture(look, &atlas, size);
    let n = tex.width * tex.height;
    let mut rgba = Vec::with_capacity(n * 4);
    for i in 0..n {
        let c = &tex.data[i * tex.channels..(i + 1) * tex.channels];
        rgba.extend_from_slice(&[srgb8(c[0]), srgb8(*c.get(1).unwrap_or(&c[0])), srgb8(*c.get(2).unwrap_or(&c[0])), 255]);
    }
    png_member(st, &rgba, tex.width)
}

fn eye(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let eyeball = material_key(st, args, "eyeball")?;
    let cornea = material_key(st, args, "cornea")?;
    if eyeball.is_none() && cornea.is_none() {
        return Err(EngineError::args("give eyeball, cornea or both"));
    }
    let look: EyeLook = match args.get("look").filter(|v| !v.is_null()) {
        Some(v) => parse(v, "look")?,
        None => EyeLook::default(),
    };
    let look = look.clamped();
    let record = LookRecord { eyes: look, ..LookRecord::default() };
    let pbr = record.openpbr_eye();
    let size = map_size(args)?;
    let mut steps: Vec<(&str, Value)> = Vec::new();
    let mut embedded = false;
    let mut map = Value::Null;
    if let Some(k) = cornea {
        let p = st.editor.document().material(k).map(|m| m.params).unwrap_or_default();
        if st.editor.document().material(k).is_some_and(|m| m.type_id != "eye_cornea") {
            steps.push(("material.set_type", json!({"key": k.raw(), "type_id": "eye_cornea", "keep": true})));
        }
        let p = SurfaceParams { specular_ior: pbr.cornea_ior, specular_roughness: pbr.cornea_roughness, ..p };
        steps.push(("material.set_params", json!({"key": k.raw(), "values": serde_json::to_value(p).unwrap_or(Value::Null)})));
    }
    if let Some(k) = eyeball {
        let (path, new) = eye_map(st, &look, size)?;
        embedded |= new;
        let p = st.editor.document().material(k).map(|m| m.params).unwrap_or_default();
        if st.editor.document().material(k).is_some_and(|m| m.type_id != "eye_sclera") {
            steps.push(("material.set_type", json!({"key": k.raw(), "type_id": "eye_sclera", "keep": true})));
        }
        let p = SurfaceParams {
            base_color: lin(pbr.sclera_color),
            subsurface_weight: 1.0,
            subsurface_color: lin(pbr.sclera_color),
            subsurface_radius: (pbr.sclera_subsurface_radius * 1.0e-3).max(1.0e-6),
            specular_roughness: pbr.sclera_specular_roughness,
            ..p
        };
        steps.push(("material.set_params", json!({"key": k.raw(), "values": serde_json::to_value(p).unwrap_or(Value::Null)})));
        steps.push(("material.set_slot", json!({"key": k.raw(), "input": "base_color", "slot": {"colour_space": "srgb", "wrap": "clamp"}, "path": path})));
        steps.push(("material.set_slot", json!({"key": k.raw(), "input": "subsurface_color", "slot": {"colour_space": "srgb", "wrap": "clamp"}, "path": path})));
        map = json!(path);
    }
    let forward = vec3_arg(args, "forward")?.unwrap_or(Vec3::Z);
    if forward.length() < 1.0e-6 {
        return Err(EngineError::args("forward must not be zero"));
    }
    let forward = forward.normalize();
    let mut first = Vec::new();
    let mut warnings = Vec::new();
    if let Some(v) = args.get("eye_part").filter(|v| !v.is_null()) {
        let id = key_of(v).map(NodeId::from_raw).ok_or_else(|| EngineError::args("eye_part must be a node id"))?;
        let doc = st.editor.document();
        let Some(NodeKind::Part { mesh: mk, .. }) = doc.node(id).map(|n| &n.kind) else {
            return Err(EngineError::args(format!("node {} is not a part", id.raw())));
        };
        let mk = *mk;
        let mesh = doc.mesh(mk).filter(|m| m.triangle_count() > 0).ok_or_else(|| EngineError::args("the eye part's mesh has no triangles"))?;
        let mut m: Mesh = Mesh::clone(mesh);
        let uvs = eye_uvs(&m, forward);
        if m.uvs.is_empty() {
            m.uvs.push(uvs);
        } else {
            m.uvs[0] = uvs;
        }
        first.push(Command::MeshReplace(MeshReplace { key: mk, mesh: Arc::new(m), merge: false }));
    } else if let Some(k) = eyeball {
        let doc = st.editor.document();
        for (id, n) in doc.nodes() {
            let NodeKind::Part { mesh, material: Some(mat) } = n.kind else { continue };
            if mat != k {
                continue;
            }
            if doc.mesh(mesh).is_some_and(|m| !eye_uvs_match(m, forward)) {
                warnings.push(format!(
                    "part {} ({}) has no uvs on the front-hemisphere projection, so the iris will not show on it; run again with eye_part {} to write them",
                    id.raw(),
                    n.name,
                    id.raw()
                ));
            }
        }
    }
    let mut reply = grouped_with(engine, st, "material.eye_from_look", "Eye from look", first, steps, embedded)?;
    if !warnings.is_empty() {
        reply["warnings"] = json!(warnings);
    }
    reply["eye_map"] = map;
    reply["cornea_ior"] = json!(pbr.cornea_ior);
    Ok(reply)
}

fn eye_uv(d: Vec3, forward: Vec3, side: Vec3, up: Vec3) -> Vec2 {
    let r = d.dot(forward).clamp(-1.0, 1.0).acos() / std::f32::consts::PI;
    let phi = d.dot(up).atan2(d.dot(side));
    Vec2::new(0.5 + r * phi.cos(), 0.5 + r * phi.sin())
}

fn eye_frame(forward: Vec3) -> (Vec3, Vec3) {
    let helper = if forward.y.abs() > 0.9 { Vec3::Z } else { Vec3::Y };
    let side = helper.cross(forward).normalize();
    (side, forward.cross(side))
}

fn eye_uvs(mesh: &Mesh, forward: Vec3) -> Vec<Vec2> {
    let b = mesh.bounds();
    let c = (b.min + b.max) * 0.5;
    let (side, up) = eye_frame(forward);
    mesh.positions.iter().map(|p| eye_uv((*p - c).normalize_or(forward), forward, side, up)).collect()
}

fn eye_uvs_match(mesh: &Mesh, forward: Vec3) -> bool {
    let Some(have) = mesh.uvs.first().filter(|u| u.len() == mesh.positions.len()) else { return false };
    let want = eye_uvs(mesh, forward);
    let b = mesh.bounds();
    let c = (b.min + b.max) * 0.5;
    let (mut sum, mut n) = (0.0f32, 0usize);
    for ((p, h), w) in mesh.positions.iter().zip(have).zip(&want) {
        if (*p - c).normalize_or(Vec3::ZERO).dot(forward) > 0.5 {
            sum += (*h - *w).length();
            n += 1;
        }
    }
    n > 0 && sum / (n as f32) < 0.05
}

struct Texels {
    at: Vec<usize>,
    positions: Vec<[f32; 3]>,
    normals: Vec<[f32; 3]>,
}

fn rasterize(mesh: &fsh_scene::Mesh, set: usize, size: usize) -> Result<Texels> {
    let uvs = mesh.uvs.get(set).filter(|u| u.len() == mesh.positions.len()).ok_or_else(|| EngineError::args(format!("the part's mesh has no uv set {set}")))?;
    let smooth = mesh.normals.len() == mesh.positions.len();
    let mut seen = vec![false; size * size];
    let mut out = Texels { at: Vec::new(), positions: Vec::new(), normals: Vec::new() };
    let px = |uv: Vec2| Vec2::new(uv.x * size as f32, (1.0 - uv.y) * size as f32);
    for tri in mesh.indices.as_chunks::<3>().0 {
        let [a, b, c] = [tri[0] as usize, tri[1] as usize, tri[2] as usize];
        let (Some(&pa), Some(&pb), Some(&pc)) = (mesh.positions.get(a), mesh.positions.get(b), mesh.positions.get(c)) else { continue };
        let (ta, tb, tc) = (px(uvs[a]), px(uvs[b]), px(uvs[c]));
        let area = (tb.x - ta.x) * (tc.y - ta.y) - (tc.x - ta.x) * (tb.y - ta.y);
        if area.abs() < 1.0e-12 || !area.is_finite() {
            continue;
        }
        let face = (pb - pa).cross(pc - pa).normalize_or(Vec3::Z);
        let x0 = ta.x.min(tb.x).min(tc.x).floor().max(0.0) as usize;
        let x1 = (ta.x.max(tb.x).max(tc.x).ceil() as usize).min(size);
        let y0 = ta.y.min(tb.y).min(tc.y).floor().max(0.0) as usize;
        let y1 = (ta.y.max(tb.y).max(tc.y).ceil() as usize).min(size);
        for y in y0..y1 {
            for x in x0..x1 {
                let i = y * size + x;
                if seen[i] {
                    continue;
                }
                let p = Vec2::new(x as f32 + 0.5, y as f32 + 0.5);
                let w1 = ((p.x - ta.x) * (tc.y - ta.y) - (tc.x - ta.x) * (p.y - ta.y)) / area;
                let w2 = ((tb.x - ta.x) * (p.y - ta.y) - (p.x - ta.x) * (tb.y - ta.y)) / area;
                let w0 = 1.0 - w1 - w2;
                if w0 < -1.0e-5 || w1 < -1.0e-5 || w2 < -1.0e-5 {
                    continue;
                }
                seen[i] = true;
                let q = pa * w0 + pb * w1 + pc * w2;
                let n = if smooth { (mesh.normals[a] * w0 + mesh.normals[b] * w1 + mesh.normals[c] * w2).normalize_or(face) } else { face };
                out.at.push(i);
                out.positions.push(q.to_array());
                out.normals.push(n.to_array());
            }
        }
    }
    Ok(out)
}

fn makeup(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let part = args.get("part").and_then(key_of).map(NodeId::from_raw).ok_or_else(|| EngineError::args("part must be a node id"))?;
    let doc = st.editor.document();
    let node = doc.node(part).ok_or_else(|| EngineError::args(format!("no node with id {}", part.raw())))?;
    let mesh_key = node.mesh().ok_or_else(|| EngineError::args("part must be a part with a mesh"))?;
    let key = match material_key(st, args, "key")? {
        Some(k) => k,
        None => node.material().filter(|k| doc.material(*k).is_some()).ok_or_else(|| EngineError::args("the part wears no material; give key"))?,
    };
    let mesh = doc.mesh(mesh_key).cloned().ok_or_else(|| EngineError::state("the part's mesh went missing"))?;
    let base = doc.material(key).map(|m| m.params).unwrap_or_default();
    let left = vec3_arg(args, "eye_left")?.ok_or_else(|| EngineError::args("eye_left is needed"))?;
    let right = vec3_arg(args, "eye_right")?.ok_or_else(|| EngineError::args("eye_right is needed"))?;
    if (left - right).length() <= 1.0e-6 {
        return Err(EngineError::args("eye_left and eye_right must differ"));
    }
    let up = vec3_arg(args, "up")?.unwrap_or(Vec3::Y);
    let to = |v: Vec3| glam::Vec3::new(v.x, v.y, v.z);
    let frame = FaceFrame::from_eyes(to(left), to(right), to(up));
    let chart_at = |k: &str| -> Result<Option<glam::Vec2>> { Ok(vec3_arg(args, k)?.map(|p| frame.chart(to(p)))) };
    let chart = FaceChart::fitted(Some(frame.chart(to(left))), chart_at("nose_tip")?, chart_at("mouth")?, chart_at("mouth_corner")?, chart_at("chin")?);
    let list = args.get("layers").and_then(Value::as_array).ok_or_else(|| EngineError::args("layers must be a list"))?;
    if list.is_empty() || list.len() > 32 {
        return Err(EngineError::args("layers must hold 1 to 32 layers"));
    }
    let mut layers = Vec::with_capacity(list.len());
    for (i, l) in list.iter().enumerate() {
        let kind = parse(l.get("kind").unwrap_or(&Value::Null), &format!("layers[{i}].kind"))?;
        let color: [f32; 3] = match l.get("color") {
            Some(c) => parse(c, &format!("layers[{i}].color"))?,
            None => [0.5, 0.3, 0.25],
        };
        let opacity = l.get("opacity").and_then(Value::as_f64).unwrap_or(0.5) as f32;
        let mut layer = Layer::of(kind, color, opacity.clamp(0.0, 1.0), &chart);
        if let Some(b) = l.get("blend").filter(|v| !v.is_null()) {
            layer.blend = parse(b, &format!("layers[{i}].blend"))?;
        }
        if let Some(r) = l.get("roughness").and_then(Value::as_f64) {
            layer.roughness = Some((r as f32).clamp(0.0, 1.0));
        }
        if let Some(g) = l.get("gloss").and_then(Value::as_f64) {
            layer.gloss = (g as f32).clamp(0.0, 1.0);
        }
        layers.push(layer);
    }
    let size = map_size(args)?;
    let set = get_u32(args, "uv_set")?.unwrap_or(0) as usize;
    let texels = rasterize(&mesh, set, size)?;
    let masks = vertex_masks(&layers, &frame, &texels.positions, &texels.normals);
    let albedo = base.base_color.to_linear_srgb();
    let plain = Surface { albedo, roughness: base.specular_roughness, oil: base.coat_weight, shimmer: 0.0 };
    let fill = |s: &Surface| ([srgb8(s.albedo[0]), srgb8(s.albedo[1]), srgb8(s.albedo[2]), 255], (s.roughness.clamp(0.0, 1.0) * 255.0 + 0.5) as u8, (s.oil.clamp(0.0, 1.0) * 255.0 + 0.5) as u8);
    let (c0, r0, o0) = fill(&plain);
    let mut colour = Vec::with_capacity(size * size * 4);
    for _ in 0..size * size {
        colour.extend_from_slice(&c0);
    }
    let mut rough = vec![r0; size * size];
    let mut oil = vec![o0; size * size];
    let scatters = base.subsurface_weight > 0.0;
    let under = Surface { albedo: base.subsurface_color.to_linear_srgb(), ..plain };
    let mut deep = Vec::new();
    if scatters {
        let (u0, _, _) = fill(&under);
        for _ in 0..size * size {
            deep.extend_from_slice(&u0);
        }
    }
    let mut touched = 0usize;
    for (t, &i) in texels.at.iter().enumerate() {
        let pairs: Vec<(&Layer, f32)> = layers.iter().zip(&masks).map(|(l, m)| (l, m[t])).collect();
        if pairs.iter().all(|(_, m)| *m <= 0.0) {
            continue;
        }
        touched += 1;
        let s = composite(plain, &pairs);
        let (c, r, o) = fill(&s);
        colour[i * 4..i * 4 + 4].copy_from_slice(&c);
        rough[i] = r;
        oil[i] = o;
        if scatters {
            let (d, _, _) = fill(&composite(under, &pairs));
            deep[i * 4..i * 4 + 4].copy_from_slice(&d);
        }
    }
    let grey = |v: &[u8]| v.iter().flat_map(|&g| [g, g, g, 255]).collect::<Vec<u8>>();
    let (cp, n1) = png_member(st, &colour, size)?;
    let (rp, n2) = png_member(st, &grey(&rough), size)?;
    let (op, n3) = png_member(st, &grey(&oil), size)?;
    let slot = |space: &str, channel: &str| json!({"colour_space": space, "channel": channel, "projection": {"kind": "uv", "set": set}});
    let mut steps = vec![
        ("material.set_slot", json!({"key": key.raw(), "input": "base_color", "slot": slot("srgb", "rgb"), "path": cp})),
        ("material.set_slot", json!({"key": key.raw(), "input": "specular_roughness", "slot": slot("data", "r"), "path": rp})),
        ("material.set_slot", json!({"key": key.raw(), "input": "coat_weight", "slot": slot("data", "r"), "path": op})),
    ];
    let mut maps = json!({"base_color": cp, "specular_roughness": rp, "coat_weight": op});
    let mut new = n1 || n2 || n3;
    if scatters {
        let (dp, n4) = png_member(st, &deep, size)?;
        new |= n4;
        steps.push(("material.set_slot", json!({"key": key.raw(), "input": "subsurface_color", "slot": slot("srgb", "rgb"), "path": dp})));
        maps["subsurface_color"] = json!(dp);
    }
    let mut reply = grouped(engine, st, "material.makeup", "Makeup", steps, new)?;
    reply["maps"] = maps;
    reply["texels"] = json!({"covered": texels.at.len(), "made_up": touched, "size": size});
    Ok(reply)
}
