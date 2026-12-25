//! The HDRI editor (0.18.0): adjust the environment's picture and bake it, with its brightness and pins, into a new
//! Radiance HDR file the project uses.
//!
//! The environment's light is its picture times its brightness, plus its pins in the same units. `environment.edit`
//! turns the current source (an HDR or OpenEXR image, the built-in studio or a uniform colour) into a picture, applies
//! exposure, white balance, saturation, contrast, blur and rotation, multiplies in the brightness and adds the pins
//! when asked, so the file alone lights the scene as before plus the edits. It answers a preview, writes the file when
//! given a path, and with `apply` points the environment at it with brightness 1 (and no pins when they were baked).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{base64, get_bool, get_f32, get_str, get_u32};
use fsh_core::math::dir_from_equirect_uv;
use fsh_core::{Rgb, Vec2};
use fsh_render_cpu::{studio_radiance, STUDIO_PATH};
use fsh_scene::lighting::eval::pins_radiance;
use fsh_scene::lighting::env_to_world;
use fsh_scene::{flatten, ChangeLevel, EnvironmentSource};
use serde_json::{json, Value};
use std::path::Path;

/// Width of a picture made from the studio or a uniform colour, and the widest picture the editor writes.
const MADE_WIDTH: u32 = 2048;
const MAX_WIDTH: u32 = 8192;
const PREVIEW_WIDTH: u32 = 512;
/// Grey the contrast turns around (scene-linear).
const MID_GREY: f32 = 0.18;

