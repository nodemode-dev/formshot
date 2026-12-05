use super::draft::MapSource;
use fsh_core::{srgb_decode, Rgb};
use fsh_scene::fsh_materials::{ColourSpace, Filter, Wrap};
use fsh_scene::{Channel, UvTransform};
use roxmltree::{Document, Node};
use std::cell::RefCell;
use std::collections::BTreeMap;
use std::path::{Component, Path, PathBuf};

const MAX_DEPTH: usize = 32;

/// A parsed input value; colours are linear Rec.709 whatever colour space the document wrote them in.
#[derive(Clone, Debug, PartialEq)]
pub(super) enum Val {
    Num(Vec<f32>),
    Bool(bool),
    Text(String),
}

/// An image reached from an input through the simple nodes FormShot follows.
#[derive(Clone, Debug, PartialEq)]
pub(super) struct Image {
    pub source: MapSource,
    pub file: String,
    pub colour: bool,
    pub colour_space: ColourSpace,
    pub channel: Channel,
    pub uv_set: u32,
    pub transform: UvTransform,
    pub wrap: Wrap,
    pub filter: Filter,
    pub factor: Option<Vec<f32>>,
    pub normal: Option<f32>,
    pub outside: bool,
    pub notes: Vec<String>,
}

/// What drives a shader input.
#[derive(Clone, Debug, PartialEq)]
pub(super) enum Bound {
    Value(Val),
    Image(Box<Image>),
    Broken(String),
}

enum Traced {
    Value(Val),
    Image(Box<Image>),
}

/// A MaterialX document with its folder, indexed for following connections.
pub(super) struct Doc<'a, 'i> {
    pub root: Node<'a, 'i>,
    top: BTreeMap<&'a str, Node<'a, 'i>>,
    graphs: BTreeMap<&'a str, Node<'a, 'i>>,
    folder: PathBuf,
    pub warnings: RefCell<Vec<String>>,
}

fn is_port(n: &Node) -> bool {
    matches!(n.tag_name().name(), "input" | "output" | "parameter" | "token")
}

fn child<'a, 'i>(scope: Node<'a, 'i>, name: &str) -> Option<Node<'a, 'i>> {
    scope.children().find(|c| c.is_element() && !is_port(c) && c.attribute("name") == Some(name))
}

fn port<'a, 'i>(node: Node<'a, 'i>, tag: &str, name: &str) -> Option<Node<'a, 'i>> {
    node.children().find(|c| c.is_element() && c.tag_name().name() == tag && c.attribute("name") == Some(name))
}

fn nearest<'a>(n: Node<'a, '_>, attr: &str) -> Option<&'a str> {
    n.ancestors().filter(|a| a.is_element()).find_map(|a| a.attribute(attr)).filter(|v| !v.trim().is_empty())
}

fn parse_numbers(s: &str) -> Option<Vec<f32>> {
    let v: Option<Vec<f32>> = s.split(',').map(|t| t.trim().parse::<f32>().ok().filter(|x| x.is_finite())).collect();
    v.filter(|v| !v.is_empty())
}

fn lexical(p: &Path) -> PathBuf {
    let mut out = PathBuf::new();
    for c in p.components() {
        match c {
            Component::ParentDir => {
                if !out.pop() {
                    out.push("..");
                }
            }
            Component::CurDir => {}
            other => out.push(other.as_os_str()),
        }
    }
    out
}

fn wrap_of(mode: Option<&str>) -> Wrap {
    match mode.unwrap_or("periodic") {
        "clamp" | "constant" => Wrap::Clamp,
        "mirror" => Wrap::Mirror,
        _ => Wrap::Repeat,
    }
}

