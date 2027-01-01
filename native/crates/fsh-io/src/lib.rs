//! FormShot import and export: model readers to a neutral raw scene, the shared clean-up pass, conversion to one
//! `scene.import` command, a GLB writer, and PNG, Radiance HDR and OpenEXR pictures.

#[cfg(not(target_arch = "wasm32"))]
mod alembic;
mod clean;
mod convert;
pub mod deflate;
mod error;
pub mod export;
#[cfg(not(target_arch = "wasm32"))]
mod fbx;
mod exr;
pub mod family;
mod glb_write;
mod gltf;
mod gltf_pose;
mod hdr;
pub mod ies;
pub mod ifc;
mod jpeg;
pub mod mapset;
pub mod mtlx;
mod obj;
mod paths;
mod picture;
mod ply;
mod png;
mod raw;
pub mod rhino;
mod stl;
mod tangents;
mod threemf;
mod triangulate;
pub mod usd;
mod watch;
pub mod write;
mod zip;

pub use clean::{clean, guess_unit, world_bounds, CleanOptions, CleanReport, UnitGuess};
pub use convert::{
    surface_params, to_import_command, ImportOptions, ALPHA_CUTOFF_KEY, EMISSIVE_NITS_PER_UNIT, VARIANTS_KEY,
    VERTEX_COLOURS_KEY, VERTEX_COLOURS_MULTIPLY,
};
pub use error::{IoError, Result};
pub use exr::write_exr;
pub use glb_write::write_glb;
pub use gltf::{gltf_texture_transform, read_gltf, read_gltf_at};
pub use gltf_pose::Moment;
pub use hdr::{read_hdr, write_hdr};
pub use jpeg::{is_jpeg, read_jpeg, JPEG_MAX_SIDE};
pub use obj::{read_obj, roughness_from_phong};
pub use paths::Siblings;
pub use picture::{decode_image, detect_image, half_to_f32, DecodedImage, FloatPicture, ImageFormat, ImagePixels, Picture, Samples};
pub use ply::read_ply;
pub use png::{read_png, write_png, write_png_rgb16, write_png_rgba8};
pub use raw::{
    RawImage, RawLight, RawLightKind, RawMaterial, RawMaterialExtra, RawMesh, RawNative, RawNode, RawNodeExtra, RawScene,
    RawSlot, RawTexture, UpAxis, EMBEDDED_PREFIX,
};
#[cfg(not(target_arch = "wasm32"))]
pub use fbx::read_fbx;
pub use stl::read_stl;
pub use threemf::read_3mf;
pub use watch::{Stage, Watch};

use std::path::Path;

/// Model file formats this crate reads.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ModelFormat {
    /// glTF 2.0 JSON.
    Gltf,
    /// Binary glTF.
    Glb,
    /// Wavefront OBJ (with MTL).
    Obj,
    /// STL, binary or ASCII.
    Stl,
    /// PLY, ASCII or binary.
    Ply,
    /// 3D Manufacturing Format package.
    ThreeMf,
    /// Autodesk FBX, binary or ASCII (not in the wasm32 build).
    Fbx,
    /// STEP (ISO 10303-21); read by the CAD worker through fsh-cad, not by this crate.
    Step,
    /// IGES; read by the CAD worker through fsh-cad, not by this crate.
    Iges,
    /// Pixar USD: usda text, usdc crate or a USDZ package.
    Usd,
    /// Rhino 3DM.
    Rhino,
    /// IFC building model (ISO 10303-21 text).
    Ifc,
    /// Alembic (Ogawa): curves as strands, polygon meshes are not read (not in the wasm32 build).
    Alembic,
}

/// Short name used by the import commands.
pub type Format = ModelFormat;

impl ModelFormat {
    /// Every format.
    pub const ALL: [ModelFormat; 13] = [
        ModelFormat::Gltf,
        ModelFormat::Glb,
        ModelFormat::Obj,
        ModelFormat::Stl,
        ModelFormat::Ply,
        ModelFormat::ThreeMf,
        ModelFormat::Fbx,
        ModelFormat::Step,
        ModelFormat::Iges,
        ModelFormat::Usd,
        ModelFormat::Rhino,
        ModelFormat::Ifc,
        ModelFormat::Alembic,
    ];

