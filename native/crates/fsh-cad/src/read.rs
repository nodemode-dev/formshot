use crate::client::Worker;
use crate::error::{CadError, Result};
use crate::locate::{locate, Located};
use crate::mesh::{self, BodyMesh};
use crate::quality::Quality;
use fsh_core::{LengthUnit, Mat4, Vec3};
use fsh_io::{RawMaterial, RawMesh, RawNode, RawScene, Stage, UpAxis, Watch};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;

/// Environment variable giving the per-request timeout in seconds.
pub const TIMEOUT_ENV: &str = "FORMSHOT_CAD_TIMEOUT";
/// Environment variable giving the longest wait in seconds for the worker to start and say hello.
pub const HELLO_TIMEOUT_ENV: &str = "FORMSHOT_CAD_HELLO_TIMEOUT";
/// Hello wait when the environment does not set one: a cold start of the worker on a busy machine.
pub const HELLO_TIMEOUT_SECS: u64 = 120;

/// The hello wait: [`HELLO_TIMEOUT_ENV`] when it holds a positive number of seconds, else [`HELLO_TIMEOUT_SECS`].
pub fn hello_timeout() -> Duration {
    let secs = std::env::var(HELLO_TIMEOUT_ENV).ok().and_then(|s| s.trim().parse::<u64>().ok()).filter(|s| *s > 0);
    Duration::from_secs(secs.unwrap_or(HELLO_TIMEOUT_SECS))
}
const MM: f64 = 0.001;
const RETRIES: u32 = 2;
const MAX_BODIES: usize = 5000;

/// CAD exchange formats the worker opens.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CadFormat {
    /// ISO 10303-21 (STEP).
    Step,
    /// IGES 5.x.
    Iges,
}

impl CadFormat {
    /// Lower-case extension the worker accepts.
    pub fn extension(self) -> &'static str {
        match self {
            CadFormat::Step => "step",
            CadFormat::Iges => "iges",
        }
    }

    /// Format named by a file extension (step, stp, iges, igs).
    pub fn from_extension(ext: &str) -> Option<CadFormat> {
        match ext.trim_start_matches('.').to_ascii_lowercase().as_str() {
            "step" | "stp" => Some(CadFormat::Step),
            "iges" | "igs" => Some(CadFormat::Iges),
            _ => None,
        }
    }

    /// Format of a file: its extension, else its first bytes.
    pub fn detect(path: &Path, head: &[u8]) -> Option<CadFormat> {
        if let Some(f) = path.extension().and_then(|e| e.to_str()).and_then(CadFormat::from_extension) {
            return Some(f);
        }
        let start = head.iter().position(|b| !b.is_ascii_whitespace()).map(|i| &head[i..]).unwrap_or(&[]);
        if start.starts_with(b"ISO-10303-21") {
            return Some(CadFormat::Step);
        }
        let first = head.split(|&b| b == b'\n').next().unwrap_or(&[]);
        let first = first.strip_suffix(b"\r").unwrap_or(first);
        (first.len() == 80 && first[72] == b'S').then_some(CadFormat::Iges)
    }
}

/// True when the path's extension is one of the CAD formats.
pub fn is_cad_path(path: &Path) -> bool {
    path.extension().and_then(|e| e.to_str()).and_then(CadFormat::from_extension).is_some()
}

/// How to read a CAD file.
#[derive(Clone, Debug)]
pub struct ReadOptions {
    /// Tessellation quality.
    pub quality: Quality,
    /// Longest wait for one worker answer (the open, or one body's tessellation).
    pub timeout: Duration,
    /// Longest wait for the worker to start and say hello.
    pub hello_timeout: Duration,
    /// Worker to use; found with [`locate`] when absent.
    pub worker: Option<Located>,
}

impl Default for ReadOptions {
    fn default() -> Self {
        let secs = std::env::var(TIMEOUT_ENV).ok().and_then(|s| s.trim().parse::<u64>().ok()).filter(|s| *s > 0).unwrap_or(600);
        Self { quality: Quality::default(), timeout: Duration::from_secs(secs), hello_timeout: hello_timeout(), worker: None }
    }
}

