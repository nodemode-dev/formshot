use super::archive::{children, children_lossy, Chunk, Cursor, Uuid, TC_CLASS, TC_COMMENT, TC_EOF, TC_IDEF_RECORD, TC_IDEF_TABLE, TC_LAYER_RECORD, TC_LAYER_TABLE, TC_LIGHT_RECORD, TC_LIGHT_TABLE, TC_MATERIAL_RECORD, TC_MATERIAL_TABLE, TC_OBJECT_ATTRIBUTES, TC_OBJECT_RECORD, TC_OBJECT_TABLE, TC_OBJECT_TYPE, TC_PROPERTIES_TABLE, TC_SETTINGS_TABLE};
use super::geometry::{class_object, read_geometry, Geometry, CLASS_BREP, CLASS_EXTRUSION, CLASS_SUBD};
use super::tables::{read_attributes, read_idef, read_layer, read_material, read_properties, read_settings, Archive, Attributes, Idef, Layer, Material};
use crate::error::{IoError, Result};
use crate::obj::roughness_from_phong;
use crate::{RawMaterial, RawMesh, RawNode, RawScene, Stage, UpAxis, Watch};
use fsh_core::{srgb_decode, Mat4};
use std::collections::{BTreeMap, HashMap};

const MAX_DEPTH: usize = 32;
const MAX_LAYER_DEPTH: usize = 128;
const MAX_NODES: usize = 1_000_000;

/// What an object record held.
enum Geom {
    Mesh(usize, &'static str),
    Instance(Uuid, Mat4),
    None,
}

struct Object {
    attrs: Attributes,
    geom: Geom,
}

/// The material and display colour an object passes to the objects of a block it places.
#[derive(Clone, Copy)]
struct Context {
    material: Option<usize>,
    colour: [u8; 3],
}

struct Builder {
    archive: Archive,
    layers: Vec<Layer>,
    layer_by_index: HashMap<i32, usize>,
    layer_by_id: HashMap<Uuid, usize>,
    layer_node: Vec<Option<usize>>,
    materials: Vec<Material>,
    material_by_index: HashMap<i32, usize>,
    idefs: HashMap<Uuid, Idef>,
    objects: Vec<Object>,
    object_by_id: HashMap<Uuid, usize>,
    pool: Vec<RawMesh>,
    pool_home: Vec<Option<usize>>,
    mesh_by_key: HashMap<(usize, Option<usize>), usize>,
    scene_material: HashMap<usize, usize>,
    colour_material: HashMap<[u8; 3], usize>,
    skipped: BTreeMap<Kind, usize>,
    damaged: BTreeMap<&'static str, usize>,
    no_mesh: BTreeMap<Kind, usize>,
    partial: usize,
    hidden: usize,
    hidden_layer: usize,
    missing_members: usize,
    deep: bool,
    capped: bool,
    scene: RawScene,
}

/// The top level chunks; a table cut short by the end of the file keeps what is there, and the flag says so.
fn top_chunks<'a>(c: &mut Cursor<'a>) -> Result<(Vec<Chunk<'a>>, bool)> {
    let mut out = Vec::new();
    let head = if c.big { 12 } else { 8 };
    let mut eof = false;
    while c.left() >= head {
        let at = c.pos;
        match c.chunk() {
            Ok(ch) => {
                eof = ch.tc == TC_EOF;
                out.push(ch);
                if eof {
                    break;
                }
            }
            Err(e) => {
                c.pos = at;
                let tc = c.u32()?;
                if tc & 0xFFFF_0000 != 0x1000_0000 || out.is_empty() {
                    return Err(e);
                }
                c.skip(head - 4, "a table header")?;
                let body = &c.data[c.pos..];
                out.push(Chunk { tc, value: body.len() as i64, body, crc: None });
                return Ok((out, true));
            }
        }
    }
    Ok((out, !eof))
}

/// Reads the archive version from the start section ("3D Geometry File Format" and a right aligned number).
fn start_version(bytes: &[u8]) -> Result<u32> {
    let digits = std::str::from_utf8(&bytes[24..32]).map_err(|_| IoError::Malformed("the 3DM start section is damaged".into()))?;
    let v: u32 = digits.trim().parse().map_err(|_| IoError::Malformed("the 3DM start section has no version number".into()))?;
    Ok(v)
}