    /// Lower-case extension.
    pub fn extension(self) -> &'static str {
        match self {
            ModelFormat::Gltf => "gltf",
            ModelFormat::Glb => "glb",
            ModelFormat::Obj => "obj",
            ModelFormat::Stl => "stl",
            ModelFormat::Ply => "ply",
            ModelFormat::ThreeMf => "3mf",
            ModelFormat::Fbx => "fbx",
            ModelFormat::Step => "step",
            ModelFormat::Iges => "iges",
            ModelFormat::Usd => "usd",
            ModelFormat::Rhino => "3dm",
            ModelFormat::Ifc => "ifc",
            ModelFormat::Alembic => "abc",
        }
    }

    /// Format named by a file extension.
    pub fn from_extension(ext: &str) -> Option<ModelFormat> {
        Some(match ext.trim_start_matches('.').to_ascii_lowercase().as_str() {
            "gltf" => ModelFormat::Gltf,
            "glb" => ModelFormat::Glb,
            "obj" => ModelFormat::Obj,
            "stl" => ModelFormat::Stl,
            "ply" => ModelFormat::Ply,
            "3mf" => ModelFormat::ThreeMf,
            "fbx" => ModelFormat::Fbx,
            "step" | "stp" => ModelFormat::Step,
            "iges" | "igs" => ModelFormat::Iges,
            "usd" | "usda" | "usdc" | "usdz" => ModelFormat::Usd,
            "3dm" => ModelFormat::Rhino,
            "ifc" => ModelFormat::Ifc,
            "abc" => ModelFormat::Alembic,
            _ => return None,
        })
    }

    /// True for formats this crate reads itself; false for the B-rep formats the CAD worker reads.
    pub fn read_here(self) -> bool {
        !matches!(self, ModelFormat::Step | ModelFormat::Iges)
    }
}

fn looks_like_fbx(bytes: &[u8]) -> bool {
    bytes.starts_with(b"Kaydara FBX Binary") || bytes[..bytes.len().min(4096)].windows(18).any(|w| w == b"FBXHeaderExtension")
}

fn looks_like_step(bytes: &[u8]) -> bool {
    let trimmed = bytes.iter().position(|b| !b.is_ascii_whitespace()).map(|i| &bytes[i..]).unwrap_or(&[]);
    trimmed.starts_with(b"ISO-10303-21;")
}

fn looks_like_iges(bytes: &[u8]) -> bool {
    bytes.len() >= 80 && bytes[72] == b'S' && bytes[73..80].iter().all(|b| b.is_ascii_digit() || *b == b' ')
}

fn looks_like_obj(bytes: &[u8]) -> bool {
    let head = String::from_utf8_lossy(&bytes[..bytes.len().min(4096)]);
    head.lines().any(|l| {
        let l = l.trim_start();
        l.starts_with("v ") || l.starts_with("vn ") || l.starts_with("vt ") || l.starts_with("f ") || l.starts_with("mtllib ")
    })
}

/// Detects a model format from content first, then from the extension of `name`.
pub fn detect_model(name: &str, bytes: &[u8]) -> Option<ModelFormat> {
    if gltf::is_glb(bytes) {
        return Some(ModelFormat::Glb);
    }
    if ply::is_ply(bytes) {
        return Some(ModelFormat::Ply);
    }
    if threemf::is_3mf(bytes) {
        return Some(ModelFormat::ThreeMf);
    }
    if usd::is_usd(bytes) {
        return Some(ModelFormat::Usd);
    }
    if rhino::is_3dm(bytes) {
        return Some(ModelFormat::Rhino);
    }
    if bytes.starts_with(b"Ogawa") {
        return Some(ModelFormat::Alembic);
    }
    if looks_like_fbx(bytes) {
        return Some(ModelFormat::Fbx);
    }
    if stl::is_binary_stl(bytes) || stl::is_ascii_stl(bytes) {
        return Some(ModelFormat::Stl);
    }
    if ifc::is_ifc(bytes) {
        return Some(ModelFormat::Ifc);
    }
    if looks_like_step(bytes) {
        return Some(ModelFormat::Step);
    }
    if looks_like_iges(bytes) {
        return Some(ModelFormat::Iges);
    }
    let ext = Path::new(name).extension().and_then(|e| e.to_str()).and_then(ModelFormat::from_extension);
    let trimmed = bytes.iter().position(|b| !b.is_ascii_whitespace()).map(|i| &bytes[i..]).unwrap_or(&[]);
    if trimmed.starts_with(b"{") && (ext == Some(ModelFormat::Gltf) || bytes.windows(7).take(1 << 16).any(|w| w == b"\"asset\"")) {
        return Some(ModelFormat::Gltf);
    }
    if let Some(e) = ext {
        return Some(e);
    }
    if looks_like_obj(bytes) {
        return Some(ModelFormat::Obj);
    }
    None
}

