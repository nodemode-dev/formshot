//! A finished job's pictures as image files: the beauty and the passes laid out for the chosen format, encoded with
//! fsh_io::write, written as part files and renamed only when every file of the job is ready.
#![cfg_attr(target_arch = "wasm32", allow(dead_code))]

use super::denoise::Beauty;
use super::naming;
use super::spec::Output;
use fsh_io::write::{encode, Alpha, Chromaticities, Depth, Layer, LayeredImage, Metadata, TiffSample, WriteOptions};
use fsh_render_cpu::{develop_pass, develop_precise, display, PassBuffer};
use fsh_scene::{BackgroundMode, PassClass, PassKind, RenderSnapshot, ToneMap};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};

/// One file to write: the pass it holds (`beauty` for the beauty and for layered files) and its picture.
pub(crate) struct Planned {
    pub pass: String,
    pub image: LayeredImage,
}

/// What a job knows when it names and writes its files.
pub(crate) struct Context<'a> {
    pub snapshot: &'a RenderSnapshot,
    pub output: &'a Output,
    pub tokens: BTreeMap<&'static str, String>,
    pub samples: u32,
    pub camera: String,
    pub title: String,
}

fn scene_linear(o: &WriteOptions) -> bool {
    matches!(o, WriteOptions::Exr(_)) || matches!(o, WriteOptions::Tiff(t) if t.sample == TiffSample::F32)
}

fn sixteen(o: &WriteOptions) -> bool {
    match o {
        WriteOptions::Png(p) => p.depth == Depth::Sixteen,
        WriteOptions::Psd(p) => p.depth == Depth::Sixteen,
        WriteOptions::Tiff(t) => t.sample == TiffSample::U16,
        _ => false,
    }
}

fn full_float(k: PassKind) -> bool {
    matches!(
        k,
        PassKind::Depth | PassKind::Position | PassKind::Uv | PassKind::ObjectId | PassKind::MaterialId | PassKind::SampleCount
    ) || k.class() == PassClass::Cryptomatte
}

fn metadata(cx: &Context, linear: bool) -> Metadata {
    let s = cx.snapshot;
    let mut entries = vec![
        ("formshot/project".to_string(), cx.title.clone()),
        ("formshot/exposure".to_string(), format!("{}", s.image.exposure)),
        ("formshot/size".to_string(), format!("{}x{}", s.render.width, s.render.height)),
    ];
    if linear {
        entries.push(("formshot/colourSpace".to_string(), "ACEScg (scene-linear, before exposure and grade)".to_string()));
    }
    Metadata {
        software: Some(format!("FormShot {}", fsh_core::ENGINE_VERSION)),
        description: Some(cx.title.clone()),
        display_transform: Some(s.image.tone_map.name().to_string()),
        camera: Some(cx.camera.clone()),
        samples: Some(cx.samples),
        entries,
        scene_primaries: linear.then_some(Chromaticities::ACES_CG),
        ..Default::default()
    }
}

/// The beauty as the format wants it: scene-linear ACEScg premultiplied (exr, float tiff) or display-referred with
/// straight alpha (the integer formats).
fn beauty_layer(cx: &Context, b: &Beauty, w: u32, h: u32, linear: bool, alpha: bool) -> (Layer, Alpha) {
    let transparent = cx.snapshot.environment.background == BackgroundMode::Transparent;
    let n = w as usize * h as usize;
    let channels: &[&str] = if alpha { &["R", "G", "B", "A"] } else { &["R", "G", "B"] };
    let mut data = Vec::with_capacity(n * channels.len());
    if linear {
        for i in 0..n {
            let c = b.radiance[i];
            data.extend_from_slice(&[c.r, c.g, c.b]);
            if alpha {
                data.push(if transparent { b.alpha[i].clamp(0.0, 1.0) } else { 1.0 });
            }
        }
        return (Layer::new("beauty", channels, data), Alpha::Premultiplied);
    }
    let (img, shown) = develop_precise(&b.radiance, &b.alpha, w, h, &cx.snapshot.image, transparent);
    let precise = sixteen(&cx.output.options) && !matches!(cx.snapshot.image.tone_map, ToneMap::Ocio(_));
    for i in 0..n {
        let rgb = if let Some(v) = shown.as_ref().filter(|_| precise) {
            v[i]
        } else if precise {
            let l = &img.linear[i * 4..i * 4 + 3];
            display([l[0], l[1], l[2]], cx.snapshot.image.tone_map)
        } else {
            let p = &img.rgba8[i * 4..i * 4 + 3];
            [p[0] as f32 / 255.0, p[1] as f32 / 255.0, p[2] as f32 / 255.0]
        };
        data.extend_from_slice(&rgb);
        if alpha {
            data.push(if precise { img.linear[i * 4 + 3] } else { img.rgba8[i * 4 + 3] as f32 / 255.0 });
        }
    }
    (Layer::new("beauty", channels, data), Alpha::Straight)
}