pub fn read(bytes: &[u8], name: &str, watch: &Watch) -> Result<RawScene> {
    watch.step(Stage::Reading, 0.0)?;
    let version = start_version(bytes)?;
    if version < 5 {
        return Err(IoError::Unsupported(format!(
            "3DM version {version}: FormShot reads versions 5 to 8; open the file in Rhino and save it again"
        )));
    }
    let big = version >= 50;
    let mut c = Cursor::new(&bytes[32..], big);
    let (chunks, cut) = top_chunks(&mut c)?;
    if chunks.first().map(|ch| ch.tc) != Some(TC_COMMENT) {
        return Err(IoError::Malformed("the 3DM start section has no comment block".into()));
    }
    if !chunks.iter().any(|ch| ch.tc == TC_OBJECT_TABLE) {
        return Err(IoError::Malformed("the 3DM file has no object table (it may be cut short)".into()));
    }
    let mut b = Builder {
        archive: Archive { version, opennurbs: 0 },
        layers: Vec::new(),
        layer_by_index: HashMap::new(),
        layer_by_id: HashMap::new(),
        layer_node: Vec::new(),
        materials: Vec::new(),
        material_by_index: HashMap::new(),
        idefs: HashMap::new(),
        objects: Vec::new(),
        object_by_id: HashMap::new(),
        pool: Vec::new(),
        pool_home: Vec::new(),
        mesh_by_key: HashMap::new(),
        scene_material: HashMap::new(),
        colour_material: HashMap::new(),
        skipped: BTreeMap::new(),
        damaged: BTreeMap::new(),
        no_mesh: BTreeMap::new(),
        partial: 0,
        hidden: 0,
        hidden_layer: 0,
        missing_members: 0,
        deep: false,
        capped: false,
        scene: RawScene::named(name),
    };
    if version > 80 {
        b.scene.warnings.push(format!("3DM version {version} is newer than this reader (5 to 8); parts may be missing"));
    }
    if cut {
        b.scene.warnings.push("the 3DM file is cut short (it has no end mark); what was there was read".into());
    }
    let mut units = None;
    for ch in &chunks {
        match ch.tc {
            TC_PROPERTIES_TABLE => b.archive.opennurbs = read_properties(ch.body, big).unwrap_or(0),
            TC_SETTINGS_TABLE => units = read_settings(ch.body, big).unwrap_or(None),
            _ => {}
        }
    }
    for ch in &chunks {
        match ch.tc {
            TC_MATERIAL_TABLE => b.read_table(ch.body, TC_MATERIAL_RECORD, "material", watch)?,
            TC_LAYER_TABLE => b.read_table(ch.body, TC_LAYER_RECORD, "layer", watch)?,
            TC_IDEF_TABLE => b.read_table(ch.body, TC_IDEF_RECORD, "block definition", watch)?,
            TC_OBJECT_TABLE => b.read_objects(ch.body, watch)?,
            TC_LIGHT_TABLE => {
                let n = children_lossy(ch.body, big).0.iter().filter(|r| r.tc == TC_LIGHT_RECORD).count();
                if n > 0 {
                    b.scene.warnings.push(format!("{} skipped (FormShot does not read 3DM lights yet)", counted(n, ("light", "lights"))));
                }
            }
            _ => {}
        }
    }
    b.scene.up_axis = Some(UpAxis::Z);
    let mut scale = 1.0;
    match units.as_ref().and_then(|u| u.to_formshot()) {
        Some((unit, s, label)) => {
            b.scene.unit = Some(unit);
            scale = s;
            if s != 1.0 {
                b.scene.warnings.push(format!("the model is in {label}; it was scaled to {}", unit_name(unit)));
            }
        }
        None if units.as_ref().is_some_and(|u| u.system != 0) => {
            b.scene.warnings.push("the model uses a unit FormShot does not know; no unit was set".into());
        }
        None => {}
    }
    b.apply_scale(scale);
    b.build(watch)?;
    b.report();
    watch.step(Stage::Reading, 1.0)?;
    if b.scene.meshes.is_empty() && (!b.damaged.is_empty() || cut) {
        return Err(IoError::Malformed("the 3DM file is damaged or cut short, and none of its objects could be read".into()));
    }
    Ok(b.scene)
}

