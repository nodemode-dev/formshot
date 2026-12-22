use super::super::import::textures::{embed, keep};
use super::super::library::locate::{cache_dir, root as library_root};
use super::super::look::{eye_map, lin, parse, png_member, skin_params, srgb8, vec3_arg};
use super::super::toon::{in_group, Group};
use crate::engine::{frame_values, has_parts, Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_str, get_u32, key_of};
use fsh_character::{Figure, Kind, Packs, Piece, Recipe, DETAILS};
use fsh_core::{DocKey, MeshKey, NodeId, Vec2, Vec3, Vec4};
use fsh_io::{CleanOptions, ImportOptions, ModelFormat, Siblings, Watch};
use fsh_scene::mesh_replace::MeshReplace;
use fsh_scene::{Command, Document, MaterialInput, Mesh, MeshAdd, NodeKind, SurfaceParams};
use serde_json::{json, Map, Value};
use std::collections::BTreeMap;
use std::path::PathBuf;
use std::sync::{Arc, Mutex, PoisonError};

/// Metadata key on a character's group: its recipe as JSON.
pub const RECIPE: &str = "character.recipe";
/// Metadata key on each of its parts: the piece the part shows.
pub const PIECE: &str = "character.piece";
/// Argument the service adds when the person has turned MHR's pose correctives on; it takes the name from no client.
const CORRECTIVES: &str = "mhr_correctives";
const SKIN_MAP: usize = 2048;
const EYE_MAP: usize = 1024;
const SWATCH: usize = 64;
const PACKS: [&str; 6] = ["basemeshes", "bodies", "ellie", "groom", "looks", "poses"];

type Placed = (Vec<[f32; 3]>, Vec<[f32; 3]>);

fn fail(e: String) -> EngineError {
    EngineError::args(e)
}

fn installed() -> Packs {
    let root = cache_dir().map(|d| d.join("formshot").join("packs"));
    let found = |name: &str| root.as_ref().map(|r| r.join(name)).filter(|p| p.join(".pack.json").is_file());
    let own = library_root().ok().map(|(r, _)| r.join("garments")).filter(|p| p.join("passed.json").is_file());
    let packs = PACKS.iter().filter_map(|n| found(n).map(|p: PathBuf| (n.to_string(), p)));
    Packs(packs.chain(own.map(|p| ("garments".to_string(), p))).collect())
}

pub(super) fn list(args: &Value) -> Result<Value> {
    let packs = installed();
    let bases: Vec<Value> = fsh_character::BASES
        .iter()
        .map(|b| json!({"id": b.id, "name": b.name, "packs": b.packs(), "installed": b.packs().iter().all(|p| packs.0.contains_key(*p)), "expressions": b.has_expressions(), "sliders": b.source == fsh_character::Source::Bodies}))
        .collect();
    let when = |need: &str, f: &dyn Fn() -> std::result::Result<Value, String>| if packs.0.contains_key(need) { f().map_err(fail) } else { Ok(Value::Null) };
    let mut out = json!({
        "characters": bases,
        "packs": PACKS.iter().map(|p| (p.to_string(), json!(packs.0.contains_key(*p)))).collect::<Map<_, _>>(),
        "looks": fsh_character::looks(),
        "defaults": serde_json::to_value(Recipe::default()).unwrap_or(Value::Null),
        "styles": when("groom", &|| fsh_character::styles(&packs))?,
        "sliders": when("bodies", &|| fsh_character::sliders(&packs))?,
        "models": when("basemeshes", &|| fsh_character::models(&packs))?,
    });
    if let Some(id) = get_str(args, "base") {
        let base = fsh_character::base(id).map_err(fail)?;
        let ((garments, pairs), outfit) = fsh_character::garments(&packs, base, &BTreeMap::new()).map_err(fail)?;
        out["garments"] = json!(garments);
        out["garment_pairs"] = pairs.iter().map(|(over, under)| json!({"over": over, "under": under})).collect();
        out["outfit"] = json!(outfit);
        if base.source == fsh_character::Source::Ellie {
            out["clips"] = when("ellie", &|| {
                let f = fsh_character::figure(&packs, &Recipe { base: id.into(), ..Recipe::default() })?;
                Ok(f.info())
            })?;
        } else {
            out["poses"] = when("poses", &|| fsh_character::poses(&packs, base))?;
            out["clips"] = fsh_character::IDLES.iter().map(|(id, name, ..)| json!({"name": id, "title": name, "loop": true})).collect();
        }
    }
    Ok(out)
}

