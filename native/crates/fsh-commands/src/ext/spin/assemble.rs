//! The spin export's own thread: waits for every frame file, then writes the frames, the sprite sheet, the manifest
//! and the page into the staging folder and renames it into place.

use super::{now_ms, occupied, Background, Phase, Plan, Spin, View};
use fsh_io::write::{write_file, JpegOptions, LayeredImage, Metadata, PngOptions, WriteOptions};
use fsh_io::ImagePixels;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::sync::atomic::Ordering;
use std::time::Duration;

const INDEX_HTML: &str = include_str!("index.html");
const SPIN_JS: &str = include_str!("spin.js");
const SPIN_CSS: &str = include_str!("spin.css");
const SPRITE_PIXELS: f64 = 16_777_216.0;
const POLL: Duration = Duration::from_millis(150);

enum Stop {
    Cancelled,
    Failed(String),
}

fn stopped(spin: &Spin) -> Result<(), Stop> {
    if spin.stop.load(Ordering::SeqCst) {
        Err(Stop::Cancelled)
    } else {
        Ok(())
    }
}

fn rendered(spin: &Spin, k: usize) -> PathBuf {
    spin.render_dir().join(format!("{:04}.png", k + 1))
}

/// Runs until every frame file is written (then assembles) or the export is stopped from a dispatch.
pub(super) fn watch(spin: &Spin) {
    let n = spin.plan.views.len();
    loop {
        if spin.stop.load(Ordering::SeqCst) {
            return;
        }
        if (0..n).all(|k| rendered(spin, k).is_file()) {
            break;
        }
        std::thread::sleep(POLL);
    }
    {
        let mut p = spin.lock();
        if spin.stop.load(Ordering::SeqCst) {
            return;
        }
        p.phase = Phase::Assembling;
        p.rendered = n;
        p.render_progress = 1.0;
    }
    let out = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| assemble(spin))).unwrap_or_else(|_| Err(Stop::Failed("the spin export stopped after an internal error".into())));
    let phase = match out {
        Ok((files, sprite)) => {
            let mut p = spin.lock();
            p.files = files;
            p.sprite = sprite;
            Phase::Done
        }
        Err(stop) => {
            let _ = std::fs::remove_dir_all(&spin.staging);
            match stop {
                Stop::Cancelled => Phase::Cancelled,
                Stop::Failed(m) => Phase::Failed(m),
            }
        }
    };
    let mut p = spin.lock();
    p.phase = phase;
    p.finished_ms = Some(now_ms());
}

struct Frame {
    width: u32,
    height: u32,
    px: Vec<[f32; 4]>,
}

fn read_frame(path: &Path) -> Result<Frame, Stop> {
    let fail = |e: String| Stop::Failed(format!("{}: {e}", path.display()));
    let bytes = std::fs::read(path).map_err(|e| fail(e.to_string()))?;
    let img = fsh_io::decode_image(&path.to_string_lossy(), &bytes).map_err(|e| fail(e.to_string()))?;
    let px: Vec<[f32; 4]> = match &img.pixels {
        ImagePixels::Rgba8(v) => v.as_chunks::<4>().0.iter().map(|p| p.map(|c| c as f32 / 255.0)).collect(),
        ImagePixels::Rgba16(v) => v.as_chunks::<4>().0.iter().map(|p| p.map(|c| c as f32 / 65535.0)).collect(),
        ImagePixels::RgbaF32(v) => v.as_chunks::<4>().0.to_vec(),
    };
    Ok(Frame { width: img.width, height: img.height, px })
}

fn taps(src: usize, dst: usize) -> Vec<Vec<(usize, f32)>> {
    let scale = src as f64 / dst as f64;
    (0..dst)
        .map(|d| {
            let (a, b) = (d as f64 * scale, (d + 1) as f64 * scale);
            let mut v = Vec::new();
            let mut i = a.floor() as usize;
            while (i as f64) < b && i < src {
                let w = b.min(i as f64 + 1.0) - a.max(i as f64);
                if w > 1.0e-9 {
                    v.push((i, w as f32));
                }
                i += 1;
            }
            let sum: f32 = v.iter().map(|t| t.1).sum();
            v.iter_mut().for_each(|t| t.1 /= sum.max(1.0e-12));
            v
        })
        .collect()
}