/// A `place2d` (pivot, scale, rotation in degrees, offset, operation order) as a slot transform. MaterialX rotates
/// clockwise, FormShot counter-clockwise, so the angle changes sign.
fn place2d(pivot: [f32; 2], scale: [f32; 2], degrees: f32, offset: [f32; 2], order: i32, notes: &mut Vec<String>) -> UvTransform {
    let s = scale.map(|v| if v.abs() > 1.0e-8 { 1.0 / v } else { 1.0 });
    if scale.iter().any(|v| v.abs() <= 1.0e-8) {
        notes.push("a texture placement scale of 0 was read as 1".into());
    }
    let r = -degrees.to_radians();
    let (sn, cs) = r.sin_cos();
    let rot = |v: [f32; 2]| [cs * v[0] - sn * v[1], sn * v[0] + cs * v[1]];
    let o = if order == 1 {
        if r != 0.0 && (scale[0] - scale[1]).abs() > 1.0e-6 {
            notes.push("a placement that scales unevenly after rotating was read as scaling before rotating".into());
        }
        let q = rot([(pivot[0] + offset[0]) * s[0], (pivot[1] + offset[1]) * s[1]]);
        [pivot[0] - q[0], pivot[1] - q[1]]
    } else {
        let q = rot([pivot[0] * s[0], pivot[1] * s[1]]);
        [pivot[0] - offset[0] - q[0], pivot[1] - offset[1] - q[1]]
    };
    UvTransform { offset: o, scale: s, rotation: r, ..UvTransform::default() }
}

fn then(first: UvTransform, second: UvTransform, notes: &mut Vec<String>) -> UvTransform {
    if first.is_identity() {
        return second;
    }
    if second.is_identity() {
        return first;
    }
    if first.rotation != 0.0 || second.rotation != 0.0 {
        notes.push("two texture placements with rotation were combined without the inner one's rotation".into());
    }
    UvTransform {
        offset: [first.offset[0] * second.scale[0] + second.offset[0], first.offset[1] * second.scale[1] + second.offset[1]],
        scale: [first.scale[0] * second.scale[0], first.scale[1] * second.scale[1]],
        rotation: second.rotation,
        ..UvTransform::default()
    }
}

impl<'a, 'i> Doc<'a, 'i> {
    pub fn new(doc: &'a Document<'i>, folder: &Path) -> Self {
        let root = doc.root_element();
        let mut top = BTreeMap::new();
        let mut graphs = BTreeMap::new();
        for c in root.children().filter(|c| c.is_element()) {
            if let Some(name) = c.attribute("name") {
                if c.tag_name().name() == "nodegraph" {
                    graphs.insert(name, c);
                } else if !is_port(&c) {
                    top.insert(name, c);
                }
            }
        }
        Self { root, top, graphs, folder: folder.to_path_buf(), warnings: RefCell::new(Vec::new()) }
    }

    pub fn top(&self, name: &str) -> Option<Node<'a, 'i>> {
        self.top.get(name).copied()
    }

