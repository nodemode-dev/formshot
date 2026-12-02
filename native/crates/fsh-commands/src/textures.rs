use crate::engine::State;
use crate::render::Held;
use fsh_core::Rgb;
use fsh_format::Project;
use fsh_io::{decode_image, ImagePixels};
pub use fsh_render_cpu::EnvImage;
use fsh_scene::fsh_materials::{ColourSpace, TextureImage, TextureSet};
use fsh_scene::{RenderSnapshot, RenderTexture};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;

/// Decodes an image file (PNG, JPEG, Radiance HDR or OpenEXR) into a texture for `colour_space`, with its mip
/// pyramid when `mipmaps`. 8-bit files keep 8-bit texels; 16-bit files become linear floats (sRGB decoded when the
/// colour space is sRGB); float files stay as they are.
pub fn texture_image(name: &str, bytes: &[u8], colour_space: ColourSpace, mipmaps: bool) -> Result<TextureImage, String> {
    let d = decode_image(name, bytes).map_err(|e| e.to_string())?;
    let img = match d.pixels {
        ImagePixels::Rgba8(v) => TextureImage::from_rgba8(d.width, d.height, v, colour_space, mipmaps),
        ImagePixels::Rgba16(v) => TextureImage::from_rgba16(d.width, d.height, &v, colour_space, mipmaps),
        ImagePixels::RgbaF32(v) => TextureImage::from_rgba_f32(d.width, d.height, v, colour_space, mipmaps),
    };
    img.ok_or_else(|| format!("{name} decoded to an image of the wrong size"))
}

/// Decodes an environment image (Radiance HDR or OpenEXR, scene-linear sRGB, top row first) into ACEScg pixels.
pub fn environment_image(name: &str, bytes: &[u8]) -> Result<EnvImage, String> {
    match fsh_io::detect_picture(name, bytes) {
        Some(fsh_io::PictureFormat::Hdr) => {
            let p = fsh_io::read_hdr(bytes).map_err(|e| e.to_string())?;
            let pixels = (0..p.height)
                .flat_map(|y| (0..p.width).map(move |x| (x, y)))
                .map(|(x, y)| Rgb::from_linear_srgb(p.rgb(x, y)))
                .collect();
            EnvImage::new(p.width, p.height, pixels).map_err(|e| e.to_string())
        }
        Some(fsh_io::PictureFormat::Exr) => {
            let d = decode_image(name, bytes).map_err(|e| e.to_string())?;
            let ImagePixels::RgbaF32(v) = d.pixels else {
                return Err(format!("environment image {name} does not hold float pixels"));
            };
            let pixels = v.as_chunks::<4>().0.iter().map(|p| Rgb::from_linear_srgb([p[0], p[1], p[2]])).collect();
            EnvImage::new(d.width, d.height, pixels).map_err(|e| e.to_string())
        }
        _ => Err(format!("environment image {name} is not a Radiance .hdr or OpenEXR file")),
    }
}

/// Where a texture path points: an `fshot:` member of the project or a file (relative paths against `base`).
pub fn texture_location(path: &str, base: Option<&Path>) -> PathBuf {
    let p = Path::new(path);
    match base {
        Some(b) if p.is_relative() => b.join(p),
        _ => p.to_path_buf(),
    }
}

#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord)]
struct Key {
    path: String,
    colour_space: ColourSpace,
    length: u64,
    modified: u128,
}

/// What one load found.
#[derive(Clone, Debug, Default)]
pub struct LoadedTextures {
    /// Images in `RenderSnapshot::textures` order.
    pub set: TextureSet,
    /// One readable line per image that could not be read or decoded (its fallback is used).
    pub warnings: Vec<String>,
    /// Images decoded by this load (the others came from the cache).
    pub decoded: usize,
}

/// Decoded images by (path, colour space, file length, modified time); embedded members use their length and time 0
/// (their names carry a content hash).
#[derive(Default)]
pub struct TextureCache {
    images: BTreeMap<Key, Arc<TextureImage>>,
}

impl TextureCache {
    /// Loads every texture of a snapshot list: `fshot:` paths from `project`'s embedded members, other paths from disk
    /// (relative ones against `base`, normally the document's folder). Missing or undecodable images are `None` with
    /// a warning; the cache keeps only the images of this list afterwards.
    pub fn load(&mut self, list: &[RenderTexture], project: &Project, base: Option<&Path>) -> LoadedTextures {
        let (out, used) = self.gather(list, project, base);
        self.images.retain(|k, _| used.contains(k));
        out
    }

    /// `load` without dropping other cached images (for a list other than the renderer's, such as a preview's).
    pub fn lookup(&mut self, list: &[RenderTexture], project: &Project, base: Option<&Path>) -> LoadedTextures {
        self.gather(list, project, base).0
    }

