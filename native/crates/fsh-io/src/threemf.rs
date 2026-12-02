use crate::error::{malformed, IoError, Result};
use crate::raw::{RawMaterial, RawMesh, RawNode, RawScene, RawSlot, RawTexture, UpAxis};
use crate::watch::{Stage, Watch};
use crate::zip::{is_zip, Zip};
use fsh_core::{srgb_decode, srgb_encode, LengthUnit, Mat4, Vec2, Vec3, Vec4};
use fsh_scene::fsh_materials::{Filter, Wrap};
use fsh_scene::{MaterialInput, TextureRole, TextureSlot};
use roxmltree::{Document, Node, ParsingOptions};
use std::collections::HashMap;

const MAX_MODEL_XML: u64 = 1 << 31;
const MAX_NODES: usize = 1 << 20;
const MAX_DEPTH: usize = 64;
const MAX_IMAGE: u64 = 256 << 20;

/// True for a ZIP package that holds a 3MF model part.
pub fn is_3mf(bytes: &[u8]) -> bool {
    is_zip(bytes)
        && Zip::open(bytes)
            .map(|z| z.entries.iter().any(|e| e.name.to_ascii_lowercase().ends_with(".model")))
            .unwrap_or(false)
}

struct Tri {
    v: [u32; 3],
    pid: Option<u32>,
    p: [Option<u32>; 3],
}

#[derive(Clone, Copy)]
struct Display {
    metallic: f32,
    roughness: f32,
    transmission: f32,
    ior: f32,
}

struct Base {
    name: String,
    colour: [f32; 4],
    display: Option<Display>,
}

enum Group {
    Base(Vec<Base>),
    Colour(Vec<[f32; 4]>),
    Tex { tex: u32, uvs: Vec<Vec2> },
    Composite { base: u32, mats: Vec<u32>, rows: Vec<Vec<f32>> },
    Multi { pids: Vec<u32>, rows: Vec<Vec<u32>> },
}

#[derive(Clone, Copy, PartialEq, Eq, Hash)]
enum Bucket {
    Plain,
    Base(u32, u32),
    Colour,
    Tex(u32),
}

enum Corner {
    None,
    Base(u32, u32),
    Colour([f32; 4]),
    Tex(u32, Vec2),
}

#[derive(Default)]
struct MeshData {
    verts: Vec<Vec3>,
    tris: Vec<Tri>,
}

struct Component {
    path: Option<String>,
    id: u32,
    transform: Mat4,
}

struct Object {
    name: String,
    skipped: bool,
    pid: Option<u32>,
    pindex: u32,
    mesh: Option<MeshData>,
    components: Vec<Component>,
}

struct Item {
    path: Option<String>,
    id: u32,
    transform: Mat4,
}

#[derive(Default)]
struct Model {
    unit: Option<(LengthUnit, f32)>,
    objects: HashMap<u32, Object>,
    build: Vec<Item>,
    groups: HashMap<u32, Group>,
    displays: HashMap<u32, Vec<Display>>,
    textures: HashMap<u32, Tex2d>,
}

struct Tex2d {
    path: String,
    wrap: Wrap,
    filter: Filter,
}

fn tile(s: Option<&str>) -> Wrap {
    match s.map(str::trim) {
        Some("mirror") => Wrap::Mirror,
        Some("clamp") | Some("none") => Wrap::Clamp,
        _ => Wrap::Repeat,
    }
}

fn colour(s: &str) -> Option<[f32; 4]> {
    let h = s.trim().strip_prefix('#')?;
    if !(h.len() == 6 || h.len() == 8) || !h.is_ascii() {
        return None;
    }
    let byte = |i: usize| u8::from_str_radix(&h[i..i + 2], 16).ok().map(|v| v as f32 / 255.0);
    let a = if h.len() == 8 { byte(6)? } else { 1.0 };
    Some([srgb_decode(byte(0)?), srgb_decode(byte(2)?), srgb_decode(byte(4)?), a])
}