/// Which body and colour slot a raw mesh came from; stable for the same file and worker, whatever the quality.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct MeshTag {
    /// Body index in the worker's reading order.
    pub body: usize,
    /// Colour slot within the body (0 is the body colour; later slots are face colours).
    pub slot: usize,
}

/// A CAD file read into a raw scene, with what the reader decided.
#[derive(Clone, Debug)]
pub struct CadRead {
    /// The scene: Z up, metres, one node per body under groups for its assembly path.
    pub scene: RawScene,
    /// One tag per mesh of `scene`.
    pub tags: Vec<MeshTag>,
    /// The body each node shows, per node of `scene` (none for assembly groups).
    pub node_body: Vec<Option<usize>>,
    /// Bodies the worker returned.
    pub bodies: usize,
    /// Bodies drawn with another body's mesh and a transform.
    pub shared: usize,
    /// Format read.
    pub format: CadFormat,
    /// Bounding-box diagonal of the model in millimetres.
    pub diagonal_mm: f64,
    /// Linear deflection asked of the worker, in millimetres.
    pub linear_mm: f64,
    /// Angular deflection asked of the worker, in radians.
    pub angular_rad: f64,
    /// Quality asked for.
    pub quality: Quality,
    /// Worker's OpenCascade version.
    pub occt: String,
    /// Worker release tag when it came from the cache.
    pub tag: Option<String>,
}

#[derive(Clone, Debug, Default)]
struct Body {
    id: String,
    name: String,
    rgb: Option<[f32; 3]>,
    path: Vec<String>,
    def: String,
    bbox: Option<[f64; 6]>,
    face_rgb: Vec<Option<[f32; 3]>>,
    faces: usize,
}

fn rgb_of(v: &Value) -> Option<[f32; 3]> {
    let a = v.as_array()?;
    if a.len() != 3 {
        return None;
    }
    let mut out = [0.0f32; 3];
    for (o, x) in out.iter_mut().zip(a) {
        let f = x.as_f64().filter(|f| f.is_finite())?;
        *o = f.clamp(0.0, 1.0) as f32;
    }
    Some(out)
}

fn bbox_of(v: &Value) -> Option<[f64; 6]> {
    let a = v.as_array()?;
    if a.len() != 6 {
        return None;
    }
    let mut out = [0.0f64; 6];
    for (o, x) in out.iter_mut().zip(a) {
        *o = x.as_f64().filter(|f| f.is_finite())?;
    }
    (out[0] <= out[3] && out[1] <= out[4] && out[2] <= out[5]).then_some(out)
}

fn text(v: Option<&Value>) -> String {
    v.and_then(Value::as_str).map(|s| s.chars().filter(|c| !c.is_control()).take(256).collect()).unwrap_or_default()
}

fn parse_bodies(reply: &Value) -> Result<Vec<Body>> {
    let list = reply
        .get("bodies")
        .and_then(Value::as_array)
        .ok_or_else(|| CadError::Protocol("the open reply has no bodies list".into()))?;
    let mut out = Vec::with_capacity(list.len().min(MAX_BODIES));
    for (i, b) in list.iter().take(MAX_BODIES).enumerate() {
        let id = b.get("id").and_then(Value::as_str).filter(|s| !s.is_empty() && s.len() < 64);
        let id = id.ok_or_else(|| CadError::Protocol(format!("body {i} has no shape id")))?.to_string();
        out.push(Body {
            id,
            name: text(b.get("name")),
            rgb: b.get("rgb").and_then(rgb_of),
            path: b
                .get("path")
                .and_then(Value::as_array)
                .map(|a| a.iter().take(64).map(|s| text(Some(s))).filter(|s| !s.is_empty()).collect())
                .unwrap_or_default(),
            def: text(b.get("def")),
            bbox: b.get("summary").and_then(|s| s.get("bbox")).and_then(bbox_of),
            faces: b.pointer("/summary/faces").and_then(Value::as_u64).unwrap_or(0) as usize,
            face_rgb: b
                .get("face_rgb")
                .and_then(Value::as_array)
                .map(|a| a.iter().take(1 << 20).map(rgb_of).collect())
                .unwrap_or_default(),
        });
    }
    if out.is_empty() {
        return Err(CadError::File("the file holds no solids or surfaces".into()));
    }
    Ok(out)
}