/// Reads model bytes of a known format; `siblings` resolves buffers, MTL libraries and textures.
pub fn read_model_bytes(format: ModelFormat, bytes: &[u8], name: &str, siblings: &Siblings, watch: &Watch) -> Result<RawScene> {
    match format {
        ModelFormat::Gltf | ModelFormat::Glb => read_gltf(bytes, name, siblings, watch),
        ModelFormat::Obj => read_obj(bytes, name, siblings, watch),
        ModelFormat::Stl => read_stl(bytes, name, watch),
        ModelFormat::Ply => read_ply(bytes, name, watch),
        ModelFormat::ThreeMf => read_3mf(bytes, name, watch),
        #[cfg(not(target_arch = "wasm32"))]
        ModelFormat::Fbx => read_fbx(bytes, name, siblings, watch),
        #[cfg(target_arch = "wasm32")]
        ModelFormat::Fbx => Err(IoError::Unsupported("FBX files are read by the desktop engine, not in the browser".into())),
        ModelFormat::Usd => usd::read_usd(bytes, name, siblings, watch),
        ModelFormat::Rhino => rhino::read_3dm(bytes, name, watch),
        ModelFormat::Ifc => ifc::read_ifc(bytes, name, watch),
        #[cfg(not(target_arch = "wasm32"))]
        ModelFormat::Alembic => alembic::read_alembic(bytes, name, watch),
        #[cfg(target_arch = "wasm32")]
        ModelFormat::Alembic => Err(IoError::Unsupported("Alembic files are read by the desktop engine, not in the browser".into())),
        ModelFormat::Step | ModelFormat::Iges => Err(IoError::Unsupported(format!(
            "{} files are read by the CAD worker (fsh-cad), not by the mesh readers",
            format.extension().to_ascii_uppercase()
        ))),
    }
}

/// Reads a model file, detecting its format; sibling files are read only from the model's own folder.
pub fn read_model(path: &Path, watch: &Watch) -> Result<RawScene> {
    read_model_at(path, None, watch)
}

/// Same as [`read_model`], with a glTF or GLB posed as one of its clips has it at one moment.
pub fn read_model_at(path: &Path, moment: Option<&Moment>, watch: &Watch) -> Result<RawScene> {
    let bytes = std::fs::read(path)?;
    let name = path.file_name().and_then(|n| n.to_str()).unwrap_or("");
    let format = detect_model(name, &bytes).ok_or_else(|| IoError::UnknownFormat(name.to_string()))?;
    if moment.is_some() {
        return match format {
            ModelFormat::Gltf | ModelFormat::Glb => read_gltf_at(&bytes, &paths::stem(path), &Siblings::of(path), moment, watch),
            _ => Err(IoError::Unsupported("clip, which is read from glTF and GLB files only".into())),
        };
    }
    read_model_bytes(format, &bytes, &paths::stem(path), &Siblings::of(path), watch)
}

/// Same as [`detect_model`].
pub fn detect(name: &str, bytes: &[u8]) -> Option<ModelFormat> {
    detect_model(name, bytes)
}