fn floats(s: &str) -> Option<Vec<f32>> {
    s.split_whitespace().map(|t| t.parse::<f32>().ok().filter(|v| v.is_finite())).collect()
}

fn ints(s: &str) -> Option<Vec<u32>> {
    s.split_whitespace().map(|t| t.parse::<u32>().ok()).collect()
}

fn read_group(r: Node, part: &str, model: &mut Model, scene: &mut RawScene) -> Result<()> {
    let kind = local(&r);
    let Some(id) = index(&r, "id")? else { return Ok(()) };
    let bad = |what: &str| IoError::Malformed(format!("{part}: {kind} {id}: {what}"));
    let group = match kind {
        "basematerials" => {
            let disp = index(&r, "displaypropertiesid")?;
            let mut v = Vec::new();
            for (i, b) in children(r, "base").enumerate() {
                let c = attr(&b, "displaycolor").and_then(colour).ok_or_else(|| bad("a base material has no valid displaycolor"))?;
                let name = attr(&b, "name").map(str::to_string).filter(|s| !s.trim().is_empty()).unwrap_or_else(|| format!("Material {id}.{i}"));
                let display = match index(&b, "displaypropertiesid")? {
                    Some(d) => model.displays.get(&d).and_then(|d| d.get(i).or(d.first())).copied(),
                    None => disp.and_then(|d| model.displays.get(&d)).and_then(|d| d.get(i)).copied(),
                };
                v.push(Base { name, colour: c, display });
            }
            Group::Base(v)
        }
        "colorgroup" => {
            let v = children(r, "color").map(|c| attr(&c, "color").and_then(colour).ok_or_else(|| bad("a colour is not #RRGGBB or #RRGGBBAA"))).collect::<Result<_>>()?;
            Group::Colour(v)
        }
        "texture2d" => {
            let p = attr(&r, "path").ok_or_else(|| bad("no path"))?;
            let (u, v) = (tile(attr(&r, "tilestyleu")), tile(attr(&r, "tilestylev")));
            if u != v {
                scene.warnings.push(format!("{part}: texture {id} tiles differently along u and v; its u tiling is used for both"));
            }
            let filter = match attr(&r, "filter").map(str::trim) {
                Some("nearest") => Filter::Nearest,
                Some("linear") => Filter::Bilinear,
                _ => Filter::Trilinear,
            };
            model.textures.insert(id, Tex2d { path: p.trim().to_string(), wrap: u, filter });
            return Ok(());
        }
        "texture2dgroup" => {
            let tex = index(&r, "texid")?.ok_or_else(|| bad("no texid"))?;
            let uvs = children(r, "tex2coord").map(|c| Ok(Vec2::new(num(&c, "u")?, 1.0 - num(&c, "v")?))).collect::<Result<_>>()?;
            Group::Tex { tex, uvs }
        }
        "compositematerials" => {
            let base = index(&r, "matid")?.ok_or_else(|| bad("no matid"))?;
            let mats = attr(&r, "matindices").and_then(ints).ok_or_else(|| bad("bad matindices"))?;
            let rows = children(r, "composite").map(|c| attr(&c, "values").and_then(floats).ok_or_else(|| bad("bad values"))).collect::<Result<_>>()?;
            Group::Composite { base, mats, rows }
        }
        "multiproperties" => {
            let pids = attr(&r, "pids").and_then(ints).ok_or_else(|| bad("bad pids"))?;
            let rows = children(r, "multi").map(|c| attr(&c, "pindices").and_then(ints).ok_or_else(|| bad("bad pindices"))).collect::<Result<_>>()?;
            scene.warnings.push(format!("{part}: multiproperties {id} are approximated by their first layer"));
            Group::Multi { pids, rows }
        }
        "pbmetallicdisplayproperties" | "pbspeculardisplayproperties" | "translucentdisplayproperties" => {
            let mut v = Vec::new();
            for c in r.children().filter(|c| c.is_element()) {
                let f = |k: &str, d: f32| attr(&c, k).and_then(|s| s.trim().parse::<f32>().ok()).filter(|x| x.is_finite()).unwrap_or(d);
                v.push(match local(&c) {
                    "pbmetallic" => Display { metallic: f("metallicness", 0.0), roughness: f("roughness", 1.0), transmission: 0.0, ior: 1.5 },
                    "pbspecular" => Display { metallic: 0.0, roughness: 1.0 - f("glossiness", 0.0), transmission: 0.0, ior: 1.5 },
                    "translucent" => {
                        let ior = attr(&c, "refractiveindex").and_then(floats).and_then(|v| v.first().copied()).unwrap_or(1.5);
                        Display { metallic: 0.0, roughness: f("roughness", 0.0), transmission: 1.0, ior }
                    }
                    _ => continue,
                });
            }
            model.displays.insert(id, v);
            return Ok(());
        }
        _ => return Ok(()),
    };
    model.groups.insert(id, group);
    Ok(())
}