    fn gather(&mut self, list: &[RenderTexture], project: &Project, base: Option<&Path>) -> (LoadedTextures, Vec<Key>) {
        let mut out = LoadedTextures { set: TextureSet { images: Vec::with_capacity(list.len()) }, ..Default::default() };
        let mut used = Vec::with_capacity(list.len());
        for t in list {
            match self.one(t, project, base, &mut out.decoded) {
                Ok((key, img)) => {
                    used.push(key);
                    out.set.images.push(Some(img));
                }
                Err(e) => {
                    out.warnings.push(format!("texture {}: {e}; its fallback value is used", t.path));
                    out.set.images.push(None);
                }
            }
        }
        (out, used)
    }

    fn one(&mut self, t: &RenderTexture, project: &Project, base: Option<&Path>, decoded: &mut usize) -> Result<(Key, Arc<TextureImage>), String> {
        let embedded = t.path.starts_with(fsh_format::EMBED_SCHEME);
        let (key, file) = if embedded {
            let bytes = project.texture_bytes(&t.path).ok_or("the project has no such embedded member")?;
            (Key { path: t.path.clone(), colour_space: t.colour_space, length: bytes.len() as u64, modified: 0 }, None)
        } else {
            let at = texture_location(&t.path, base);
            let (length, modified) = file_stamp(&at).map_err(|e| format!("cannot read {}: {e}", at.display()))?;
            (Key { path: at.to_string_lossy().into_owned(), colour_space: t.colour_space, length, modified }, Some(at))
        };
        if let Some(img) = self.images.get_mut(&key) {
            if t.mipmaps && img.levels.len() == 1 && (img.levels[0].width > 1 || img.levels[0].height > 1) {
                Arc::make_mut(img).build_mips();
            }
            return Ok((key, Arc::clone(img)));
        }
        let img = match &file {
            Some(at) => {
                let bytes = std::fs::read(at).map_err(|e| format!("cannot read {}: {e}", at.display()))?;
                texture_image(&t.path, &bytes, t.colour_space, t.mipmaps)?
            }
            None => texture_image(&t.path, project.texture_bytes(&t.path).unwrap_or_default(), t.colour_space, t.mipmaps)?,
        };
        *decoded += 1;
        let img = Arc::new(img);
        self.images.insert(key.clone(), Arc::clone(&img));
        Ok((key, img))
    }
}

/// Length and modified time (nanoseconds since the epoch, 0 when unknown) of a file.
fn file_stamp(at: &Path) -> std::io::Result<(u64, u128)> {
    let meta = std::fs::metadata(at)?;
    let modified = meta.modified().ok().and_then(|m| m.duration_since(std::time::UNIX_EPOCH).ok()).map_or(0, |d| d.as_nanos());
    Ok((meta.len(), modified))
}

/// File stamps of a texture list (`None` for embedded members and unreadable files).
fn stamps(list: &[RenderTexture], base: Option<&Path>) -> Vec<Option<(u64, u128)>> {
    list.iter()
        .map(|t| (!t.path.starts_with(fsh_format::EMBED_SCHEME)).then(|| file_stamp(&texture_location(&t.path, base)).ok()).flatten())
        .collect()
}

type Given = (Vec<RenderTexture>, Option<PathBuf>, Vec<Option<(u64, u128)>>);

/// The engine session's texture state: the cache, the list last handed to the renderer (with its folder and the
/// files' stamps) and the last warnings.
#[derive(Default)]
pub(crate) struct Textures {
    cache: TextureCache,
    given: Option<Given>,
    warnings: Vec<String>,
    loaded: usize,
}

impl Textures {
    /// Loads the list for a new renderer or a still and remembers it as given.
    pub(crate) fn load(&mut self, list: &[RenderTexture], project: &Project, base: Option<&Path>, warnings: &mut Vec<String>) -> TextureSet {
        let now = stamps(list, base);
        let l = self.cache.load(list, project, base);
        self.loaded = l.set.images.iter().filter(|i| i.is_some()).count();
        if l.decoded > 0 || !self.same(list, base, &now) {
            warnings.extend(l.warnings.iter().cloned());
        }
        self.warnings = l.warnings;
        self.given = Some((list.to_vec(), base.map(Path::to_path_buf), now));
        l.set
    }

    fn same(&self, list: &[RenderTexture], base: Option<&Path>, now: &[Option<(u64, u128)>]) -> bool {
        self.given.as_ref().is_some_and(|(l, b, s)| l.as_slice() == list && b.as_deref() == base && s.as_slice() == now)
    }