fn points(p: &[[f32; 3]]) -> Vec<Vec3> {
    p.iter().map(|p| Vec3::new(p[0], p[1], p[2])).collect()
}

fn mesh_of(p: &Piece, (positions, normals): &Placed) -> Result<Mesh> {
    let mut m = if p.counts.is_empty() {
        let mut m = Mesh::new(p.key(), points(positions), p.mesh.indices.clone())?;
        m.normals = points(normals);
        if let Some(colours) = p.colours.as_ref().filter(|_| p.kind != Kind::Skin) {
            m.uvs = vec![swatch(colours).0];
        } else if p.mesh.uvs.len() == positions.len() {
            m.uvs = vec![p.mesh.uvs.iter().map(|uv| Vec2::new(uv[0], 1.0 - uv[1])).collect()];
        }
        m
    } else {
        let mut m = Mesh::strands(p.key(), points(positions), p.counts.clone(), p.radii.clone())?;
        m.colours = p.colours.iter().flatten().map(|c| Vec4::new(c[0], c[1], c[2], c[3])).collect();
        m
    };
    m.validate()?;
    Ok(m)
}

/// Vertex colours as places on a small picture that runs evenly from the darkest to the lightest of them across and
/// along what differs most from that line up, so a triangle blends between its corners as it would with the colours
/// themselves. Answers the uvs (v up) and the picture.
fn swatch(colours: &[[f32; 4]]) -> (Vec<Vec2>, Vec<u8>) {
    let c: Vec<Vec3> = colours.iter().map(|c| Vec3::new(c[0], c[1], c[2])).collect();
    let by = |f: &dyn Fn(&Vec3) -> f32| c.iter().copied().max_by(|a, b| f(a).total_cmp(&f(b))).unwrap_or_default();
    let (low, high) = (by(&|v| -v.sum()), by(&|v| v.sum()));
    let x = (high - low).normalize_or(Vec3::ZERO);
    let off = |v: &Vec3| (*v - low) - x * (*v - low).dot(x);
    let y = off(&by(&|v| off(v).length_squared())).normalize_or(Vec3::ZERO);
    let span = |d: Vec3| c.iter().map(|v| (*v - low).dot(d)).fold((0.0f32, 0.0f32), |(a, b), t| (a.min(t), b.max(t)));
    let ((x0, x1), (y0, y1)) = (span(x), span(y));
    let (wide, tall) = ((x1 - x0).max(1.0e-6), (y1 - y0).max(1.0e-6));
    let n = SWATCH as f32;
    let place = |t: f32| (0.5 + t.clamp(0.0, 1.0) * (n - 1.0)) / n;
    let uvs = c.iter().map(|v| Vec2::new(place(((*v - low).dot(x) - x0) / wide), 1.0 - place(((*v - low).dot(y) - y0) / tall))).collect();
    let px = (0..SWATCH * SWATCH)
        .flat_map(|i| {
            let (s, t) = ((i % SWATCH) as f32 / (n - 1.0), (i / SWATCH) as f32 / (n - 1.0));
            let v = low + x * (x0 + s * wide) + y * (y0 + t * tall);
            [srgb8(v.x), srgb8(v.y), srgb8(v.z), 255]
        })
        .collect();
    (uvs, px)
}

