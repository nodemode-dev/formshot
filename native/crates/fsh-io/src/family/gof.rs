use super::FamilyApp;
use crate::error::{IoError, Result};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

/// The manifest file name in a GoF folder.
pub const GOF_MANIFEST: &str = "gof.json";

/// GoF targets FormShot takes without being named: "any" and its own name.
pub const GOF_TARGETS: [&str; 2] = ["formshot", "any"];

const MAX_MANIFEST: u64 = 4 << 20;

/// One object a sender put in the GoF folder.
#[derive(Clone, Debug, PartialEq)]
pub struct GofEntry {
    /// Sender's object id.
    pub id: i64,
    /// Object name in the sender.
    pub name: String,
    /// File name inside the folder.
    pub file: String,
    /// glb, fbx, obj or package.
    pub format: String,
    /// The app it was sent for (blender, unreal, unity, formsurface, substance, any).
    pub target: String,
    /// Sender's revision of the object.
    pub revision: i64,
    /// Vertex count the sender wrote.
    pub vertices: u64,
    /// Triangle count the sender wrote.
    pub triangles: u64,
    /// When it was sent, Unix seconds.
    pub sent: i64,
    /// True when the file is a bridge the sender reads back.
    pub returns: bool,
    /// Unit of the file: m, cm or scene.
    pub units: Option<String>,
    /// Sender scene units to file units.
    pub scale: Option<f64>,
    /// The app that wrote the entry: the entry's own `app`, else the manifest's.
    pub app: Option<FamilyApp>,
    /// The writer's name as the manifest gives it, when it is not a family app.
    pub writer: String,
    /// A MaterialX document beside the file that holds the entry's materials (`materialx` in the manifest).
    pub materialx: Option<String>,
}

impl GofEntry {
    /// The file's path in `folder`.
    pub fn path_in(&self, folder: &Path) -> PathBuf {
        folder.join(&self.file)
    }

    /// The entry's MaterialX sidecar in `folder` when it is there: the one the manifest names, else a `.mtlx` file with
    /// the model file's stem.
    pub fn materialx_in(&self, folder: &Path) -> Option<PathBuf> {
        let named = self.materialx.as_ref().map(|m| folder.join(m));
        let beside = Path::new(&self.file).file_stem().map(|s| folder.join(format!("{}.mtlx", s.to_string_lossy())));
        named.or(beside).filter(|p| p.is_file())
    }

    /// True when FormShot is meant to take it without being named (target any or formshot).
    pub fn for_formshot(&self) -> bool {
        GOF_TARGETS.contains(&self.target.as_str())
    }

    /// The entry as JSON, with whether its file is present in `folder`.
    pub fn to_json(&self, folder: &Path) -> Value {
        json!({
            "id": self.id, "name": self.name, "file": self.file, "path": self.path_in(folder).to_string_lossy(),
            "present": self.path_in(folder).is_file(), "format": self.format, "target": self.target,
            "revision": self.revision, "vertices": self.vertices, "triangles": self.triangles, "sent": self.sent,
            "returns": self.returns, "units": self.units, "scale": self.scale,
            "app": self.app.map(FamilyApp::id), "app_name": self.app.map(FamilyApp::name).unwrap_or(self.writer.as_str()),
            "materialx": self.materialx_in(folder).map(|p| p.to_string_lossy().into_owned()),
        })
    }
}

/// A GoF folder's manifest.
#[derive(Clone, Debug, PartialEq)]
pub struct GofManifest {
    /// The folder.
    pub folder: PathBuf,
    /// Manifest version (1).
    pub gof: i64,
    /// The app that wrote the manifest last.
    pub app: Option<FamilyApp>,
    /// That app's name as written.
    pub writer: String,
    /// That app's version.
    pub version: String,
    /// Up axis of the files ("y").
    pub up_axis: String,
    /// Sender's real size: millimetres per scene unit, when it has one.
    pub mm_per_unit: Option<f64>,
    /// Objects, newest last.
    pub objects: Vec<GofEntry>,
}

impl GofManifest {
    /// The entry for a file name, or for an id given as text.
    pub fn find(&self, item: &str) -> Option<&GofEntry> {
        let item = item.trim();
        self.objects
            .iter()
            .rev()
            .find(|e| e.file == item)
            .or_else(|| item.parse::<i64>().ok().and_then(|id| self.objects.iter().rev().find(|e| e.id == id)))
            .or_else(|| self.objects.iter().rev().find(|e| e.name == item))
    }

