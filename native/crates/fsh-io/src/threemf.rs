use crate::error::{malformed, IoError, Result};
use crate::raw::{RawMesh, RawNode, RawScene, UpAxis};
use crate::watch::{Stage, Watch};
use crate::zip::{is_zip, Zip};
use fsh_core::{LengthUnit, Mat4, Vec3};
use roxmltree::{Document, Node, ParsingOptions};
use std::collections::HashMap;

const MAX_MODEL_XML: u64 = 1 << 31;
const MAX_NODES: usize = 1 << 20;
const MAX_DEPTH: usize = 64;

/// True for a ZIP package that holds a 3MF model part.
pub fn is_3mf(bytes: &[u8]) -> bool {
    is_zip(bytes)
        && Zip::open(bytes)
            .map(|z| z.entries.iter().any(|e| e.name.to_ascii_lowercase().ends_with(".model")))
            .unwrap_or(false)
}

struct Tri {
    v: [u32; 3],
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
            out.tris.push(Tri { v });
        }
    }
    Ok(out)
}

fn parse_model(text: &str, part: &str, scene: &mut RawScene, watch: &Watch) -> Result<Model> {
    let opts = ParsingOptions { allow_dtd: false, ..ParsingOptions::default() };
    let doc = Document::parse_with_options(text, opts).map_err(|e| IoError::Malformed(format!("{part}: {e}")))?;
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
        for r in res.children().filter(|c| c.is_element()) {
            if local(&r) != "object" {
                continue;
            }
            let id = index(&r, "id")?.ok_or_else(|| IoError::Malformed(format!("{part}: an object has no id")))?;
            let name = attr(&r, "name").map(str::to_string).filter(|s| !s.trim().is_empty()).unwrap_or_else(|| format!("Object {id}"));
            let kind = attr(&r, "type").unwrap_or("model");
            let skipped = matches!(kind, "support" | "solidsupport");
            let mut obj = Object { name, skipped, mesh: None, components: Vec::new() };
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
        let Some(obj) = self.parts[part].1.objects.get(&id) else { return Ok(Vec::new()) };
        let mut out = Vec::new();
        if let (Some(md), false) = (&obj.mesh, obj.skipped) {
            if !md.tris.is_empty() {
                let mut m = RawMesh { name: obj.name.clone(), ..Default::default() };
                m.positions = md.verts.iter().map(|p| *p * self.scale).collect();
                m.indices = md.tris.iter().flat_map(|t| t.v).collect();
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
        if scene.nodes.len() % 256 == 0 {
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
    let mut r = Reader { zip, watch, parts: Vec::new(), meshes: HashMap::new(), scale: 1.0 };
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