fn schema() -> Value {
    let n = |min: f64, max: f64, def: f64, d: &str| json!({"type": "number", "minimum": min, "maximum": max, "default": def, "description": d});
    json!({"type": "object", "properties": {
        "exposure": n(-10.0, 10.0, 0.0, "Brightness change in stops"),
        "temperature": n(-1.0, 1.0, 0.0, "Cooler (-1) to warmer (+1)"),
        "tint": n(-1.0, 1.0, 0.0, "Green (-1) to magenta (+1)"),
        "saturation": n(0.0, 3.0, 1.0, "0 grey, 1 unchanged"),
        "contrast": n(0.25, 3.0, 1.0, "Around mid grey; 1 unchanged"),
        "blur": n(0.0, 45.0, 0.0, "Blur radius in degrees"),
        "rotate": n(-180.0, 180.0, 0.0, "Turn the picture about the vertical axis, in degrees"),
        "bake_pins": {"type": "boolean", "default": true, "description": "Paint the environment's pins into the picture"},
        "width": {"type": "integer", "minimum": 64, "maximum": MAX_WIDTH, "description": "Width of the written picture; the source's (2048 for the studio or a colour) when absent"},
        "path": {"type": "string", "description": "Absolute .hdr path to write"},
        "apply": {"type": "boolean", "default": false, "description": "Use the written picture as the environment (brightness 1; no pins when they were baked); needs path"},
        "preview": {"type": "integer", "minimum": 64, "maximum": 2048, "default": PREVIEW_WIDTH, "description": "Width of the preview answered as png_base64"}
    }, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "environment.edit",
    description: "Edit the environment's picture (an HDR or EXR image, the built-in studio or a uniform colour): exposure, temperature, tint, saturation, contrast, blur and rotation, with its brightness and, unless bake_pins is false, its pins baked in. Answers an equirectangular preview as png_base64; writes a Radiance .hdr to path when given; apply makes it the environment with brightness 1 (and no pins when baked), undoable.",
    level: ChangeLevel::Full,
    mutates: true,
    read_only: false,
    schema,
}];

struct Edit {
    gain: [f32; 3],
    saturation: f32,
    contrast: f32,
    blur: f32,
    rotate: f32,
}

fn num(args: &Value, k: &str, def: f32, lo: f32, hi: f32) -> Result<f32> {
    let v = get_f32(args, k)?.unwrap_or(def);
    if !v.is_finite() || v < lo || v > hi {
        return Err(EngineError::args(format!("{k} must be between {lo} and {hi}")));
    }
    Ok(v)
}

fn edit_of(args: &Value) -> Result<Edit> {
    let g = 2f32.powf(num(args, "exposure", 0.0, -10.0, 10.0)?);
    let warm = num(args, "temperature", 0.0, -1.0, 1.0)?;
    let tint = num(args, "tint", 0.0, -1.0, 1.0)?;
    Ok(Edit {
        gain: [g * (1.0 + 0.3 * warm), g * (1.0 - 0.3 * tint), g * (1.0 - 0.3 * warm)],
        saturation: num(args, "saturation", 1.0, 0.0, 3.0)?,
        contrast: num(args, "contrast", 1.0, 0.25, 3.0)?,
        blur: num(args, "blur", 0.0, 0.0, 45.0)?,
        rotate: num(args, "rotate", 0.0, -180.0, 180.0)?,
    })
}

/// The source picture in linear sRGB at its own size (or `MADE_WIDTH` for the studio and a uniform colour).
fn source(st: &State) -> Result<(u32, u32, Vec<[f32; 3]>)> {
    let env = st.editor.document().environment();
    let made = |f: &dyn Fn(fsh_core::Vec3) -> Rgb| {
        let (w, h) = (MADE_WIDTH, MADE_WIDTH / 2);
        let px = (0..h)
            .flat_map(|y| (0..w).map(move |x| (x, y)))
            .map(|(x, y)| f(dir_from_equirect_uv(Vec2::new((x as f32 + 0.5) / w as f32, (y as f32 + 0.5) / h as f32))).to_linear_srgb())
            .collect();
        (w, h, px)
    };
    match &env.source {
        EnvironmentSource::Studio => Ok(made(&studio_radiance)),
        EnvironmentSource::Hdri { path } if path == STUDIO_PATH => Ok(made(&studio_radiance)),
        EnvironmentSource::Uniform { colour } => {
            let c = *colour;
            Ok(made(&move |_| c))
        }
        EnvironmentSource::Hdri { path } => {
            let bytes = match path.strip_prefix(fsh_format::EMBED_SCHEME) {
                Some(_) => st.kept.texture_bytes(path).map(<[u8]>::to_vec),
                None => std::fs::read(path).ok(),
            }
            .ok_or_else(|| EngineError::args(format!("the environment picture {path} cannot be read")))?;
            let img = crate::textures::environment_image(path, &bytes).map_err(EngineError::args)?;
            Ok((img.width, img.height, img.pixels.iter().map(|p| p.to_linear_srgb()).collect()))
        }
        EnvironmentSource::Sky { .. } => Err(EngineError::args("the sky is not a picture: choose an HDRI, the studio or a colour to edit")),
    }
}

fn resize(w: u32, h: u32, px: &[[f32; 3]], nw: u32) -> (u32, u32, Vec<[f32; 3]>) {
    if nw == w {
        return (w, h, px.to_vec());
    }
    let nh = (nw / 2).max(1);
    let mut out = Vec::with_capacity((nw * nh) as usize);
    for y in 0..nh {
        let (y0, y1) = (y * h / nh, ((y + 1) * h / nh).max(y * h / nh + 1).min(h));
        for x in 0..nw {
            let (x0, x1) = (x * w / nw, ((x + 1) * w / nw).max(x * w / nw + 1).min(w));
            let mut s = [0f32; 3];
            for sy in y0..y1 {
                for sx in x0..x1 {
                    let p = px[(sy * w + sx) as usize];
                    s = [s[0] + p[0], s[1] + p[1], s[2] + p[2]];
                }
            }
            let k = ((y1 - y0) * (x1 - x0)) as f32;
            out.push([s[0] / k, s[1] / k, s[2] / k]);
        }
    }
    (nw, nh, out)
}

fn box_rows(w: usize, h: usize, px: &mut [[f32; 3]], r: usize) {
    if r == 0 {
        return;
    }
    let mut row = vec![[0f32; 3]; w];
    let k = (2 * r + 1) as f32;
    for y in 0..h {
        let line = &px[y * w..(y + 1) * w];
        let mut s = [0f32; 3];
        for i in 0..=2 * r {
            let p = line[(i + w * (r / w + 1) - r) % w];
            s = [s[0] + p[0], s[1] + p[1], s[2] + p[2]];
        }
        for x in 0..w {
            row[x] = [s[0] / k, s[1] / k, s[2] / k];
            let out = line[(x + w * (r / w + 1) - r) % w];
            let inn = line[(x + r + 1) % w];
            s = [s[0] - out[0] + inn[0], s[1] - out[1] + inn[1], s[2] - out[2] + inn[2]];
        }
        px[y * w..(y + 1) * w].copy_from_slice(&row);
    }
}

fn box_cols(w: usize, h: usize, px: &mut [[f32; 3]], r: usize) {
    if r == 0 {
        return;
    }
    let mut col = vec![[0f32; 3]; h];
    for x in 0..w {
        for (y, c) in col.iter_mut().enumerate() {
            let (a, b) = (y.saturating_sub(r), (y + r).min(h - 1));
            let mut s = [0f32; 3];
            for yy in a..=b {
                let p = px[yy * w + x];
                s = [s[0] + p[0], s[1] + p[1], s[2] + p[2]];
            }
            let k = (b - a + 1) as f32;
            *c = [s[0] / k, s[1] / k, s[2] / k];
        }
        for y in 0..h {
            px[y * w + x] = col[y];
        }
    }
}

fn adjust(p: [f32; 3], e: &Edit) -> [f32; 3] {
    let c = [p[0] * e.gain[0], p[1] * e.gain[1], p[2] * e.gain[2]];
    let l = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
    let c = [l + (c[0] - l) * e.saturation, l + (c[1] - l) * e.saturation, l + (c[2] - l) * e.saturation];
    if (e.contrast - 1.0).abs() < 1.0e-6 {
        return c.map(|v| v.max(0.0));
    }
    c.map(|v| if v > 0.0 { MID_GREY * (v / MID_GREY).powf(e.contrast) } else { 0.0 })
}

/// The edited picture in linear sRGB: rotated, blurred, adjusted, times `brightness`, with `pins` added.
fn edited(w: u32, h: u32, px: Vec<[f32; 3]>, e: &Edit, brightness: f32, rotation: f32, pins: &[fsh_scene::lighting::RenderPin]) -> Vec<[f32; 3]> {
    let (wu, hu) = (w as usize, h as usize);
    let shift = ((e.rotate / 360.0) * w as f32).round() as i64;
    let mut out: Vec<[f32; 3]> = (0..hu)
        .flat_map(|y| (0..wu).map(move |x| (x, y)))
        .map(|(x, y)| px[y * wu + (x as i64 - shift).rem_euclid(w as i64) as usize])
        .collect();
    let rx = ((e.blur / 360.0) * w as f32).round() as usize;
    let ry = ((e.blur / 180.0) * h as f32).round() as usize;
    for _ in 0..3 {
        box_rows(wu, hu, &mut out, rx.min(wu / 2));
        box_cols(wu, hu, &mut out, ry.min(hu / 2));
    }
    for (i, p) in out.iter_mut().enumerate() {
        let a = adjust(*p, e);
        let mut c = [a[0] * brightness, a[1] * brightness, a[2] * brightness];
        if !pins.is_empty() {
            let (x, y) = (i % wu, i / wu);
            let d = dir_from_equirect_uv(Vec2::new((x as f32 + 0.5) / w as f32, (y as f32 + 0.5) / h as f32));
            let add = pins_radiance(pins, env_to_world(d, rotation), false).to_linear_srgb();
            c = [c[0] + add[0], c[1] + add[1], c[2] + add[2]];
        }
        *p = c;
    }
    out
}

fn preview(w: u32, h: u32, px: &[[f32; 3]], width: u32) -> Result<Vec<u8>> {
    let (pw, ph, small) = resize(w, h, px, width.min(w));
    let mut rgba = Vec::with_capacity((pw * ph * 4) as usize);
    for p in &small {
        for v in p {
            let t = v.max(0.0) / (1.0 + v.max(0.0));
            rgba.push((t.powf(1.0 / 2.2) * 255.0 + 0.5) as u8);
        }
        rgba.push(255);
    }
    Ok(fsh_io::write_png_rgba8(pw, ph, &rgba)?)
}

fn edit(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let e = edit_of(args)?;
    let bake = get_bool(args, "bake_pins").unwrap_or(true);
    let apply = get_bool(args, "apply").unwrap_or(false);
    let path = get_str(args, "path");
    if apply && path.is_none() {
        return Err(EngineError::args("apply needs path: the environment points at the written file"));
    }
    if let Some(p) = path {
        let pp = Path::new(p);
        if !pp.is_absolute() || pp.extension().and_then(|x| x.to_str()).map(str::to_ascii_lowercase).as_deref() != Some("hdr") {
            return Err(EngineError::args("path must be an absolute .hdr path"));
        }
    }
    let (w, h, px) = source(st)?;
    let (w, h, px) = match get_u32(args, "width")? {
        Some(nw) if nw < w => resize(w, h, &px, nw.clamp(64, MAX_WIDTH)),
        _ if w > MAX_WIDTH => resize(w, h, &px, MAX_WIDTH),
        _ => (w, h, px),
    };
    let doc = st.editor.document();
    let env = doc.environment().clone();
    let snapshot = flatten(doc);
    let pins = if bake { snapshot.lighting.pins.clone() } else { Vec::new() };
    let out = edited(w, h, px, &e, env.brightness.max(0.0), env.rotation, &pins);
    let mut written = Value::Null;
    if let Some(p) = path {
        let data: Vec<f32> = out.iter().flat_map(|c| c.iter().copied()).collect();
        let pic = fsh_io::FloatPicture::new(w, h, 3, data)?;
        let bytes = fsh_io::write_hdr(&pic)?;
        if let Some(dir) = Path::new(p).parent() {
            std::fs::create_dir_all(dir).map_err(|err| EngineError::state(format!("cannot make {}: {err}", dir.display())))?;
        }
        std::fs::write(p, &bytes).map_err(|err| EngineError::state(format!("cannot write {p}: {err}")))?;
        written = json!(p);
    }
    let mut change = None;
    if apply {
        let mut values = json!({"source": {"kind": "hdri", "path": path}, "brightness": 1.0});
        if bake {
            values["pins"] = json!([]);
        }
        let mut set = json!({"values": values});
        let embedded = crate::textures::embed_command_path(st, "environment.set", &mut set);
        let out = st.editor.dispatch("environment.set", set)?;
        st.note(&out);
        st.journal_embedded(embedded);
        change = Some(engine.changed(st, &out, false));
    }
    let side = get_u32(args, "preview")?.unwrap_or(PREVIEW_WIDTH).clamp(64, 2048);
    let png = preview(w, h, &out, side)?;
    let mut answer = json!({"width": w, "height": h, "path": written, "applied": change.is_some(), "pins_baked": bake && !pins.is_empty(), "png_base64": base64(&png)});
    if let Some(change) = change {
        for k in ["change", "revision", "dirty"] {
            answer[k] = change[k].clone();
        }
    }
    Ok(answer)
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "environment.edit" => Some(edit(engine, st, args)),
        _ => None,
    }
}
