use super::app::{origin_of, FamilyApp, Origin};
use super::gof::{is_gof_folder, read_gof, GofEntry, GofManifest};
use super::maps::{role_name, set_name, template_of, texture_sets, MapRef, MAP_EXTENSIONS};
use super::surface::{is_formsurface_obj, read_surface, SurfaceExport};
use crate::error::{IoError, Result};
use crate::raw::{RawMaterial, RawScene, RawTexture};
use crate::watch::Watch;
use fsh_core::LengthUnit;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

const CAD_ROOT: &str = "FormCAD Z-up to Y-up";

/// What a hand-off is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum HandoffKind {
    /// One model file.
    Model,
    /// A FormSurface export folder: maps by role, with or without the painted mesh.
    MapFolder,
    /// A GoF folder; one of its entries is read.
    GofFolder,
}

impl HandoffKind {
    /// Short name.
    pub fn as_str(self) -> &'static str {
        match self {
            HandoffKind::Model => "model",
            HandoffKind::MapFolder => "map_folder",
            HandoffKind::GofFolder => "gof_folder",
        }
    }
}

/// What a file or folder another Form app wrote is, found without reading its geometry.
#[derive(Clone, Debug, PartialEq)]
pub struct Inspection {
    /// The path as given, made absolute.
    pub path: PathBuf,
    /// What it is.
    pub kind: HandoffKind,
    /// The app that wrote it, when it can be told.
    pub app: Option<FamilyApp>,
    /// The writer as the file names it.
    pub writer: Option<String>,
    /// A name for what arrives: the sender's title or object name, else the file or folder name.
    pub title: String,
    /// The model file that is read, when there is one.
    pub model: Option<PathBuf>,
    /// The unit the model was designed in, when the file records it apart from its own unit.
    pub design_unit: Option<String>,
    /// The GoF manifest, for GoF folders and files inside one.
    pub gof: Option<GofManifest>,
    /// The GoF entry that is read.
    pub entry: Option<GofEntry>,
    /// The FormSurface export folder.
    pub surface: Option<SurfaceExport>,
    /// Notes for the person.
    pub warnings: Vec<String>,
}

fn is_map(path: &Path) -> bool {
    path.extension().and_then(|e| e.to_str()).is_some_and(|e| MAP_EXTENSIONS.iter().any(|m| e.eq_ignore_ascii_case(m)))
}

fn name_of(path: &Path) -> String {
    path.file_stem().and_then(|s| s.to_str()).filter(|s| !s.is_empty()).unwrap_or("Hand-off").to_string()
}

fn absolute(path: &Path) -> PathBuf {
    path.canonicalize().unwrap_or_else(|_| if path.is_absolute() { path.to_path_buf() } else { std::env::current_dir().map(|d| d.join(path)).unwrap_or(path.to_path_buf()) })
}

fn model_origin(path: &Path) -> Origin {
    use std::io::Read;
    let ext = path.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default();
    let limit: u64 = if matches!(ext.as_str(), "gltf" | "3mf") { 256 << 20 } else { 4 << 20 };
    let mut bytes = Vec::new();
    match std::fs::File::open(path) {
        Ok(f) => {
            let _ = f.take(limit).read_to_end(&mut bytes);
        }
        Err(_) => return Origin::default(),
    }
    origin_of(path, &bytes)
}

fn inspect_gof(folder: &Path, item: Option<&str>) -> Result<Inspection> {
    let gof = read_gof(folder)?;
    let entry = match item {
        Some(i) => Some(gof.find(i).cloned().ok_or_else(|| IoError::MissingSibling(format!("{i} is not an entry of {}", folder.join("gof.json").display())))?),
        None => gof.newest().cloned(),
    };
    let mut warnings = Vec::new();
    let model = match &entry {
        Some(e) if e.format == "package" => {
            warnings.push(format!("{} is a Substance package; FormShot reads the GoF entries that are model files", e.file));
            None
        }
        Some(e) if !e.path_in(folder).is_file() => {
            warnings.push(format!("{} is listed in gof.json but is not in the folder", e.file));
            None
        }
        Some(e) => Some(e.path_in(folder)),
        None => {
            warnings.push("the GoF folder has no entry FormShot can read".into());
            None
        }
    };
    let origin = model.as_deref().map(model_origin).unwrap_or_default();
    let app = origin.app.or(entry.as_ref().and_then(|e| e.app)).or(gof.app);
    let title = entry.as_ref().map(|e| e.name.clone()).unwrap_or_else(|| name_of(folder));
    Ok(Inspection {
        path: folder.to_path_buf(),
        kind: HandoffKind::GofFolder,
        app,
        writer: origin.writer.or_else(|| Some(gof.writer.clone()).filter(|w| !w.is_empty())),
        title,
        model,
        design_unit: None,
        gof: Some(gof),
        entry,
        surface: None,
        warnings,
    })
}