/// Area-averaged copy of premultiplied pixels at `dw` by `dh`.
fn shrink(px: &[[f32; 4]], w: usize, h: usize, dw: usize, dh: usize) -> Vec<[f32; 4]> {
    if (dw, dh) == (w, h) {
        return px.to_vec();
    }
    let (tx, ty) = (taps(w, dw), taps(h, dh));
    let mut row = vec![[0.0f32; 4]; dw * h];
    for y in 0..h {
        for (x, t) in tx.iter().enumerate() {
            let mut acc = [0.0f32; 4];
            for &(i, k) in t {
                let s = px[y * w + i];
                (0..4).for_each(|c| acc[c] += s[c] * k);
            }
            row[y * dw + x] = acc;
        }
    }
    let mut out = vec![[0.0f32; 4]; dw * dh];
    for (y, t) in ty.iter().enumerate() {
        for x in 0..dw {
            let mut acc = [0.0f32; 4];
            for &(j, k) in t {
                let s = row[j * dw + x];
                (0..4).for_each(|c| acc[c] += s[c] * k);
            }
            out[y * dw + x] = acc;
        }
    }
    out
}

/// Cell size and scale of the sprite sheet: every frame scaled evenly so no side passes `max` and the sheet stays
/// within `SPRITE_PIXELS`.
fn cells(plan: &Plan, w: u32, h: u32) -> (u32, u32, f64) {
    let (sw, sh) = ((plan.columns as f64) * w as f64, (plan.rows as f64) * h as f64);
    let max = plan.sprite_max as f64;
    let s = 1.0f64.min(max / sw).min(max / sh).min((SPRITE_PIXELS / (sw * sh)).sqrt());
    let cw = ((w as f64 * s).floor() as u32).max(1);
    let ch = ((h as f64 * s).floor() as u32).max(1);
    (cw, ch, s)
}

fn options(plan: &Plan, opaque: bool) -> WriteOptions {
    if plan.png {
        WriteOptions::Png(PngOptions { drop_alpha: opaque, ..Default::default() })
    } else {
        let matte = match plan.background {
            Background::Colour(c) => c,
            _ => [1.0, 1.0, 1.0],
        };
        WriteOptions::Jpeg(JpegOptions { quality: plan.quality, matte, ..Default::default() })
    }
}

fn image(w: u32, h: u32, px: &[[f32; 4]], what: String) -> LayeredImage {
    let mut img = LayeredImage::new(w, h, &["R", "G", "B", "A"], px.iter().flatten().copied().collect());
    img.metadata = Metadata { software: Some(format!("FormShot {}", fsh_core::ENGINE_VERSION)), description: Some(what), ..Default::default() };
    img
}

fn write(path: &Path, img: &LayeredImage, o: &WriteOptions) -> Result<u64, Stop> {
    write_file(path, img, o).map_err(|e| Stop::Failed(format!("cannot write {}: {e}", path.display())))?;
    Ok(std::fs::metadata(path).map(|m| m.len()).unwrap_or(0))
}

fn text(path: &Path, s: &str) -> Result<u64, Stop> {
    std::fs::write(path, s).map_err(|e| Stop::Failed(format!("cannot write {}: {e}", path.display())))?;
    Ok(s.len() as u64)
}

fn r6(x: f64) -> Value {
    json!((x * 1.0e6).round() / 1.0e6)
}

fn v3(v: fsh_core::Vec3) -> Value {
    json!([r6(v.x as f64), r6(v.y as f64), r6(v.z as f64)])
}

fn view_json(plan: &Plan, v: &View) -> Value {
    json!({
        "row": v.row,
        "column": v.column,
        "file": format!("frames/{}.{}", plan.frame_name(v), plan.extension()),
        "azimuth": r6(v.azimuth),
        "elevation": r6(v.elevation),
        "position": v3(v.position),
        "target": v3(v.target),
    })
}

