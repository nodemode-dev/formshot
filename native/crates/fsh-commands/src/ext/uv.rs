//! UV editing for the UV editor window: layouts, unwrapping, relaxing, symmetry, packing and layout pictures (0.11.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{base64, get_bool, get_f32, get_str, get_u32, key_of, num};
use fsh_core::{DocKey, MeshKey, NodeId, Vec2, Vec3};
use fsh_scene::fsh_materials::MAX_UV_SETS;
use fsh_scene::mesh_replace::MeshReplace;
use fsh_scene::{ChangeLevel, Command, Document, MapProjection, MaterialInput, Mesh, NodeKind};
use fsh_uv::{
    accumulate_tangents, layout_charts, measure, overlap_fraction, uv_cuts, Axis, ChartTransform, MeshView, Measures, PackOptions,
    PictureOptions, Rebuilt, RelaxOptions, SymmetryOptions, Topology, UnwrapOptions, NO_EDGE,
};
use serde_json::{json, Map, Value};
use std::sync::Arc;

const DEFAULT_ANGLE: f32 = 66.0;
const DEFAULT_MARGIN: f32 = 4.0;
const DEFAULT_PACK_SIZE: u32 = 1024;
const DEFAULT_PICTURE: u32 = 2048;
const MAX_PICTURE: u32 = 8192;
const OVERLAP_SIZE: u32 = 256;

fn target_props() -> Map<String, Value> {
    let mut p = Map::new();
    p.insert("mesh".into(), json!({"type": ["string", "integer"], "description": "Mesh key (scene.meshes lists them); give this or node"}));
    p.insert("node".into(), json!({"type": ["string", "integer"], "description": "A part showing the mesh; texel density then follows the part's scale"}));
    p.insert("set".into(), json!({"type": "integer", "minimum": 0, "maximum": MAX_UV_SETS - 1, "default": 0, "description": "UV set index"}));
    p
}

fn schema_with(extra: Value, required: &[&str]) -> Value {
    let mut p = target_props();
    if let Value::Object(e) = extra {
        p.extend(e);
    }
    json!({"type": "object", "properties": p, "required": required, "additionalProperties": false})
}

fn pairs_schema(desc: &str) -> Value {
    json!({"type": "array", "items": {"type": "array", "items": {"type": "integer", "minimum": 0}, "minItems": 2, "maxItems": 2}, "description": desc})
}

fn pack_props() -> Value {
    json!({
        "margin": {"type": "number", "minimum": 0, "maximum": 256, "default": DEFAULT_MARGIN, "description": "Gap between charts and to the border, in pixels of a size texture"},
        "size": {"type": "integer", "minimum": 16, "maximum": 16384, "default": DEFAULT_PACK_SIZE, "description": "Texture size the margin is measured in"},
        "rotate": {"type": "boolean", "default": true, "description": "Allow quarter turns"},
        "fit": {"type": "boolean", "default": true, "description": "Turn each chart to its smallest bounding rectangle first"},
        "uniform": {"type": "boolean", "default": true, "description": "Scale charts by their 3D area so texel density is even"}
    })
}

fn layout_schema() -> Value {
    schema_with(
        json!({
            "binary": {"type": "boolean", "default": false, "description": "Give the arrays as base64 little-endian bytes (uvs_b64 f32, indices_b64 and charts_b64 and geo_b64 u32, edges_b64 u8, stretch_b64 f32)"},
            "overlap": {"type": "boolean", "default": true, "description": "Estimate how much charts overlap (a 256 pixel coverage test)"},
            "picture": {"type": "boolean", "default": false, "description": "With node, add the part material's base colour image as picture {mime, data_b64, set, flip_y} (PNG or JPEG files up to 24 MB; null otherwise)"}
        }),
        &[],
    )
}

fn unwrap_schema() -> Value {
    let mut extra = pack_props();
    if let Value::Object(o) = &mut extra {
        o.insert("seams".into(), pairs_schema("Edges to cut, as vertex index pairs (any copy of a vertex names the same edge)"));
        o.insert("joins".into(), pairs_schema("Edges never to cut (wins over angle and existing, not over seams)"));
        o.insert("angle".into(), json!({"type": "number", "minimum": 0, "maximum": 180, "default": DEFAULT_ANGLE, "description": "Cut where faces meet at more than this many degrees; 0 for no angle cuts"}));
        o.insert("existing".into(), json!({"type": "boolean", "default": true, "description": "Keep the cuts the set's current layout has"}));
        o.insert("relax".into(), json!({"type": "integer", "minimum": 0, "maximum": 100, "default": 0, "description": "Relax rounds after the conformal map"}));
    }
    schema_with(extra, &[])
}