/// A vertex-coloured mesh's colours as a texture on its uvs, grown a few texels past every chart.
fn bake(p: &Piece, size: usize) -> Vec<u8> {
    let fill = p.paint.colour;
    let mut px = vec![fill; size * size];
    let mut done = vec![false; size * size];
    let Some(colours) = p.colours.as_ref() else { return Vec::new() };
    let at = |v: u32| {
        let uv = p.mesh.uvs[v as usize];
        (uv[0].rem_euclid(1.000_001) * size as f32, uv[1].rem_euclid(1.000_001) * size as f32)
    };
    for t in p.mesh.indices.as_chunks::<3>().0 {
        let [a, b, c] = t.map(at);
        let area = (b.0 - a.0) * (c.1 - a.1) - (c.0 - a.0) * (b.1 - a.1);
        if area.abs() < 1.0e-9 {
            continue;
        }
        let span = |x: f32, y: f32, z: f32| (x.min(y).min(z).floor().max(0.0) as usize, (x.max(y).max(z).ceil() as usize).min(size));
        let ((x0, x1), (y0, y1)) = (span(a.0, b.0, c.0), span(a.1, b.1, c.1));
        for y in y0..y1 {
            for x in x0..x1 {
                let q = (x as f32 + 0.5, y as f32 + 0.5);
                let w1 = ((q.0 - a.0) * (c.1 - a.1) - (c.0 - a.0) * (q.1 - a.1)) / area;
                let w2 = ((b.0 - a.0) * (q.1 - a.1) - (q.0 - a.0) * (b.1 - a.1)) / area;
                if w1 < -1.0e-4 || w2 < -1.0e-4 || w1 + w2 > 1.0001 {
                    continue;
                }
                let c = t.map(|v| colours[v as usize]);
                px[y * size + x] = [0, 1, 2].map(|k| c[0][k] * (1.0 - w1 - w2) + c[1][k] * w1 + c[2][k] * w2);
                done[y * size + x] = true;
            }
        }
    }
    for _ in 0..8 {
        let before = done.clone();
        for y in 0..size {
            for x in 0..size {
                let i = y * size + x;
                if before[i] {
                    continue;
                }
                let near = [(x > 0).then(|| i - 1), (x + 1 < size).then(|| i + 1), (y > 0).then(|| i - size), (y + 1 < size).then(|| i + size)];
                if let Some(j) = near.into_iter().flatten().find(|j| before[*j]) {
                    px[i] = px[j];
                    done[i] = true;
                }
            }
        }
    }
    px.iter().flat_map(|c| [srgb8(c[0]), srgb8(c[1]), srgb8(c[2]), 255]).collect()
}

fn values(p: SurfaceParams) -> Value {
    serde_json::to_value(p).unwrap_or(Value::Null)
}

fn slot(g: &mut Group, st: &mut State, key: u64, input: &str, spec: Value, path: &str) -> Result<()> {
    g.run(st, "material.set_slot", json!({"key": key, "input": input, "slot": spec, "path": path}))?;
    Ok(())
}

fn detail(g: &mut Group, st: &mut State, key: u64, name: &str) -> Result<()> {
    let Some((id, _, side)) = DETAILS.iter().find(|d| d.0 == name) else { return Ok(()) };
    let packs = installed();
    let path = packs.need("looks").map_err(fail)?.join("tiles").join(id).join("normal.png");
    let bytes = std::fs::read(&path).map_err(|e| EngineError::File(format!("{} could not be read ({e}); install the looks pack again", path.display())))?;
    let member = fsh_format::texture_member(&bytes, "png").ok_or_else(|| EngineError::state("a skin tile has no project member name"))?;
    st.kept.textures.entry(member.clone()).or_insert(bytes);
    let n = 1.0 / side;
    slot(g, st, key, "normal", json!({"projection": {"kind": "box", "blend": 0.5}, "transform": {"scale": [n, n]}, "strength": 0.6}), &format!("{}{member}", fsh_format::EMBED_SCHEME))
}