fn unit_name(u: fsh_core::LengthUnit) -> &'static str {
    match u {
        fsh_core::LengthUnit::Millimetre => "millimetres",
        fsh_core::LengthUnit::Centimetre => "centimetres",
        fsh_core::LengthUnit::Metre => "metres",
        fsh_core::LengthUnit::Inch => "inches",
        fsh_core::LengthUnit::Foot => "feet",
        fsh_core::LengthUnit::Unspecified => "no unit",
    }
}

/// A kind of object in warnings: its singular and plural names.
type Kind = (&'static str, &'static str);

fn kind_of_type(t: i64) -> Kind {
    match t {
        1 => ("point", "points"),
        2 => ("point cloud", "point clouds"),
        4 => ("curve", "curves"),
        8 => ("surface", "surfaces"),
        0x10 => ("polysurface", "polysurfaces"),
        0x20 => ("mesh", "meshes"),
        0x100 => ("light", "lights"),
        0x200 => ("annotation", "annotations"),
        0x1000 => ("block instance", "block instances"),
        0x2000 => ("text dot", "text dots"),
        0x8000 => ("detail view", "detail views"),
        0x10000 => ("hatch", "hatches"),
        0x20000 => ("morph control", "morph controls"),
        0x40000 => ("SubD object", "SubD objects"),
        0x0800_0000 => ("cage", "cages"),
        0x2000_0000 => ("clipping plane", "clipping planes"),
        0x4000_0000 => ("extrusion", "extrusions"),
        _ => ("object of another kind", "objects of other kinds"),
    }
}

/// "1 curve was" or "3 curves were".
fn counted(n: usize, k: Kind) -> String {
    if n == 1 {
        format!("1 {} was", k.0)
    } else {
        format!("{n} {} were", k.1)
    }
}

impl Builder {
    fn read_table(&mut self, body: &[u8], record: u32, what: &'static str, watch: &Watch) -> Result<()> {
        let big = self.archive.version >= 50;
        let (recs, damaged) = children_lossy(body, big);
        if damaged {
            *self.damaged.entry(what).or_default() += 1;
        }
        for (i, r) in recs.iter().enumerate() {
            watch.poll(i)?;
            if r.tc != record {
                continue;
            }
            match self.read_record(r, record, i, big) {
                Ok(()) => {}
                Err(IoError::Cancelled) => return Err(IoError::Cancelled),
                Err(_) => *self.damaged.entry(what).or_default() += 1,
            }
        }
        Ok(())
    }

    fn read_record(&mut self, r: &Chunk<'_>, record: u32, order: usize, big: bool) -> Result<()> {
        if !r.container_ok(big) {
            return Err(IoError::Malformed("checksum".into()));
        }
        let mut c = Cursor::new(r.body, big);
        let class = c.expect(TC_CLASS, "a table record")?;
        let Some(obj) = class_object(class)? else { return Ok(()) };
        let mut d = obj.data;
        match record {
            TC_LAYER_RECORD => {
                let l = read_layer(&mut d, &self.archive, self.layers.len())?;
                let i = self.layers.len();
                self.layer_by_index.entry(l.index).or_insert(i);
                if !l.id.is_nil() {
                    self.layer_by_id.entry(l.id).or_insert(i);
                }
                self.layers.push(l);
                self.layer_node.push(None);
            }
            TC_MATERIAL_RECORD => {
                let m = read_material(&obj, &self.archive, order)?;
                let i = self.materials.len();
                self.material_by_index.entry(m.index).or_insert(i);
                self.materials.push(m);
            }
            _ => {
                let idef = read_idef(&mut d, &self.archive)?;
                self.idefs.insert(idef.id, idef);
            }
        }
        Ok(())
    }