fn relax_schema() -> Value {
    schema_with(
        json!({
            "charts": {"type": "array", "items": {"type": "integer", "minimum": 0}, "description": "Chart ids from uv.layout; every chart when absent"},
            "iterations": {"type": "integer", "minimum": 1, "maximum": 200, "default": 10, "description": "Relax rounds"}
        }),
        &[],
    )
}

fn pack_schema() -> Value {
    schema_with(pack_props(), &[])
}

fn symmetry_schema() -> Value {
    schema_with(
        json!({
            "axis": {"type": "string", "enum": ["x", "y", "z"], "default": "x", "description": "Normal of the mirror plane, in the mesh's own axes"},
            "offset": {"type": "number", "default": 0, "description": "Plane position along the axis in metres of the mesh"},
            "from": {"type": "string", "enum": ["positive", "negative"], "default": "positive", "description": "The side whose layout both sides share"},
            "tolerance": {"type": "number", "exclusiveMinimum": 0, "description": "Largest distance between a vertex and its mirror image in metres; a millionth of the mesh's size when absent"}
        }),
        &[],
    )
}

fn transform_schema() -> Value {
    schema_with(
        json!({
            "charts": {"type": "array", "items": {"type": "integer", "minimum": 0}, "minItems": 1, "description": "Chart ids from uv.layout"},
            "translate": {"type": "array", "items": {"type": "number"}, "minItems": 2, "maxItems": 2, "description": "Offset in UV units"},
            "rotate": {"type": "number", "default": 0, "description": "Counter-clockwise turn in degrees about the pivot"},
            "scale": {"oneOf": [{"type": "number"}, {"type": "array", "items": {"type": "number"}, "minItems": 2, "maxItems": 2}], "description": "Scale about the pivot, one number or [u, v]; negative mirrors"},
            "pivot": {"type": "array", "items": {"type": "number"}, "minItems": 2, "maxItems": 2, "description": "Pivot in UV units; the centre of the charts' bounds when absent"},
            "merge": {"type": "boolean", "default": false, "description": "Merge with the previous merging UV edit of this mesh into one undo step until history.barrier (drags)"}
        }),
        &["charts"],
    )
}

fn add_set_schema() -> Value {
    let mut p = target_props();
    p.remove("set");
    p.insert("empty".into(), json!({"type": "boolean", "default": false, "description": "Fill the new set with zeros instead of unwrapping it"}));
    p.insert("angle".into(), json!({"type": "number", "minimum": 0, "maximum": 180, "default": DEFAULT_ANGLE, "description": "Angle cuts of the automatic unwrap"}));
    json!({"type": "object", "properties": p, "additionalProperties": false})
}

fn remove_set_schema() -> Value {
    schema_with(json!({}), &["set"])
}

fn copy_set_schema() -> Value {
    let mut p = target_props();
    p.remove("set");
    p.insert("from".into(), json!({"type": "integer", "minimum": 0, "description": "Set to copy"}));
    p.insert("to".into(), json!({"type": "integer", "minimum": 0, "description": "Set to overwrite; a new set is added when absent"}));
    json!({"type": "object", "properties": p, "required": ["from"], "additionalProperties": false})
}