struct TempDir(PathBuf);

impl TempDir {
    fn new() -> Result<TempDir> {
        static COUNTER: AtomicU64 = AtomicU64::new(0);
        let nanos = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_nanos()).unwrap_or(0);
        let dir = std::env::temp_dir().join(format!(
            "formshot-cad-{}-{nanos}-{}",
            std::process::id(),
            COUNTER.fetch_add(1, Ordering::Relaxed)
        ));
        std::fs::create_dir_all(&dir).map_err(|e| CadError::File(format!("no scratch folder for the worker: {e}")))?;
        Ok(TempDir(dir))
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

fn srgb_hex(c: [f32; 3]) -> String {
    let enc = |v: f32| {
        let v = v.clamp(0.0, 1.0);
        let s = if v <= 0.003_130_8 { 12.92 * v } else { 1.055 * v.powf(1.0 / 2.4) - 0.055 };
        (s * 255.0).round().clamp(0.0, 255.0) as u8
    };
    format!("#{:02X}{:02X}{:02X}", enc(c[0]), enc(c[1]), enc(c[2]))
}

fn colour_key(c: [f32; 3]) -> [i32; 3] {
    c.map(|v| (v * 10000.0).round() as i32)
}

type M3 = [[f64; 3]; 3];

fn sub(a: [f64; 3], b: [f64; 3]) -> [f64; 3] {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

fn cross(a: [f64; 3], b: [f64; 3]) -> [f64; 3] {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

fn dot(a: [f64; 3], b: [f64; 3]) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

fn len(a: [f64; 3]) -> f64 {
    dot(a, a).sqrt()
}

fn cols(a: [f64; 3], b: [f64; 3], c: [f64; 3]) -> M3 {
    [[a[0], b[0], c[0]], [a[1], b[1], c[1]], [a[2], b[2], c[2]]]
}

fn inverse3(m: &M3) -> Option<M3> {
    let det = m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
        + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0]);
    if !det.is_finite() || det.abs() < 1e-300 {
        return None;
    }
    let mut inv = [[0.0; 3]; 3];
    for (r, row) in inv.iter_mut().enumerate() {
        for (c, v) in row.iter_mut().enumerate() {
            let (r1, r2) = ((c + 1) % 3, (c + 2) % 3);
            let (c1, c2) = ((r + 1) % 3, (r + 2) % 3);
            *v = (m[r1][c1] * m[r2][c2] - m[r1][c2] * m[r2][c1]) / det;
        }
    }
    Some(inv)
}

fn mul3(a: &M3, b: &M3) -> M3 {
    let mut o = [[0.0; 3]; 3];
    for (r, row) in o.iter_mut().enumerate() {
        for (c, v) in row.iter_mut().enumerate() {
            *v = (0..3).map(|k| a[r][k] * b[k][c]).sum();
        }
    }
    o
}

fn p64(p: [f32; 3]) -> [f64; 3] {
    [p[0] as f64, p[1] as f64, p[2] as f64]
}

fn farthest(points: &[[f32; 3]], score: impl Fn([f64; 3]) -> f64) -> usize {
    let mut best = (0usize, -1.0f64);
    for (i, p) in points.iter().enumerate() {
        let s = score(p64(*p));
        if s > best.1 {
            best = (i, s);
        }
    }
    best.0
}

fn frame(points: &[[f32; 3]], idx: [usize; 3], scale: f64) -> Option<(M3, [f64; 3])> {
    let p0 = p64(*points.get(idx[0])?);
    let e1 = sub(p64(*points.get(idx[1])?), p0);
    let e2 = sub(p64(*points.get(idx[2])?), p0);
    let n = cross(e1, e2);
    let ln = len(n);
    if ln <= 0.0 {
        return None;
    }
    let e3 = n.map(|v| v / ln * scale);
    Some((cols(e1, e2, e3), p0))
}

fn relative_transform(owner: &BodyMesh, other: &BodyMesh, tol: f64) -> Option<(M3, [f64; 3])> {
    if owner.positions.len() != other.positions.len() || owner.indices != other.indices || owner.positions.len() < 3 {
        return None;
    }
    let pts = &owner.positions;
    let p0 = p64(pts[0]);
    let i1 = farthest(pts, |p| len(sub(p, p0)));
    let a = sub(p64(pts[i1]), p0);
    let i2 = farthest(pts, |p| len(cross(a, sub(p, p0))));
    let scale = len(a).max(1e-9);
    let (e, o) = frame(pts, [0, i1, i2], scale)?;
    let (f, q) = frame(&other.positions, [0, i1, i2], scale)?;
    let a3 = mul3(&f, &inverse3(&e)?);
    let t = sub(q, [dot(a3[0], o), dot(a3[1], o), dot(a3[2], o)]);
    for (p, q) in owner.positions.iter().zip(&other.positions) {
        let p = p64(*p);
        let mapped = [dot(a3[0], p) + t[0], dot(a3[1], p) + t[1], dot(a3[2], p) + t[2]];
        if len(sub(mapped, p64(*q))) > tol {
            return None;
        }
    }
    Some((a3, t))
}

fn mat_metres(a: &M3, t: [f64; 3]) -> Mat4 {
    Mat4::from_rows([
        [a[0][0] as f32, a[0][1] as f32, a[0][2] as f32, (t[0] * MM) as f32],
        [a[1][0] as f32, a[1][1] as f32, a[1][2] as f32, (t[1] * MM) as f32],
        [a[2][0] as f32, a[2][1] as f32, a[2][2] as f32, (t[2] * MM) as f32],
        [0.0, 0.0, 0.0, 1.0],
    ])
}

fn slot_meshes(body: &Body, m: &BodyMesh) -> Vec<(Option<[f32; 3]>, Vec<usize>)> {
    if body.face_rgb.iter().all(Option::is_none) {
        return vec![(body.rgb, (0..m.triangle_count()).collect())];
    }
    let mut slots: Vec<(Option<[f32; 3]>, Vec<usize>)> = vec![(body.rgb, Vec::new())];
    let mut by_key: HashMap<[i32; 3], usize> = HashMap::new();
    for t in 0..m.triangle_count() {
        let face = m.tri_face.get(t).copied().unwrap_or(0) as usize;
        match body.face_rgb.get(face).copied().flatten() {
            Some(c) if body.rgb.map(colour_key) != Some(colour_key(c)) => {
                let s = *by_key.entry(colour_key(c)).or_insert_with(|| {
                    slots.push((Some(c), Vec::new()));
                    slots.len() - 1
                });
                slots[s].1.push(t);
            }
            _ => slots[0].1.push(t),
        }
    }
    slots
}

fn raw_mesh(name: String, m: &BodyMesh, tris: &[usize]) -> RawMesh {
    let mut remap: HashMap<u32, u32> = HashMap::new();
    let mut positions = Vec::new();
    let mut normals = Vec::new();
    let mut indices = Vec::with_capacity(tris.len() * 3);
    let mut normals_ok = true;
    for &t in tris {
        for k in 0..3 {
            let v = m.indices[t * 3 + k];
            let id = *remap.entry(v).or_insert_with(|| {
                let p = m.positions[v as usize];
                positions.push(Vec3::new((p[0] as f64 * MM) as f32, (p[1] as f64 * MM) as f32, (p[2] as f64 * MM) as f32));
                let n = m.normals.get(v as usize).copied().unwrap_or([0.0; 3]);
                let n = Vec3::new(n[0], n[1], n[2]);
                let l = n.length();
                if l.is_finite() && l > 1e-6 {
                    normals.push(n / l);
                } else {
                    normals_ok = false;
                    normals.push(Vec3::Y);
                }
                (positions.len() - 1) as u32
            });
            indices.push(id);
        }
    }
    RawMesh { name, positions, normals: if normals_ok { normals } else { Vec::new() }, indices, ..Default::default() }
}

fn worker_path(path: &Path, format: CadFormat, scratch: &TempDir) -> Result<PathBuf> {
    let abs = path.canonicalize().map_err(|e| CadError::File(format!("{} cannot be opened: {e}", path.display())))?;
    if is_cad_path(&abs) {
        return Ok(abs);
    }
    let copy = scratch.0.join(format!("source.{}", format.extension()));
    std::fs::copy(&abs, &copy).map_err(|e| CadError::File(format!("{} cannot be copied for the worker: {e}", abs.display())))?;
    Ok(copy)
}

fn open(worker: &mut Worker, path: &Path, format: CadFormat, opts: &ReadOptions, watch: &Watch) -> Result<Value> {
    let p = path.to_string_lossy().to_string();
    if worker.hello().has("xde_read") || worker.hello().methods.is_empty() {
        match worker.call("xde_read", json!({"path": p, "unit": "mm", "pmi": false}), opts.timeout, Some(watch)) {
            Err(CadError::Worker(m)) if m.starts_with("Unknown method") => {}
            other => return other,
        }
    }
    let method = match format {
        CadFormat::Step => "open_step",
        CadFormat::Iges => "open_iges",
    };
    worker.call(method, json!({"path": p}), opts.timeout, Some(watch))
}

fn tessellate(worker: &mut Worker, id: &str, linear: f64, angular: f64, out: &Path, opts: &ReadOptions, watch: &Watch) -> Result<(BodyMesh, f64)> {
    let mut lin = linear;
    for attempt in 0..=RETRIES {
        let params = json!({"id": id, "linear": lin, "angular": angular, "path": out.to_string_lossy()});
        match worker.call("tessellate", params, opts.timeout, Some(watch)) {
            Ok(_) => {
                let bytes = std::fs::read(out).map_err(|e| CadError::Protocol(format!("the worker's tessellation file is missing: {e}")))?;
                let _ = std::fs::remove_file(out);
                return Ok((mesh::parse(&bytes)?, lin));
            }
            Err(CadError::Worker(m)) if m.contains("too fine") && attempt < RETRIES => lin *= 4.0,
            Err(e) => return Err(e),
        }
    }
    Err(CadError::Worker("the tessellation stayed too fine".into()))
}

fn synthetic_name(name: &str, index: usize) -> bool {
    name.is_empty() || name.rsplit_once(' ').is_some_and(|(_, n)| n == (index + 1).to_string())
}

/// The worker's XDE read gives IGES bodies no colour and numbered names. When the file's manifold solids match the
/// bodies one to one (same count, directory order), their colours and names are taken from the file; otherwise a
/// note says why not.
fn iges_colours(path: &Path, bodies: &mut [Body]) -> Option<String> {
    let bytes = std::fs::read(path).ok()?;
    let h = crate::scan::iges(&bytes);
    if h.solids.iter().all(|s| s.rgb.is_none() && s.name.is_empty()) {
        return None;
    }
    if h.solids.len() != bodies.len() {
        return Some(format!(
            "the IGES file has {} solids for {} bodies, so its colours and names could not be matched and were left out",
            h.solids.len(),
            bodies.len()
        ));
    }
    for (i, (b, s)) in bodies.iter_mut().zip(h.solids).enumerate() {
        b.rgb = s.rgb;
        if synthetic_name(&b.name, i) && !s.name.is_empty() {
            b.name = s.name;
        }
    }
    None
}

const FACE_COLOUR_SCAN_BYTES: u64 = 256 << 20;

/// The worker reports one colour per body. A STEP file that styles single faces has them read here: each body takes
/// the face colours of the one manifold solid with its face count (the worker numbers faces in shell order). Bodies
/// whose face count several differently coloured solids share keep their body colour, and a note says so.
fn step_face_colours(path: &Path, bodies: &mut [Body]) -> Option<String> {
    if std::fs::metadata(path).ok()?.len() > FACE_COLOUR_SCAN_BYTES {
        return None;
    }
    let bytes = std::fs::read(path).ok()?;
    let solids = crate::scan::step_face_colours(&bytes);
    if solids.is_empty() {
        return None;
    }
    let mut ambiguous = 0usize;
    for b in bodies.iter_mut() {
        let same: Vec<&crate::scan::StepSolid> = solids.iter().filter(|s| s.faces.len() == b.faces && b.faces > 0).collect();
        let Some(first) = same.first() else { continue };
        if same.iter().any(|s| s.faces != first.faces) {
            ambiguous += 1;
            continue;
        }
        if first.faces.iter().any(Option::is_some) {
            b.face_rgb = first.faces.clone();
        }
    }
    (ambiguous > 0).then(|| format!("{ambiguous} bodies have a face count that several differently coloured solids share, so their face colours were left out"))
}

/// Opens a STEP or IGES file with the worker and tessellates every body at the asked quality.
pub fn read(path: &Path, opts: &ReadOptions, watch: &Watch) -> Result<CadRead> {
    watch.step(Stage::Reading, 0.0).map_err(|_| CadError::Cancelled)?;
    let mut head = vec![0u8; 512];
    let n = std::fs::File::open(path)
        .and_then(|mut f| std::io::Read::read(&mut f, &mut head))
        .map_err(|e| CadError::File(format!("{} cannot be read: {e}", path.display())))?;
    head.truncate(n);
    let format = CadFormat::detect(path, &head).ok_or_else(|| CadError::File(format!("{} is not a STEP or IGES file", path.display())))?;
    let located = match &opts.worker {
        Some(l) => l.clone(),
        None => locate()?,
    };
    let scratch = TempDir::new()?;
    let source = worker_path(path, format, &scratch)?;
    let mut worker = Worker::start(&located, opts.hello_timeout, Some(watch))?;
    let occt = worker.hello().occt.clone();
    watch.step(Stage::Reading, 0.02).map_err(|_| CadError::Cancelled)?;
    let reply = open(&mut worker, &source, format, opts, watch)?;
    let mut bodies = parse_bodies(&reply)?;
    let mut warnings: Vec<String> = Vec::new();
    if format == CadFormat::Iges && bodies.iter().all(|b| b.rgb.is_none()) {
        if let Some(note) = iges_colours(path, &mut bodies) {
            warnings.push(note);
        }
    }
    if format == CadFormat::Step && bodies.iter().all(|b| b.face_rgb.is_empty()) {
        if let Some(note) = step_face_colours(path, &mut bodies) {
            warnings.push(note);
        }
    }
    if let Some(list) = reply.get("untranslated").and_then(Value::as_array).filter(|a| !a.is_empty()) {
        let names: Vec<String> = list.iter().take(8).map(|v| text(Some(v))).collect();
        warnings.push(format!("{} entities had no geometry the worker could translate ({})", list.len(), names.join(", ")));
    }
    let mut lo = [f64::INFINITY; 3];
    let mut hi = [f64::NEG_INFINITY; 3];
    for b in bodies.iter().filter_map(|b| b.bbox) {
        for k in 0..3 {
            lo[k] = lo[k].min(b[k]);
            hi[k] = hi[k].max(b[k + 3]);
        }
    }
    let diagonal_mm = len(sub(hi, lo));
    if !diagonal_mm.is_finite() || diagonal_mm <= 0.0 {
        return Err(CadError::File("the model has no usable size (check the length unit in the file)".into()));
    }
    let (linear, angular) = opts.quality.deflection(diagonal_mm);
    let stem = path.file_stem().and_then(|s| s.to_str()).unwrap_or("CAD").to_string();
    let mut scene = RawScene::named(stem.clone());
    scene.unit = Some(LengthUnit::Metre);
    scene.up_axis = Some(UpAxis::Z);
    let mut tags = Vec::new();
    let mut node_body = Vec::new();
    let mut materials: HashMap<[i32; 3], usize> = HashMap::new();
    let mut groups: HashMap<Vec<String>, usize> = HashMap::new();
    let mut owners: HashMap<String, Vec<(usize, BodyMesh, Vec<usize>)>> = HashMap::new();
    let mut shared = 0usize;
    let mut coarsened = 0usize;
    let mut empty = 0usize;
    let total = bodies.len();
    for (bi, body) in bodies.iter().enumerate() {
        watch.step(Stage::Reading, 0.1 + 0.9 * bi as f32 / total as f32).map_err(|_| CadError::Cancelled)?;
        let out = scratch.0.join(format!("b{bi}.mesh"));
        let (m, used) = tessellate(&mut worker, &body.id, linear, angular, &out, opts, watch)?;
        if used > linear {
            coarsened += 1;
        }
        if m.triangle_count() == 0 {
            empty += 1;
            continue;
        }
        let mut parent = None;
        for depth in 1..=body.path.len() {
            let key = body.path[..depth].to_vec();
            let idx = match groups.get(&key) {
                Some(&g) => g,
                None => {
                    scene.nodes.push(RawNode::new(key[depth - 1].clone(), parent, Vec::new()));
                    node_body.push(None);
                    groups.insert(key, scene.nodes.len() - 1);
                    scene.nodes.len() - 1
                }
            };
            parent = Some(idx);
        }
        let name = if body.name.is_empty() { format!("{stem} {}", bi + 1) } else { body.name.clone() };
        let tol = (diagonal_mm * 1e-6).max(1e-6) + used * 1e-3;
        let reuse = if body.def.is_empty() {
            None
        } else {
            owners.get(&body.def).and_then(|list| {
                list.iter().find_map(|(ob, om, meshes)| {
                    let same_colour = bodies[*ob].rgb.map(colour_key) == body.rgb.map(colour_key) && bodies[*ob].face_rgb == body.face_rgb;
                    if !same_colour {
                        return None;
                    }
                    relative_transform(om, &m, tol).map(|(a, t)| (meshes.clone(), mat_metres(&a, t)))
                })
            })
        };
        let mut node = RawNode::new(name.clone(), parent, Vec::new());
        if let Some((meshes, xf)) = reuse {
            node.meshes = meshes;
            node.transform = xf;
            shared += 1;
        } else {
            let slots = slot_meshes(body, &m);
            let several = slots.iter().filter(|s| !s.1.is_empty()).count() > 1;
            let mut ids = Vec::new();
            for (si, (colour, tris)) in slots.iter().enumerate() {
                if tris.is_empty() {
                    continue;
                }
                let mesh_name = match (several, colour) {
                    (true, Some(c)) => format!("{name} {}", srgb_hex(*c)),
                    _ => name.clone(),
                };
                let mut raw = raw_mesh(mesh_name, &m, tris);
                if let Some(c) = colour {
                    let next = scene.materials.len();
                    let mi = *materials.entry(colour_key(*c)).or_insert(next);
                    if mi == next {
                        scene.materials.push(RawMaterial {
                            name: format!("Colour {}", srgb_hex(*c)),
                            base_colour: *c,
                            roughness: 0.4,
                            ..RawMaterial::default()
                        });
                    }
                    raw.material = Some(mi);
                }
                scene.meshes.push(raw);
                tags.push(MeshTag { body: bi, slot: si });
                ids.push(scene.meshes.len() - 1);
            }
            node.meshes = ids.clone();
            if !body.def.is_empty() {
                owners.entry(body.def.clone()).or_default().push((bi, m, ids));
            }
        }
        scene.nodes.push(node);
        node_body.push(Some(bi));
    }
    worker.shutdown();
    if scene.meshes.is_empty() {
        let what = if total == 1 { "its one body is".to_string() } else { format!("all {total} of its bodies are") };
        return Err(CadError::File(format!("the file holds no surfaces to draw: {what} curves or points only")));
    }
    if empty > 0 {
        warnings.push(format!("{empty} bodies have no surfaces (curves or points only) and were left out"));
    }
    if coarsened > 0 {
        warnings.push(format!("{coarsened} bodies were too fine at this quality and were tessellated coarser"));
    }
    scene.warnings = warnings;
    watch.set(Stage::Reading, 1.0);
    Ok(CadRead {
        scene,
        tags,
        node_body,
        bodies: total,
        shared,
        format,
        diagonal_mm,
        linear_mm: linear,
        angular_rad: angular,
        quality: opts.quality,
        occt,
        tag: located.tag.clone(),
    })
}