fn manifest(plan: &Plan, w: u32, h: u32, sprite: &Value) -> Value {
    let mut rows: Vec<Value> = Vec::with_capacity(plan.rows);
    for r in 0..plan.rows {
        let el = plan.views.iter().find(|v| v.row == r).map_or(0.0, |v| v.elevation);
        rows.push(json!({"row": r, "elevation": r6(el)}));
    }
    let target = plan.views.first().map(|v| v3(v.target)).unwrap_or(Value::Null);
    json!({
        "kind": "formshot-spin",
        "version": 1,
        "generator": format!("FormShot {}", fsh_core::ENGINE_VERSION),
        "title": plan.title,
        "columns": plan.columns,
        "rows": plan.rows,
        "start": {"row": plan.start_row, "column": 0},
        "frame": {"width": w, "height": h, "format": plan.extension()},
        "sprite": sprite,
        "background": plan.background.json(),
        "inertia": plan.inertia,
        "camera": {"target": target, "distance": r6(plan.distance), "up": [0, 1, 0], "turn": "the camera turns counterclockwise seen from above as the column grows"},
        "elevations": rows,
        "views": plan.views.iter().map(|v| view_json(plan, v)).collect::<Vec<_>>(),
    })
}

fn assemble(spin: &Spin) -> Result<(Vec<String>, Value), Stop> {
    let plan = &spin.plan;
    let staging = &spin.staging;
    let frames = staging.join("frames");
    std::fs::create_dir_all(&frames).map_err(|e| Stop::Failed(format!("cannot make {}: {e}", frames.display())))?;
    let ext = plan.extension();
    let mut files: Vec<String> = Vec::with_capacity(plan.views.len() + 7);
    let mut sheet: Vec<[f32; 4]> = Vec::new();
    let (mut w, mut h, mut cw, mut ch, mut scale) = (0u32, 0u32, 0u32, 0u32, 1.0f64);
    let mut opaque = plan.background != Background::Transparent;
    for (k, v) in plan.views.iter().enumerate() {
        stopped(spin)?;
        let mut f = read_frame(&rendered(spin, k))?;
        if k == 0 {
            (w, h) = (f.width, f.height);
            (cw, ch, scale) = cells(plan, w, h);
            sheet = vec![[0.0; 4]; (cw * plan.columns as u32) as usize * (ch * plan.rows as u32) as usize];
            if plan.background == Background::Document && f.px.iter().any(|p| p[3] < 1.0) {
                opaque = false;
            }
        }
        if (f.width, f.height) != (w, h) {
            return Err(Stop::Failed(format!("frame {} is {}x{}, the first {w}x{h}", plan.frame_name(v), f.width, f.height)));
        }
        if let (true, Background::Colour(c)) = (plan.png, plan.background) {
            for p in f.px.iter_mut() {
                let a = p[3].clamp(0.0, 1.0);
                *p = [p[0] * a + c[0] * (1.0 - a), p[1] * a + c[1] * (1.0 - a), p[2] * a + c[2] * (1.0 - a), 1.0];
            }
        }
        let name = format!("{}.{ext}", plan.frame_name(v));
        write(&frames.join(&name), &image(w, h, &f.px, format!("Spin view row {} column {}", v.row, v.column)), &options(plan, opaque))?;
        files.push(format!("frames/{name}"));
        let pre: Vec<[f32; 4]> = f.px.iter().map(|p| [p[0] * p[3], p[1] * p[3], p[2] * p[3], p[3]]).collect();
        drop(f);
        let small = shrink(&pre, w as usize, h as usize, cw as usize, ch as usize);
        let stride = cw as usize * plan.columns;
        let (x0, y0) = (v.column * cw as usize, v.row * ch as usize);
        for y in 0..ch as usize {
            for x in 0..cw as usize {
                let s = small[y * cw as usize + x];
                let a = s[3];
                let k = if a > 1.0e-6 { 1.0 / a } else { 0.0 };
                sheet[(y0 + y) * stride + x0 + x] = [s[0] * k, s[1] * k, s[2] * k, a];
            }
        }
        spin.lock().assembled = k + 1;
    }
    stopped(spin)?;
    let (sw, sh) = (cw * plan.columns as u32, ch * plan.rows as u32);
    let sprite_name = format!("sprite.{ext}");
    let bytes = write(&staging.join(&sprite_name), &image(sw, sh, &sheet, format!("Spin sprite sheet, {} by {} frames", plan.columns, plan.rows)), &options(plan, opaque))?;
    drop(sheet);
    files.push(sprite_name.clone());
    let sprite = json!({
        "file": sprite_name,
        "width": sw,
        "height": sh,
        "cell_width": cw,
        "cell_height": ch,
        "scale": r6(cw as f64 / w as f64),
        "scale_y": r6(ch as f64 / h as f64),
        "fit": r6(scale),
        "bytes": bytes,
    });
    let m = manifest(plan, w, h, &sprite);
    let body = serde_json::to_string_pretty(&m).unwrap_or_default();
    text(&staging.join("manifest.json"), &format!("{body}\n"))?;
    text(&staging.join("manifest.js"), &format!("window.FORMSHOT_SPIN = {};\n", serde_json::to_string(&m).unwrap_or_default()))?;
    text(&staging.join("index.html"), INDEX_HTML)?;
    text(&staging.join("spin.js"), SPIN_JS)?;
    text(&staging.join("spin.css"), SPIN_CSS)?;
    files.extend(["manifest.json", "manifest.js", "index.html", "spin.js", "spin.css"].map(String::from));
    let _ = std::fs::remove_dir_all(spin.render_dir());
    stopped(spin)?;
    let movies = movies(spin, &frames, w, h, opaque, &mut files)?;
    spin.lock().movies = movies;
    stopped(spin)?;
    place(spin)?;
    Ok((files, sprite))
}