fn export_schema() -> Value {
    schema_with(
        json!({
            "path": {"type": "string", "minLength": 1, "description": "File to write (.svg or .png); without it the picture comes back as data_b64 with its mime type"},
            "format": {"type": "string", "enum": ["svg", "png"], "description": "Picture format; from the path's extension when absent (png otherwise)"},
            "size": {"type": "integer", "minimum": 16, "maximum": MAX_PICTURE, "default": DEFAULT_PICTURE, "description": "Side in pixels"},
            "fill": {"type": "boolean", "default": true, "description": "Fill the charts"},
            "stretch": {"type": "boolean", "default": false, "description": "Colour the fill by stretch (blue none, yellow 1.5, red 2 and more)"},
            "grid": {"type": "boolean", "default": false, "description": "Draw a grid of eighths"},
            "background": {"type": ["string", "null"], "description": "Background colour as #rrggbb; transparent when absent"}
        }),
        &[],
    )
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "uv.layout",
        description: "One UV set of a mesh (by mesh key or part node) as the UV editor draws it: uvs, indices, the chart of every triangle (charts are islands joined where UVs agree; uv.transform and uv.relax take these ids), the kind of every triangle corner's edge (0 inside a chart, 1 seam, 2 open border), each vertex's welded vertex (geo; seam pairs use these), the seams as vertex pairs, per-triangle stretch (1 is none), stats (area-weighted mean and worst stretch, flipped and degenerate triangles, overlap and outside fractions, UV units per metre and millimetres per UV unit), the set count and the parts that share the mesh.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: layout_schema,
    },
    ExtCommand {
        name: "uv.unwrap",
        description: "Unwrap one UV set: cut at the given seams, where faces meet at more than angle degrees and (existing) where the layout is cut now, never at joins; cut closed or holed charts until each is a disc; flatten each chart by least squares conformal maps; pack them into the unit square. Vertices split where a seam needs it; tangents follow set 0. One undo step for every part showing the mesh.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: unwrap_schema,
    },
    ExtCommand {
        name: "uv.relax",
        description: "Relax charts of one UV set towards the least stretch (as-rigid-as-possible rounds), keeping each chart's UV area and centre; every chart or the given chart ids. One undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: relax_schema,
    },
    ExtCommand {
        name: "uv.pack",
        description: "Pack the charts of one UV set into the unit square deterministically: scaled by 3D area for even texel density, turned to their smallest rectangle and by quarter turns, with a margin in pixels of a size texture; charts lying exactly on each other (symmetry copies) stay stacked. One undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: pack_schema,
    },
    ExtCommand {
        name: "uv.symmetrize",
        description: "Mirror one side's layout onto the other across the plane axis = offset (mesh space): every triangle on the receiving side whose mirror image exists takes that image's UVs, so both halves share one region of the texture. One undo step; answers matched and unmatched triangle counts.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: symmetry_schema,
    },
    ExtCommand {
        name: "uv.transform",
        description: "Move, turn and scale chosen charts (ids from uv.layout) of one UV set about a pivot (their bounds' centre by default). With merge true, edits of the same mesh merge into one undo step until history.barrier, as a drag does.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: transform_schema,
    },
    ExtCommand {
        name: "uv.add_set",
        description: "Add a UV set to a mesh (at most 4): an automatic unwrap with angle cuts, or zeros with empty true. Answers the new set index. One undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: add_set_schema,
    },
    ExtCommand {
        name: "uv.remove_set",
        description: "Remove a UV set from a mesh; later sets move down one index (texture slots that name a set by index then read the next one). One undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: remove_set_schema,
    },
    ExtCommand {
        name: "uv.copy_set",
        description: "Copy one UV set of a mesh over another (to) or into a new set. One undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: copy_set_schema,
    },
    ExtCommand {
        name: "uv.export_layout",
        description: "Write a picture of one UV set's layout to path as SVG or PNG (size pixels square, v up), or answer it as data_b64 when no path is given: charts filled (or coloured by stretch), inner edges thin, seams and open borders strong. The document is not changed.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: export_schema,
    },
];

struct Target {
    key: MeshKey,
    mesh: Arc<Mesh>,
    node: Option<NodeId>,
    scale: f64,
}

fn world_scale(doc: &Document, id: NodeId) -> f64 {
    let Ok(t) = doc.world_transform(id) else { return 1.0 };
    let (x, y, z) = (t.vector(Vec3::X), t.vector(Vec3::Y), t.vector(Vec3::Z));
    let det = x.x as f64 * (y.y as f64 * z.z as f64 - y.z as f64 * z.y as f64) - y.x as f64 * (x.y as f64 * z.z as f64 - x.z as f64 * z.y as f64)
        + z.x as f64 * (x.y as f64 * y.z as f64 - x.z as f64 * y.y as f64);
    let s = det.abs().cbrt();
    if s.is_finite() && s > 0.0 {
        s
    } else {
        1.0
    }
}

fn target(doc: &Document, args: &Value) -> Result<Target> {
    if let Some(n) = args.get("node").and_then(key_of) {
        let id = NodeId::from_raw(n);
        let node = doc.get_node(id)?;
        let NodeKind::Part { mesh, .. } = node.kind else {
            return Err(EngineError::args(format!("node {n} is not a part")));
        };
        let m = doc.mesh(mesh).ok_or_else(|| EngineError::state(format!("part {n} shows mesh {mesh}, which is missing")))?;
        return Ok(Target { key: mesh, mesh: m.clone(), node: Some(id), scale: world_scale(doc, id) });
    }
    let k = args.get("mesh").and_then(key_of).ok_or_else(|| EngineError::args("give mesh (a mesh key) or node (a part id)"))?;
    let key = MeshKey::from_raw(k);
    let m = doc.mesh(key).ok_or_else(|| EngineError::args(format!("mesh {k} does not exist")))?;
    Ok(Target { key, mesh: m.clone(), node: None, scale: 1.0 })
}

