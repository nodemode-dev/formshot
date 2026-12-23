//! Light transport: which devices run spectral rendering, media, caustics, cutaways, rounded edges and fibres (0.10.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use fsh_core::{NodeId, Transform};
use fsh_scene::{ChangeLevel, Document, RenderCutaway, RenderSnapshot, SurfaceParams};
use serde_json::{json, Value};

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "transport.features",
    description: "Per light transport feature (spectral, nested_media, volume, subsurface, caustics, cutaways, rounded_edges, fibres, motion_blur): whether the CPU engine renders it, whether the GPU path renders or refuses it (with the refusal code), and whether the open document uses it. A refused scene renders on the CPU. Turn spectral rendering on with render.set_settings values {transport: {spectral: {enabled: true}}}.",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: empty_schema,
}];

fn empty_schema() -> Value {
    json!({"type": "object", "properties": {}, "required": []})
}

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, _args: &Value) -> Option<Result<Value>> {
    match name {
        "transport.features" => {
            let snap = st.editor.snapshot();
            Some(Ok(features(&snap, st.editor.document())))
        }
        _ => None,
    }
}

/// One feature row. `probe` turns the feature on in a copy of the snapshot (false when the snapshot has nothing to
/// turn it on for, such as no part), so the GPU column comes from the GPU path's own refusals; `used` reads the
/// snapshot and the document. Each feature's owner fills its row as the feature lands.
struct Feature {
    name: &'static str,
    code: &'static str,
    cpu: bool,
    probe: Option<fn(&mut RenderSnapshot) -> bool>,
    used: Option<fn(&RenderSnapshot, &Document) -> bool>,
}

fn spectral_on(s: &mut RenderSnapshot) -> bool {
    s.render.transport.spectral.enabled = true;
    true
}

fn spectral_used(s: &RenderSnapshot, _: &Document) -> bool {
    s.render.transport.spectral.enabled
}

/// Parameters of the materials parts wear.
fn worn(s: &RenderSnapshot) -> impl Iterator<Item = &SurfaceParams> {
    s.instances.iter().filter_map(|i| s.materials.get(i.material.index())).map(|m| &m.params)
}

/// Changes the material the first part wears, through a copy of it; false without parts.
fn first_material(s: &mut RenderSnapshot, f: impl Fn(&mut SurfaceParams)) -> bool {
    let Some(k) = s.instances.first().map(|i| i.material.index()) else { return false };
    let Some(m) = s.materials.get_mut(k) else { return false };
    f(&mut m.params);
    true
}

fn solid(p: &SurfaceParams) -> bool {
    p.transmission_weight > 0.0 && !p.geometry_thin_walled
}

fn make_solid(p: &mut SurfaceParams) {
    p.transmission_weight = 1.0;
    p.geometry_thin_walled = false;
}

fn nested_on(s: &mut RenderSnapshot) -> bool {
    first_material(s, |p| {
        make_solid(p);
        p.medium_priority = 1;
    })
}

fn nested_used(s: &RenderSnapshot, _: &Document) -> bool {
    worn(s).any(|p| solid(p) && p.medium_priority > 0)
}

fn volume_on(s: &mut RenderSnapshot) -> bool {
    first_material(s, |p| {
        make_solid(p);
        p.transmission_depth = 0.1;
    })
}

fn volume_used(s: &RenderSnapshot, _: &Document) -> bool {
    worn(s).any(|p| solid(p) && p.transmission_depth > 0.0)
}

fn subsurface_on(s: &mut RenderSnapshot) -> bool {
    first_material(s, |p| {
        p.subsurface_weight = 1.0;
        p.geometry_thin_walled = false;
    })
}

fn subsurface_used(s: &RenderSnapshot, _: &Document) -> bool {
    worn(s).any(|p| p.subsurface_weight > 0.0 && !p.geometry_thin_walled)
}

fn cutaways_on(s: &mut RenderSnapshot) -> bool {
    let c = fsh_scene::Cutaway::default();
    let node = s.cutaways.first().map(|c| c.node).unwrap_or(NodeId::NONE);
    s.cutaways.push(RenderCutaway { transform: Transform::IDENTITY, shape: c.shape, cap: c.cap, instances: Vec::new(), node, invert: false });
    !s.instances.is_empty()
}

fn cutaways_used(s: &RenderSnapshot, _: &Document) -> bool {
    s.cutaways.iter().any(|c| !c.instances.is_empty() || !s.instances.is_empty())
}

fn edges_on(s: &mut RenderSnapshot) -> bool {
    first_material(s, |p| p.edge_radius = 0.002)
}

fn edges_used(s: &RenderSnapshot, _: &Document) -> bool {
    fsh_render_cpu::edges::rounded_material(s).is_some()
}