/// Makes or rewrites a piece's material; answers its key.
fn paint(g: &mut Group, st: &mut State, p: &Piece, r: &Recipe, who: &str, had: Option<u64>) -> Result<u64> {
    let (type_id, label) = match p.kind {
        Kind::Skin => ("skin", "skin"),
        Kind::Eye => ("generic", "eyes"),
        Kind::Hair => ("generic", "hair"),
        Kind::Brows => ("generic", "brows"),
        Kind::Lashes => ("generic", "lashes"),
        Kind::Cloth => ("fabric", p.key()),
        _ => ("generic", p.key()),
    };
    let key = match had {
        Some(k) => k,
        None => Group::first(&g.run(st, "material.create", json!({"type": type_id, "name": format!("{who} {label}")}))?)?,
    };
    let now = st.editor.document().material(fsh_core::MaterialKey::from_raw(key)).map(|m| m.params).unwrap_or_default();
    match p.kind {
        Kind::Skin => {
            let v = fsh_character::skin_values(r).map_err(fail)?;
            g.run(st, "material.set_params", json!({"key": key, "values": values(skin_params(now, &fsh_character::record(&v)))}))?;
            if p.mesh.uvs.len() == p.mesh.positions.len() {
                let (path, _) = png_member(st, &bake(p, SKIN_MAP), SKIN_MAP)?;
                for input in ["base_color", "subsurface_color"] {
                    slot(g, st, key, input, json!({"colour_space": "srgb"}), &path)?;
                }
            }
            if r.detail.is_empty() {
                let doc = st.editor.document();
                if doc.material(fsh_core::MaterialKey::from_raw(key)).is_some_and(|m| m.slots.contains_key(&MaterialInput::Normal)) {
                    g.run(st, "material.clear_slot", json!({"key": key, "input": "normal"}))?;
                }
            } else {
                detail(g, st, key, &r.detail)?;
            }
        }
        Kind::Eye => {
            let look = fsh_character::eye_look(&r.eyes).map_err(fail)?;
            let v = SurfaceParams { specular_roughness: 0.3, coat_weight: 1.0, coat_roughness: 0.02, coat_ior: 1.376, ..now };
            g.run(st, "material.set_params", json!({"key": key, "values": values(v)}))?;
            let (path, _) = eye_map(st, &look, EYE_MAP)?;
            slot(g, st, key, "base_color", json!({"colour_space": "srgb", "wrap": "clamp"}), &path)?;
        }
        Kind::Hair | Kind::Brows | Kind::Lashes => {
            let v = SurfaceParams { fibre_own_color: false, fibre_roughness: p.paint.roughness, fibre_radial_roughness: 0.45, ..now };
            g.run(st, "material.set_params", json!({"key": key, "values": values(v)}))?;
        }
        _ => {
            let colour = if p.colours.is_some() { [1.0; 3] } else { p.paint.colour };
            let v = SurfaceParams { base_color: lin(colour), specular_roughness: p.paint.roughness, ..now };
            g.run(st, "material.set_params", json!({"key": key, "values": values(v)}))?;
            if let Some(colours) = &p.colours {
                let (path, _) = png_member(st, &swatch(colours).1, SWATCH)?;
                slot(g, st, key, "base_color", json!({"colour_space": "srgb", "wrap": "clamp"}), &path)?;
            }
        }
    }
    Ok(key)
}

/// The parts of a character by piece: node, mesh and material.
fn worn(doc: &Document, group: NodeId) -> BTreeMap<String, (NodeId, MeshKey, Option<u64>)> {
    doc.subtree(group)
        .into_iter()
        .filter_map(|id| {
            let n = doc.node(id)?;
            let NodeKind::Part { mesh, material } = n.kind else { return None };
            Some((n.metadata.get(PIECE)?.clone(), (id, mesh, material.map(|m| m.raw()))))
        })
        .collect()
}

fn write(g: &mut Group, st: &mut State, group: u64, figure: &Figure, placed: &[Placed], r: &Recipe, repaint: &dyn Fn(Kind) -> bool) -> Result<()> {
    let had = worn(st.editor.document(), NodeId::from_raw(group));
    let who = st.editor.document().node(NodeId::from_raw(group)).map(|n| n.name.clone()).unwrap_or_default();
    let pieces = figure.pieces();
    let gone: Vec<u64> = had.iter().filter(|(k, _)| !pieces.iter().any(|p| p.key() == *k)).map(|(_, (id, ..))| id.raw()).collect();
    if !gone.is_empty() {
        g.run(st, "scene.remove", json!({"ids": gone}))?;
    }
    let mut eyes: Option<u64> = None;
    let mut painted = false;
    for (p, at) in pieces.iter().zip(placed) {
        let old = had.get(p.key());
        if let Some((_, key, _)) = old {
            let mesh = if p.kind == Kind::Model {
                still_model(st.editor.document(), *key, at)?
            } else {
                mesh_of(p, at)?
            };
            g.exec(st, Command::MeshReplace(MeshReplace { key: *key, mesh: Arc::new(mesh), merge: false }))?;
        }
        if p.kind == Kind::Model {
            continue;
        }
        let shared = eyes.filter(|_| p.kind == Kind::Eye);
        let material = match (old.and_then(|o| o.2), shared) {
            (Some(k), _) if !repaint(p.kind) => k,
            (Some(k), Some(done)) if k == done => k,
            (Some(k), _) => paint(g, st, p, r, &who, Some(k))?,
            (None, Some(k)) => k,
            (None, None) => paint(g, st, p, r, &who, None)?,
        };
        painted = true;
        if p.kind == Kind::Eye {
            eyes = Some(material);
        }
        if old.is_none() {
            let mesh = Group::first(&g.exec(st, Command::MeshAdd(MeshAdd { key: None, mesh: Arc::new(mesh_of(p, at)?) }))?)?;
            let name = p.key()[..1].to_uppercase() + &p.key()[1..];
            let part = Group::first(&g.run(st, "scene.add_part", json!({"name": name,"mesh": mesh, "material": material, "parent": group}))?)?;
            g.run(st, "scene.set_metadata", json!({"id": part, "key": PIECE, "value": p.key()}))?;
        }
    }
    if !painted && had.is_empty() {
        import(g, st, group, figure, placed)?;
    }
    Ok(())
}

