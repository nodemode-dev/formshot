//! Light transport: which devices run spectral rendering, media, caustics, cutaways, rounded edges and fibres (0.10.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use fsh_scene::{ChangeLevel, RenderSnapshot};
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
        "transport.features" => Some(Ok(features(&st.editor.snapshot()))),
        _ => None,
    }
}

/// One feature row. `probe` turns the feature on in a copy of the snapshot, so the GPU column comes from the GPU
/// path's own refusals; `used` reads the snapshot. Each feature's owner fills its row as the feature lands.
struct Feature {
    name: &'static str,
    code: &'static str,
    cpu: bool,
    probe: Option<fn(&mut RenderSnapshot)>,
    used: Option<fn(&RenderSnapshot) -> bool>,
}

fn spectral_on(s: &mut RenderSnapshot) {
    s.render.transport.spectral.enabled = true;
}

fn spectral_used(s: &RenderSnapshot) -> bool {
    s.render.transport.spectral.enabled
}

fn subsurface_used(s: &RenderSnapshot) -> bool {
    s.instances.iter().any(|i| s.materials.get(i.material.index()).is_some_and(|m| m.params.subsurface_weight > 0.0))
}

fn cutaways_used(s: &RenderSnapshot) -> bool {
    !s.cutaways.is_empty()
}

static FEATURES: &[Feature] = &[
    Feature { name: "spectral", code: "spectral", cpu: true, probe: Some(spectral_on), used: Some(spectral_used) },
    Feature { name: "nested_media", code: "nested_media", cpu: false, probe: None, used: None },
    Feature { name: "volume", code: "volume", cpu: false, probe: None, used: None },
    Feature { name: "subsurface", code: "subsurface", cpu: false, probe: None, used: Some(subsurface_used) },
    Feature { name: "caustics", code: "caustics", cpu: false, probe: None, used: None },
    Feature { name: "cutaways", code: "cutaways", cpu: false, probe: None, used: Some(cutaways_used) },
    Feature { name: "rounded_edges", code: "rounded_edges", cpu: false, probe: None, used: None },
    Feature { name: "fibres", code: "fibres", cpu: false, probe: None, used: None },
    Feature { name: "motion_blur", code: "motion_blur", cpu: false, probe: None, used: None },
];

#[cfg(not(target_arch = "wasm32"))]
fn gpu_codes(s: &RenderSnapshot) -> Option<Vec<&'static str>> {
    Some(fsh_render_gpu::Refusals::check(s, None).codes())
}

#[cfg(target_arch = "wasm32")]
fn gpu_codes(_s: &RenderSnapshot) -> Option<Vec<&'static str>> {
    None
}

fn features(s: &RenderSnapshot) -> Value {
    let now = gpu_codes(s);
    let rows: Vec<Value> = FEATURES
        .iter()
        .map(|f| {
            let gpu = match (f.probe, now.is_some()) {
                (Some(probe), true) => {
                    let mut p = s.clone();
                    probe(&mut p);
                    let refused = gpu_codes(&p).is_some_and(|c| c.contains(&f.code));
                    if refused { "refuses" } else { "renders" }
                }
                _ => "unknown",
            };
            json!({
                "feature": f.name,
                "cpu": f.cpu,
                "gpu": gpu,
                "gpu_refusal": (gpu == "refuses").then_some(f.code),
                "used": f.used.map(|u| u(s)),
            })
        })
        .collect();
    json!({
        "features": rows,
        "gpu_refusals": now,
        "note": "cpu: the CPU engine renders the feature. gpu: renders, refuses (the scene falls back to the CPU, gpu_refusal is the code) or unknown (not probed yet, or no GPU path in this build). used: null when the open document cannot be checked for it yet. gpu_refusals: the codes the GPU path lists for the open document now.",
    })
}