/// A pass as layers: raw values for the scene-linear formats (Cryptomatte split into its rank layers), the preview
/// mapping of `develop_pass` (RGB, display-referred) for the integer formats.
fn pass_layers(cx: &Context, buf: &PassBuffer, linear: bool, meta: &mut Vec<(String, String)>) -> Vec<Layer> {
    let k = buf.kind;
    if !linear {
        let img = develop_pass(buf, &cx.snapshot.image);
        let data = img.rgba8.as_chunks::<4>().0.iter().flat_map(|p| [p[0] as f32 / 255.0, p[1] as f32 / 255.0, p[2] as f32 / 255.0]).collect();
        return vec![Layer::new(k.name(), &["R", "G", "B"], data)];
    }
    if let Some(c) = &buf.crypto {
        meta.push((format!("cryptomatte/{}/name", c.key), c.layer.clone()));
        meta.push((format!("cryptomatte/{}/hash", c.key), c.hash.clone()));
        meta.push((format!("cryptomatte/{}/conversion", c.key), c.conversion.clone()));
        meta.push((format!("cryptomatte/{}/manifest", c.key), c.manifest.clone()));
        return Layer::split_groups(&c.layer, buf.channels, &buf.data, true);
    }
    let layer = Layer::new(k.name(), buf.channels, buf.data.clone());
    vec![if full_float(k) { layer.full_float() } else { layer }]
}

/// The files of a job, before naming: one layered file (exr, psd) or one file per layer.
pub(crate) fn plan(cx: &Context, beauty: &Beauty, passes: &[PassBuffer], w: u32, h: u32) -> Result<Vec<Planned>, String> {
    let o = &cx.output.options;
    let linear = scene_linear(o);
    let transparent = cx.snapshot.environment.background == BackgroundMode::Transparent;
    let alpha = cx.output.alpha.unwrap_or(transparent) && !matches!(o, WriteOptions::Jpeg(_));
    let (layer, how) = beauty_layer(cx, beauty, w, h, linear, alpha);
    let mut meta = Vec::new();
    let mut layers = Vec::new();
    for buf in passes {
        if (buf.width, buf.height) != (w, h) {
            return Err(format!("the {} pass is {}x{}, the picture {w}x{h}", buf.kind.name(), buf.width, buf.height));
        }
        layers.extend(pass_layers(cx, buf, linear, &mut meta));
    }
    let mut md = metadata(cx, linear);
    md.entries.extend(meta);
    let image = LayeredImage { width: w, height: h, beauty: layer, passes: layers, alpha: how, metadata: md };
    if o.holds_passes() && !matches!(o, WriteOptions::Tiff(_)) {
        image.check().map_err(|e| e.to_string())?;
        return Ok(vec![Planned { pass: "beauty".into(), image }]);
    }
    let names: Vec<String> = image.layers().map(|l| l.name.clone()).collect();
    let mut out = Vec::with_capacity(names.len());
    for (i, name) in names.into_iter().enumerate() {
        let mut one = image.layer_image(i).ok_or("a layer went missing")?;
        if i > 0 {
            one.alpha = match o {
                WriteOptions::Tiff(t) => t.alpha,
                _ => Alpha::Straight,
            };
        }
        one.check().map_err(|e| e.to_string())?;
        out.push(Planned { pass: name, image: one });
    }
    Ok(out)
}

