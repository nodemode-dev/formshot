//! Measurements: picking points on the model, reading every measurement with its current world points and value,
//! and queueing renders with the visible measurements drawn into the picture (0.9.0).
#![cfg_attr(target_arch = "wasm32", allow(dead_code))]

mod draw;
mod font;

use super::output::{queue_documents, Queued};
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_f32, get_str, vec3_json};
use fsh_core::{LengthUnit, NodeId, Rgb, Vec3};
use fsh_scene::measure::{evaluate, format_length, project, MeasureValue, Measurements};
use fsh_scene::{ChangeLevel, Document, RenderCamera, RenderSnapshot};
use serde_json::{json, Value};
use std::collections::BTreeMap;

/// Snap radius in viewport pixels when measure.pick is asked to snap and gives none.
const SNAP_RADIUS: f32 = 12.0;

/// A line in picture pixels with its width.
type Segment = ((f32, f32), (f32, f32), f32);

fn list_schema() -> Value {
    json!({"type": "object", "properties": {
        "id": {"type": "string", "description": "Only this measurement"},
        "visible_only": {"type": "boolean", "default": false, "description": "Leave out hidden measurements"}
    }, "additionalProperties": false})
}

fn pick_schema() -> Value {
    json!({"type": "object", "properties": {
        "x": {"type": "number", "description": "Viewport x in pixels from the left edge"},
        "y": {"type": "number", "description": "Viewport y in pixels from the top edge"},
        "width": {"type": "number", "minimum": 1, "description": "Viewport width in pixels"},
        "height": {"type": "number", "minimum": 1, "description": "Viewport height in pixels"},
        "snap": {"type": "string", "enum": ["none", "vertex"], "default": "none", "description": "vertex moves the point to the picked part's nearest vertex within radius pixels"},
        "radius": {"type": "number", "minimum": 1, "maximum": 200, "default": SNAP_RADIUS, "description": "Snap radius in viewport pixels"}
    }, "required": ["x", "y", "width", "height"], "additionalProperties": false})
}

fn render_schema() -> Value {
    let mut s = super::output::add_schema();
    if let Some(p) = s.get_mut("properties").and_then(Value::as_object_mut) {
        p.remove("project");
        p.insert("label".into(), json!({"type": "string", "description": "Free text shown in the list; \"Measured\" when absent"}));
    }
    s
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "measure.list",
        description: "Every measurement in order with its current world points (a distance's two ends; an angle's vertex and arm ends; a size box's eight corners), its value in metres or degrees and as text in the document's display unit, its definition, and the nodes it names that are gone (missing; the value is null then). id lists one.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: list_schema,
    },
    ExtCommand {
        name: "measure.pick",
        description: "The surface point, normal and part under a viewport pixel through the active camera (as view.pick), with the point in the part's own space; snap vertex moves it to the part's nearest vertex within radius pixels. Pass the point and node to measure.add_distance or measure.add_angle.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: pick_schema,
    },
    ExtCommand {
        name: "measure.render",
        description: "Queue final renders of the document with its visible measurements drawn into the beauty (lines, end ticks and labels in a plain built-in style); render.queue_add (and shot, configurator and frame renders) draw them with measurements true. Takes render.queue_add's output, size, samples, passes, camera and device arguments.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: render_schema,
    },
];

fn ids(nodes: &[NodeId]) -> Vec<String> {
    nodes.iter().map(|n| n.raw().to_string()).collect()
}

fn unit_of(doc: &Document) -> LengthUnit {
    match doc.display_unit() {
        LengthUnit::Unspecified => LengthUnit::Metre,
        u => u,
    }
}

