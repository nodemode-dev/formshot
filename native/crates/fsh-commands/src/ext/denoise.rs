//! The built-in denoiser and Open Image Denoise (0.8.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use crate::util::get_bool;
use fsh_render_cpu::{Image, PixelMean, Upscale};
use fsh_scene::{ChangeLevel, ImageStyle, RenderSnapshot};
use serde_json::{json, Value};
use std::sync::Mutex;

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "denoise.status",
        description: "Which denoiser denoised developments use (own or Open Image Denoise) at which quality and strength, and what the last denoise did: the denoiser asked for, the one that ran, its time, and why the own denoiser ran when Open Image Denoise was asked for.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: empty_schema,
    },
    ExtCommand {
        name: "denoise.oidn_status",
        description: "Whether Intel Open Image Denoise is installed, where and which release; probe loads it once and reports its version and devices. The library is fetched by the service or ./formshot oidn, never by the engine.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: oidn_status_schema,
    },
    ExtCommand {
        name: "denoise.oidn_device",
        description: "Choose the device Open Image Denoise runs on for this engine session: cpu (the default) or gpu, which is used only when the library reports a GPU and it passes a small test, else the CPU with a note. Answers denoise.oidn_status.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: oidn_device_schema,
    },
    ExtCommand {
        name: "denoise.oidn_release",
        description: "Free Open Image Denoise's device and the filters it keeps per picture size (their memory stays held for the session otherwise); the next denoise makes them again. Answers denoise.oidn_status.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: empty_schema,
    },
];

fn oidn_device_schema() -> Value {
    json!({
        "type": "object",
        "properties": {"device": {"type": "string", "enum": ["cpu", "gpu"], "description": "cpu or gpu"}},
        "required": ["device"]
    })
}

fn empty_schema() -> Value {
    json!({"type": "object", "properties": {}, "required": []})
}

fn oidn_status_schema() -> Value {
    json!({
        "type": "object",
        "properties": {"probe": {"type": "boolean", "description": "Load the library and make its device to report the version and devices"}},
        "required": []
    })
}

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "denoise.status" => Some(Ok(status(&st.editor.snapshot()))),
        "denoise.oidn_status" => Some(Ok(native::oidn_status(get_bool(args, "probe").unwrap_or(false)))),
        "denoise.oidn_device" => Some(match crate::util::get_str(args, "device") {
            Some("cpu") => Ok(native::oidn_device(false)),
            Some("gpu") => Ok(native::oidn_device(true)),
            _ => Err(crate::error::EngineError::args("device must be cpu or gpu")),
        }),
        "denoise.oidn_release" => Some(Ok(native::oidn_release())),
        _ => None,
    }
}

/// The denoiser a document asks for.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Denoiser {
    Own,
    Oidn,
}

impl Denoiser {
    fn as_str(self) -> &'static str {
        match self {
            Denoiser::Own => "own",
            Denoiser::Oidn => "oidn",
        }
    }
}

/// The quality names of the denoise settings.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Quality {
    Fast,
    Balanced,
    High,
}

impl Quality {
    fn as_str(self) -> &'static str {
        match self {
            Quality::Fast => "fast",
            Quality::Balanced => "balanced",
            Quality::High => "high",
        }
    }

    fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "fast" => Some(Quality::Fast),
            "balanced" => Some(Quality::Balanced),
            "high" => Some(Quality::High),
            _ => None,
        }
    }
}

/// Denoiser, final quality and strength for a denoised development.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Choice {
    pub denoiser: Denoiser,
    pub quality: Quality,
    pub strength: f32,
}

/// The choice of the document behind `snapshot` (`render.denoising`, final quality); FORMSHOT_DENOISER and
/// FORMSHOT_DENOISE_QUALITY override it when set.
pub(crate) fn choice(snapshot: &RenderSnapshot) -> Choice {
    let d = &snapshot.render.denoising;
    let mut c = Choice {
        denoiser: match d.denoiser {
            fsh_scene::Denoiser::Oidn => Denoiser::Oidn,
            fsh_scene::Denoiser::Own => Denoiser::Own,
        },
        quality: match d.quality_final {
            fsh_scene::Quality::Fast => Quality::Fast,
            fsh_scene::Quality::Balanced => Quality::Balanced,
            fsh_scene::Quality::High => Quality::High,
        },
        strength: d.strength,
    };
    if let Ok(v) = std::env::var("FORMSHOT_DENOISER") {
        c.denoiser = if v.trim().eq_ignore_ascii_case("oidn") { Denoiser::Oidn } else { Denoiser::Own };
    }
    if let Some(q) = std::env::var("FORMSHOT_DENOISE_QUALITY").ok().and_then(|v| Quality::parse(&v)) {
        c.quality = q;
    }
    c
}