fn set_of(args: &Value, mesh: &Mesh, allow_first: bool) -> Result<usize> {
    let set = get_u32(args, "set")?.unwrap_or(0) as usize;
    if set < mesh.uvs.len() || (allow_first && set == 0 && mesh.uvs.is_empty()) {
        Ok(set)
    } else {
        Err(EngineError::args(format!("set {set} does not exist (the mesh has {} UV sets)", mesh.uvs.len())))
    }
}

fn view<'a>(m: &'a Mesh, set: usize) -> MeshView<'a> {
    MeshView { positions: &m.positions, indices: &m.indices, uvs: m.uvs.get(set).map(Vec::as_slice).unwrap_or(&[]) }
}

fn uv_err(e: fsh_uv::UvError) -> EngineError {
    EngineError::state(e.0)
}

fn pairs(args: &Value, k: &str) -> Result<Vec<[u32; 2]>> {
    let Some(v) = args.get(k).filter(|v| !v.is_null()) else { return Ok(Vec::new()) };
    let list = v.as_array().ok_or_else(|| EngineError::args(format!("{k} must be a list of vertex pairs")))?;
    list.iter()
        .map(|p| match p.as_array().map(|a| a.iter().filter_map(key_of).collect::<Vec<_>>()) {
            Some(a) if a.len() == 2 && a.iter().all(|x| *x <= u32::MAX as u64) => Ok([a[0] as u32, a[1] as u32]),
            _ => Err(EngineError::args(format!("{k} must be a list of [a, b] vertex index pairs"))),
        })
        .collect()
}

fn chart_ids(args: &Value) -> Result<Vec<u32>> {
    let Some(v) = args.get("charts").filter(|v| !v.is_null()) else { return Ok(Vec::new()) };
    let list = v.as_array().ok_or_else(|| EngineError::args("charts must be a list of chart ids"))?;
    list.iter().map(|c| key_of(c).and_then(|x| u32::try_from(x).ok()).ok_or_else(|| EngineError::args("charts must be a list of chart ids"))).collect()
}

fn pair(args: &Value, k: &str) -> Result<Option<[f64; 2]>> {
    match args.get(k) {
        None | Some(Value::Null) => Ok(None),
        Some(Value::Array(a)) if a.len() == 2 && a.iter().all(|x| x.as_f64().is_some_and(f64::is_finite)) => {
            Ok(Some([a[0].as_f64().unwrap_or(0.0), a[1].as_f64().unwrap_or(0.0)]))
        }
        Some(_) => Err(EngineError::args(format!("{k} must be two numbers"))),
    }
}

fn pack_options(args: &Value) -> Result<PackOptions> {
    Ok(PackOptions {
        margin_px: get_f32(args, "margin")?.unwrap_or(DEFAULT_MARGIN).clamp(0.0, 256.0) as f64,
        size: get_u32(args, "size")?.unwrap_or(DEFAULT_PACK_SIZE).clamp(16, 16384),
        rotate: get_bool(args, "rotate").unwrap_or(true),
        fit: get_bool(args, "fit").unwrap_or(true),
        uniform: get_bool(args, "uniform").unwrap_or(true),
    })
}

fn stats_json(m: &Measures, overlap: Option<f64>, scale: f64) -> Value {
    let f = |x: f64| num(x as f32);
    json!({
        "mean": f(m.mean),
        "worst": f(m.worst),
        "flipped": m.flipped,
        "degenerate": m.degenerate,
        "overlap": overlap.map(f).unwrap_or(Value::Null),
        "outside": f(m.outside),
        "area_3d": f(m.area_3d),
        "area_uv": f(m.area_uv),
        "uv_per_metre": f(m.uv_per_metre),
        "mm_per_uv": f(m.mm_per_uv),
        "scale": f(scale),
    })
}

fn users(doc: &Document, key: MeshKey) -> Value {
    Value::Array(
        doc.parts_using_mesh(key)
            .into_iter()
            .map(|id| json!({"id": id.raw().to_string(), "name": doc.node(id).map(|n| n.name.clone()).unwrap_or_default()}))
            .collect(),
    )
}

fn bytes_f32(v: impl Iterator<Item = f32>) -> String {
    base64(&v.flat_map(f32::to_le_bytes).collect::<Vec<u8>>())
}

fn bytes_u32(v: impl Iterator<Item = u32>) -> String {
    base64(&v.flat_map(u32::to_le_bytes).collect::<Vec<u8>>())
}

