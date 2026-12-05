use super::classes::class_look;
use super::step::{at, Model, V};
use crate::obj::roughness_from_phong;
use crate::raw::RawMaterial;
use fsh_core::srgb_decode;
use std::collections::HashMap;

/// Surface styles, material associations and the class colours, as deduplicated raw materials.
pub(crate) struct Styles {
    pub mats: Vec<RawMaterial>,
    dedup: HashMap<(String, [i32; 6]), usize>,
    item: HashMap<u32, usize>,
    surface: HashMap<u32, Option<usize>>,
    material_style: HashMap<u32, usize>,
    assoc: HashMap<u32, u32>,
}

fn unit(v: Option<f64>, d: f32) -> f32 {
    v.filter(|v| v.is_finite()).map(|v| v.clamp(0.0, 1.0) as f32).unwrap_or(d)
}

impl Styles {
    pub fn build(m: &Model) -> Styles {
        let mut s = Styles {
            mats: Vec::new(),
            dedup: HashMap::new(),
            item: HashMap::new(),
            surface: HashMap::new(),
            material_style: HashMap::new(),
            assoc: HashMap::new(),
        };
        for &k in m.all("IFCSTYLEDITEM") {
            let a = m.args(k);
            let Some(item) = at(&a, 0).id().and_then(|id| m.find(id)) else { continue };
            if let Some(mi) = s.styles(m, at(&a, 1)) {
                s.item.entry(item).or_insert(mi);
            }
        }
        for &k in m.all("IFCMATERIALDEFINITIONREPRESENTATION") {
            let a = m.args(k);
            let Some(mat) = at(&a, 3).id().and_then(|id| m.find(id)) else { continue };
            'reps: for r in at(&a, 2).list() {
                let Some((_, ra)) = m.args_of(r) else { continue };
                for it in at(&ra, 3).list() {
                    let Some((_, ia)) = m.args_of(it) else { continue };
                    if let Some(mi) = s.styles(m, at(&ia, 1)) {
                        s.material_style.insert(mat, mi);
                        break 'reps;
                    }
                }
            }
        }
        for &k in m.all("IFCRELASSOCIATESMATERIAL") {
            let a = m.args(k);
            let Some(mat) = material_of(m, at(&a, 5), 0) else { continue };
            for o in at(&a, 4).list() {
                if let Some(ok) = o.id().and_then(|id| m.find(id)) {
                    s.assoc.entry(ok).or_insert(mat);
                }
            }
        }
        s
    }

    fn styles(&mut self, m: &Model, v: &V) -> Option<usize> {
        let mut todo: Vec<&V> = v.list().iter().collect();
        if todo.is_empty() && v.id().is_some() {
            todo.push(v);
        }
        let mut owned: Vec<V> = Vec::new();
        for x in &todo {
            let Some(k) = x.id().and_then(|id| m.find(id)) else { continue };
            match m.type_name(k) {
                b"IFCSURFACESTYLE" => {
                    if let Some(mi) = self.surface_style(m, k) {
                        return Some(mi);
                    }
                }
                b"IFCPRESENTATIONSTYLEASSIGNMENT" => owned.extend(m.args(k).into_iter().take(1).flat_map(|l| match l {
                    V::List(l) => l,
                    _ => Vec::new(),
                })),
                _ => {}
            }
        }
        for x in &owned {
            let Some(k) = x.id().and_then(|id| m.find(id)) else { continue };
            if m.type_name(k) == b"IFCSURFACESTYLE" {
                if let Some(mi) = self.surface_style(m, k) {
                    return Some(mi);
                }
            }
        }
        None
    }

    fn surface_style(&mut self, m: &Model, k: u32) -> Option<usize> {
        if let Some(r) = self.surface.get(&k) {
            return *r;
        }
        let a = m.args(k);
        let name = at(&a, 0).text().filter(|n| !n.trim().is_empty()).unwrap_or_else(|| "Surface style".into());
        let mut found = None;
        for st in at(&a, 2).list() {
            let Some(sk) = st.id().and_then(|id| m.find(id)) else { continue };
            let t = m.type_name(sk);
            if t != b"IFCSURFACESTYLERENDERING" && t != b"IFCSURFACESTYLESHADING" {
                continue;
            }
            let sa = m.args(sk);
            let Some(base) = colour(m, at(&sa, 0)) else { continue };
            let mut mat = RawMaterial { name: name.clone(), base_colour: base, ..RawMaterial::default() };
            mat.opacity = 1.0 - unit(at(&sa, 1).num(), 0.0);
            if t == b"IFCSURFACESTYLERENDERING" {
                if let Some(c) = colour(m, at(&sa, 2)) {
                    mat.base_colour = c;
                }
                match at(&sa, 7) {
                    V::Typed(n, v) if n.eq_ignore_ascii_case(b"IFCSPECULAREXPONENT") => {
                        if let Some(e) = v.num() {
                            mat.roughness = roughness_from_phong(e as f32);
                        }
                    }
                    V::Typed(n, v) if n.eq_ignore_ascii_case(b"IFCSPECULARROUGHNESS") => mat.roughness = unit(v.num(), 0.5),
                    _ => {}
                }
                match at(&sa, 8).enumeration() {
                    Some(b"METAL") => mat.metallic = 1.0,
                    Some(b"GLASS") if mat.opacity < 1.0 => mat.roughness = mat.roughness.min(0.1),
                    Some(b"MIRROR") => {
                        mat.metallic = 1.0;
                        mat.roughness = 0.02;
                    }
                    _ => {}
                }
            }
            if mat.opacity < 1.0 {
                mat.double_sided = true;
            }
            found = Some(self.add(mat));
            if t == b"IFCSURFACESTYLERENDERING" {
                break;
            }
        }
        self.surface.insert(k, found);
        found
    }

    pub fn add(&mut self, m: RawMaterial) -> usize {
        let q = |v: f32| (v * 1000.0).round() as i32;
        let key = (m.name.clone(), [q(m.base_colour[0]), q(m.base_colour[1]), q(m.base_colour[2]), q(m.opacity), q(m.metallic), q(m.roughness)]);
        if let Some(&i) = self.dedup.get(&key) {
            return i;
        }
        self.mats.push(m);
        self.dedup.insert(key, self.mats.len() - 1);
        self.mats.len() - 1
    }

    /// Style set directly on a representation item.
    pub fn of_item(&self, k: u32) -> Option<usize> {
        self.item.get(&k).copied()
    }

    /// Material of an element without item styles: its associated material's style, else the class look.
    pub fn of_element(&mut self, m: &Model, element: u32, ty: Option<u32>, class: &[u8]) -> usize {
        let mat = self.assoc.get(&element).or_else(|| ty.and_then(|t| self.assoc.get(&t))).copied();
        if let Some(mk) = mat {
            if let Some(&mi) = self.material_style.get(&mk) {
                return mi;
            }
        }
        let (label, srgb, opacity, metallic, roughness) = class_look(class);
        let name = mat
            .and_then(|mk| (m.type_name(mk) == b"IFCMATERIAL").then(|| m.args(mk)))
            .and_then(|a| at(&a, 0).text())
            .filter(|n| !n.trim().is_empty())
            .unwrap_or_else(|| format!("IFC {}", label.to_ascii_lowercase()));
        let mut r = RawMaterial {
            name,
            base_colour: srgb.map(srgb_decode),
            opacity,
            metallic,
            roughness,
            ..RawMaterial::default()
        };
        if opacity < 1.0 {
            r.double_sided = true;
        }
        self.add(r)
    }
}