fn inspect_surface(surface: SurfaceExport) -> Inspection {
    let mut warnings = Vec::new();
    if surface.mesh.is_none() {
        warnings.push("no mesh travels with these maps; they arrive as materials only".into());
    }
    Inspection {
        path: surface.folder.clone(),
        kind: HandoffKind::MapFolder,
        app: Some(FamilyApp::FormSurface),
        writer: Some("FormSurface".into()),
        title: surface.stem.clone(),
        model: surface.mesh.clone(),
        design_unit: None,
        gof: None,
        entry: None,
        surface: Some(surface),
        warnings,
    }
}

/// Finds out what `path` is: a GoF folder (with `item` naming an entry by file, id or name; the newest meant for
/// FormShot otherwise), a FormSurface export folder or one of its files, or a model file another Form app wrote.
pub fn inspect(path: &Path, item: Option<&str>) -> Result<Inspection> {
    if !path.exists() {
        return Err(IoError::Io(format!("{} does not exist", path.display())));
    }
    let path = absolute(path);
    if path.is_dir() {
        if is_gof_folder(&path) {
            return inspect_gof(&path, item);
        }
        return read_surface(&path).map(inspect_surface).ok_or_else(|| {
            IoError::Unsupported(format!("{} is neither a GoF folder nor a FormSurface export folder", path.display()))
        });
    }
    let parent = path.parent().map(Path::to_path_buf).unwrap_or_default();
    if is_map(&path) {
        return read_surface(&parent).map(inspect_surface).ok_or_else(|| {
            IoError::Unsupported(format!("{} is a picture outside a FormSurface export folder", path.display()))
        });
    }
    if is_formsurface_obj(&path) {
        if let Some(mut s) = read_surface(&parent) {
            s.mesh = Some(path.clone());
            s.mesh_from = Some("export");
            return Ok(inspect_surface(s));
        }
    }
    let origin = model_origin(&path);
    let file = path.file_name().and_then(|n| n.to_str()).unwrap_or("").to_string();
    let (gof, entry) = match is_gof_folder(&parent).then(|| read_gof(&parent)).and_then(|g| g.ok()) {
        Some(g) => {
            let e = g.objects.iter().rev().find(|e| e.file == file).cloned();
            (Some(g), e)
        }
        None => (None, None),
    };
    let app = origin.app.or(entry.as_ref().and_then(|e| e.app));
    let title = origin.title.clone().or_else(|| entry.as_ref().map(|e| e.name.clone())).unwrap_or_else(|| name_of(&path));
    Ok(Inspection {
        kind: HandoffKind::Model,
        app,
        writer: origin.writer,
        title,
        model: Some(path.clone()),
        design_unit: origin.design_unit,
        gof,
        entry,
        surface: None,
        warnings: Vec::new(),
        path,
    })
}