fn item(doc: &Document, all: &Measurements, m: &fsh_scene::measure::Measurement) -> Value {
    let e = evaluate(doc, all, m);
    let precision = all.precision_of(m);
    let unit = unit_of(doc);
    let (metres, degrees, size) = match &e.value {
        Some(MeasureValue::Length(l)) => (json!(l), Value::Null, Value::Null),
        Some(MeasureValue::Angle(a)) => (Value::Null, json!(a), Value::Null),
        Some(MeasureValue::Size(s)) => {
            let t = |v: f64| format_length(v, unit, precision);
            let size = json!({
                "width": s[0], "height": s[1], "depth": s[2],
                "text": {"width": t(s[0]), "height": t(s[1]), "depth": t(s[2])},
            });
            (Value::Null, Value::Null, size)
        }
        None => (Value::Null, Value::Null, Value::Null),
    };
    let display = match &e.value {
        Some(MeasureValue::Length(l)) => json!(LengthUnit::Metre.convert(*l, unit)),
        _ => Value::Null,
    };
    json!({
        "id": m.id,
        "name": m.name,
        "kind": m.kind_name(),
        "visible": m.visible,
        "label": m.label,
        "precision": precision,
        "text": e.text,
        "ok": e.value.is_some() && e.missing.is_empty(),
        "metres": metres,
        "value": display,
        "degrees": degrees,
        "size": size,
        "points": e.points.iter().map(|p| vec3_json(*p)).collect::<Vec<_>>(),
        "axes": e.axes.map(|a| a.iter().map(|v| vec3_json(*v)).collect::<Vec<_>>()),
        "nodes": ids(&m.nodes()),
        "missing": ids(&e.missing),
        "definition": serde_json::to_value(m).unwrap_or(Value::Null),
    })
}

fn list(st: &State, args: &Value) -> Result<Value> {
    let doc = st.editor.document();
    let all = &doc.data().measurements;
    let only = get_str(args, "id");
    if let Some(id) = only.filter(|id| all.get(id).is_none()) {
        return Err(EngineError::args(format!("no measurement has the id \"{id}\"")));
    }
    let visible_only = get_bool(args, "visible_only").unwrap_or(false);
    let items: Vec<Value> = all
        .list
        .iter()
        .filter(|m| only.is_none_or(|id| m.id == id) && (!visible_only || m.visible))
        .map(|m| item(doc, all, m))
        .collect();
    Ok(json!({
        "unit": unit_of(doc).as_str(),
        "precision": all.precision,
        "count": all.list.len(),
        "measurements": items,
    }))
}

fn world_per_pixel(cam: &RenderCamera, depth: f32, width: f32, height: f32) -> f32 {
    match cam.projection {
        fsh_scene::Projection::Orthographic => cam.ortho_height / height,
        _ => 2.0 * depth * (cam.sensor_width.max(1.0e-5) / (2.0 * cam.focal_length.max(1.0e-5))) / width,
    }
}

fn snap_vertex(doc: &Document, cam: &RenderCamera, node: NodeId, hit: Vec3, (x, y): (f32, f32), (w, h): (f32, f32), radius: f32) -> Option<Vec3> {
    let mesh = doc.node(node).and_then(|n| n.mesh()).and_then(|k| doc.mesh(k))?;
    let world = doc.world_transform(node).ok()?;
    let (_, _, depth) = project(cam, hit, w, h)?;
    let reach = radius * world_per_pixel(cam, depth, w, h) * 1.5;
    let mut best: Option<(f32, Vec3)> = None;
    for v in &mesh.positions {
        let p = world.point(*v);
        if (p - hit).length() > reach {
            continue;
        }
        let Some((px, py, _)) = project(cam, p, w, h) else { continue };
        let d = ((px - x).powi(2) + (py - y).powi(2)).sqrt();
        if d <= radius && best.is_none_or(|(bd, _)| d < bd) {
            best = Some((d, p));
        }
    }
    best.map(|(_, p)| p)
}

fn pick(st: &mut State, args: &Value) -> Result<Value> {
    let need = |k: &str| get_f32(args, k)?.ok_or_else(|| EngineError::args(format!("measure.pick needs {k}")));
    let (x, y, w, h) = (need("x")?, need("y")?, need("width")?, need("height")?);
    let snapping = match get_str(args, "snap").unwrap_or("none") {
        "none" => false,
        "vertex" => true,
        other => return Err(EngineError::args(format!("snap \"{other}\" is not none or vertex"))),
    };
    let radius = get_f32(args, "radius")?.unwrap_or(SNAP_RADIUS).clamp(1.0, 200.0);
    let snap = st.editor.snapshot();
    let State { editor, picks, .. } = st;
    let doc = editor.document();
    let mut hit = crate::view::pick(doc, &snap, picks, x, y, w, h)?;
    let node = hit.get("node").and_then(Value::as_str).and_then(|s| s.parse::<u64>().ok()).map(NodeId);
    let point = hit.get("point").and_then(Value::as_array).and_then(|a| {
        let f = |i: usize| a.get(i).and_then(Value::as_f64).map(|v| v as f32);
        Some(Vec3::new(f(0)?, f(1)?, f(2)?))
    });
    let mut snapped = false;
    let mut local = Value::Null;
    let mut part = Value::Null;
    if let (Some(node), Some(mut p)) = (node, point) {
        if snapping {
            if let Some(v) = snap_vertex(doc, &snap.camera, node, p, (x, y), (w, h), radius) {
                p = v;
                snapped = true;
                hit["point"] = vec3_json(p);
            }
        }
        if let Ok(t) = doc.world_transform(node) {
            local = vec3_json(t.inverse().point(p));
        }
        part = doc.node(node).map(|n| Value::String(n.name.clone())).unwrap_or(Value::Null);
    }
    hit["local"] = local;
    hit["snapped"] = Value::Bool(snapped);
    hit["part"] = part;
    Ok(hit)
}