fn layout(st: &State, args: &Value) -> Result<Value> {
    let doc = st.editor.document();
    let t = target(doc, args)?;
    let m = &*t.mesh;
    let set = set_of(args, m, true)?;
    let v = view(m, set);
    let topo = Topology::new(&v);
    let charts = layout_charts(&v, &topo);
    let cuts = uv_cuts(&v, &topo);
    let measures = measure(&v, t.scale);
    let overlap = if get_bool(args, "overlap").unwrap_or(true) && !v.uvs.is_empty() { Some(overlap_fraction(&v, &charts, OVERLAP_SIZE)) } else { None };
    let edges: Vec<u8> = topo
        .corner_edge
        .iter()
        .map(|&e| {
            if e == NO_EDGE {
                0
            } else if topo.edges[e as usize].len == 1 {
                2
            } else if cuts[e as usize] {
                1
            } else {
                0
            }
        })
        .collect();
    let seams: Vec<Value> = topo.edges.iter().zip(&cuts).filter(|(e, c)| **c && e.len == 2).map(|(e, _)| json!([e.a, e.b])).collect();
    let mut out = json!({
        "mesh": t.key.raw().to_string(),
        "node": t.node.map(|n| n.raw().to_string()),
        "name": m.name,
        "set": set,
        "sets": m.uvs.len(),
        "max_sets": MAX_UV_SETS,
        "vertices": m.vertex_count(),
        "triangles": m.triangle_count(),
        "chart_count": charts.count,
        "users": users(doc, t.key),
        "seams": seams,
        "stats": stats_json(&measures, overlap, t.scale),
    });
    if get_bool(args, "picture").unwrap_or(false) {
        out["picture"] = base_picture(st, t.node);
    }
    if get_bool(args, "binary").unwrap_or(false) {
        out["uvs_b64"] = json!(bytes_f32(v.uvs.iter().flat_map(|w| [w.x, w.y])));
        out["indices_b64"] = json!(bytes_u32(m.indices.iter().copied()));
        out["charts_b64"] = json!(bytes_u32(charts.tri_chart.iter().copied()));
        out["geo_b64"] = json!(bytes_u32(topo.geo.iter().copied()));
        out["edges_b64"] = json!(base64(&edges));
        out["stretch_b64"] = json!(bytes_f32(measures.stretch.iter().copied()));
    } else {
        out["uvs"] = Value::Array(v.uvs.iter().flat_map(|w| [num(w.x), num(w.y)]).collect());
        out["indices"] = json!(m.indices);
        out["charts"] = json!(charts.tri_chart);
        out["geo"] = json!(topo.geo);
        out["edges"] = json!(edges);
        out["stretch"] = Value::Array(measures.stretch.iter().map(|s| num(*s)).collect());
    }
    Ok(out)
}

const PICTURE_LIMIT: usize = 24 << 20;

fn base_picture(st: &State, node: Option<NodeId>) -> Value {
    let doc = st.editor.document();
    let Some(material) = node.and_then(|n| doc.node(n)).and_then(|n| n.material()).and_then(|k| doc.material(k)) else { return Value::Null };
    let Some(slot) = material.slots.get(&MaterialInput::BaseColor) else { return Value::Null };
    let Some(tex) = doc.textures().get(&slot.texture) else { return Value::Null };
    let bytes: Option<Vec<u8>> = if tex.path.starts_with(fsh_format::EMBED_SCHEME) {
        st.kept.texture_bytes(&tex.path).map(<[u8]>::to_vec)
    } else {
        let base = st.path.as_deref().and_then(std::path::Path::parent);
        std::fs::read(crate::textures::texture_location(&tex.path, base)).ok()
    };
    let Some(bytes) = bytes.filter(|b| b.len() <= PICTURE_LIMIT) else { return Value::Null };
    let mime = if bytes.starts_with(b"\x89PNG") {
        "image/png"
    } else if bytes.starts_with(&[0xff, 0xd8, 0xff]) {
        "image/jpeg"
    } else {
        return Value::Null;
    };
    let set = match slot.projection {
        MapProjection::Uv { set } => json!(set),
        _ => Value::Null,
    };
    json!({"mime": mime, "data_b64": base64(&bytes), "set": set, "flip_y": slot.flip_y})
}

fn pick<T: Copy>(v: &[T], source: &[u32]) -> Vec<T> {
    if v.is_empty() {
        Vec::new()
    } else {
        source.iter().map(|&s| v[s as usize]).collect()
    }
}