/// The mesh an importer made of a finished model's surface, standing where `at` puts it.
fn still_model(doc: &Document, key: MeshKey, (positions, normals): &Placed) -> Result<Mesh> {
    let m = doc.mesh(key).ok_or_else(|| EngineError::state("a character's part lost its mesh"))?;
    if m.positions.len() != positions.len() {
        return Err(EngineError::state(format!("{} no longer has the points of its character; add the character again", m.name)));
    }
    let mut out = Mesh::clone(m);
    out.positions = points(positions);
    out.normals = points(normals);
    out.validate()?;
    Ok(out)
}

fn import(g: &mut Group, st: &mut State, group: u64, figure: &Figure, placed: &[Placed]) -> Result<()> {
    let bytes = figure.file(placed).ok_or_else(|| EngineError::state("the character has no surfaces"))?.map_err(fail)?;
    let watch = Watch::default();
    let mut raw = fsh_io::read_model_bytes(ModelFormat::Glb, &bytes, "Character", &Siblings::default(), &watch)?;
    let clean = CleanOptions { weld: false, generate_tangents: false, detect_instances: false, stand_on_floor: false, centre: false, ..CleanOptions::default() };
    fsh_io::clean(&mut raw, &clean, &watch)?;
    let mut textures = embed(&mut raw, None, &watch);
    let place = ImportOptions { parent: Some(NodeId::from_raw(group)), wrap_in_group: false };
    let cmd = fsh_io::to_import_command(&raw, st.editor.document(), &place, &watch)?;
    keep(st, &mut textures.members);
    let made = g.exec(st, cmd)?.created;
    for id in made {
        let name = match st.editor.document().node(NodeId::from_raw(id)) {
            Some(n) if matches!(n.kind, NodeKind::Part { .. }) => n.name.clone(),
            _ => continue,
        };
        if let Some((k, p)) = figure.pieces().iter().enumerate().find(|(_, p)| p.key() == name) {
            let key = match st.editor.document().node(NodeId::from_raw(id)).map(|n| &n.kind) {
                Some(NodeKind::Part { mesh, .. }) => *mesh,
                _ => continue,
            };
            still_model(st.editor.document(), key, &placed[k])?;
            g.run(st, "scene.set_metadata", json!({"id": id, "key": PIECE, "value": p.key()}))?;
        }
    }
    Ok(())
}

fn remember(g: &mut Group, st: &mut State, group: u64, r: &Recipe, figure: &Figure) -> Result<()> {
    let text = serde_json::to_string(r).map_err(|e| EngineError::state(e.to_string()))?;
    g.run(st, "scene.set_metadata", json!({"id": group, "key": RECIPE, "value": text}))?;
    if r.play {
        let end = st.editor.document().data().animation.end;
        g.run(st, "anim.set_track", json!({"target": {"kind": "visibility", "node": group}, "keys": [{"time": 0.0, "value": true}]}))?;
        let long = figure.info()["clips"].as_array().and_then(|c| c.iter().find(|c| c["name"] == r.clip.as_str())).and_then(|c| c["seconds"].as_f64()).unwrap_or(0.0) as f32;
        if long > end {
            g.run(st, "anim.set", json!({"end": long}))?;
        }
    }
    Ok(())
}

fn build(r: &Recipe, args: &Value) -> Result<(Arc<Figure>, Vec<Placed>)> {
    let packs = installed();
    if !r.detail.is_empty() {
        packs.need("looks").map_err(fail)?;
    }
    let figure = fsh_character::figure(&packs, r).map_err(fail)?;
    let correctives = args.get(CORRECTIVES).and_then(Value::as_bool).unwrap_or(false);
    let placed = figure.place(r, r.time, correctives).map_err(fail)?;
    Ok((figure, placed))
}