    fn read_objects(&mut self, body: &[u8], watch: &Watch) -> Result<()> {
        let big = self.archive.version >= 50;
        let (recs, damaged) = children_lossy(body, big);
        if damaged {
            *self.damaged.entry("object").or_default() += 1;
        }
        let n = recs.len().max(1);
        for (i, r) in recs.iter().enumerate() {
            if i % 64 == 0 {
                watch.step(Stage::Reading, 0.05 + 0.9 * i as f32 / n as f32)?;
            }
            if r.tc != TC_OBJECT_RECORD {
                continue;
            }
            match self.read_object(r, big, watch) {
                Ok(()) => {}
                Err(IoError::Cancelled) => return Err(IoError::Cancelled),
                Err(_) => *self.damaged.entry("object").or_default() += 1,
            }
        }
        Ok(())
    }

    fn read_object(&mut self, r: &Chunk<'_>, big: bool, watch: &Watch) -> Result<()> {
        if !r.container_ok(big) {
            return Err(IoError::Malformed("checksum".into()));
        }
        let parts = children(r.body, big)?;
        let mut kind = 0i64;
        let mut class = None;
        let mut attrs = Attributes::default();
        for p in &parts {
            match p.tc {
                TC_OBJECT_TYPE => kind = p.value,
                TC_CLASS => class = Some(p.body),
                TC_OBJECT_ATTRIBUTES => attrs = read_attributes(&mut Cursor::new(p.body, big), &self.archive)?,
                _ => {}
            }
        }
        let Some(class) = class else { return Err(IoError::Malformed("an object record has no object".into())) };
        let Some(obj) = class_object(Cursor::new(class, big))? else { return Ok(()) };
        let geom = match read_geometry(&obj, watch)? {
            Geometry::Mesh(m, partial) => {
                if m.indices.is_empty() {
                    Geom::None
                } else {
                    if partial {
                        self.partial += 1;
                    }
                    let label = match obj.class {
                        CLASS_BREP => "Polysurface",
                        CLASS_EXTRUSION => "Extrusion",
                        _ => "Mesh",
                    };
                    self.pool.push(*m);
                    self.pool_home.push(None);
                    Geom::Mesh(self.pool.len() - 1, label)
                }
            }
            Geometry::Instance(id, x) => Geom::Instance(id, x),
            Geometry::NoMesh(c) => {
                let k = match c {
                    CLASS_BREP => ("polysurface", "polysurfaces"),
                    CLASS_EXTRUSION => ("extrusion", "extrusions"),
                    CLASS_SUBD => ("SubD object", "SubD objects"),
                    _ => ("surface", "surfaces"),
                };
                *self.no_mesh.entry(k).or_default() += 1;
                Geom::None
            }
            Geometry::Other => {
                *self.skipped.entry(kind_of_type(kind)).or_default() += 1;
                Geom::None
            }
        };
        let i = self.objects.len();
        if !attrs.id.is_nil() {
            self.object_by_id.entry(attrs.id).or_insert(i);
        }
        self.objects.push(Object { attrs, geom });
        Ok(())
    }

    fn apply_scale(&mut self, s: f64) {
        if s == 1.0 || !s.is_finite() || s <= 0.0 {
            return;
        }
        let s = s as f32;
        for m in &mut self.pool {
            for p in &mut m.positions {
                *p *= s;
            }
        }
        for o in &mut self.objects {
            if let Geom::Instance(_, x) = &mut o.geom {
                for r in 0..3 {
                    x.m[r][3] *= s;
                }
            }
        }
    }

    fn layer_of(&self, index: i32) -> Option<usize> {
        self.layer_by_index.get(&index).copied()
    }

    /// True when the layer and all its parents are visible.
    fn layer_visible(&self, li: usize) -> bool {
        let mut cur = Some(li);
        let mut guard = 0;
        while let Some(i) = cur {
            let Some(l) = self.layers.get(i) else { break };
            if !l.visible {
                return false;
            }
            cur = if l.parent.is_nil() { None } else { self.layer_by_id.get(&l.parent).copied() };
            guard += 1;
            if guard > self.layers.len() {
                break;
            }
        }
        true
    }