fn local<'a>(n: &Node<'a, '_>) -> &'a str {
    n.tag_name().name()
}

fn attr<'a>(n: &Node<'a, '_>, name: &str) -> Option<&'a str> {
    n.attributes().find(|a| a.name() == name).map(|a| a.value())
}

fn children<'a, 'i>(n: Node<'a, 'i>, name: &'static str) -> impl Iterator<Item = Node<'a, 'i>> {
    n.children().filter(move |c| c.is_element() && local(c) == name)
}

fn num(n: &Node, name: &str) -> Result<f32> {
    let s = attr(n, name).ok_or_else(|| IoError::Malformed(format!("<{}> has no {name}", local(n))))?;
    let v: f32 = s.trim().parse().map_err(|_| IoError::Malformed(format!("<{}> {name}={s:?} is not a number", local(n))))?;
    if !v.is_finite() {
        return Err(IoError::InvalidData(format!("<{}> {name} is not finite", local(n))));
    }
    Ok(v)
}

fn index(n: &Node, name: &str) -> Result<Option<u32>> {
    match attr(n, name) {
        None => Ok(None),
        Some(s) => s
            .trim()
            .parse::<u32>()
            .map(Some)
            .map_err(|_| IoError::Malformed(format!("<{}> {name}={s:?} is not an index", local(n)))),
    }
}

fn transform(n: &Node) -> Result<Mat4> {
    let Some(s) = attr(n, "transform") else { return Ok(Mat4::IDENTITY) };
    let v: Vec<f32> = s
        .split_whitespace()
        .map(|t| t.parse::<f32>().map_err(|_| IoError::Malformed(format!("transform value {t:?} is not a number"))))
        .collect::<Result<_>>()?;
    if v.len() != 12 || v.iter().any(|x| !x.is_finite()) {
        return malformed(format!("a transform needs 12 finite numbers, found {s:?}"));
    }
    Ok(Mat4::from_rows([
        [v[0], v[3], v[6], v[9]],
        [v[1], v[4], v[7], v[10]],
        [v[2], v[5], v[8], v[11]],
        [0.0, 0.0, 0.0, 1.0],
    ]))
}

fn unit_of(s: &str) -> Option<(LengthUnit, f32)> {
    Some(match s {
        "micron" => (LengthUnit::Millimetre, 0.001),
        "millimeter" => (LengthUnit::Millimetre, 1.0),
        "centimeter" => (LengthUnit::Centimetre, 1.0),
        "meter" => (LengthUnit::Metre, 1.0),
        "inch" => (LengthUnit::Inch, 1.0),
        "foot" => (LengthUnit::Foot, 1.0),
        _ => return None,
    })
}

fn path_attr(n: &Node) -> Option<String> {
    attr(n, "path").map(|p| p.trim().to_string()).filter(|p| !p.is_empty())
}