fn group_args(args: &Value, name: &str) -> Result<Value> {
    let at = vec3_arg(args, "position")?.unwrap_or(Vec3::ZERO);
    let name = get_str(args, "name").filter(|s| !s.trim().is_empty()).unwrap_or(name);
    let mut out = json!({"name": name, "transform": {"translation": [at.x, at.y, at.z], "rotation": [0, 0, 0, 1], "scale": [1, 1, 1]}});
    if let Some(p) = args.get("parent").and_then(key_of) {
        out["parent"] = json!(p);
    }
    Ok(out)
}

fn frame(g: &mut Group, st: &mut State, was_empty: bool) -> Result<()> {
    if was_empty {
        if let Ok(values) = frame_values(st.editor.document(), 1.15) {
            let index = st.editor.document().active_camera_index();
            g.run(st, "camera.set", json!({"index": index, "values": values}))?;
        }
    }
    Ok(())
}

pub(super) fn add(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let mut fields = args.as_object().cloned().unwrap_or_default();
    for k in ["name", "position", "parent", CORRECTIVES] {
        fields.remove(k);
    }
    fields.retain(|_, v| !v.is_null());
    let r: Recipe = parse(&Value::Object(fields), "character")?;
    let base = r.check().map_err(fail)?;
    let (figure, placed) = build(&r, args)?;
    let was_empty = !has_parts(st.editor.document());
    let node = group_args(args, base.name)?;
    let mut made = 0;
    let mut reply = in_group(engine, st, "character.add", &format!("Add {}", base.name), true, |st, g| {
        made = Group::first(&g.run(st, "scene.add_group", node)?)?;
        g.made(made);
        write(g, st, made, &figure, &placed, &r, &|_| true)?;
        remember(g, st, made, &r, &figure)?;
        frame(g, st, was_empty)
    })?;
    reply["character"] = json!(made.to_string());
    reply["info"] = figure.info();
    Ok(reply)
}

fn recipe_of(doc: &Document, id: NodeId) -> Option<Recipe> {
    serde_json::from_str(doc.node(id)?.metadata.get(RECIPE)?).ok()
}

pub(super) fn update(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let id = args.get("id").and_then(key_of).ok_or_else(|| EngineError::args("character.update needs id"))?;
    let old = recipe_of(st.editor.document(), NodeId::from_raw(id)).ok_or_else(|| EngineError::args(format!("node {id} is not a character made with character.add")))?;
    let mut fields = match serde_json::to_value(&old) {
        Ok(Value::Object(o)) => o,
        _ => Map::new(),
    };
    for (k, v) in args.as_object().into_iter().flatten().filter(|(k, _)| *k != "id" && *k != CORRECTIVES) {
        if v.is_null() {
            fields.remove(k);
        } else {
            fields.insert(k.clone(), v.clone());
        }
    }
    let r: Recipe = parse(&Value::Object(fields), "character")?;
    r.check().map_err(fail)?;
    let (figure, placed) = build(&r, args)?;
    let whole = r.base != old.base;
    let hair = (&r.hair, &r.brows, &r.hair_colour, &r.hair_values) != (&old.hair, &old.brows, &old.hair_colour, &old.hair_values);
    let skin = hair || r.wear != old.wear || (&r.skin, &r.skin_values, &r.detail, &r.sliders, r.level) != (&old.skin, &old.skin_values, &old.detail, &old.sliders, old.level);
    let repaint = |k: Kind| match k {
        Kind::Skin => whole || skin,
        Kind::Eye => whole || r.eyes != old.eyes,
        _ => whole,
    };
    let mut reply = in_group(engine, st, "character.update", "Change character", true, |st, g| {
        if whole {
            let ids: Vec<u64> = worn(st.editor.document(), NodeId::from_raw(id)).values().map(|(n, ..)| n.raw()).collect();
            if !ids.is_empty() {
                g.run(st, "scene.remove", json!({"ids": ids}))?;
            }
        }
        write(g, st, id, &figure, &placed, &r, &repaint)?;
        remember(g, st, id, &r, &figure)
    })?;
    reply["character"] = json!(id.to_string());
    reply["info"] = figure.info();
    Ok(reply)
}