/// The visible measurements of `doc` as world-space shapes for `draw_into` (JSON text); `None` when there is none to
/// draw.
pub(crate) fn drawing(doc: &Document) -> Option<String> {
    let all = &doc.data().measurements;
    let unit = unit_of(doc);
    let items: Vec<Value> = all
        .list
        .iter()
        .filter(|m| m.visible)
        .filter_map(|m| {
            let e = evaluate(doc, all, m);
            let value = e.value.as_ref()?;
            let texts: Vec<String> = match value {
                MeasureValue::Size(s) => s.iter().map(|v| format_length(*v, unit, all.precision_of(m))).collect(),
                _ => vec![e.text.clone()],
            };
            let texts = if m.label.hidden { Vec::new() } else { texts };
            let pts: Vec<[f32; 3]> = e.points.iter().map(|p| [p.x, p.y, p.z]).collect();
            Some(json!({"kind": m.kind_name(), "points": pts, "texts": texts}))
        })
        .collect();
    (!items.is_empty()).then(|| json!({"items": items}).to_string())
}

fn render(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    if args.get("project").is_some() {
        return Err(EngineError::args("measure.render renders the open document; it takes no project"));
    }
    let doc = st.editor.document().clone();
    let Some(shapes) = drawing(&st.editor.evaluated()) else {
        return Err(EngineError::args("there is no visible measurement to draw (measure.add_distance adds one)"));
    };
    let label = get_str(args, "label").filter(|l| !l.trim().is_empty()).unwrap_or("Measured").to_string();
    let mut a = args.clone();
    if let Some(o) = a.as_object_mut() {
        o.remove("label");
    }
    queue_documents(engine, st, &a, vec![Queued { doc, label, tokens: BTreeMap::new(), time: st.editor.time(), measure: Some(shapes) }])
}

fn point(v: &Value) -> Option<Vec3> {
    let a = v.as_array()?;
    let f = |i: usize| a.get(i).and_then(Value::as_f64).map(|x| x as f32);
    Some(Vec3::new(f(0)?, f(1)?, f(2)?))
}