    /// The entry FormShot opens when none is named: the newest meant for FormShot whose file is present, else the
    /// newest present one that FormShot can read.
    pub fn newest(&self) -> Option<&GofEntry> {
        let readable = |e: &&GofEntry| e.format != "package" && e.path_in(&self.folder).is_file();
        let newest = |only: bool| self.objects.iter().filter(readable).filter(|e| !only || e.for_formshot()).max_by_key(|e| e.sent);
        newest(true).or_else(|| newest(false))
    }

    /// The manifest as JSON.
    pub fn to_json(&self) -> Value {
        json!({
            "folder": self.folder.to_string_lossy(), "gof": self.gof, "app": self.app.map(FamilyApp::id),
            "app_name": self.app.map(FamilyApp::name).unwrap_or(self.writer.as_str()), "version": self.version,
            "up_axis": self.up_axis, "mm_per_unit": self.mm_per_unit,
            "objects": self.objects.iter().map(|e| e.to_json(&self.folder)).collect::<Vec<_>>(),
        })
    }
}

fn text(v: &Value, k: &str) -> String {
    match v.get(k) {
        Some(Value::String(s)) => s.clone(),
        Some(Value::Number(n)) => n.to_string(),
        _ => String::new(),
    }
}

fn int(v: &Value, k: &str) -> i64 {
    v.get(k).and_then(|x| x.as_i64().or_else(|| x.as_f64().map(|f| f as i64))).unwrap_or(0)
}

fn entry(v: &Value, top: Option<FamilyApp>, top_writer: &str) -> Option<GofEntry> {
    let file = text(v, "file");
    if file.is_empty() || Path::new(&file).file_name().and_then(|n| n.to_str()) != Some(file.as_str()) {
        return None;
    }
    let own = text(v, "app");
    let app = FamilyApp::parse(&own).or(if own.is_empty() { top } else { None });
    let format = match text(v, "format").to_ascii_lowercase() {
        f if f.is_empty() => Path::new(&file).extension().and_then(|e| e.to_str()).unwrap_or("").to_ascii_lowercase(),
        f => f,
    };
    Some(GofEntry {
        id: int(v, "id"),
        name: Some(text(v, "name")).filter(|n| !n.is_empty()).unwrap_or_else(|| file.clone()),
        format,
        target: text(v, "target").to_ascii_lowercase(),
        revision: int(v, "revision"),
        vertices: int(v, "vertices").max(0) as u64,
        triangles: int(v, "triangles").max(0) as u64,
        sent: int(v, "sent"),
        returns: v.get("returns").and_then(Value::as_bool).unwrap_or(false),
        units: Some(text(v, "units")).filter(|u| !u.is_empty()),
        scale: v.get("scale").and_then(Value::as_f64),
        app,
        writer: if own.is_empty() { top_writer.to_string() } else { own },
        materialx: Some(text(v, "materialx"))
            .filter(|m| !m.is_empty() && Path::new(m).file_name().and_then(|n| n.to_str()) == Some(m.as_str()) && m.to_ascii_lowercase().ends_with(".mtlx")),
        file,
    })
}

/// True when `folder` holds a GoF manifest.
pub fn is_gof_folder(folder: &Path) -> bool {
    folder.join(GOF_MANIFEST).is_file()
}

/// Reads a GoF folder's manifest; entries whose file name is not a plain name are skipped.
pub fn read_gof(folder: &Path) -> Result<GofManifest> {
    let path = folder.join(GOF_MANIFEST);
    let size = std::fs::metadata(&path).map_err(|e| IoError::Io(format!("{}: {e}", path.display())))?.len();
    if size > MAX_MANIFEST {
        return Err(IoError::Unsupported(format!("{} is larger than 4 MB", path.display())));
    }
    let bytes = std::fs::read(&path)?;
    let v: Value = serde_json::from_slice(&bytes).map_err(|e| IoError::Malformed(format!("{GOF_MANIFEST}: {e}")))?;
    if !v.is_object() {
        return Err(IoError::Malformed(format!("{GOF_MANIFEST} is not an object")));
    }
    let writer = text(&v, "app");
    let app = FamilyApp::parse(&writer);
    let objects = v.get("objects").and_then(Value::as_array).map(|a| a.iter().filter_map(|o| entry(o, app, &writer)).collect()).unwrap_or_default();
    Ok(GofManifest {
        folder: folder.to_path_buf(),
        gof: int(&v, "gof"),
        app,
        writer,
        version: text(&v, "version"),
        up_axis: Some(text(&v, "up_axis")).filter(|u| !u.is_empty()).unwrap_or_else(|| "y".into()),
        mm_per_unit: v.get("mm_per_unit").and_then(Value::as_f64),
        objects,
    })
}