    /// The group node of a layer, made with its parents on first use.
    fn layer_node(&mut self, li: usize, depth: usize) -> Option<usize> {
        if let Some(n) = self.layer_node.get(li).copied().flatten() {
            return Some(n);
        }
        let l = self.layers.get(li)?.clone();
        let parent = if l.parent.is_nil() || depth > MAX_LAYER_DEPTH {
            None
        } else {
            self.layer_by_id.get(&l.parent).copied().filter(|&p| p != li).and_then(|p| self.layer_node(p, depth + 1))
        };
        let name = if l.name.is_empty() { format!("Layer {}", l.index) } else { l.name.clone() };
        self.scene.nodes.push(RawNode::new(name, parent, Vec::new()));
        let n = self.scene.nodes.len() - 1;
        self.layer_node[li] = Some(n);
        Some(n)
    }

    fn file_material(&self, index: i32) -> Option<usize> {
        if index < 0 {
            return None;
        }
        self.material_by_index.get(&index).copied()
    }

    /// The object's material and display colour, from its layer, itself or the block instance that places it.
    fn resolve(&self, a: &Attributes, parent: Option<Context>) -> Context {
        let layer = self.layer_of(a.layer).and_then(|i| self.layers.get(i));
        let layer_mat = layer.and_then(|l| self.file_material(l.material));
        let layer_rgb = layer.map(|l| [l.colour[0], l.colour[1], l.colour[2]]).unwrap_or([0, 0, 0]);
        let material = match (a.material_source, parent) {
            (1, _) => self.file_material(a.material),
            (3, Some(p)) => p.material,
            _ => layer_mat,
        };
        let colour = match (a.colour_source, parent) {
            (1, _) => [a.colour[0], a.colour[1], a.colour[2]],
            (2, _) => material.and_then(|m| self.materials.get(m)).map(|m| [m.diffuse[0], m.diffuse[1], m.diffuse[2]]).unwrap_or(layer_rgb),
            (3, Some(p)) => p.colour,
            _ => layer_rgb,
        };
        Context { material, colour }
    }

    /// The scene material for a context: the file's material, else one made from the display colour.
    fn scene_material(&mut self, ctx: Context) -> Option<usize> {
        if let Some(fm) = ctx.material {
            if let Some(&s) = self.scene_material.get(&fm) {
                return Some(s);
            }
            let raw = convert_material(&self.materials[fm]);
            self.scene.materials.push(raw.0);
            let s = self.scene.materials.len() - 1;
            if let Some(x) = raw.1 {
                *self.scene.extra_mut(s) = x;
            }
            self.scene_material.insert(fm, s);
            return Some(s);
        }
        if ctx.colour == [0, 0, 0] {
            return None;
        }
        if let Some(&s) = self.colour_material.get(&ctx.colour) {
            return Some(s);
        }
        let [r, g, b] = ctx.colour;
        let m = RawMaterial {
            name: format!("Colour #{r:02X}{g:02X}{b:02X}"),
            base_colour: [srgb_decode(r as f32 / 255.0), srgb_decode(g as f32 / 255.0), srgb_decode(b as f32 / 255.0)],
            ..Default::default()
        };
        self.scene.materials.push(m);
        let s = self.scene.materials.len() - 1;
        self.colour_material.insert(ctx.colour, s);
        Some(s)
    }

    /// The scene mesh for a pooled mesh with a material; a mesh placed with several materials is copied once per material.
    fn scene_mesh(&mut self, pool: usize, material: Option<usize>, name: &str) -> usize {
        if let Some(&m) = self.mesh_by_key.get(&(pool, material)) {
            return m;
        }
        let mut m = match self.pool_home[pool] {
            Some(home) => self.scene.meshes[home].clone(),
            None => std::mem::take(&mut self.pool[pool]),
        };
        m.material = material;
        if m.name.is_empty() {
            m.name = name.to_string();
        }
        self.scene.meshes.push(m);
        let i = self.scene.meshes.len() - 1;
        if self.pool_home[pool].is_none() {
            self.pool_home[pool] = Some(i);
        }
        self.mesh_by_key.insert((pool, material), i);
        i
    }

    fn build(&mut self, watch: &Watch) -> Result<()> {
        let mut counters: HashMap<&'static str, usize> = HashMap::new();
        for oi in 0..self.objects.len() {
            watch.poll(oi)?;
            let a = &self.objects[oi].attrs;
            if a.mode == 3 || matches!(self.objects[oi].geom, Geom::None) {
                continue;
            }
            if !a.visible || a.mode == 1 {
                self.hidden += 1;
                continue;
            }
            let li = self.layer_of(a.layer);
            if li.is_some_and(|l| !self.layer_visible(l)) {
                self.hidden_layer += 1;
                continue;
            }
            let parent = li.and_then(|l| self.layer_node(l, 0));
            let ctx = self.resolve(&self.objects[oi].attrs.clone(), None);
            self.place(oi, parent, ctx, &mut Vec::new(), &mut counters)?;
        }
        Ok(())
    }