fn rebuilt_mesh(old: &Mesh, set: usize, r: Rebuilt) -> Result<Mesh> {
    let mut m = old.clone();
    m.positions = pick(&old.positions, &r.source);
    m.normals = pick(&old.normals, &r.source);
    m.colours = pick(&old.colours, &r.source);
    m.tangents = pick(&old.tangents, &r.source);
    m.uvs = old.uvs.iter().map(|s| pick(s, &r.source)).collect();
    if set < m.uvs.len() {
        m.uvs[set] = r.uvs;
    } else {
        m.uvs.push(r.uvs);
    }
    m.indices = r.indices;
    if set == 0 {
        follow_tangents(&mut m, old);
    }
    m.validate()?;
    Ok(m)
}

fn follow_tangents(m: &mut Mesh, old: &Mesh) {
    if old.tangents.is_empty() {
        return;
    }
    m.tangents = match m.uvs.first() {
        Some(uv) => accumulate_tangents(&m.positions, &m.normals, &m.indices, uv),
        None => Vec::new(),
    };
}

fn commit(engine: &Engine, st: &mut State, name: &str, t: &Target, set: usize, mesh: Mesh, merge: bool) -> Result<Value> {
    let before = t.mesh.vertex_count();
    let v = view(&mesh, set.min(mesh.uvs.len().saturating_sub(1)));
    let measures = measure(&v, t.scale);
    let (vertices, sets) = (mesh.vertex_count(), mesh.uvs.len());
    let out = st.editor.execute(Command::MeshReplace(MeshReplace { key: t.key, mesh: Arc::new(mesh), merge }))?;
    st.note(&out);
    let mut reply = engine.changed(st, &out, false);
    reply["name"] = json!(name);
    reply["mesh"] = json!(t.key.raw().to_string());
    reply["set"] = json!(set);
    reply["sets"] = json!(sets);
    reply["vertices_before"] = json!(before);
    reply["vertices"] = json!(vertices);
    reply["parts"] = json!(st.editor.document().parts_using_mesh(t.key).len());
    reply["stats"] = stats_json(&measures, None, t.scale);
    Ok(reply)
}

fn unwrap_cmd(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let t = target(st.editor.document(), args)?;
    let set = set_of(args, &t.mesh, true)?;
    let angle = get_f32(args, "angle")?.unwrap_or(DEFAULT_ANGLE).clamp(0.0, 180.0) as f64;
    let opts = UnwrapOptions {
        seams: pairs(args, "seams")?,
        joins: pairs(args, "joins")?,
        angle: (angle > 0.0).then_some(angle),
        keep_existing: get_bool(args, "existing").unwrap_or(true),
        relax: get_u32(args, "relax")?.unwrap_or(0).min(100) as usize,
        pack: pack_options(args)?,
    };
    let v = view(&t.mesh, set);
    let topo = Topology::new(&v);
    let (r, report) = fsh_uv::unwrap(&v, &topo, &opts).map_err(uv_err)?;
    let mesh = rebuilt_mesh(&t.mesh, set, r)?;
    let mut reply = commit(engine, st, "uv.unwrap", &t, set, mesh, false)?;
    reply["charts"] = json!(report.charts);
    reply["cut_edges"] = json!(report.cut_edges);
    reply["added_cuts"] = json!(report.added_cuts);
    reply["not_discs"] = json!(report.not_discs);
    reply["unknown_pairs"] = json!(report.unknown_pairs);
    reply["iterations"] = json!(report.iterations);
    Ok(reply)
}

fn relax_cmd(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let t = target(st.editor.document(), args)?;
    let set = set_of(args, &t.mesh, false)?;
    let opts = RelaxOptions { iterations: get_u32(args, "iterations")?.unwrap_or(10).clamp(1, 200) as usize, charts: chart_ids(args)? };
    let v = view(&t.mesh, set);
    let r = fsh_uv::relax(&v, &Topology::new(&v), &opts).map_err(uv_err)?;
    let mesh = rebuilt_mesh(&t.mesh, set, r)?;
    commit(engine, st, "uv.relax", &t, set, mesh, false)
}

fn pack_cmd(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let t = target(st.editor.document(), args)?;
    let set = set_of(args, &t.mesh, false)?;
    let v = view(&t.mesh, set);
    let (r, report) = fsh_uv::pack(&v, &Topology::new(&v), &pack_options(args)?).map_err(uv_err)?;
    let mesh = rebuilt_mesh(&t.mesh, set, r)?;
    let mut reply = commit(engine, st, "uv.pack", &t, set, mesh, false)?;
    reply["charts"] = json!(report.charts);
    reply["stacked"] = json!(report.stacked);
    reply["coverage"] = num(report.coverage as f32);
    reply["margin"] = num(report.margin as f32);
    Ok(reply)
}