fn percent_decode(s: &str) -> String {
    let b = s.as_bytes();
    let mut out = Vec::with_capacity(b.len());
    let mut i = 0;
    while i < b.len() {
        let hex = |c: u8| (c as char).to_digit(16);
        if b[i] == b'%' && i + 2 < b.len() {
            if let (Some(h), Some(l)) = (hex(b[i + 1]), hex(b[i + 2])) {
                out.push((h * 16 + l) as u8);
                i += 3;
                continue;
            }
        }
        out.push(b[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).into_owned()
}

fn resolve_texture(uri: &str, folder: &Path) -> String {
    if uri.starts_with('#') || uri.starts_with("data:") {
        return uri.to_string();
    }
    let decoded = percent_decode(uri).replace('\\', "/");
    let p = Path::new(&decoded);
    let full = if p.is_absolute() { p.to_path_buf() } else { folder.join(p) };
    full.canonicalize().unwrap_or(full).to_string_lossy().into_owned()
}

fn attach(material: &mut RawMaterial, textures: &mut Vec<RawTexture>, maps: &[&MapRef]) {
    for m in maps {
        textures.push(RawTexture { uri: m.path.to_string_lossy().into_owned(), role: m.role, uv_set: m.uv_set, colour_space: m.colour_space });
        material.textures.push(textures.len() - 1);
    }
}

fn add_maps(scene: &mut RawScene, maps: &[MapRef], stem: &str) {
    let sets = texture_sets(maps);
    let single = sets.len() == 1 && sets[0].is_empty();
    if scene.materials.is_empty() {
        for s in &sets {
            let name = if s.is_empty() { stem.to_string() } else { s.clone() };
            scene.materials.push(RawMaterial { name, ..RawMaterial::default() });
        }
        if single {
            for mesh in scene.meshes.iter_mut().filter(|m| m.material.is_none()) {
                mesh.material = Some(0);
            }
        }
    }
    let mut used = vec![false; sets.len()];
    for i in 0..scene.materials.len() {
        let wanted = set_name(&scene.materials[i].name);
        let chosen: Vec<&MapRef> = maps.iter().filter(|m| single || m.texture_set == wanted).collect();
        if let Some(k) = sets.iter().position(|s| single || *s == wanted) {
            used[k] = true;
        }
        let mut material = std::mem::take(&mut scene.materials[i]);
        attach(&mut material, &mut scene.textures, &chosen);
        scene.materials[i] = material;
    }
    for (k, s) in sets.iter().enumerate().filter(|(k, _)| !used[*k]) {
        scene.warnings.push(format!("the maps of texture set {s} match no material of the mesh; they arrive as material {s}"));
        let mut material = RawMaterial { name: s.clone(), ..RawMaterial::default() };
        let chosen: Vec<&MapRef> = maps.iter().filter(|m| m.texture_set == sets[k]).collect();
        attach(&mut material, &mut scene.textures, &chosen);
        scene.materials.push(material);
    }
}

impl Inspection {
    /// The maps that travel with the hand-off.
    pub fn maps(&self) -> &[MapRef] {
        self.surface.as_ref().map(|s| s.maps.as_slice()).unwrap_or(&[])
    }

    /// The file that is read: the model, else the folder.
    pub fn source_path(&self) -> &Path {
        self.model.as_deref().unwrap_or(&self.path)
    }

    /// The GoF entry's MaterialX sidecar, when the entry has one in its folder.
    pub fn materialx(&self) -> Option<PathBuf> {
        self.entry.as_ref()?.materialx_in(&self.gof.as_ref()?.folder)
    }

    /// The unit the sender declares for the file apart from the file itself (a GoF entry's units).
    pub fn declared_unit(&self) -> Option<LengthUnit> {
        match self.entry.as_ref()?.units.as_deref()? {
            "m" => Some(LengthUnit::Metre),
            "cm" => Some(LengthUnit::Centimetre),
            "mm" => Some(LengthUnit::Millimetre),
            _ => None,
        }
    }

    /// True when only materials arrive (maps without a mesh).
    pub fn materials_only(&self) -> bool {
        self.model.is_none() && !self.maps().is_empty()
    }

    /// Reads the hand-off into a raw scene: the model through fsh-io's readers with what its app adds (FormCAD's title
    /// on the root, texture paths made absolute), and FormSurface's maps as texture references by role on the
    /// materials they belong to. Maps without a mesh give a scene with materials and no meshes.
    pub fn read(&self, watch: &Watch) -> Result<RawScene> {
        let mut scene = match &self.model {
            Some(model) => crate::read_model(model, watch)?,
            None if !self.maps().is_empty() => RawScene::named(self.title.clone()),
            None => return Err(IoError::Unsupported(format!("{} holds nothing FormShot can read", self.path.display()))),
        };
        let folder = self.model.as_deref().and_then(Path::parent).map(Path::to_path_buf).unwrap_or_else(|| self.path.clone());
        let mut found = Vec::new();
        for t in &mut scene.textures {
            let resolved = resolve_texture(&t.uri, &folder);
            if resolved != t.uri && Path::new(&resolved).is_file() {
                found.push(t.uri.clone());
            }
            t.uri = resolved;
        }
        scene.warnings.retain(|w| !found.iter().any(|uri| w.contains(uri.as_str()) && w.contains("not found")));
        if self.app == Some(FamilyApp::FormSurface) {
            scene.warnings.retain(|w| !(w.starts_with("material ") && w.ends_with("is not defined in any library; a default was used")));
        }
        if self.app == Some(FamilyApp::FormCad) {
            for n in scene.nodes.iter_mut().filter(|n| n.parent.is_none() && n.name == CAD_ROOT) {
                n.name = self.title.clone();
            }
        }
        if let Some(s) = &self.surface {
            add_maps(&mut scene, &s.maps, &s.stem);
        }
        scene.name = self.title.clone();
        Ok(scene)
    }

    /// Metadata FormShot records on the nodes that arrive, besides `source.path` and `source.node`.
    pub fn metadata(&self) -> Vec<(String, String)> {
        let mut out: Vec<(String, String)> = vec![("source.handoff".into(), self.kind.as_str().into())];
        if let Some(app) = self.app {
            out.push(("source.app".into(), app.id().into()));
        }
        if let Some(w) = self.writer.as_ref().filter(|w| !w.is_empty()) {
            out.push(("source.writer".into(), w.clone()));
        }
        out.push(("source.title".into(), self.title.clone()));
        if self.path != self.source_path() {
            out.push(("source.folder".into(), self.path.to_string_lossy().into_owned()));
        }
        if let Some(u) = &self.design_unit {
            out.push(("source.design_unit".into(), u.clone()));
        }
        if let Some(e) = &self.entry {
            out.push(("source.gof.id".into(), e.id.to_string()));
            out.push(("source.gof.target".into(), e.target.clone()));
            out.push(("source.gof.revision".into(), e.revision.to_string()));
            out.push(("source.gof.sent".into(), e.sent.to_string()));
            if let Some(u) = &e.units {
                out.push(("source.gof.units".into(), u.clone()));
            }
            if let Some(s) = e.scale {
                out.push(("source.gof.scale".into(), s.to_string()));
            }
        }
        if let Some(mm) = self.gof.as_ref().and_then(|g| g.mm_per_unit) {
            out.push(("source.gof.mm_per_unit".into(), mm.to_string()));
        }
        if let Some(s) = &self.surface {
            if let Some(t) = template_of(&s.maps) {
                out.push(("source.template".into(), t.into()));
            }
            if !s.maps.is_empty() {
                let maps: Vec<Value> = s.maps.iter().map(MapRef::to_json).collect();
                out.push(("source.maps".into(), Value::Array(maps).to_string()));
            }
        }
        out
    }

    /// The inspection as JSON.
    pub fn to_json(&self) -> Value {
        let maps = self.maps();
        json!({
            "path": self.path.to_string_lossy(),
            "kind": self.kind.as_str(),
            "app": self.app.map(FamilyApp::id),
            "app_name": self.app.map(FamilyApp::name),
            "writer": self.writer,
            "title": self.title,
            "model": self.model.as_ref().map(|m| m.to_string_lossy()),
            "format": self.model.as_ref().and_then(|m| m.extension()).and_then(|e| e.to_str()).map(str::to_ascii_lowercase),
            "design_unit": self.design_unit,
            "materials_only": self.materials_only(),
            "gof": self.gof.as_ref().map(GofManifest::to_json),
            "entry": match (&self.entry, &self.gof) {
                (Some(e), Some(g)) => e.to_json(&g.folder),
                _ => Value::Null,
            },
            "mesh_from": self.surface.as_ref().and_then(|s| s.mesh_from),
            "template": template_of(maps),
            "texture_sets": texture_sets(maps),
            "maps": maps.iter().map(MapRef::to_json).collect::<Vec<_>>(),
            "roles": maps.iter().map(|m| role_name(m.role)).collect::<std::collections::BTreeSet<_>>(),
            "warnings": self.warnings,
        })
    }
}