    /// The set to hand to the running renderer when the list, the folder relative paths start from, or a file's
    /// length or modified time differs from what it has; `None` when unchanged.
    pub(crate) fn changed(&mut self, list: &[RenderTexture], project: &Project, base: Option<&Path>, warnings: &mut Vec<String>) -> Option<TextureSet> {
        if self.same(list, base, &stamps(list, base)) {
            return None;
        }
        Some(self.load(list, project, base, warnings))
    }

    /// `render.status` entry: `{count, loaded, missing, warnings}`.
    pub(crate) fn status(&self) -> Value {
        let count = self.given.as_ref().map_or(0, |(l, _, _)| l.len());
        json!({"count": count, "loaded": self.loaded, "missing": count.saturating_sub(self.loaded), "warnings": self.warnings})
    }
}

fn base(st: &State) -> Option<PathBuf> {
    st.path.as_deref().and_then(Path::parent).map(Path::to_path_buf)
}

/// The image path a scene command brings in: `path` of `material.set_slot`, `material.label_add` and
/// `material.label_set`, `texture.path` of `texture.add`, `values.source.path` of an `environment.set` to an HDRI.
fn command_path<'a>(name: &str, args: &'a mut Value) -> Option<&'a mut Value> {
    match name {
        "material.set_slot" | "material.label_add" | "material.label_set" => args.get_mut("path"),
        "texture.add" => args.get_mut("texture").and_then(|t| t.get_mut("path")),
        "environment.set" => args
            .get_mut("values")
            .and_then(|v| v.get_mut("source"))
            .filter(|s| s.get("kind").and_then(Value::as_str) == Some("hdri"))
            .and_then(|s| s.get_mut("path")),
        _ => None,
    }
}

/// Keeps the image a scene command names by file path inside the project (`fshot:textures/<sha256-32>.<ext>`) and
/// rewrites the argument to that member before the command runs, so the document, its journal and the saved `.fshot`
/// never depend on the file staying where it was. Relative paths start at the document's folder. Missing files,
/// files above 256 MiB and formats the engine does not decode keep their path (the render reports them). True when a
/// member new to the project was kept.
pub(crate) fn embed_command_path(st: &mut State, name: &str, args: &mut Value) -> bool {
    let b = base(st);
    let Some(slot) = command_path(name, args) else { return false };
    let Some(path) = slot.as_str().filter(|p| !p.is_empty() && !p.starts_with(fsh_format::EMBED_SCHEME)) else { return false };
    let at = texture_location(path, b.as_deref());
    let fits = std::fs::metadata(&at).is_ok_and(|m| m.is_file() && m.len() <= fsh_format::MAX_EMBED_TEXTURE_BYTES as u64);
    let Some(bytes) = fits.then(|| std::fs::read(&at).ok()).flatten() else { return false };
    let ext = match fsh_io::detect_image("", &bytes) {
        Some(fsh_io::ImageFormat::Png) => "png",
        Some(fsh_io::ImageFormat::Jpeg) => "jpg",
        Some(fsh_io::ImageFormat::Hdr) => "hdr",
        Some(fsh_io::ImageFormat::Exr) => "exr",
        None => return false,
    };
    let Some(member) = fsh_format::texture_member(&bytes, ext) else { return false };
    *slot = Value::String(format!("{}{member}", fsh_format::EMBED_SCHEME));
    match st.kept.textures.entry(member) {
        std::collections::btree_map::Entry::Vacant(v) => {
            v.insert(bytes);
            true
        }
        std::collections::btree_map::Entry::Occupied(_) => false,
    }
}

/// The images of a texture list other than the renderer's (a material preview's) from the session's cache, which keeps
/// the renderer's images.
pub(crate) fn lookup(st: &mut State, list: &[RenderTexture]) -> TextureSet {
    let b = base(st);
    st.textures.cache.lookup(list, &st.kept, b.as_deref()).set
}

/// The set for a new renderer or a still of `snap` (remembered as what the renderer has); `None` without textures.
pub(crate) fn for_snapshot(st: &mut State, snap: &RenderSnapshot, warnings: &mut Vec<String>) -> Option<TextureSet> {
    let b = base(st);
    let set = st.textures.load(&snap.textures, &st.kept, b.as_deref(), warnings);
    (!set.images.is_empty()).then_some(set)
}

/// Hands the held renderer a new set when `snap`'s texture list differs from the one it has; true when it did (the
/// renderer then restarted the whole film).
pub(crate) fn sync(st: &mut State, held: &mut Held, snap: &RenderSnapshot, warnings: &mut Vec<String>) -> bool {
    let b = base(st);
    let Some(set) = st.textures.changed(&snap.textures, &st.kept, b.as_deref(), warnings) else { return false };
    match held.renderer() {
        Some(r) => {
            r.set_textures((!set.images.is_empty()).then_some(set));
            true
        }
        None => false,
    }
}