fn symmetry_cmd(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let t = target(st.editor.document(), args)?;
    let set = set_of(args, &t.mesh, false)?;
    let axis = match get_str(args, "axis").unwrap_or("x") {
        "x" | "X" => Axis::X,
        "y" | "Y" => Axis::Y,
        "z" | "Z" => Axis::Z,
        other => return Err(EngineError::args(format!("axis {other:?} must be x, y or z"))),
    };
    let from_positive = match get_str(args, "from").unwrap_or("positive") {
        "positive" => true,
        "negative" => false,
        other => return Err(EngineError::args(format!("from {other:?} must be positive or negative"))),
    };
    let opts = SymmetryOptions {
        axis,
        offset: get_f32(args, "offset")?.unwrap_or(0.0) as f64,
        from_positive,
        tolerance: get_f32(args, "tolerance")?.map(f64::from),
    };
    let v = view(&t.mesh, set);
    let (r, report) = fsh_uv::symmetrize(&v, &Topology::new(&v), &opts).map_err(uv_err)?;
    if report.matched == 0 {
        return Err(EngineError::state(format!(
            "no triangle on the receiving side has a mirror image across that plane ({} without one); check the axis and offset",
            report.unmatched
        )));
    }
    let mesh = rebuilt_mesh(&t.mesh, set, r)?;
    let mut reply = commit(engine, st, "uv.symmetrize", &t, set, mesh, false)?;
    reply["matched"] = json!(report.matched);
    reply["unmatched"] = json!(report.unmatched);
    reply["tolerance"] = num(report.tolerance as f32);
    Ok(reply)
}

fn transform_cmd(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let t = target(st.editor.document(), args)?;
    let set = set_of(args, &t.mesh, false)?;
    let scale = match args.get("scale") {
        None | Some(Value::Null) => [1.0, 1.0],
        Some(Value::Number(n)) => {
            let s = n.as_f64().unwrap_or(1.0);
            [s, s]
        }
        Some(_) => pair(args, "scale")?.unwrap_or([1.0, 1.0]),
    };
    let tr = ChartTransform {
        charts: chart_ids(args)?,
        translate: pair(args, "translate")?.unwrap_or([0.0, 0.0]),
        rotate: get_f32(args, "rotate")?.unwrap_or(0.0) as f64,
        scale,
        pivot: pair(args, "pivot")?,
    };
    let v = view(&t.mesh, set);
    let (r, pivot) = fsh_uv::transform_charts(&v, &Topology::new(&v), &tr).map_err(uv_err)?;
    let mesh = rebuilt_mesh(&t.mesh, set, r)?;
    let mut reply = commit(engine, st, "uv.transform", &t, set, mesh, get_bool(args, "merge").unwrap_or(false))?;
    reply["pivot"] = json!([num(pivot[0] as f32), num(pivot[1] as f32)]);
    Ok(reply)
}

fn add_set_cmd(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let t = target(st.editor.document(), args)?;
    if t.mesh.uvs.len() >= MAX_UV_SETS {
        return Err(EngineError::state(format!("the mesh already has {MAX_UV_SETS} UV sets, the most a material can read")));
    }
    let set = t.mesh.uvs.len();
    let mesh = if get_bool(args, "empty").unwrap_or(false) {
        let mut m = (*t.mesh).clone();
        m.uvs.push(vec![Vec2::ZERO; m.vertex_count()]);
        m
    } else {
        let angle = get_f32(args, "angle")?.unwrap_or(DEFAULT_ANGLE).clamp(0.0, 180.0) as f64;
        let opts = UnwrapOptions { angle: (angle > 0.0).then_some(angle), keep_existing: false, ..Default::default() };
        let v = MeshView { positions: &t.mesh.positions, indices: &t.mesh.indices, uvs: &[] };
        let (r, _) = fsh_uv::unwrap(&v, &Topology::new(&v), &opts).map_err(uv_err)?;
        rebuilt_mesh(&t.mesh, set, r)?
    };
    commit(engine, st, "uv.add_set", &t, set, mesh, false)
}

fn remove_set_cmd(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let t = target(st.editor.document(), args)?;
    if args.get("set").is_none() {
        return Err(EngineError::args("uv.remove_set needs set"));
    }
    let set = set_of(args, &t.mesh, false)?;
    let mut m = (*t.mesh).clone();
    m.uvs.remove(set);
    if set == 0 {
        follow_tangents(&mut m, &t.mesh);
    }
    m.validate()?;
    commit(engine, st, "uv.remove_set", &t, set.min(m.uvs.len().saturating_sub(1)), m, false)
}