fn colour(m: &Model, v: &V) -> Option<[f32; 3]> {
    let (k, a) = m.args_of(v)?;
    if m.type_name(k) != b"IFCCOLOURRGB" {
        return None;
    }
    let c = [unit(at(&a, 1).num(), 0.8), unit(at(&a, 2).num(), 0.8), unit(at(&a, 3).num(), 0.8)];
    Some(c.map(srgb_decode))
}

/// The IfcMaterial behind a material select (layer sets and their usages, lists, constituents, profile sets).
fn material_of(m: &Model, v: &V, depth: usize) -> Option<u32> {
    if depth > 6 {
        return None;
    }
    let (k, a) = m.args_of(v)?;
    match m.type_name(k) {
        b"IFCMATERIAL" => Some(k),
        b"IFCMATERIALLAYERSETUSAGE" | b"IFCMATERIALPROFILESETUSAGE" | b"IFCMATERIALPROFILESETUSAGETAPERING" => material_of(m, at(&a, 0), depth + 1),
        b"IFCMATERIALLAYERSET" | b"IFCMATERIALLIST" => at(&a, 0).list().iter().find_map(|x| material_of(m, x, depth + 1)),
        b"IFCMATERIALLAYER" | b"IFCMATERIALLAYERWITHOFFSETS" => material_of(m, at(&a, 0), depth + 1),
        b"IFCMATERIALCONSTITUENTSET" | b"IFCMATERIALPROFILESET" => at(&a, 2).list().iter().find_map(|x| material_of(m, x, depth + 1)),
        b"IFCMATERIALCONSTITUENT" | b"IFCMATERIALPROFILE" | b"IFCMATERIALPROFILEWITHOFFSETS" => material_of(m, at(&a, 2), depth + 1),
        _ => None,
    }
}
