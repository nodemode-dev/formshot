//! The one place final pictures are denoised: queued renders and render.still.
#![cfg_attr(target_arch = "wasm32", allow(dead_code))]

use crate::device::PreviewRenderer;
use crate::error::Result;
use crate::ext::denoise::{choice, Choice, Denoiser, Quality};
use fsh_core::Rgb;
use fsh_render_cpu::{Image, PixelMean};
use fsh_scene::{BackgroundMode, RenderSnapshot};
use serde_json::{json, Value};

/// What denoised a final beauty.
#[derive(Clone, Debug)]
pub(crate) struct Route {
    pub used: Denoiser,
    pub quality: Quality,
    pub strength: f32,
    pub seconds: f64,
    pub note: Option<String>,
}

impl Route {
    pub(crate) fn json(&self) -> Value {
        json!({
            "used": match self.used { Denoiser::Own => "own", Denoiser::Oidn => "oidn" },
            "quality": quality_name(self.quality),
            "strength": crate::util::num(self.strength),
            "seconds": self.seconds,
            "note": self.note,
        })
    }
}

fn quality_name(q: Quality) -> &'static str {
    match q {
        Quality::Fast => "fast",
        Quality::Balanced => "balanced",
        Quality::High => "high",
    }
}

/// The beauty of a final render at film size: mean ACEScg radiance (premultiplied by coverage, as the film holds it)
/// and coverage, denoised when asked.
pub(crate) struct Beauty {
    pub radiance: Vec<Rgb>,
    pub alpha: Vec<f32>,
    pub route: Option<Route>,
}

fn quality_of(q: Quality) -> fsh_scene::Quality {
    match q {
        Quality::Fast => fsh_scene::Quality::Fast,
        Quality::Balanced => fsh_scene::Quality::Balanced,
        Quality::High => fsh_scene::Quality::High,
    }
}

/// Denoises a finished film with the document's choice (`render.denoising`: denoiser, `quality_final`, strength):
/// Open Image Denoise when asked and installed, else the own filter; coverage is denoised too on a transparent
/// background. Without `denoise` the film means are returned as they are.
pub(crate) fn final_beauty(snapshot: &RenderSnapshot, means: &[PixelMean], width: u32, height: u32, samples: u32, denoise: bool) -> Beauty {
    let raw_alpha: Vec<f32> = means.iter().map(|m| m.alpha).collect();
    let c = choice(snapshot);
    if !denoise || c.strength <= 0.0 {
        return Beauty { radiance: means.iter().map(|m| m.radiance).collect(), alpha: raw_alpha, route: None };
    }
    let transparent = snapshot.environment.background == BackgroundMode::Transparent;
    let t0 = crate::clock::Moment::now();
    let mut note = None;
    if c.denoiser == Denoiser::Oidn {
        match oidn::run(means, width, height, samples, c, transparent) {
            Ok((radiance, alpha)) => {
                let route = Route { used: Denoiser::Oidn, quality: c.quality, strength: c.strength, seconds: t0.elapsed().as_secs_f64(), note: None };
                return Beauty { radiance, alpha, route: Some(route) };
            }
            Err(why) => note = Some(format!("Open Image Denoise was asked for and the own denoiser ran: {why}")),
        }
    }
    let options = fsh_render_cpu::DenoiseOptions { quality: fsh_render_cpu::quality_of(quality_of(c.quality)), strength: c.strength.clamp(0.0, 1.0) };
    let radiance = fsh_render_cpu::denoise_options(means, width, height, &options, true);
    let alpha = if transparent { fsh_render_cpu::denoise_alpha(means, width, height, &options, true) } else { raw_alpha };
    let route = Route { used: Denoiser::Own, quality: c.quality, strength: c.strength, seconds: t0.elapsed().as_secs_f64(), note };
    Beauty { radiance, alpha, route: Some(route) }
}

/// The still's develop (render.still and the CLI's plain `render`): the renderer's own develop, denoised when asked
/// with the document's final quality and strength (Open Image Denoise when the document chooses it and it loads).
pub(crate) fn still_develop(r: &mut dyn PreviewRenderer, snapshot: &RenderSnapshot, denoise: bool) -> Result<Image> {
    let c = choice(snapshot);
    let options = fsh_render_cpu::DenoiseOptions { quality: fsh_render_cpu::quality_of(quality_of(c.quality)), strength: c.strength.clamp(0.0, 1.0) };
    r.develop(denoise.then_some(options))
}

#[cfg(not(target_arch = "wasm32"))]
mod oidn {
    use super::{Choice, Quality};
    use fsh_core::Rgb;
    use fsh_render_cpu::PixelMean;

    const PREFILTER_BELOW: u32 = 4;

    fn quality(q: Quality) -> fsh_oidn::Quality {
        match q {
            Quality::Fast => fsh_oidn::Quality::Fast,
            Quality::Balanced => fsh_oidn::Quality::Balanced,
            Quality::High => fsh_oidn::Quality::High,
        }
    }

    pub(super) fn run(means: &[PixelMean], w: u32, h: u32, samples: u32, c: Choice, transparent: bool) -> Result<(Vec<Rgb>, Vec<f32>), String> {
        let colour: Vec<[f32; 3]> = means.iter().map(|m| [m.radiance.r, m.radiance.g, m.radiance.b]).collect();
        let albedo: Vec<[f32; 3]> = means.iter().map(|m| [m.albedo.r, m.albedo.g, m.albedo.b]).collect();
        let normal: Vec<[f32; 3]> = means.iter().map(|m| [m.normal.x, m.normal.y, m.normal.z]).collect();
        let alpha: Vec<f32> = means.iter().map(|m| m.alpha).collect();
        let input = fsh_oidn::DenoiseInput {
            width: w,
            height: h,
            colour: &colour,
            albedo: Some(&albedo),
            normal: Some(&normal),
            alpha: Some(&alpha),
            guides_noisy: samples < PREFILTER_BELOW,
        };
        let options = fsh_oidn::DenoiseOptions { quality: quality(c.quality), strength: c.strength.clamp(0.0, 1.0) };
        let out = fsh_oidn::denoise(&input, &options).map_err(|e| e.to_string())?;
        let alpha = if transparent { fsh_oidn::denoise_alpha(&alpha, w, h, &options).unwrap_or(alpha) } else { alpha };
        Ok((out.into_iter().map(|p| Rgb { r: p[0], g: p[1], b: p[2] }).collect(), alpha))
    }
}

#[cfg(target_arch = "wasm32")]
mod oidn {
    use super::Choice;
    use fsh_core::Rgb;
    use fsh_render_cpu::PixelMean;

    pub(super) fn run(_means: &[PixelMean], _w: u32, _h: u32, _samples: u32, _c: Choice, _transparent: bool) -> Result<(Vec<Rgb>, Vec<f32>), String> {
        Err("this build has no Open Image Denoise".into())
    }
}