fn part_path(p: &Path) -> PathBuf {
    let mut s = p.as_os_str().to_owned();
    s.push(".part");
    PathBuf::from(s)
}

/// Final paths for the planned files: the template per file (with `_<pass>` added when a per-pass format's template
/// has no `{pass}`), then `_2`, `_3`, ... while a name is taken on disk (unless overwriting) or within the job.
pub(crate) fn name_files(cx: &Context, planned: &[Planned]) -> Vec<PathBuf> {
    let o = cx.output;
    let ext = o.options.format().extension();
    let has_pass = o.name.contains("{pass}");
    let mut taken: Vec<PathBuf> = Vec::new();
    let mut out = Vec::with_capacity(planned.len());
    for p in planned {
        let mut tokens = cx.tokens.clone();
        tokens.insert("pass", naming::safe(&p.pass));
        let mut stem = naming::expand(&o.name, &tokens);
        if !has_pass && p.pass != "beauty" {
            stem = format!("{stem}_{}", naming::safe(&p.pass));
        }
        let mut path = o.folder.join(format!("{stem}.{ext}"));
        let mut k = 2;
        while taken.contains(&path) || (!o.overwrite && (path.exists() || part_path(&path).exists())) {
            path = o.folder.join(format!("{stem}_{k}.{ext}"));
            k += 1;
        }
        taken.push(path.clone());
        out.push(path);
    }
    out
}

/// Why a write stopped.
pub(crate) enum Stopped {
    Cancelled,
    Failed(String),
}

/// Encodes every planned file and writes it as `<path>.part`, then renames them all; on cancel or error the part
/// files are removed and nothing is left under a final name. `progress(done, total)` follows each file.
pub(crate) fn write_all(planned: &[Planned], paths: &[PathBuf], options: &WriteOptions, cancel: &AtomicBool, progress: &mut dyn FnMut(usize, usize)) -> Result<Vec<u64>, Stopped> {
    let folder = paths.first().and_then(|p| p.parent()).ok_or_else(|| Stopped::Failed("no file to write".into()))?;
    std::fs::create_dir_all(folder).map_err(|e| Stopped::Failed(format!("cannot make the folder {}: {e}", folder.display())))?;
    let mut parts: Vec<PathBuf> = Vec::with_capacity(paths.len());
    let mut sizes = Vec::with_capacity(paths.len());
    let clean = |parts: &[PathBuf]| {
        for p in parts {
            let _ = std::fs::remove_file(p);
        }
    };
    for (i, (p, path)) in planned.iter().zip(paths).enumerate() {
        if cancel.load(Ordering::SeqCst) {
            clean(&parts);
            return Err(Stopped::Cancelled);
        }
        let bytes = match encode(&p.image, options) {
            Ok(b) => b,
            Err(e) => {
                clean(&parts);
                return Err(Stopped::Failed(format!("{}: {e}", path.display())));
            }
        };
        let part = part_path(path);
        parts.push(part.clone());
        if let Err(e) = std::fs::write(&part, &bytes) {
            clean(&parts);
            return Err(Stopped::Failed(format!("cannot write {}: {e}", part.display())));
        }
        sizes.push(bytes.len() as u64);
        progress(i + 1, planned.len());
    }
    if cancel.load(Ordering::SeqCst) {
        clean(&parts);
        return Err(Stopped::Cancelled);
    }
    for (i, (part, path)) in parts.iter().zip(paths).enumerate() {
        if let Err(e) = std::fs::rename(part, path) {
            clean(&parts[i..]);
            return Err(Stopped::Failed(format!("cannot rename {} to {}: {e}", part.display(), path.display())));
        }
    }
    Ok(sizes)
}