pub(super) fn add_model(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let packs = installed();
    let id = get_str(args, "model").ok_or_else(|| EngineError::args("character.add_model needs model"))?;
    let level = get_u32(args, "level")?.unwrap_or(1);
    let shapes: BTreeMap<String, f32> = match args.get("shapes").filter(|v| !v.is_null()) {
        Some(v) => parse(v, "shapes")?,
        None => BTreeMap::new(),
    };
    let meshes = fsh_character::model(&packs, id, level, &shapes).map_err(fail)?;
    let was_empty = !has_parts(st.editor.document());
    let node = group_args(args, id)?;
    in_group(engine, st, "character.add_model", "Add base mesh", false, |st, g| {
        let group = Group::first(&g.run(st, "scene.add_group", node)?)?;
        g.made(group);
        let key = Group::first(&g.run(st, "material.create", json!({"type": "generic", "name": "Clay"}))?)?;
        g.run(st, "material.set_params", json!({"key": key, "values": {"base_color": lin([0.55, 0.5, 0.46]).to_array(), "specular_roughness": 0.55}}))?;
        let mut cloth: Option<u64> = None;
        for (m, layer) in &meshes {
            let material = match (layer, cloth) {
                (None, _) => key,
                (Some(_), Some(k)) => k,
                (Some(colour), None) => {
                    let k = Group::first(&g.run(st, "material.create", json!({"type": "fabric", "name": "Base layer"}))?)?;
                    g.run(st, "material.set_params", json!({"key": k, "values": {"base_color": lin(*colour).to_array(), "specular_roughness": 0.85}}))?;
                    cloth = Some(k);
                    k
                }
            };
            let mut mesh = Mesh::new(m.name.clone(), points(&m.positions), m.indices.clone())?;
            mesh.normals = points(&m.normals);
            if m.uvs.len() == m.positions.len() {
                mesh.uvs = vec![m.uvs.iter().map(|uv| Vec2::new(uv[0], 1.0 - uv[1])).collect()];
            }
            mesh.validate()?;
            let mk = Group::first(&g.exec(st, Command::MeshAdd(MeshAdd { key: None, mesh: Arc::new(mesh) }))?)?;
            g.run(st, "scene.add_part", json!({"name": m.name, "mesh": mk, "material": material, "parent": group}))?;
        }
        frame(g, st, was_empty)
    })
}

type Shown = Vec<(MeshKey, Arc<Mesh>)>;

/// The last frames playing characters were posed at, so one snapshot's many readings share a pose and its BVH.
static SHOWN: Mutex<Vec<(String, Shown)>> = Mutex::new(Vec::new());
const SHOWN_HELD: usize = 6;

/// The meshes of every character that plays its clip, at `time`. A character whose pack is missing keeps the pose it
/// was saved in.
pub(super) fn playing(doc: &Document, time: f32) -> Shown {
    let mut out = Vec::new();
    for (id, n) in doc.nodes() {
        let Some(text) = n.metadata.get(RECIPE) else { continue };
        let Some(r) = serde_json::from_str::<Recipe>(text).ok().filter(|r| r.play && !r.clip.is_empty()) else { continue };
        let parts = worn(doc, *id);
        let key = format!("{time}|{text}|{:?}", parts.iter().map(|(k, v)| (k, v.1)).collect::<Vec<_>>());
        let held = || SHOWN.lock().unwrap_or_else(PoisonError::into_inner);
        if let Some((_, s)) = held().iter().find(|(k, _)| *k == key) {
            out.extend(s.iter().cloned());
            continue;
        }
        let posed = || -> Result<Shown> {
            let figure = fsh_character::figure(&installed(), &r).map_err(fail)?;
            let placed = figure.place(&r, time, false).map_err(fail)?;
            figure
                .pieces()
                .iter()
                .zip(&placed)
                .filter_map(|(p, at)| parts.get(p.key()).map(|part| (p, at, part.1)))
                .map(|(p, at, key)| Ok((key, Arc::new(if p.kind == Kind::Model { still_model(doc, key, at)? } else { mesh_of(p, at)? }))))
                .collect()
        };
        if let Ok(s) = posed() {
            out.extend(s.iter().cloned());
            let mut all = held();
            if all.len() >= SHOWN_HELD {
                all.remove(0);
            }
            all.push((key, s));
        }
    }
    out
}