/// What the last denoised development did.
#[derive(Clone, Debug)]
struct Route {
    asked: Denoiser,
    used: Denoiser,
    quality: Quality,
    size: Option<(u32, u32)>,
    seconds: Option<f64>,
    prefiltered: bool,
    device: Option<String>,
    note: Option<String>,
}

static LAST: Mutex<Option<Route>> = Mutex::new(None);

fn last() -> Option<Route> {
    LAST.lock().unwrap_or_else(|e| e.into_inner()).clone()
}

fn remember(route: Route) {
    *LAST.lock().unwrap_or_else(|e| e.into_inner()) = Some(route);
}

fn route_json(r: &Route) -> Value {
    json!({
        "asked": r.asked.as_str(), "used": r.used.as_str(), "quality": r.quality.as_str(),
        "width": r.size.map(|s| s.0), "height": r.size.map(|s| s.1), "seconds": r.seconds, "prefiltered": r.prefiltered,
        "device": r.device, "note": r.note,
    })
}

fn status(snapshot: &RenderSnapshot) -> Value {
    let c = choice(snapshot);
    json!({
        "denoise": snapshot.render.denoise,
        "denoiser": c.denoiser.as_str(),
        "quality": c.quality.as_str(),
        "strength": crate::util::num(c.strength),
        "oidn": native::oidn_status(false),
        "last": last().as_ref().map(route_json),
    })
}

/// The denoiser part of render.status: the last route, with the note when Open Image Denoise was asked for and the
/// own denoiser ran; null before the first denoised development.
pub(crate) fn status_note() -> Value {
    last().as_ref().map_or(Value::Null, route_json)
}

/// A film ready to develop: means at film size, output size and display.
#[cfg_attr(target_arch = "wasm32", allow(dead_code))]
pub(crate) struct Film {
    pub means: Vec<PixelMean>,
    pub film: (u32, u32),
    pub output: (u32, u32),
    pub style: ImageStyle,
    pub transparent: bool,
    pub upscale: Upscale,
    pub samples: u32,
}

/// Open Image Denoise's answer for a film, at film size.
pub(crate) struct Denoised {
    radiance: Vec<fsh_core::Rgb>,
    alpha: Vec<f32>,
    seconds: f64,
    prefiltered: bool,
    device: String,
}

/// Develops the film that `make` reads, denoised with `options` (the caller's quality and strength) through Open
/// Image Denoise, when the document asks for it. `None` means the caller develops with the own denoiser as before:
/// the document asks for it, or Open Image Denoise is missing or failed (then the reason is kept for render.status and
/// denoise.status). `make` runs only when Open Image Denoise is asked for.
pub(crate) fn develop_routed(snapshot: &RenderSnapshot, options: fsh_render_cpu::DenoiseOptions, make: impl FnOnce() -> std::result::Result<Film, String>) -> Option<Image> {
    let mut c = choice(snapshot);
    c.quality = match options.quality {
        fsh_denoise::Quality::Fast => Quality::Fast,
        fsh_denoise::Quality::Balanced => Quality::Balanced,
        fsh_denoise::Quality::High => Quality::High,
    };
    c.strength = options.strength;
    let strength = options.strength;
    let mut route = Route { asked: c.denoiser, used: Denoiser::Own, quality: c.quality, size: None, seconds: None, prefiltered: false, device: None, note: None };
    if c.denoiser == Denoiser::Own || strength <= 0.0 {
        remember(route);
        return None;
    }
    let film = match make() {
        Ok(f) => f,
        Err(reason) => {
            route.note = Some(format!("Open Image Denoise was asked for and the own denoiser ran: {reason}"));
            remember(route);
            return None;
        }
    };
    let (fw, fh) = film.film;
    route.size = Some((fw, fh));
    match native::denoise(&film, c, strength) {
        Ok(Denoised { radiance, alpha, seconds, prefiltered, device }) => {
            route.used = Denoiser::Oidn;
            route.seconds = Some(seconds);
            route.prefiltered = prefiltered;
            route.device = Some(device);
            remember(route);
            let (w, h) = film.output;
            if (fw, fh) == (w, h) {
                return Some(fsh_render_cpu::develop(&radiance, &alpha, w, h, &film.style, film.transparent));
            }
            let (radiance, alpha) = fsh_render_cpu::upscale(&radiance, &alpha, fw, fh, w, h, film.upscale);
            Some(fsh_render_cpu::develop(&radiance, &alpha, w, h, &film.style, film.transparent))
        }
        Err(reason) => {
            route.note = Some(format!("Open Image Denoise was asked for and the own denoiser ran: {reason}"));
            remember(route);
            None
        }
    }
}