fn copy_set_cmd(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let t = target(st.editor.document(), args)?;
    let n = t.mesh.uvs.len();
    let from = get_u32(args, "from")?.ok_or_else(|| EngineError::args("uv.copy_set needs from"))? as usize;
    if from >= n {
        return Err(EngineError::args(format!("set {from} does not exist (the mesh has {n} UV sets)")));
    }
    let to = match get_u32(args, "to")? {
        Some(k) if (k as usize) < n => k as usize,
        Some(k) => return Err(EngineError::args(format!("set {k} does not exist (the mesh has {n} UV sets); leave to out to add a set"))),
        None if n >= MAX_UV_SETS => return Err(EngineError::state(format!("the mesh already has {MAX_UV_SETS} UV sets"))),
        None => n,
    };
    let mut m = (*t.mesh).clone();
    let copy = m.uvs[from].clone();
    if to < n {
        m.uvs[to] = copy;
    } else {
        m.uvs.push(copy);
    }
    if to == 0 {
        follow_tangents(&mut m, &t.mesh);
    }
    m.validate()?;
    commit(engine, st, "uv.copy_set", &t, to, m, false)
}

fn colour(s: &str) -> Result<[u8; 4]> {
    let h = s.trim().trim_start_matches('#');
    if h.len() == 6 {
        if let Ok(n) = u32::from_str_radix(h, 16) {
            return Ok([(n >> 16) as u8, (n >> 8) as u8, n as u8, 255]);
        }
    }
    Err(EngineError::args(format!("background {s:?} must be #rrggbb")))
}

fn export_cmd(st: &State, args: &Value) -> Result<Value> {
    let doc = st.editor.document();
    let t = target(doc, args)?;
    let set = set_of(args, &t.mesh, false)?;
    let path = get_str(args, "path").filter(|p| !p.trim().is_empty());
    let format = match get_str(args, "format") {
        Some("svg") => "svg",
        Some("png") => "png",
        Some(other) => return Err(EngineError::args(format!("format {other:?} must be svg or png"))),
        None if path.is_some_and(|p| p.to_ascii_lowercase().ends_with(".svg")) => "svg",
        None => "png",
    };
    let size = get_u32(args, "size")?.unwrap_or(DEFAULT_PICTURE).clamp(16, MAX_PICTURE);
    let opts = PictureOptions {
        size,
        fill: get_bool(args, "fill").unwrap_or(true),
        grid: get_bool(args, "grid").unwrap_or(false),
        background: get_str(args, "background").map(colour).transpose()?,
    };
    let v = view(&t.mesh, set);
    let topo = Topology::new(&v);
    let charts = layout_charts(&v, &topo);
    let stretch = get_bool(args, "stretch").unwrap_or(false).then(|| measure(&v, t.scale).stretch);
    let bytes = if format == "svg" {
        fsh_uv::svg(&v, &topo, &charts, stretch.as_deref(), &opts).into_bytes()
    } else {
        let rgba = fsh_uv::raster(&v, &topo, &charts, stretch.as_deref(), &opts);
        fsh_io::write_png_rgba8(size, size, &rgba)?
    };
    let mut out = json!({"ok": true, "change": "none", "format": format, "size": size, "bytes": bytes.len(), "charts": charts.count, "set": set});
    match path {
        Some(p) => {
            std::fs::write(p, &bytes).map_err(|e| EngineError::File(format!("the layout could not be written to {p}: {e}")))?;
            out["path"] = json!(p);
        }
        None => {
            out["mime"] = json!(if format == "svg" { "image/svg+xml" } else { "image/png" });
            out["data_b64"] = json!(base64(&bytes));
        }
    }
    Ok(out)
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "uv.layout" => layout(st, args),
        "uv.unwrap" => unwrap_cmd(engine, st, args),
        "uv.relax" => relax_cmd(engine, st, args),
        "uv.pack" => pack_cmd(engine, st, args),
        "uv.symmetrize" => symmetry_cmd(engine, st, args),
        "uv.transform" => transform_cmd(engine, st, args),
        "uv.add_set" => add_set_cmd(engine, st, args),
        "uv.remove_set" => remove_set_cmd(engine, st, args),
        "uv.copy_set" => copy_set_cmd(engine, st, args),
        "uv.export_layout" => export_cmd(st, args),
        _ => return None,
    })
}