/// Same as [`read_model`]: reads any model file this crate reads; STEP and IGES answer that the CAD worker reads them.
pub fn read_any(path: &Path, watch: &Watch) -> Result<RawScene> {
    read_model(path, watch)
}

/// What a model file holds, read without cleaning or touching any document (for `import.probe`).
#[derive(Clone, Debug, PartialEq)]
pub struct Probe {
    /// Detected format.
    pub format: ModelFormat,
    /// Unit the file declares, if any.
    pub units_declared: Option<fsh_core::LengthUnit>,
    /// The size-based guess (always filled, so the window can offer it even when the file declares a unit).
    pub units_guess: UnitGuess,
    /// True when no unit is declared, so an import would use the guess.
    pub unit_guessed: bool,
    /// Up axis the file declares, if any.
    pub up_axis: Option<UpAxis>,
    /// World bounds in file units and file axes.
    pub bounds: fsh_core::Aabb,
    /// Triangles drawn by the nodes (instanced meshes counted once per use).
    pub triangles: usize,
    /// Meshes in the file.
    pub meshes: usize,
    /// Nodes in the file.
    pub nodes: usize,
    /// Materials in the file.
    pub materials: usize,
    /// Reader warnings.
    pub warnings: Vec<String>,
}

/// Reads a model file and summarises it; STEP and IGES answer that the CAD worker reads them.
pub fn probe(path: &Path, watch: &Watch) -> Result<Probe> {
    let bytes = std::fs::read(path)?;
    let name = path.file_name().and_then(|n| n.to_str()).unwrap_or("");
    let format = detect_model(name, &bytes).ok_or_else(|| IoError::UnknownFormat(name.to_string()))?;
    let mut raw = read_model_bytes(format, &bytes, &paths::stem(path), &Siblings::of(path), watch)?;
    raw.add_nodes_for_loose_meshes();
    let bounds = world_bounds(&raw);
    let triangles = raw.nodes.iter().flat_map(|n| n.meshes.iter()).filter_map(|&m| raw.meshes.get(m)).map(RawMesh::triangle_count).sum();
    let units_declared = raw.unit.filter(|u| *u != fsh_core::LengthUnit::Unspecified);
    Ok(Probe {
        format,
        units_declared,
        units_guess: guess_unit(bounds.diagonal().length()),
        unit_guessed: units_declared.is_none(),
        up_axis: raw.up_axis,
        bounds,
        triangles,
        meshes: raw.meshes.len(),
        nodes: raw.nodes.len(),
        materials: raw.materials.len(),
        warnings: raw.warnings,
    })
}

/// Reads, cleans and converts a model file into one `scene.import` command plus the clean-up report.
pub fn import_file(
    path: &Path,
    doc: &fsh_scene::Document,
    clean_opts: &CleanOptions,
    import_opts: &ImportOptions,
    watch: &Watch,
) -> Result<(fsh_scene::Command, CleanReport)> {
    let mut raw = read_model(path, watch)?;
    let report = clean(&mut raw, clean_opts, watch)?;
    let cmd = to_import_command(&raw, doc, import_opts, watch)?;
    watch.set(Stage::Done, 1.0);
    Ok((cmd, report))
}

/// Picture file formats this crate reads or writes.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PictureFormat {
    /// PNG (read and write).
    Png,
    /// Radiance RGBE (read and write).
    Hdr,
    /// OpenEXR (write only).
    Exr,
}

/// Detects a picture format from content, then from the extension of `name`.
pub fn detect_picture(name: &str, bytes: &[u8]) -> Option<PictureFormat> {
    if png::is_png(bytes) {
        return Some(PictureFormat::Png);
    }
    if hdr::is_hdr(bytes) {
        return Some(PictureFormat::Hdr);
    }
    if bytes.starts_with(&[0x76, 0x2f, 0x31, 0x01]) {
        return Some(PictureFormat::Exr);
    }
    match Path::new(name).extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).as_deref() {
        Some("png") => Some(PictureFormat::Png),
        Some("hdr") | Some("rgbe") => Some(PictureFormat::Hdr),
        Some("exr") => Some(PictureFormat::Exr),
        _ => None,
    }
}
