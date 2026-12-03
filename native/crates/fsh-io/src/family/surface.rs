use super::maps::{read_maps, MapRef};
use std::path::{Path, PathBuf};

const OBJ_MARK: &[u8] = b"# FormSurface";
const MESH_EXTENSIONS: [&str; 4] = ["glb", "gltf", "obj", "fbx"];

/// A FormSurface export folder: `<data>/exports/<stem>/` with maps and, when exported, the painted mesh.
#[derive(Clone, Debug, PartialEq)]
pub struct SurfaceExport {
    /// The folder.
    pub folder: PathBuf,
    /// Its name, the stem every file starts with.
    pub stem: String,
    /// Maps found.
    pub maps: Vec<MapRef>,
    /// The mesh: the OBJ FormSurface wrote beside the maps, else the mesh it painted, from its workspace's meshes folder.
    pub mesh: Option<PathBuf>,
    /// "export" when the mesh is the OBJ in the folder, "workspace" when it is the mesh FormSurface loaded.
    pub mesh_from: Option<&'static str>,
}

/// True when the file is an OBJ FormSurface wrote (its first line starts `# FormSurface`).
pub fn is_formsurface_obj(path: &Path) -> bool {
    use std::io::Read;
    let mut head = [0u8; 13];
    std::fs::File::open(path).and_then(|mut f| f.read_exact(&mut head)).is_ok() && head == OBJ_MARK
}

fn folder_stem(folder: &Path) -> String {
    folder.file_name().and_then(|n| n.to_str()).unwrap_or("").to_string()
}

fn painted_mesh(folder: &Path, stem: &str) -> Option<PathBuf> {
    let exports = folder.parent()?;
    if exports.file_name().and_then(|n| n.to_str()) != Some("exports") {
        return None;
    }
    let meshes = exports.parent()?.join("meshes");
    MESH_EXTENSIONS.iter().map(|e| meshes.join(format!("{stem}.{e}"))).find(|p| p.is_file())
}

/// Reads a FormSurface export folder; `None` when the folder holds neither a known map named after it nor a
/// FormSurface OBJ.
pub fn read_surface(folder: &Path) -> Option<SurfaceExport> {
    if !folder.is_dir() {
        return None;
    }
    let stem = folder_stem(folder);
    let maps: Vec<MapRef> = read_maps(folder, &stem).into_iter().filter(|m| m.file.starts_with(&format!("{stem}_"))).collect();
    let own = folder.join(format!("{stem}.obj"));
    let obj = if own.is_file() && is_formsurface_obj(&own) {
        Some(own)
    } else {
        std::fs::read_dir(folder)
            .ok()?
            .filter_map(|e| e.ok().map(|e| e.path()))
            .filter(|p| p.extension().and_then(|e| e.to_str()).is_some_and(|e| e.eq_ignore_ascii_case("obj")))
            .find(|p| is_formsurface_obj(p))
    };
    if maps.is_empty() && obj.is_none() {
        return None;
    }
    let (mesh, mesh_from) = match obj {
        Some(p) => (Some(p), Some("export")),
        None => match painted_mesh(folder, &stem) {
            Some(p) => (Some(p), Some("workspace")),
            None => (None, None),
        },
    };
    Some(SurfaceExport { folder: folder.to_path_buf(), stem, maps, mesh, mesh_from })
}