fn read_mesh(m: Node, name: &str, watch: &Watch) -> Result<MeshData> {
    let mut out = MeshData::default();
    for vs in children(m, "vertices") {
        for (i, v) in children(vs, "vertex").enumerate() {
            if i % 65536 == 0 {
                watch.step(Stage::Reading, 0.5)?;
            }
            out.verts.push(Vec3::new(num(&v, "x")?, num(&v, "y")?, num(&v, "z")?));
        }
    }
    let nv = out.verts.len() as u32;
    for ts in children(m, "triangles") {
        for (i, t) in children(ts, "triangle").enumerate() {
            if i % 65536 == 0 {
                watch.step(Stage::Reading, 0.6)?;
            }
            let mut v = [0u32; 3];
            for (k, key) in ["v1", "v2", "v3"].iter().enumerate() {
                v[k] = index(&t, key)?.ok_or_else(|| IoError::Malformed(format!("{name}: a triangle has no {key}")))?;
                if v[k] >= nv {
                    return Err(IoError::InvalidData(format!("{name}: vertex {} is out of range ({nv} defined)", v[k])));
                }
            }
            let p1 = index(&t, "p1")?;
            let p = [p1, index(&t, "p2")?.or(p1), index(&t, "p3")?.or(p1)];
            out.tris.push(Tri { v, pid: index(&t, "pid")?, p });
        }
    }
    Ok(out)
}

fn xml_opts<'a>() -> ParsingOptions<'a> {
    ParsingOptions { allow_dtd: false, ..ParsingOptions::default() }
}

fn declare_prefixes(text: &str, part: &str, scene: &mut RawScene) -> Result<String> {
    let mut cur = text.to_string();
    for _ in 0..8 {
        let prefix = match Document::parse_with_options(&cur, xml_opts()) {
            Ok(_) => return Ok(cur),
            Err(roxmltree::Error::UnknownNamespace(p, _)) if p.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_') => p,
            Err(e) => return malformed(format!("{part}: {e}")),
        };
        let at = cur.find("<model").map(|i| i + 6).ok_or_else(|| IoError::Malformed(format!("{part}: no <model> element")))?;
        cur.insert_str(at, &format!(" xmlns:{prefix}=\"urn:formshot:undeclared:{prefix}\""));
        scene.warnings.push(format!("{part}: the namespace prefix {prefix:?} is used without a declaration; read by element name"));
    }
    malformed(format!("{part}: too many undeclared namespace prefixes"))
}

fn parse_model(text: &str, part: &str, scene: &mut RawScene, watch: &Watch) -> Result<Model> {
    let fixed;
    let doc = match Document::parse_with_options(text, xml_opts()) {
        Ok(d) => d,
        Err(roxmltree::Error::UnknownNamespace(..)) => {
            fixed = declare_prefixes(text, part, scene)?;
            Document::parse_with_options(&fixed, xml_opts()).map_err(|e| IoError::Malformed(format!("{part}: {e}")))?
        }
        Err(e) => return malformed(format!("{part}: {e}")),
    };
    watch.step(Stage::Reading, 0.4)?;
    let root = doc.root_element();
    if local(&root) != "model" {
        return malformed(format!("{part}: the root element is <{}>, not <model>", local(&root)));
    }
    let mut model = Model::default();
    if let Some(u) = attr(&root, "unit") {
        match unit_of(u.trim()) {
            Some(x) => model.unit = Some(x),
            None => scene.warnings.push(format!("{part}: unknown unit {u:?}; millimetres assumed")),
        }
    }
    if let Some(req) = attr(&root, "requiredextensions") {
        let known: Vec<&str> = root.namespaces().filter(|ns| ns.uri().contains("/material/") || ns.uri().contains("/production/")).filter_map(|ns| ns.name()).collect();
        for prefix in req.split_whitespace().filter(|p| !known.contains(p)) {
            let uri = root.lookup_namespace_uri(Some(prefix)).unwrap_or(prefix);
            scene.warnings.push(format!("{part}: requires the extension {uri}, which is not read; the model may be incomplete"));
        }
    }
    for res in children(root, "resources") {
        for r in res.children().filter(|c| c.is_element() && local(c).ends_with("displayproperties")) {
            read_group(r, part, &mut model, scene)?;
        }
    }
    for res in children(root, "resources") {
        for r in res.children().filter(|c| c.is_element()) {
            if local(&r) != "object" {
                if !local(&r).ends_with("displayproperties") {
                    read_group(r, part, &mut model, scene)?;
                }
                continue;
            }
            let id = index(&r, "id")?.ok_or_else(|| IoError::Malformed(format!("{part}: an object has no id")))?;
            let name = attr(&r, "name").map(str::to_string).filter(|s| !s.trim().is_empty()).unwrap_or_else(|| format!("Object {id}"));
            let kind = attr(&r, "type").unwrap_or("model");
            let skipped = matches!(kind, "support" | "solidsupport");
            let pid = index(&r, "pid")?;
            let pindex = index(&r, "pindex")?.unwrap_or(0);
            let mut obj = Object { name, skipped, pid, pindex, mesh: None, components: Vec::new() };
            if let Some(m) = children(r, "mesh").next() {
                obj.mesh = Some(read_mesh(m, &obj.name, watch)?);
            }
            for cs in children(r, "components") {
                for c in children(cs, "component") {
                    let cid = index(&c, "objectid")?.ok_or_else(|| IoError::Malformed(format!("{part}: a component has no objectid")))?;
                    obj.components.push(Component { path: path_attr(&c), id: cid, transform: transform(&c)? });
                }
            }
            if model.objects.insert(id, obj).is_some() {
                return malformed(format!("{part}: object id {id} is used twice"));
            }
        }
    }
    for b in children(root, "build") {
        for it in children(b, "item") {
            let id = index(&it, "objectid")?.ok_or_else(|| IoError::Malformed(format!("{part}: a build item has no objectid")))?;
            model.build.push(Item { path: path_attr(&it), id, transform: transform(&it)? });
        }
    }
    Ok(model)
}