/// Draws the measurements a job carries (`Output::measure`, from measure.render or `measurements: true`) into its scene-linear beauty, projected
/// through the job's camera; jobs without them, and projections other than pinhole and orthographic, are untouched.
pub(crate) fn draw_into(token: Option<&str>, snapshot: &RenderSnapshot, radiance: &mut [Rgb], alpha: &mut [f32], width: u32, height: u32) {
    let Some(shapes) = token.and_then(|t| serde_json::from_str::<Value>(t).ok()) else { return };
    let (w, h) = (width as f32, height as f32);
    if radiance.len() != width as usize * height as usize || alpha.len() != radiance.len() {
        return;
    }
    let cam = &snapshot.camera;
    let s = (w.min(h) / 720.0).max(1.0);
    let k = ((h / 360.0).round() as usize).clamp(1, 8);
    let white_level = 8.0 * (-snapshot.image.exposure).exp2();
    let ink = Rgb { r: white_level, g: white_level, b: white_level };
    let dark = Rgb { r: 0.0, g: 0.0, b: 0.0 };
    let mut canvas = draw::Canvas { width: width as usize, height: height as usize, radiance, alpha };
    let (heavy, light) = (1.6 * s, 1.0 * s);
    let mut segs: Vec<Segment> = Vec::new();
    let mut labels: Vec<(String, f32, f32)> = Vec::new();
    for it in shapes["items"].as_array().into_iter().flatten() {
        let pts: Vec<Vec3> = it["points"].as_array().into_iter().flatten().filter_map(point).collect();
        let texts: Vec<String> = it["texts"].as_array().into_iter().flatten().filter_map(|t| t.as_str().map(str::to_string)).collect();
        let proj: Vec<Option<(f32, f32, f32)>> = pts.iter().map(|p| project(cam, *p, w, h)).collect();
        match it["kind"].as_str() {
            Some("distance") => {
                let (Some(Some(a)), Some(Some(b))) = (proj.first(), proj.get(1)) else { continue };
                let (dx, dy) = (b.0 - a.0, b.1 - a.1);
                let len = (dx * dx + dy * dy).sqrt().max(1.0e-3);
                let (nx, ny) = (-dy / len * 7.0 * s, dx / len * 7.0 * s);
                segs.push(((a.0, a.1), (b.0, b.1), heavy));
                for e in [a, b] {
                    segs.push(((e.0 - nx, e.1 - ny), (e.0 + nx, e.1 + ny), heavy));
                }
                if let Some(t) = texts.first() {
                    labels.push((t.clone(), (a.0 + b.0) * 0.5, (a.1 + b.1) * 0.5));
                }
            }
            Some("angle") => {
                let (Some(Some(v)), Some(Some(a)), Some(Some(b))) = (proj.first(), proj.get(1), proj.get(2)) else { continue };
                segs.push(((v.0, v.1), (a.0, a.1), heavy));
                segs.push(((v.0, v.1), (b.0, b.1), heavy));
                let la = ((a.0 - v.0).hypot(a.1 - v.1)).max(1.0e-3);
                let lb = ((b.0 - v.0).hypot(b.1 - v.1)).max(1.0e-3);
                let r = (0.3 * la.min(lb)).clamp(10.0 * s, 64.0 * s);
                let t0 = (a.1 - v.1).atan2(a.0 - v.0);
                let mut t1 = (b.1 - v.1).atan2(b.0 - v.0);
                while t1 - t0 > std::f32::consts::PI {
                    t1 -= std::f32::consts::TAU;
                }
                while t0 - t1 > std::f32::consts::PI {
                    t1 += std::f32::consts::TAU;
                }
                let steps = ((t1 - t0).abs() * r / (3.0 * s)).ceil().max(2.0) as usize;
                let at = |t: f32| (v.0 + r * t.cos(), v.1 + r * t.sin());
                for i in 0..steps {
                    let (p0, p1) = (t0 + (t1 - t0) * i as f32 / steps as f32, t0 + (t1 - t0) * (i + 1) as f32 / steps as f32);
                    segs.push((at(p0), at(p1), heavy));
                }
                if let Some(t) = texts.first() {
                    let mid = 0.5 * (t0 + t1);
                    let rr = r + 9.0 * k as f32;
                    labels.push((t.clone(), v.0 + rr * mid.cos(), v.1 + rr * mid.sin()));
                }
            }
            Some("size") if pts.len() == 8 => {
                for axis in 0..3 {
                    let mut best: Option<(f32, (f32, f32))> = None;
                    for c in (0..8).filter(|c| c & (1 << axis) == 0) {
                        let (Some(p), Some(q)) = (proj[c], proj[c | (1 << axis)]) else { continue };
                        segs.push(((p.0, p.1), (q.0, q.1), light));
                        let depth = p.2 + q.2;
                        if best.is_none_or(|(d, _)| depth < d) {
                            best = Some((depth, ((p.0 + q.0) * 0.5, (p.1 + q.1) * 0.5)));
                        }
                    }
                    if let (Some((_, m)), Some(t)) = (best, texts.get(axis)) {
                        labels.push((t.clone(), m.0, m.1));
                    }
                }
            }
            _ => {}
        }
    }
    for (a, b, wd) in &segs {
        canvas.line(a.0, a.1, b.0, b.1, wd + 2.8 * s, dark);
    }
    for (a, b, wd) in &segs {
        canvas.line(a.0, a.1, b.0, b.1, *wd, ink);
    }
    let mut placed: Vec<(f32, f32, f32, f32)> = Vec::new();
    for (t, x, mut y) in labels {
        let (hw, hh) = (0.5 * (font::text_width(&t) * k) as f32 + 3.0 * k as f32, 6.5 * k as f32);
        for _ in 0..6 {
            let hit = placed.iter().find(|r| (x - r.0).abs() < hw + r.2 && (y - r.1).abs() < hh + r.3);
            match hit {
                Some(r) => y = r.1 + r.3 + hh + k as f32,
                None => break,
            }
        }
        placed.push((x, y, hw, hh));
        canvas.label(&t, x, y, k, ink, dark);
    }
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "measure.list" => Some(list(st, args)),
        "measure.pick" => Some(pick(st, args)),
        "measure.render" => Some(render(engine, st, args)),
        _ => None,
    }
}