/// Encodes spin.mp4 and spin.gif from the camera's own row, one turn with every view once. A missing ffmpeg or a
/// failed encode is noted in the answer and the viewer still finishes; only a cancel stops the export.
fn movies(spin: &Spin, frames: &Path, w: u32, h: u32, opaque: bool, files: &mut Vec<String>) -> Result<Value, Stop> {
    use super::super::video::{encode, encoders};
    let plan = &spin.plan;
    let row: Vec<PathBuf> = plan.views.iter().filter(|v| v.row == plan.start_row).map(|v| frames.join(format!("{}.{}", plan.frame_name(v), plan.extension()))).collect();
    let mut out = json!({"row": plan.start_row, "frames": row.len(), "fps": plan.fps});
    for (on, format, name) in [(plan.mp4, encoders::Format::Mp4, "spin.mp4"), (plan.gif, encoders::Format::Gif, "spin.gif")] {
        let key = format.name();
        if !on {
            continue;
        }
        if !opaque {
            out[key] = json!({"skipped": "the frames are transparent; a movie needs a background (document or a colour)"});
            continue;
        }
        let gif_width = if format == encoders::Format::Gif && plan.gif_width < w { plan.gif_width } else { 0 };
        let s = encoders::Settings { format, fps: plan.fps, quality: if format == encoders::Format::Gif { 90 } else { 85 }, width: w, height: h, alpha: false, gif_width };
        match encode::encode(&row, &spin.staging.join(name), s, &spin.stop, &mut |_| {}) {
            Ok(e) => {
                files.push(name.to_string());
                out[key] = json!({"file": name, "bytes": e.bytes, "encoder": e.encoder, "codec": e.codec, "frames": e.frames});
            }
            Err(encode::Stop::Cancelled) => return Err(Stop::Cancelled),
            Err(encode::Stop::Failed(m, code)) => out[key] = json!({"skipped": m, "code": code}),
        }
    }
    Ok(out)
}

/// Renames the finished staging folder to the folder asked for; an existing folder is replaced only with overwrite.
fn place(spin: &Spin) -> Result<(), Stop> {
    let f = &spin.folder;
    let fail = |m: String| Stop::Failed(m);
    if let Some(parent) = f.parent() {
        std::fs::create_dir_all(parent).map_err(|e| fail(format!("cannot make {}: {e}", parent.display())))?;
    }
    if !f.exists() {
        return std::fs::rename(&spin.staging, f).map_err(|e| fail(format!("cannot rename {} to {}: {e}", spin.staging.display(), f.display())));
    }
    if !spin.overwrite && occupied(f) {
        return Err(fail(format!("{} was filled while the spin rendered; nothing was replaced", f.display())));
    }
    let old = spin.staging.with_extension("old");
    std::fs::rename(f, &old).map_err(|e| fail(format!("cannot move the old {} aside: {e}", f.display())))?;
    if let Err(e) = std::fs::rename(&spin.staging, f) {
        let _ = std::fs::rename(&old, f);
        return Err(fail(format!("cannot rename {} to {}: {e}", spin.staging.display(), f.display())));
    }
    let _ = std::fs::remove_dir_all(&old);
    Ok(())
}