impl Model {
    fn corner(&self, pid: u32, idx: u32, depth: u32) -> Option<Corner> {
        let i = idx as usize;
        match self.groups.get(&pid)? {
            Group::Base(v) => (i < v.len()).then_some(Corner::Base(pid, idx)),
            Group::Colour(v) => v.get(i).map(|c| Corner::Colour(*c)),
            Group::Tex { uvs, .. } => uvs.get(i).map(|uv| Corner::Tex(pid, *uv)),
            Group::Composite { base, mats, rows } => {
                let Some(Group::Base(b)) = self.groups.get(base) else { return None };
                let mut c = [0.0f32; 4];
                let mut w = 0.0f32;
                for (m, x) in mats.iter().zip(rows.get(i)?) {
                    let bc = b.get(*m as usize)?.colour;
                    for k in 0..4 {
                        c[k] += bc[k] * x.max(0.0);
                    }
                    w += x.max(0.0);
                }
                (w > 0.0).then(|| Corner::Colour(c.map(|v| v / w)))
            }
            Group::Multi { pids, rows } => {
                if depth > 0 {
                    return None;
                }
                self.corner(*pids.first()?, *rows.get(i)?.first()?, depth + 1)
            }
        }
    }
}

fn bucket_of(c: &Corner) -> Bucket {
    match c {
        Corner::None => Bucket::Plain,
        Corner::Base(g, i) => Bucket::Base(*g, *i),
        Corner::Colour(_) => Bucket::Colour,
        Corner::Tex(g, _) => Bucket::Tex(*g),
    }
}