    /// Adds an object's node under `parent`; a block instance adds its definition's objects below it.
    fn place(&mut self, oi: usize, parent: Option<usize>, ctx: Context, stack: &mut Vec<Uuid>, counters: &mut HashMap<&'static str, usize>) -> Result<()> {
        if self.scene.nodes.len() >= MAX_NODES {
            self.capped = true;
            return Ok(());
        }
        let name_of = |label: &str, attrs: &Attributes, counters: &mut HashMap<&'static str, usize>, key: &'static str| -> String {
            if !attrs.name.is_empty() {
                return attrs.name.clone();
            }
            let n = counters.entry(key).or_default();
            *n += 1;
            format!("{label} {n}")
        };
        match self.objects[oi].geom {
            Geom::None => {}
            Geom::Mesh(pool, label) => {
                let attrs = self.objects[oi].attrs.clone();
                let name = name_of(label, &attrs, counters, label);
                let mat = self.scene_material(ctx);
                let mi = self.scene_mesh(pool, mat, &name);
                self.scene.nodes.push(RawNode::new(name, parent, vec![mi]));
            }
            Geom::Instance(id, x) => {
                let attrs = self.objects[oi].attrs.clone();
                let Some(idef) = self.idefs.get(&id) else {
                    self.missing_members += 1;
                    return Ok(());
                };
                if stack.len() >= MAX_DEPTH || stack.contains(&id) {
                    self.deep = true;
                    return Ok(());
                }
                let label = if idef.name.is_empty() { "Block".to_string() } else { idef.name.clone() };
                let members = idef.objects.clone();
                let name = if attrs.name.is_empty() { label } else { attrs.name.clone() };
                let mut node = RawNode::new(name, parent, Vec::new());
                node.transform = x;
                self.scene.nodes.push(node);
                let here = self.scene.nodes.len() - 1;
                stack.push(id);
                for m in members {
                    let Some(&mi) = self.object_by_id.get(&m) else {
                        self.missing_members += 1;
                        continue;
                    };
                    let ma = self.objects[mi].attrs.clone();
                    if !ma.visible || ma.mode == 1 {
                        continue;
                    }
                    let c = self.resolve(&ma, Some(ctx));
                    self.place(mi, Some(here), c, stack, counters)?;
                }
                stack.pop();
            }
        }
        Ok(())
    }

    fn report(&mut self) {
        let w = &mut self.scene.warnings;
        for (k, n) in &self.no_mesh {
            if k.0 == "SubD object" {
                w.push(format!(
                    "{} skipped: the file keeps only SubD control cages, which FormShot does not subdivide yet; export a mesh format (OBJ, glTF) from Rhino instead",
                    counted(*n, *k)
                ));
            } else {
                w.push(format!(
                    "{} skipped because the file holds no render mesh: save the file in Rhino with render meshes, or export a mesh format (OBJ, glTF)",
                    counted(*n, *k)
                ));
            }
        }
        if self.partial > 0 {
            w.push(format!(
                "{} read with render meshes for only some faces; the faces without one are missing",
                counted(self.partial, ("polysurface", "polysurfaces"))
            ));
        }
        for (k, n) in &self.skipped {
            w.push(format!("{} skipped (FormShot imports meshes and the render meshes of surfaces)", counted(*n, *k)));
        }
        if self.hidden > 0 {
            w.push(format!("{} skipped", counted(self.hidden, ("hidden object", "hidden objects"))));
        }
        if self.hidden_layer > 0 {
            w.push(format!("{} skipped", counted(self.hidden_layer, ("object on a hidden layer", "objects on hidden layers"))));
        }
        if self.missing_members > 0 {
            w.push(format!(
                "{} not found in the file (linked blocks are not read)",
                counted(self.missing_members, ("block part or definition", "block parts or definitions"))
            ));
        }
        if self.deep {
            w.push(format!("blocks nested deeper than {MAX_DEPTH} levels, or nested in themselves, were cut"));
        }
        if self.capped {
            w.push(format!("the blocks place more than {MAX_NODES} objects; the rest were left out"));
        }
        for (k, n) in &self.damaged {
            let one = format!("damaged {k} record");
            let text = if *n == 1 { format!("1 {one} was") } else { format!("{n} {one}s were") };
            w.push(format!("{text} skipped (failed checksum or unreadable data)"));
        }
    }
}