    /// Top-level elements in document order.
    pub fn elements(&self) -> impl Iterator<Item = Node<'a, 'i>> + '_ {
        self.root.children().filter(|c| c.is_element())
    }

    fn warn(&self, w: String) {
        let mut list = self.warnings.borrow_mut();
        if !list.contains(&w) {
            list.push(w);
        }
    }

    fn colour_to_rec709(&self, at: Node, v: Vec<f32>) -> Vec<f32> {
        let space = nearest(at, "colorspace").unwrap_or("lin_rec709");
        let rgb = [v[0], v.get(1).copied().unwrap_or(v[0]), v.get(2).copied().unwrap_or(v[0])];
        let out = match space {
            "lin_rec709" | "lin_srgb" | "linear" | "" => rgb,
            "srgb_texture" | "srgb" => rgb.map(srgb_decode),
            "g22_rec709" => rgb.map(|c| c.max(0.0).powf(2.2)),
            "g18_rec709" => rgb.map(|c| c.max(0.0).powf(1.8)),
            "acescg" | "lin_ap1" | "lin_ap1_scene" => Rgb::new(rgb[0], rgb[1], rgb[2]).to_linear_srgb(),
            other => {
                self.warn(format!("colour space {other:?} is not one FormShot converts; its colours were read as linear Rec.709"));
                rgb
            }
        };
        let mut v = v;
        if v.len() < 3 {
            v = out.to_vec();
        } else {
            v[..3].copy_from_slice(&out);
        }
        v
    }

    /// The value an input element writes, converted to linear Rec.709 when it is a colour.
    pub fn value(&self, input: Node) -> Option<Val> {
        let raw = input.attribute("value")?;
        let ty = input.attribute("type").unwrap_or("");
        Some(match ty {
            "boolean" => Val::Bool(raw.trim().eq_ignore_ascii_case("true") || raw.trim() == "1"),
            "string" | "filename" => Val::Text(raw.to_string()),
            "color3" | "color4" => Val::Num(self.colour_to_rec709(input, parse_numbers(raw)?)),
            _ => match parse_numbers(raw) {
                Some(v) => Val::Num(v),
                None => Val::Text(raw.to_string()),
            },
        })
    }

    fn scope_of(input: Node<'a, 'i>) -> Option<Node<'a, 'i>> {
        input.parent_element()?.parent_element()
    }

    /// What an input of a shader or node is: a value, an image, or a connection FormShot cannot follow.
    pub fn bound(&self, input: Node<'a, 'i>) -> Option<Bound> {
        match self.trace_input(input, 0) {
            Ok(None) => None,
            Ok(Some(Traced::Value(v))) => Some(Bound::Value(v)),
            Ok(Some(Traced::Image(i))) => Some(Bound::Image(i)),
            Err(e) => Some(Bound::Broken(e)),
        }
    }

    fn trace_input(&self, input: Node<'a, 'i>, depth: usize) -> Result<Option<Traced>, String> {
        if depth > MAX_DEPTH {
            return Err("a chain of nodes too deep to follow".into());
        }
        if let Some(g) = input.attribute("nodegraph") {
            let graph = self.graphs.get(g).copied().ok_or_else(|| format!("missing node graph \"{g}\""))?;
            let out = match input.attribute("output") {
                Some(o) => port(graph, "output", o).ok_or_else(|| format!("node graph \"{g}\" has no output \"{o}\""))?,
                None => graph
                    .children()
                    .find(|c| c.is_element() && c.tag_name().name() == "output")
                    .ok_or_else(|| format!("node graph \"{g}\" has no output"))?,
            };
            return self.trace_output(graph, out, depth + 1);
        }
        if let Some(n) = input.attribute("nodename") {
            let scope = Self::scope_of(input).ok_or_else(|| format!("node \"{n}\" outside any scope"))?;
            let node = child(scope, n).ok_or_else(|| format!("missing node \"{n}\""))?;
            return self.trace_node(node, input.attribute("output"), depth + 1).map(Some);
        }
        if let Some(i) = input.attribute("interfacename") {
            let graph = Self::scope_of(input).ok_or_else(|| format!("interface input \"{i}\" outside a node graph"))?;
            return match port(graph, "input", i) {
                Some(gi) => self.trace_input(gi, depth + 1),
                None => Ok(None),
            };
        }
        Ok(self.value(input).map(Traced::Value))
    }

    fn trace_output(&self, graph: Node<'a, 'i>, out: Node<'a, 'i>, depth: usize) -> Result<Option<Traced>, String> {
        if let Some(n) = out.attribute("nodename") {
            let node = child(graph, n).ok_or_else(|| format!("missing node \"{n}\""))?;
            return self.trace_node(node, out.attribute("output"), depth + 1).map(Some);
        }
        if let Some(i) = out.attribute("interfacename") {
            return match port(graph, "input", i) {
                Some(gi) => self.trace_input(gi, depth + 1),
                None => Ok(None),
            };
        }
        Ok(self.value(out).map(Traced::Value))
    }

    fn input_of(&self, node: Node<'a, 'i>, name: &str, depth: usize) -> Result<Option<Traced>, String> {
        match port(node, "input", name) {
            Some(i) => self.trace_input(i, depth + 1),
            None => Ok(None),
        }
    }

    fn numbers_of(&self, node: Node<'a, 'i>, name: &str, depth: usize) -> Result<Option<Vec<f32>>, String> {
        match self.input_of(node, name, depth)? {
            Some(Traced::Value(Val::Num(v))) => Ok(Some(v)),
            Some(Traced::Value(_)) | None => Ok(None),
            Some(Traced::Image(_)) => Err(format!("an image driving \"{name}\" of {}", describe(node))),
        }
    }

    fn text_of(&self, node: Node<'a, 'i>, name: &str, depth: usize) -> Option<String> {
        match self.input_of(node, name, depth) {
            Ok(Some(Traced::Value(Val::Text(t)))) => Some(t),
            _ => None,
        }
    }

    fn trace_node(&self, node: Node<'a, 'i>, output: Option<&str>, depth: usize) -> Result<Traced, String> {
        if depth > MAX_DEPTH {
            return Err("a chain of nodes too deep to follow".into());
        }
        let category = node.tag_name().name();
        match category {
            "image" | "tiledimage" | "gltf_image" | "gltf_colorimage" | "gltf_normalmap" => self.image(node, output, depth),
            "normalmap" => {
                let Some(Traced::Image(mut img)) = self.input_of(node, "in", depth)? else {
                    return Err(format!("{} without an image", describe(node)));
                };
                let strength = self.numbers_of(node, "scale", depth)?.map(|v| v[0]).unwrap_or(1.0);
                if let Some(space) = self.text_of(node, "space", depth).filter(|s| s != "tangent") {
                    img.notes.push(format!("{} reads {space} space normals, which were read as tangent space", describe(node)));
                }
                img.normal = Some(strength);
                Ok(Traced::Image(img))
            }
            "separate2" | "separate3" | "separate4" | "extract" => {
                let Some(Traced::Image(mut img)) = self.input_of(node, "in", depth)? else {
                    return Err(format!("{} without an image", describe(node)));
                };
                let channel = if category == "extract" {
                    match self.numbers_of(node, "index", depth)?.map(|v| v[0] as i32).unwrap_or(0) {
                        0 => Channel::R,
                        1 => Channel::G,
                        2 => Channel::B,
                        3 => Channel::A,
                        i => return Err(format!("{} with index {i}", describe(node))),
                    }
                } else {
                    match output.unwrap_or("") {
                        "outx" | "outr" => Channel::R,
                        "outy" | "outg" => Channel::G,
                        "outz" | "outb" => Channel::B,
                        "outw" | "outa" => Channel::A,
                        o => return Err(format!("{} output \"{o}\"", describe(node))),
                    }
                };
                if img.channel != Channel::Rgb || img.normal.is_some() || img.factor.is_some() {
                    return Err(format!("{} after another channel, factor or normal map node", describe(node)));
                }
                img.channel = channel;
                Ok(Traced::Image(img))
            }
            "multiply" => {
                let a = self.input_of(node, "in1", depth)?;
                let b = self.input_of(node, "in2", depth)?;
                let (mut img, k) = match (a, b) {
                    (Some(Traced::Image(i)), Some(Traced::Value(Val::Num(k)))) | (Some(Traced::Value(Val::Num(k))), Some(Traced::Image(i))) => (i, k),
                    (Some(Traced::Image(i)), None) | (None, Some(Traced::Image(i))) => (i, vec![1.0]),
                    _ => return Err(format!("{} that does not scale one image by a constant", describe(node))),
                };
                if img.factor.is_some() || img.normal.is_some() {
                    return Err(format!("{} after another factor or normal map node", describe(node)));
                }
                img.factor = Some(k);
                Ok(Traced::Image(img))
            }
            "dot" | "convert" => match self.input_of(node, "in", depth)? {
                Some(t) => Ok(t),
                None => Err(format!("{} with nothing connected", describe(node))),
            },
            "constant" => match self.input_of(node, "value", depth)? {
                Some(t) => Ok(t),
                None => Err(format!("{} without a value", describe(node))),
            },
            _ => Err(describe(node)),
        }
    }

    fn resolve_file(&self, file_input: Node, value: &str, notes: &mut Vec<String>) -> (MapSource, bool) {
        let prefix = nearest(file_input, "fileprefix").unwrap_or("");
        let mut written = format!("{prefix}{value}").replace('\\', "/");
        for (token, tile) in [("<UDIM>", "1001"), ("<UVTILE>", "u1_v1")] {
            if written.contains(token) {
                written = written.replace(token, tile);
                notes.push(format!("{value}: a tiled image; only tile {tile} is used"));
            }
        }
        let p = Path::new(&written);
        let joined = if p.is_absolute() { p.to_path_buf() } else { lexical(&self.folder.join(p)) };
        let full = joined.canonicalize().unwrap_or(joined);
        let base = self.folder.canonicalize().unwrap_or_else(|_| self.folder.clone());
        let outside = !full.starts_with(&base);
        (MapSource::File(full), outside)
    }

    fn image(&self, node: Node<'a, 'i>, output: Option<&str>, depth: usize) -> Result<Traced, String> {
        let category = node.tag_name().name();
        let file_input = port(node, "input", "file").ok_or_else(|| format!("{} without a file", describe(node)))?;
        let file = match self.trace_input(file_input, depth + 1)? {
            Some(Traced::Value(Val::Text(t))) if !t.trim().is_empty() => t,
            _ => return Err(format!("{} without a file", describe(node))),
        };
        let mut notes = Vec::new();
        let (source, outside) = self.resolve_file(file_input, file.trim(), &mut notes);
        let ty = node.attribute("type").unwrap_or("color3");
        let colour = matches!(ty, "color3" | "color4" | "multioutput") && category != "gltf_normalmap";
        let colour_space = if colour {
            match file_input.attribute("colorspace").or_else(|| nearest(node, "colorspace")).unwrap_or("lin_rec709") {
                "srgb_texture" | "srgb" | "g22_rec709" | "g18_rec709" => ColourSpace::Srgb,
                "acescg" | "lin_ap1" | "lin_ap1_scene" => ColourSpace::Acescg,
                "raw" | "none" | "data" => ColourSpace::Data,
                "lin_rec709" | "lin_srgb" | "linear" | "" => ColourSpace::Linear,
                other => {
                    notes.push(format!("{file}: colour space {other:?} was read as linear Rec.709"));
                    ColourSpace::Linear
                }
            }
        } else {
            ColourSpace::Data
        };
        let channel = match (category, output) {
            ("gltf_colorimage", Some("outa")) => Channel::A,
            _ => Channel::Rgb,
        };
        let mut uv_set = 0;
        let mut transform = UvTransform::default();
        match port(node, "input", "texcoord") {
            Some(tc) if tc.attribute("nodename").is_some() || tc.attribute("nodegraph").is_some() => {
                transform = self.texcoord(tc, &mut uv_set, &mut notes, depth)?;
            }
            _ => {}
        }
        let num2 = |name: &str, default: [f32; 2]| -> Result<[f32; 2], String> {
            Ok(self.numbers_of(node, name, depth)?.map(|v| [v[0], v.get(1).copied().unwrap_or(v[0])]).unwrap_or(default))
        };
        let own = match category {
            "tiledimage" => {
                let tiling = num2("uvtiling", [1.0, 1.0])?;
                let offset = num2("uvoffset", [0.0, 0.0])?;
                let image_size = num2("realworldimagesize", [1.0, 1.0])?;
                let tile_size = num2("realworldtilesize", [1.0, 1.0])?;
                let k = [0, 1].map(|i| if image_size[i].abs() > 1.0e-8 { tile_size[i] / image_size[i] } else { 1.0 });
                UvTransform { scale: [tiling[0] * k[0], tiling[1] * k[1]], offset: [0.0 - offset[0] * k[0], 0.0 - offset[1] * k[1]], ..UvTransform::default() }
            }
            "gltf_image" | "gltf_colorimage" | "gltf_normalmap" => {
                let pivot = num2("pivot", [0.0, 1.0])?;
                let scale = num2("scale", [1.0, 1.0])?;
                let rotate = self.numbers_of(node, "rotate", depth)?.map(|v| v[0]).unwrap_or(0.0);
                let offset = num2("offset", [0.0, 0.0])?;
                let inv = scale.map(|v| if v.abs() > 1.0e-8 { 1.0 / v } else { 1.0 });
                place2d(pivot, inv, -rotate, [-offset[0], -offset[1]], 0, &mut notes)
            }
            _ => UvTransform::default(),
        };
        transform = then(transform, own, &mut notes);
        let (u, v) = if category == "tiledimage" {
            (None, None)
        } else {
            (self.text_of(node, "uaddressmode", depth), self.text_of(node, "vaddressmode", depth))
        };
        if u != v {
            notes.push(format!("{file}: wraps differently along u and v; its u wrapping is used for both"));
        }
        let filter = match self.text_of(node, "filtertype", depth).as_deref() {
            Some("closest") => Filter::Nearest,
            _ => Filter::Trilinear,
        };
        let normal = (category == "gltf_normalmap").then_some(1.0);
        Ok(Traced::Image(Box::new(Image {
            source,
            file,
            colour,
            colour_space,
            channel,
            uv_set,
            transform,
            wrap: wrap_of(u.as_deref()),
            filter,
            factor: None,
            normal,
            outside,
            notes,
        })))
    }

    fn texcoord(&self, input: Node<'a, 'i>, uv_set: &mut u32, notes: &mut Vec<String>, depth: usize) -> Result<UvTransform, String> {
        if depth > MAX_DEPTH {
            return Err("a chain of texture placements too deep to follow".into());
        }
        let scope = Self::scope_of(input).ok_or("texture coordinates outside any scope")?;
        let node = match (input.attribute("nodename"), input.attribute("nodegraph")) {
            (Some(n), _) => child(scope, n).ok_or_else(|| format!("missing node \"{n}\""))?,
            _ => {
                notes.push("texture coordinates from a node graph were read as the first uv set".into());
                return Ok(UvTransform::default());
            }
        };
        match node.tag_name().name() {
            "texcoord" => {
                *uv_set = self.numbers_of(node, "index", depth)?.map(|v| v[0].max(0.0) as u32).unwrap_or(0).min(3);
                Ok(UvTransform::default())
            }
            "place2d" => {
                if let Some(tc) = port(node, "input", "texcoord").filter(|t| t.attribute("nodename").is_some()) {
                    let inner = self.texcoord(tc, uv_set, notes, depth + 1)?;
                    if !inner.is_identity() {
                        notes.push("nested texture placements were read as the outer one".into());
                    }
                }
                let v2 = |name: &str, d: [f32; 2]| -> Result<[f32; 2], String> {
                    Ok(self.numbers_of(node, name, depth)?.map(|v| [v[0], v.get(1).copied().unwrap_or(v[0])]).unwrap_or(d))
                };
                let rotate = self.numbers_of(node, "rotate", depth)?.map(|v| v[0]).unwrap_or(0.0);
                let order = self.numbers_of(node, "operationorder", depth)?.map(|v| v[0] as i32).unwrap_or(0);
                Ok(place2d(v2("pivot", [0.0, 0.0])?, v2("scale", [1.0, 1.0])?, rotate, v2("offset", [0.0, 0.0])?, order, notes))
            }
            other => {
                notes.push(format!("texture coordinates from a {other} node were read as the first uv set"));
                Ok(UvTransform::default())
            }
        }
    }
}

/// `<category> node "<name>"` for messages.
pub(super) fn describe(node: Node) -> String {
    format!("{} node \"{}\"", node.tag_name().name(), node.attribute("name").unwrap_or("?"))
}