fn buckets(model: &Model, obj: &Object, md: &MeshData, scale: f32, warnings: &mut Vec<String>, watch: &Watch) -> Result<Vec<(Bucket, RawMesh)>> {
    let mut out: Vec<(Bucket, RawMesh)> = Vec::new();
    let mut slot: HashMap<Bucket, usize> = HashMap::new();
    let mut maps: Vec<HashMap<(u32, [u32; 4]), u32>> = Vec::new();
    let mut missing = false;
    for (ti, t) in md.tris.iter().enumerate() {
        watch.poll(ti)?;
        let (pid, p) = match (t.pid, obj.pid) {
            (Some(pid), _) => (Some(pid), t.p.map(|x| Some(x.unwrap_or(obj.pindex)))),
            (None, Some(pid)) => (Some(pid), [Some(obj.pindex); 3]),
            (None, None) => (None, [None; 3]),
        };
        let corners: [Corner; 3] = std::array::from_fn(|k| match (pid, p[k]) {
            (Some(g), Some(i)) => model.corner(g, i, 0).unwrap_or_else(|| {
                missing = true;
                Corner::None
            }),
            _ => Corner::None,
        });
        let b = bucket_of(&corners[0]);
        let s = *slot.entry(b).or_insert_with(|| {
            out.push((b, RawMesh { name: obj.name.clone(), ..Default::default() }));
            maps.push(HashMap::new());
            out.len() - 1
        });
        let mesh = &mut out[s].1;
        for (k, c) in corners.iter().enumerate() {
            let c = if bucket_of(c) == b { c } else { &corners[0] };
            let v = t.v[k];
            let key = match c {
                Corner::Colour(col) => (v, col.map(f32::to_bits)),
                Corner::Tex(_, uv) => (v, [uv.x.to_bits(), uv.y.to_bits(), 0, 0]),
                _ => (v, [0; 4]),
            };
            let next = mesh.positions.len() as u32;
            let id = *maps[s].entry(key).or_insert_with(|| {
                mesh.positions.push(md.verts[v as usize] * scale);
                match c {
                    Corner::Colour(col) => mesh.colours.push(Vec4::from(*col)),
                    Corner::Tex(_, uv) => {
                        if mesh.uvs.is_empty() {
                            mesh.uvs.push(Vec::new());
                        }
                        mesh.uvs[0].push(*uv);
                    }
                    _ => {}
                }
                next
            });
            mesh.indices.push(id);
        }
    }
    if missing {
        warnings.push(format!("{}: some triangles name properties that do not exist; the default material was used", obj.name));
    }
    Ok(out)
}

#[derive(PartialEq, Eq, Hash)]
enum MatKey {
    Base(usize, u32, u32),
    Flat([u32; 4]),
    VertexColours,
    Tex(usize, u32),
}

fn flat_material(name: String, c: [f32; 4]) -> RawMaterial {
    RawMaterial { name, base_colour: [c[0], c[1], c[2]], opacity: c[3].clamp(0.0, 1.0), roughness: 0.4, ..Default::default() }
}

fn hex(c: [f32; 4]) -> String {
    let b = |v: f32| (srgb_encode(v.clamp(0.0, 1.0)) * 255.0).round() as u8;
    format!("#{:02X}{:02X}{:02X}", b(c[0]), b(c[1]), b(c[2]))
}

fn root_part(zip: &Zip) -> String {
    let fallback = "3D/3dmodel.model".to_string();
    let Some(e) = zip.find("_rels/.rels") else { return fallback };
    let Ok(bytes) = zip.read(e, 1 << 24) else { return fallback };
    let text = String::from_utf8_lossy(&bytes);
    let Ok(doc) = Document::parse(&text) else { return fallback };
    doc.descendants()
        .filter(|n| n.is_element() && local(n) == "Relationship")
        .find(|n| attr(n, "Type").is_some_and(|t| t.ends_with("/3dmodel")))
        .and_then(|n| attr(&n, "Target"))
        .map(|t| t.trim_start_matches('/').to_string())
        .unwrap_or(fallback)
}

struct Reader<'z, 'w> {
    zip: Zip<'z>,
    watch: &'w Watch,
    parts: Vec<(String, Model)>,
    meshes: HashMap<(usize, u32), Vec<usize>>,
    mats: HashMap<MatKey, usize>,
    images: HashMap<String, String>,
    scale: f32,
}

impl Reader<'_, '_> {
    fn part(&mut self, path: Option<&str>, from: usize, scene: &mut RawScene) -> Result<usize> {
        let Some(p) = path else { return Ok(from) };
        let p = p.trim_start_matches('/');
        if let Some(i) = self.parts.iter().position(|(n, _)| n.eq_ignore_ascii_case(p)) {
            return Ok(i);
        }
        let e = self.zip.find(p).ok_or_else(|| IoError::Malformed(format!("the package has no part {p}")))?.clone();
        let bytes = self.zip.read(&e, MAX_MODEL_XML)?;
        let text = std::str::from_utf8(&bytes).map_err(|_| IoError::Malformed(format!("{p} is not UTF-8")))?;
        let model = parse_model(text, p, scene, self.watch)?;
        self.parts.push((p.to_string(), model));
        Ok(self.parts.len() - 1)
    }