fn fibres_on(s: &mut RenderSnapshot) -> bool {
    if s.instances.is_empty() {
        return false;
    }
    s.fibres.push(fsh_scene::fibres::RenderFibres { instance: 0, curves: Default::default(), requested: 1 });
    true
}

fn fibres_used(s: &RenderSnapshot, _: &Document) -> bool {
    !s.fibres.is_empty()
}

fn colours_on(s: &mut RenderSnapshot) -> bool {
    let Some(k) = s.instances.first().map(|i| i.mesh.index()) else { return false };
    let Some(m) = s.meshes.get_mut(k) else { return false };
    let mesh = std::sync::Arc::make_mut(m);
    mesh.colours = vec![fsh_core::Vec4::ONE; mesh.positions.len()];
    !mesh.colours.is_empty()
}

fn colours_used(s: &RenderSnapshot, _: &Document) -> bool {
    s.instances.iter().any(|i| s.meshes.get(i.mesh.index()).is_some_and(|m| !m.is_strands() && !m.colours.is_empty() && m.colours.len() == m.positions.len()))
}

fn motion_on(s: &mut RenderSnapshot) -> bool {
    let Some(i) = s.instances.first_mut() else { return false };
    i.motion = vec![i.transform, i.transform];
    true
}

/// Something moves in the snapshot now, or blur is on and the document is animated (frames rendered at their time
/// blur what moves).
fn motion_used(s: &RenderSnapshot, doc: &Document) -> bool {
    s.has_motion() || (s.render.motion_blur.enabled && !doc.data().animation.is_empty())
}

fn caustics_on(s: &mut RenderSnapshot) -> bool {
    s.render.transport.caustics.mode = fsh_scene::transport::CausticsMode::Photons;
    true
}

fn caustics_used(s: &RenderSnapshot, _: &Document) -> bool {
    s.render.transport.caustics.enabled()
}

static FEATURES: &[Feature] = &[
    Feature { name: "spectral", code: "spectral", cpu: true, probe: Some(spectral_on), used: Some(spectral_used) },
    Feature { name: "nested_media", code: "nested_media", cpu: true, probe: Some(nested_on), used: Some(nested_used) },
    Feature { name: "volume", code: "volume", cpu: true, probe: Some(volume_on), used: Some(volume_used) },
    Feature { name: "subsurface", code: "subsurface", cpu: true, probe: Some(subsurface_on), used: Some(subsurface_used) },
    Feature { name: "caustics", code: "caustics", cpu: true, probe: Some(caustics_on), used: Some(caustics_used) },
    Feature { name: "cutaways", code: "cutaways", cpu: true, probe: Some(cutaways_on), used: Some(cutaways_used) },
    Feature { name: "rounded_edges", code: "rounded_edges", cpu: true, probe: Some(edges_on), used: Some(edges_used) },
    Feature { name: "fibres", code: "fibres", cpu: true, probe: Some(fibres_on), used: Some(fibres_used) },
    Feature { name: "vertex_colours", code: "vertex_colours", cpu: true, probe: Some(colours_on), used: Some(colours_used) },
    Feature { name: "motion_blur", code: "motion_blur", cpu: true, probe: Some(motion_on), used: Some(motion_used) },
];

#[cfg(not(target_arch = "wasm32"))]
fn gpu_codes(s: &RenderSnapshot) -> Option<Vec<&'static str>> {
    Some(fsh_render_gpu::Refusals::check(s, None).codes())
}

#[cfg(target_arch = "wasm32")]
fn gpu_codes(_s: &RenderSnapshot) -> Option<Vec<&'static str>> {
    None
}

fn features(s: &RenderSnapshot, doc: &Document) -> Value {
    let now = gpu_codes(s);
    let rows: Vec<Value> = FEATURES
        .iter()
        .map(|f| {
            let gpu = match (f.probe, now.is_some()) {
                (Some(probe), true) => {
                    let mut p = s.clone();
                    if !probe(&mut p) {
                        "unknown"
                    } else if gpu_codes(&p).is_some_and(|c| c.contains(&f.code)) {
                        "refuses"
                    } else {
                        "renders"
                    }
                }
                _ => "unknown",
            };
            json!({
                "feature": f.name,
                "cpu": f.cpu,
                "gpu": gpu,
                "gpu_refusal": (gpu == "refuses").then_some(f.code),
                "used": f.used.map(|u| u(s, doc)),
            })
        })
        .collect();
    json!({
        "features": rows,
        "gpu_refusals": now,
        "note": "cpu: the CPU engine renders the feature. gpu: renders, refuses (the scene falls back to the CPU, gpu_refusal is the code) or unknown (not probed yet, or no GPU path in this build). used: null when the open document cannot be checked for it yet. gpu_refusals: the codes the GPU path lists for the open document now.",
    })
}