#[cfg(not(target_arch = "wasm32"))]
mod native {
    use super::{Choice, Denoised, Film, Quality};
    use fsh_core::Rgb;
    use serde_json::{json, Value};

    const PREFILTER_BELOW: u32 = 4;

    pub(super) fn oidn_status(probe: bool) -> Value {
        let s = fsh_oidn::status(probe);
        json!({
            "found": s.found,
            "path": s.path.map(|p| p.to_string_lossy().into_owned()),
            "origin": s.origin.map(|o| o.as_str()),
            "tag": s.tag,
            "loaded": s.loaded,
            "version": s.version,
            "device": s.device,
            "devices": s.devices.iter().map(|d| json!({"id": d.id, "kind": d.kind, "name": d.name})).collect::<Vec<_>>(),
            "preference": s.preference.as_str(),
            "note": s.note,
            "filters": s.filters,
            "cache": s.cache.to_string_lossy(),
            "installed": s.installed.iter().map(|(t, p)| json!({"tag": t, "path": p.to_string_lossy()})).collect::<Vec<_>>(),
            "reason": s.reason,
            "code": s.code,
        })
    }

    pub(super) fn oidn_device(gpu: bool) -> Value {
        fsh_oidn::set_device_preference(if gpu { fsh_oidn::DevicePreference::Gpu } else { fsh_oidn::DevicePreference::Cpu });
        oidn_status(false)
    }

    pub(super) fn oidn_release() -> Value {
        fsh_oidn::release();
        oidn_status(false)
    }

    fn quality(q: Quality) -> fsh_oidn::Quality {
        match q {
            Quality::Fast => fsh_oidn::Quality::Fast,
            Quality::Balanced => fsh_oidn::Quality::Balanced,
            Quality::High => fsh_oidn::Quality::High,
        }
    }

    pub(super) fn denoise(film: &Film, c: Choice, strength: f32) -> Result<Denoised, String> {
        let (w, h) = film.film;
        let colour: Vec<[f32; 3]> = film.means.iter().map(|m| [m.radiance.r, m.radiance.g, m.radiance.b]).collect();
        let albedo: Vec<[f32; 3]> = film.means.iter().map(|m| [m.albedo.r, m.albedo.g, m.albedo.b]).collect();
        let normal: Vec<[f32; 3]> = film.means.iter().map(|m| [m.normal.x, m.normal.y, m.normal.z]).collect();
        let alpha: Vec<f32> = film.means.iter().map(|m| m.alpha).collect();
        let input = fsh_oidn::DenoiseInput {
            width: w,
            height: h,
            colour: &colour,
            albedo: Some(&albedo),
            normal: Some(&normal),
            alpha: Some(&alpha),
            guides_noisy: film.samples < PREFILTER_BELOW,
        };
        let options = fsh_oidn::DenoiseOptions { quality: quality(c.quality), strength: (strength * c.strength).clamp(0.0, 1.0) };
        let out = fsh_oidn::denoise(&input, &options).map_err(|e| e.to_string())?;
        let mut seconds = 0.0;
        let mut prefiltered = false;
        let mut device = String::new();
        if let Some(run) = fsh_oidn::last_run() {
            seconds += run.seconds;
            prefiltered = run.prefiltered;
            device = run.device;
        }
        let alpha = if film.transparent {
            match fsh_oidn::denoise_alpha(&alpha, w, h, &options) {
                Ok(a) => {
                    seconds += fsh_oidn::last_run().map_or(0.0, |r| r.seconds);
                    a
                }
                Err(_) => alpha,
            }
        } else {
            alpha
        };
        let radiance = out.into_iter().map(|p| Rgb { r: p[0], g: p[1], b: p[2] }).collect();
        Ok(Denoised { radiance, alpha, seconds, prefiltered, device })
    }
}

#[cfg(target_arch = "wasm32")]
mod native {
    use super::{Choice, Denoised, Film};
    use serde_json::{json, Value};

    const NO_OIDN: &str = "this build has no Open Image Denoise; it runs in the desktop app and the service's engine";

    pub(super) fn oidn_status(_probe: bool) -> Value {
        json!({"found": false, "loaded": false, "reason": NO_OIDN, "code": "oidn_unsupported"})
    }

    pub(super) fn oidn_device(_gpu: bool) -> Value {
        oidn_status(false)
    }

    pub(super) fn oidn_release() -> Value {
        oidn_status(false)
    }

    pub(super) fn denoise(_film: &Film, _c: Choice, _strength: f32) -> Result<Denoised, String> {
        Err(NO_OIDN.to_string())
    }
}