    fn object_meshes(&mut self, part: usize, id: u32, scene: &mut RawScene) -> Result<Vec<usize>> {
        if let Some(v) = self.meshes.get(&(part, id)) {
            return Ok(v.clone());
        }
        let model = &self.parts[part].1;
        let Some(obj) = model.objects.get(&id) else { return Ok(Vec::new()) };
        let mut out = Vec::new();
        if let (Some(md), false) = (&obj.mesh, obj.skipped) {
            for (b, mut m) in buckets(model, obj, md, self.scale, &mut scene.warnings, self.watch)? {
                let key = match b {
                    Bucket::Plain => None,
                    Bucket::Base(g, i) => Some(MatKey::Base(part, g, i)),
                    Bucket::Tex(g) => match model.groups.get(&g) {
                        Some(Group::Tex { tex, .. }) => Some(MatKey::Tex(part, *tex)),
                        _ => None,
                    },
                    Bucket::Colour => {
                        let first = m.colours.first().copied().unwrap_or(Vec4::ONE);
                        if m.colours.iter().all(|c| *c == first) {
                            m.colours = Vec::new();
                            Some(MatKey::Flat([first.x, first.y, first.z, first.w].map(f32::to_bits)))
                        } else {
                            Some(MatKey::VertexColours)
                        }
                    }
                };
                if let Some(k) = key {
                    let slot = match self.mats.get(&k) {
                        Some(&s) => s,
                        None => {
                            let mut pending: Vec<(usize, TextureSlot)> = Vec::new();
                            let mat = match &k {
                                MatKey::Base(_, g, i) => match model.groups.get(g) {
                                    Some(Group::Base(v)) => {
                                        let base = &v[*i as usize];
                                        let mut mat = flat_material(base.name.clone(), base.colour);
                                        if let Some(d) = base.display {
                                            mat.metallic = d.metallic.clamp(0.0, 1.0);
                                            mat.roughness = d.roughness.clamp(0.0, 1.0);
                                            mat.transmission = d.transmission;
                                            mat.ior = d.ior;
                                        }
                                        mat
                                    }
                                    _ => RawMaterial::default(),
                                },
                                MatKey::Flat(bits) => {
                                    let c = bits.map(f32::from_bits);
                                    flat_material(format!("Colour {}", hex(c)), c)
                                }
                                MatKey::VertexColours => flat_material("Vertex colours".into(), [1.0; 4]),
                                MatKey::Tex(_, t) => {
                                    let mut mat = flat_material("Textured".into(), [1.0; 4]);
                                    match model.textures.get(t) {
                                        Some(tex) => {
                                            let path = tex.path.trim_start_matches('/');
                                            mat.name = path.rsplit('/').next().unwrap_or(path).to_string();
                                            let uri = match self.images.get(path) {
                                                Some(u) => Some(u.clone()),
                                                None => {
                                                    let read = self.zip.find(path).ok_or_else(|| IoError::Malformed(format!("the package has no part {path}"))).and_then(|e| self.zip.read(e, MAX_IMAGE));
                                                    match read {
                                                        Ok(bytes) => {
                                                            let u = scene.add_image(path, bytes);
                                                            self.images.insert(path.to_string(), u.clone());
                                                            Some(u)
                                                        }
                                                        Err(e) => {
                                                            scene.warnings.push(format!("texture {path}: {e}; the texture was skipped"));
                                                            None
                                                        }
                                                    }
                                                }
                                            };
                                            if let Some(uri) = uri {
                                                scene.textures.push(RawTexture { uri, role: TextureRole::BaseColour, uv_set: 0, colour_space: "srgb" });
                                                let ti = scene.textures.len() - 1;
                                                mat.textures.push(ti);
                                                let slot = TextureSlot { wrap: tex.wrap, filter: tex.filter, ..TextureSlot::default() };
                                                pending.push((ti, slot));
                                            }
                                        }
                                        None => scene.warnings.push(format!("texture {t} is not defined")),
                                    }
                                    mat
                                }
                            };
                            scene.materials.push(mat);
                            let mi = scene.materials.len() - 1;
                            for (texture, slot) in pending {
                                scene.extra_mut(mi).slots.push(RawSlot { input: MaterialInput::BaseColor, texture, slot });
                            }
                            self.mats.insert(k, mi);
                            mi
                        }
                    };
                    m.material = Some(slot);
                }
                scene.meshes.push(m);
                out.push(scene.meshes.len() - 1);
            }
        }
        self.meshes.insert((part, id), out.clone());
        Ok(out)
    }