/// Turns a file material into a raw material: the basic colours, transparency and shine, or the physically based
/// values when the material has them (their colours are taken as linear).
fn convert_material(m: &Material) -> (RawMaterial, Option<crate::RawMaterialExtra>) {
    let lin = |c: [u8; 4]| [srgb_decode(c[0] as f32 / 255.0), srgb_decode(c[1] as f32 / 255.0), srgb_decode(c[2] as f32 / 255.0)];
    let f = |v: f64, lo: f32, hi: f32, def: f32| if v.is_finite() { (v as f32).clamp(lo, hi) } else { def };
    let mut r = RawMaterial { name: if m.name.is_empty() { format!("Material {}", m.index) } else { m.name.clone() }, ..Default::default() };
    if let Some(p) = &m.pbr {
        let mut x = crate::RawMaterialExtra::default();
        r.base_colour = [p.base[0].clamp(0.0, 1.0), p.base[1].clamp(0.0, 1.0), p.base[2].clamp(0.0, 1.0)];
        r.metallic = f(p.metallic, 0.0, 1.0, 0.0);
        r.roughness = f(p.roughness, 0.0, 1.0, 0.5);
        r.specular = f(p.specular * 2.0, 0.0, 1.0, 1.0);
        r.clearcoat = f(p.clearcoat, 0.0, 1.0, 0.0);
        r.clearcoat_roughness = f(p.clearcoat_roughness, 0.0, 1.0, 0.0);
        r.transmission = f(1.0 - p.opacity, 0.0, 1.0, 0.0);
        r.ior = f(p.opacity_ior, 1.0, 3.0, 1.5);
        r.opacity = f(p.alpha, 0.0, 1.0, 1.0);
        let e = [p.emission[0], p.emission[1], p.emission[2]];
        if e.iter().all(|v| v.is_finite()) && e.iter().any(|&v| v > 0.0) {
            r.emissive = [e[0].max(0.0), e[1].max(0.0), e[2].max(0.0)];
        }
        if p.sheen.is_finite() && p.sheen > 0.0 {
            let t = f(p.sheen_tint, 0.0, 1.0, 0.0);
            let s = f(p.sheen, 0.0, 1.0, 0.0);
            let c = |b: f32| s * (1.0 - t + t * b);
            x.sheen = Some(([c(r.base_colour[0]), c(r.base_colour[1]), c(r.base_colour[2])], 0.5));
        }
        if p.anisotropic.is_finite() && p.anisotropic > 0.0 {
            x.anisotropy = Some(f(p.anisotropic, 0.0, 1.0, 0.0));
        }
        let _ = p.subsurface;
        return (r, Some(x));
    }
    r.base_colour = lin(m.diffuse);
    let t = f(m.transparency, 0.0, 1.0, 0.0);
    if t > 0.0 {
        r.transmission = t;
        r.ior = f(m.ior, 1.0, 3.0, 1.5);
        if r.ior <= 1.0 {
            r.ior = 1.5;
        }
    }
    let phong = f(m.shine, 0.0, 255.0, 0.0) * 128.0 / 255.0;
    r.roughness = roughness_from_phong(phong);
    let spec = lin(m.specular);
    r.specular = ((spec[0] + spec[1] + spec[2]) / 3.0).clamp(0.0, 1.0);
    let e = lin(m.emission);
    if e.iter().any(|&v| v > 0.0) {
        r.emissive = e;
    }
    let refl = f(m.reflectivity, 0.0, 1.0, 0.0);
    if refl > 0.0 && t == 0.0 {
        r.roughness = r.roughness.min(1.0 - 0.5 * refl);
    }
    (r, None)
}