    fn emit(&mut self, part: usize, id: u32, parent: Option<usize>, t: Mat4, stack: &mut Vec<(usize, u32)>, scene: &mut RawScene) -> Result<()> {
        if stack.contains(&(part, id)) {
            return malformed(format!("object {id} contains itself through its components"));
        }
        if stack.len() >= MAX_DEPTH {
            return malformed("components are nested too deeply");
        }
        if scene.nodes.len() >= MAX_NODES {
            return Err(IoError::Unsupported("the build expands to more than a million nodes".into()));
        }
        let (name, skipped, comps) = match self.parts[part].1.objects.get(&id) {
            Some(o) => (o.name.clone(), o.skipped, o.components.iter().map(|c| (c.path.clone(), c.id, c.transform)).collect::<Vec<_>>()),
            None => return malformed(format!("object {id} is referenced but not defined")),
        };
        if skipped {
            scene.warnings.push(format!("{name}: support geometry was skipped"));
            return Ok(());
        }
        if scene.nodes.len().is_multiple_of(256) {
            self.watch.step(Stage::Reading, 0.9)?;
        }
        let meshes = self.object_meshes(part, id, scene)?;
        let mut sc = t;
        sc.m[0][3] *= self.scale;
        sc.m[1][3] *= self.scale;
        sc.m[2][3] *= self.scale;
        let mut node = RawNode::new(name, parent, meshes);
        node.transform = sc;
        scene.nodes.push(node);
        let me = scene.nodes.len() - 1;
        stack.push((part, id));
        for (path, cid, ct) in comps {
            let cp = self.part(path.as_deref(), part, scene)?;
            self.emit(cp, cid, Some(me), ct, stack, scene)?;
        }
        stack.pop();
        Ok(())
    }
}

/// Reads a 3MF package: build items and components become nodes, meshes keep the declared unit, Z is up.
pub fn read_3mf(bytes: &[u8], name: &str, watch: &Watch) -> Result<RawScene> {
    watch.step(Stage::Reading, 0.0)?;
    let zip = Zip::open(bytes)?;
    let root = root_part(&zip);
    let mut scene = RawScene::named(name);
    scene.up_axis = Some(UpAxis::Z);
    let mut r = Reader { zip, watch, parts: Vec::new(), meshes: HashMap::new(), mats: HashMap::new(), images: HashMap::new(), scale: 1.0 };
    let main = r.part(Some(&root), 0, &mut scene)?;
    let (unit, scale) = r.parts[main].1.unit.unwrap_or((LengthUnit::Millimetre, 1.0));
    scene.unit = Some(unit);
    r.scale = scale;
    let items: Vec<(Option<String>, u32, Mat4)> = r.parts[main].1.build.iter().map(|i| (i.path.clone(), i.id, i.transform)).collect();
    if items.is_empty() {
        scene.warnings.push("the 3MF build has no items".into());
    }
    for (path, id, t) in items {
        let p = r.part(path.as_deref(), main, &mut scene)?;
        r.emit(p, id, None, t, &mut Vec::new(), &mut scene)?;
    }
    watch.step(Stage::Reading, 1.0)?;
    Ok(scene)
}
