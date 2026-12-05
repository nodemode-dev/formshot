//! Binary glTF 2.0 from an export scene, with the material extensions, texture transforms, variants, cameras and
//! lights (0.12.0).

use super::{ExportAlpha, ExportCamera, ExportLight, ExportLightKind, ExportMap, ExportMaterial, ExportMesh, ExportScene, ExportWrap};
use crate::error::{IoError, Result};
use serde_json::{json, Map, Value};
use std::collections::{BTreeMap, BTreeSet};

const ARRAY_BUFFER: u32 = 34962;
const ELEMENT_ARRAY_BUFFER: u32 = 34963;
const FLOAT: u32 = 5126;
const UNSIGNED_SHORT: u32 = 5123;
const UNSIGNED_INT: u32 = 5125;

/// GLB writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct GlbOptions {
    /// Write each material's and light's FormShot JSON into its extras, so FormShot can reopen them exactly.
    pub native: bool,
}

/// A JSON number holding the shortest decimal form of an `f32`, so reading it back as `f32` gives the same bits.
pub(crate) fn num(v: f32) -> Value {
    let v = if v.is_finite() { v } else { 0.0 };
    format!("{v}").parse::<f64>().ok().and_then(serde_json::Number::from_f64).map(Value::Number).unwrap_or(json!(0))
}

fn nums(v: &[f32]) -> Value {
    Value::Array(v.iter().map(|x| num(*x)).collect())
}

fn clamp01(v: f32) -> f32 {
    if v.is_finite() {
        v.clamp(0.0, 1.0)
    } else {
        0.0
    }
}

fn unit3(v: [f32; 3], fallback: [f32; 3]) -> [f32; 3] {
    let l = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).sqrt();
    if l.is_finite() && l > 1.0e-12 {
        [v[0] / l, v[1] / l, v[2] / l]
    } else {
        fallback
    }
}

#[derive(Default)]
struct Bin {
    data: Vec<u8>,
    views: Vec<Value>,
    accessors: Vec<Value>,
}

impl Bin {
    fn view(&mut self, bytes: &[u8], target: Option<u32>) -> usize {
        while !self.data.len().is_multiple_of(4) {
            self.data.push(0);
        }
        let mut v = json!({"buffer": 0, "byteOffset": self.data.len(), "byteLength": bytes.len()});
        if let Some(t) = target {
            v["target"] = json!(t);
        }
        self.views.push(v);
        self.data.extend_from_slice(bytes);
        self.views.len() - 1
    }

    fn floats<const N: usize>(&mut self, v: &[[f32; N]], kind: &str, bounds: bool) -> usize {
        let bytes: Vec<u8> = v.iter().flatten().flat_map(|f| f.to_le_bytes()).collect();
        let view = self.view(&bytes, Some(ARRAY_BUFFER));
        let mut a = json!({"bufferView": view, "componentType": FLOAT, "count": v.len(), "type": kind});
        if bounds {
            let mut lo = [f32::INFINITY; N];
            let mut hi = [f32::NEG_INFINITY; N];
            for e in v {
                for c in 0..N {
                    lo[c] = lo[c].min(e[c]);
                    hi[c] = hi[c].max(e[c]);
                }
            }
            a["min"] = nums(&lo);
            a["max"] = nums(&hi);
        }
        self.accessors.push(a);
        self.accessors.len() - 1
    }

    fn indices(&mut self, idx: &[u32]) -> usize {
        let max = idx.iter().copied().max().unwrap_or(0);
        let (bytes, ctype): (Vec<u8>, u32) = if max < u16::MAX as u32 {
            (idx.iter().flat_map(|i| (*i as u16).to_le_bytes()).collect(), UNSIGNED_SHORT)
        } else {
            (idx.iter().flat_map(|i| i.to_le_bytes()).collect(), UNSIGNED_INT)
        };
        let view = self.view(&bytes, Some(ELEMENT_ARRAY_BUFFER));
        let min = idx.iter().copied().min().unwrap_or(0);
        self.accessors.push(json!({"bufferView": view, "componentType": ctype, "count": idx.len(), "type": "SCALAR", "min": [min], "max": [max]}));
        self.accessors.len() - 1
    }
}

fn finite3(v: [f32; 3]) -> [f32; 3] {
    v.map(|x| if x.is_finite() { x } else { 0.0 })
}

fn attributes(bin: &mut Bin, m: &ExportMesh) -> Value {
    let n = m.positions.len();
    let mut a = Map::new();
    let positions: Vec<[f32; 3]> = m.positions.iter().map(|p| finite3(*p)).collect();
    a.insert("POSITION".into(), json!(bin.floats(&positions, "VEC3", true)));
    let has_normals = m.normals.len() == n;
    if has_normals {
        let normals: Vec<[f32; 3]> = m.normals.iter().map(|v| unit3(*v, [0.0, 0.0, 1.0])).collect();
        a.insert("NORMAL".into(), json!(bin.floats(&normals, "VEC3", false)));
    }
    if has_normals && m.tangents.len() == n {
        let tangents: Vec<[f32; 4]> = m
            .tangents
            .iter()
            .map(|t| {
                let u = unit3([t[0], t[1], t[2]], [1.0, 0.0, 0.0]);
                [u[0], u[1], u[2], if t[3] < 0.0 { -1.0 } else { 1.0 }]
            })
            .collect();
        a.insert("TANGENT".into(), json!(bin.floats(&tangents, "VEC4", false)));
    }
    for (set, uv) in m.uvs.iter().enumerate().filter(|(_, uv)| uv.len() == n) {
        let flipped: Vec<[f32; 2]> = uv.iter().map(|t| [t[0], 1.0 - t[1]]).map(|t| t.map(|x| if x.is_finite() { x } else { 0.0 })).collect();
        a.insert(format!("TEXCOORD_{set}"), json!(bin.floats(&flipped, "VEC2", false)));
    }
    if m.colours.len() == n {
        let colours: Vec<[f32; 4]> = m.colours.iter().map(|c| c.map(clamp01)).collect();
        a.insert("COLOR_0".into(), json!(bin.floats(&colours, "VEC4", false)));
    }
    Value::Object(a)
}

fn with_tangents(m: &ExportMesh) -> Option<ExportMesh> {
    use fsh_core::{Vec2, Vec3, Vec4};
    let mut raw = crate::raw::RawMesh {
        name: m.name.clone(),
        positions: m.positions.iter().map(|p| Vec3::new(p[0], p[1], p[2])).collect(),
        normals: m.normals.iter().map(|p| Vec3::new(p[0], p[1], p[2])).collect(),
        uvs: m.uvs.iter().map(|set| set.iter().map(|t| Vec2::new(t[0], t[1])).collect()).collect(),
        colours: m.colours.iter().map(|c| Vec4::new(c[0], c[1], c[2], c[3])).collect(),
        indices: m.indices.clone(),
        ..Default::default()
    };
    let t = crate::tangents::mikktspace(&mut raw);
    if t.len() != raw.positions.len() {
        return None;
    }
    Some(ExportMesh {
        name: m.name.clone(),
        positions: raw.positions.iter().map(|p| [p.x, p.y, p.z]).collect(),
        normals: raw.normals.iter().map(|p| [p.x, p.y, p.z]).collect(),
        uvs: raw.uvs.iter().map(|set| set.iter().map(|t| [t.x, t.y]).collect()).collect(),
        tangents: t.iter().map(|v| [v.x, v.y, v.z, v.w]).collect(),
        colours: raw.colours.iter().map(|c| [c.x, c.y, c.z, c.w]).collect(),
        indices: raw.indices,
    })
}

fn tangent_meshes(scene: &ExportScene) -> BTreeMap<usize, ExportMesh> {
    let normal_mapped = |m: usize| scene.materials.get(m).is_some_and(|m| m.normal_map.is_some() || m.clearcoat_normal_map.is_some());
    let mut out = BTreeMap::new();
    for n in &scene.nodes {
        let Some(mi) = n.mesh else { continue };
        let Some(mesh) = scene.meshes.get(mi) else { continue };
        let n_v = mesh.positions.len();
        let lacks = mesh.tangents.len() != n_v && mesh.normals.len() == n_v && mesh.uvs.first().is_some_and(|uv| uv.len() == n_v);
        let wants = n.material.is_some_and(normal_mapped) || n.variants.iter().any(|(_, m)| normal_mapped(*m));
        if lacks && wants && !out.contains_key(&mi) {
            if let Some(m) = with_tangents(mesh) {
                out.insert(mi, m);
            }
        }
    }
    out
}

fn wrap_code(w: ExportWrap) -> u32 {
    match w {
        ExportWrap::Repeat => 10497,
        ExportWrap::Clamp => 33071,
        ExportWrap::Mirror => 33648,
    }
}

struct Out<'a> {
    scene: &'a ExportScene,
    bin: Bin,
    used: BTreeSet<&'static str>,
    samplers: Vec<Value>,
    sampler_of: BTreeMap<(u32, u32, bool), usize>,
    textures: Vec<Value>,
    texture_of: BTreeMap<(usize, usize), usize>,
    image_index: Vec<Option<usize>>,
    images: Vec<Value>,
}

impl Out<'_> {
    fn image(&mut self, i: usize) -> Result<usize> {
        if let Some(Some(g)) = self.image_index.get(i) {
            return Ok(*g);
        }
        let img = self.scene.images.get(i).ok_or_else(|| IoError::InvalidData(format!("a map names missing image {i}")))?;
        if img.mime != "image/png" && img.mime != "image/jpeg" {
            return Err(IoError::InvalidData(format!("image {} is {}, not PNG or JPEG", img.name, img.mime)));
        }
        let view = self.bin.view(&img.bytes, None);
        self.images.push(json!({"name": img.name, "mimeType": img.mime, "bufferView": view}));
        let g = self.images.len() - 1;
        if self.image_index.len() <= i {
            self.image_index.resize(i + 1, None);
        }
        self.image_index[i] = Some(g);
        Ok(g)
    }

    fn texture(&mut self, map: &ExportMap) -> Result<usize> {
        let key = (wrap_code(map.wrap_s), wrap_code(map.wrap_t), map.nearest);
        let sampler = match self.sampler_of.get(&key) {
            Some(s) => *s,
            None => {
                let (mag, min) = if map.nearest { (9728, 9984) } else { (9729, 9987) };
                self.samplers.push(json!({"magFilter": mag, "minFilter": min, "wrapS": key.0, "wrapT": key.1}));
                self.sampler_of.insert(key, self.samplers.len() - 1);
                self.samplers.len() - 1
            }
        };
        let source = self.image(map.image)?;
        if let Some(t) = self.texture_of.get(&(source, sampler)) {
            return Ok(*t);
        }
        self.textures.push(json!({"sampler": sampler, "source": source}));
        self.texture_of.insert((source, sampler), self.textures.len() - 1);
        Ok(self.textures.len() - 1)
    }

    fn info(&mut self, map: &ExportMap) -> Result<Value> {
        let mut v = json!({"index": self.texture(map)?});
        if map.uv_set != 0 {
            v["texCoord"] = json!(map.uv_set);
        }
        if !map.untransformed() {
            let mut t = Map::new();
            if map.offset != [0.0; 2] {
                t.insert("offset".into(), nums(&map.offset));
            }
            if map.rotation != 0.0 {
                t.insert("rotation".into(), num(map.rotation));
            }
            if map.scale != [1.0; 2] {
                t.insert("scale".into(), nums(&map.scale));
            }
            v["extensions"] = json!({"KHR_texture_transform": Value::Object(t)});
            self.used.insert("KHR_texture_transform");
        }
        Ok(v)
    }

    fn put(&mut self, obj: &mut Map<String, Value>, key: &str, map: &Option<ExportMap>) -> Result<()> {
        if let Some(m) = map {
            obj.insert(key.into(), self.info(m)?);
        }
        Ok(())
    }

    fn extension(&mut self, ext: &mut Map<String, Value>, name: &'static str, body: Map<String, Value>) {
        ext.insert(name.into(), Value::Object(body));
        self.used.insert(name);
    }

    fn material(&mut self, m: &ExportMaterial, native: bool) -> Result<Value> {
        let mut pbr = Map::new();
        let c = m.base_colour;
        pbr.insert("baseColorFactor".into(), nums(&[clamp01(c[0]), clamp01(c[1]), clamp01(c[2]), clamp01(c[3])]));
        self.put(&mut pbr, "baseColorTexture", &m.base_colour_map)?;
        pbr.insert("metallicFactor".into(), num(clamp01(m.metallic)));
        pbr.insert("roughnessFactor".into(), num(clamp01(m.roughness)));
        self.put(&mut pbr, "metallicRoughnessTexture", &m.metallic_roughness_map)?;
        let mut v = Map::new();
        v.insert("name".into(), json!(m.name));
        v.insert("pbrMetallicRoughness".into(), Value::Object(pbr));
        if let Some(map) = &m.normal_map {
            let mut info = self.info(map)?;
            if m.normal_scale != 1.0 {
                info["scale"] = num(m.normal_scale);
            }
            v.insert("normalTexture".into(), info);
        }
        if let Some(map) = &m.occlusion_map {
            let mut info = self.info(map)?;
            if m.occlusion_strength != 1.0 {
                info["strength"] = num(clamp01(m.occlusion_strength));
            }
            v.insert("occlusionTexture".into(), info);
        }
        let e = m.emissive.map(clamp01);
        let emits = e.iter().any(|x| *x > 0.0);
        if emits {
            v.insert("emissiveFactor".into(), nums(&e));
            self.put(&mut v, "emissiveTexture", &m.emissive_map)?;
        }
        match m.alpha {
            ExportAlpha::Opaque => {}
            ExportAlpha::Mask(cut) => {
                v.insert("alphaMode".into(), json!("MASK"));
                v.insert("alphaCutoff".into(), num(cut.max(0.0)));
            }
            ExportAlpha::Blend => {
                v.insert("alphaMode".into(), json!("BLEND"));
            }
        }
        if m.double_sided {
            v.insert("doubleSided".into(), json!(true));
        }
        let mut ext = Map::new();
        if emits && m.emissive_strength.is_finite() && m.emissive_strength != 1.0 && m.emissive_strength > 0.0 {
            let mut b = Map::new();
            b.insert("emissiveStrength".into(), num(m.emissive_strength));
            self.extension(&mut ext, "KHR_materials_emissive_strength", b);
        }
        let transmits = m.transmission > 0.0 || m.transmission_map.is_some();
        if transmits {
            let mut b = Map::new();
            b.insert("transmissionFactor".into(), num(clamp01(m.transmission)));
            self.put(&mut b, "transmissionTexture", &m.transmission_map)?;
            self.extension(&mut ext, "KHR_materials_transmission", b);
        }
        if transmits && m.thickness > 0.0 && m.thickness.is_finite() {
            let mut b = Map::new();
            b.insert("thicknessFactor".into(), num(m.thickness));
            if m.attenuation_distance.is_finite() && m.attenuation_distance > 0.0 {
                b.insert("attenuationDistance".into(), num(m.attenuation_distance));
            }
            if m.attenuation_colour != [1.0; 3] {
                b.insert("attenuationColor".into(), nums(&m.attenuation_colour.map(clamp01)));
            }
            self.extension(&mut ext, "KHR_materials_volume", b);
            if m.dispersion > 0.0 && m.dispersion.is_finite() {
                let mut d = Map::new();
                d.insert("dispersion".into(), num(m.dispersion));
                self.extension(&mut ext, "KHR_materials_dispersion", d);
            }
        }
        if m.ior.is_finite() && m.ior != 1.5 && (m.ior >= 1.0 || m.ior == 0.0) {
            let mut b = Map::new();
            b.insert("ior".into(), num(m.ior));
            self.extension(&mut ext, "KHR_materials_ior", b);
        }
        if m.specular != 1.0 || m.specular_colour != [1.0; 3] || m.specular_map.is_some() || m.specular_colour_map.is_some() {
            let mut b = Map::new();
            b.insert("specularFactor".into(), num(clamp01(m.specular)));
            self.put(&mut b, "specularTexture", &m.specular_map)?;
            b.insert("specularColorFactor".into(), nums(&m.specular_colour.map(|x| if x.is_finite() { x.max(0.0) } else { 1.0 })));
            self.put(&mut b, "specularColorTexture", &m.specular_colour_map)?;
            self.extension(&mut ext, "KHR_materials_specular", b);
        }
        if m.clearcoat > 0.0 || m.clearcoat_map.is_some() {
            let mut b = Map::new();
            b.insert("clearcoatFactor".into(), num(clamp01(m.clearcoat)));
            self.put(&mut b, "clearcoatTexture", &m.clearcoat_map)?;
            b.insert("clearcoatRoughnessFactor".into(), num(clamp01(m.clearcoat_roughness)));
            self.put(&mut b, "clearcoatRoughnessTexture", &m.clearcoat_roughness_map)?;
            self.put(&mut b, "clearcoatNormalTexture", &m.clearcoat_normal_map)?;
            self.extension(&mut ext, "KHR_materials_clearcoat", b);
        }
        if m.sheen_colour.iter().any(|x| *x > 0.0) || m.sheen_colour_map.is_some() {
            let mut b = Map::new();
            b.insert("sheenColorFactor".into(), nums(&m.sheen_colour.map(clamp01)));
            self.put(&mut b, "sheenColorTexture", &m.sheen_colour_map)?;
            b.insert("sheenRoughnessFactor".into(), num(clamp01(m.sheen_roughness)));
            self.put(&mut b, "sheenRoughnessTexture", &m.sheen_roughness_map)?;
            self.extension(&mut ext, "KHR_materials_sheen", b);
        }
        if m.iridescence > 0.0 {
            let mut b = Map::new();
            b.insert("iridescenceFactor".into(), num(clamp01(m.iridescence)));
            b.insert("iridescenceIor".into(), num(m.iridescence_ior.max(1.0)));
            b.insert("iridescenceThicknessMaximum".into(), num(m.iridescence_thickness.max(0.0)));
            self.extension(&mut ext, "KHR_materials_iridescence", b);
        }
        if m.anisotropy > 0.0 {
            let mut b = Map::new();
            b.insert("anisotropyStrength".into(), num(clamp01(m.anisotropy)));
            if m.anisotropy_rotation != 0.0 {
                b.insert("anisotropyRotation".into(), num(m.anisotropy_rotation));
            }
            self.extension(&mut ext, "KHR_materials_anisotropy", b);
        }
        if !ext.is_empty() {
            v.insert("extensions".into(), Value::Object(ext));
        }
        if native {
            if let Some(n) = &m.native {
                let body = serde_json::from_str::<Value>(n).unwrap_or_else(|_| json!(n));
                v.insert("extras".into(), json!({ "formshot": body }));
            }
        }
        Ok(Value::Object(v))
    }
}

fn camera_json(c: &ExportCamera) -> Value {
    let znear = if c.znear.is_finite() && c.znear > 0.0 { c.znear } else { 0.01 };
    let mut v = if c.orthographic {
        let zfar = if c.zfar.is_finite() && c.zfar > znear { c.zfar } else { znear.max(1.0) * 1.0e5 };
        let ymag = if c.ymag.is_finite() && c.ymag > 0.0 { c.ymag } else { 1.0 };
        let aspect = if c.aspect.is_finite() && c.aspect > 0.0 { c.aspect } else { 1.0 };
        json!({"type": "orthographic", "orthographic": {"xmag": num(ymag * aspect), "ymag": num(ymag), "znear": num(znear), "zfar": num(zfar)}})
    } else {
        let mut p = Map::new();
        if c.aspect.is_finite() && c.aspect > 0.0 {
            p.insert("aspectRatio".into(), num(c.aspect));
        }
        p.insert("yfov".into(), num(if c.yfov.is_finite() && c.yfov > 0.0 { c.yfov } else { 0.8 }));
        p.insert("znear".into(), num(znear));
        if c.zfar.is_finite() && c.zfar > znear {
            p.insert("zfar".into(), num(c.zfar));
        }
        json!({"type": "perspective", "perspective": Value::Object(p)})
    };
    v["name"] = json!(c.name);
    let mut extras = Map::new();
    extras.insert("focal_length_mm".into(), num(c.focal_length_mm));
    extras.insert("sensor_height_mm".into(), num(c.sensor_height_mm));
    if c.f_stop > 0.0 {
        extras.insert("focus_distance".into(), num(c.focus_distance));
        extras.insert("f_stop".into(), num(c.f_stop));
    }
    v["extras"] = json!({ "formshot": Value::Object(extras) });
    v
}

fn world_area_scale(world: &[f32; 16]) -> f32 {
    let x = [world[0], world[1], world[2]];
    let y = [world[4], world[5], world[6]];
    let cross = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]];
    let a = (cross[0] * cross[0] + cross[1] * cross[1] + cross[2] * cross[2]).sqrt();
    if a.is_finite() && a > 0.0 {
        a
    } else {
        1.0
    }
}

fn area_light_candela(light: &ExportLight, world: &[f32; 16]) -> Option<f32> {
    let area = match light.kind {
        ExportLightKind::Rect { width, height } => width * height,
        ExportLightKind::Disc { radius } => std::f32::consts::PI * radius * radius,
        _ => return None,
    };
    Some(light.intensity * area * world_area_scale(world))
}

fn light_json(l: &ExportLight, world: &[f32; 16], native: bool) -> Value {
    let peak = l.colour.iter().copied().filter(|v| v.is_finite()).fold(0.0f32, f32::max);
    let colour = if peak > 0.0 { l.colour.map(|v| clamp01(v / peak)) } else { [1.0; 3] };
    let intensity = area_light_candela(l, world).unwrap_or(l.intensity);
    let mut v = Map::new();
    v.insert("name".into(), json!(l.name));
    v.insert("color".into(), nums(&colour));
    v.insert("intensity".into(), num(intensity.max(0.0)));
    let half = std::f32::consts::FRAC_PI_2;
    match l.kind {
        ExportLightKind::Point => {
            v.insert("type".into(), json!("point"));
        }
        ExportLightKind::Directional => {
            v.insert("type".into(), json!("directional"));
        }
        ExportLightKind::Spot { inner, outer } => {
            let outer = if outer.is_finite() { outer.clamp(1.0e-4, half) } else { half };
            let inner = if inner.is_finite() { inner.clamp(0.0, outer * 0.9999) } else { 0.0 };
            v.insert("type".into(), json!("spot"));
            v.insert("spot".into(), json!({"innerConeAngle": num(inner), "outerConeAngle": num(outer)}));
        }
        ExportLightKind::Rect { .. } | ExportLightKind::Disc { .. } => {
            v.insert("type".into(), json!("spot"));
            v.insert("spot".into(), json!({"innerConeAngle": 0.0, "outerConeAngle": num(half * 0.999)}));
        }
    }
    if l.range.is_finite() && l.range > 0.0 && !matches!(l.kind, ExportLightKind::Directional) {
        v.insert("range".into(), num(l.range));
    }
    if let Some(n) = l.native.as_ref().filter(|_| native) {
        let body = serde_json::from_str::<Value>(n).unwrap_or_else(|_| json!(n));
        v.insert("extras".into(), json!({ "formshot": body }));
    }
    Value::Object(v)
}

/// A glTF mesh's identity: (export mesh, material, sorted variant mappings).
type MeshUse = (usize, usize, Vec<(usize, usize)>);

fn matrix_value(m: &[f32; 16]) -> Option<Value> {
    const IDENTITY: [f32; 16] = [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0];
    if *m == IDENTITY || m.iter().any(|v| !v.is_finite()) {
        return None;
    }
    Some(nums(m))
}

/// Writes the scene as a GLB file: one JSON chunk and one binary chunk, both padded to four bytes, with the same
/// bytes for the same scene.
pub fn write_glb_scene(scene: &ExportScene, opts: &GlbOptions) -> Result<Vec<u8>> {
    let mut out = Out {
        scene,
        bin: Bin::default(),
        used: BTreeSet::new(),
        samplers: Vec::new(),
        sampler_of: BTreeMap::new(),
        textures: Vec::new(),
        texture_of: BTreeMap::new(),
        image_index: Vec::new(),
        images: Vec::new(),
    };
    if opts.native {
        for i in 0..scene.images.len() {
            out.image(i)?;
        }
    }
    let mut materials = Vec::with_capacity(scene.materials.len() + 1);
    for m in &scene.materials {
        materials.push(out.material(m, opts.native)?);
    }
    let needs_default = scene.nodes.iter().any(|n| n.mesh.is_some() && n.material.is_none_or(|m| m >= scene.materials.len()));
    let default_material = if needs_default {
        materials.push(out.material(&ExportMaterial { name: "Default".into(), ..ExportMaterial::default() }, false)?);
        Some(materials.len() - 1)
    } else {
        None
    };

    let generated = tangent_meshes(scene);
    let mut attrs: Vec<Option<Value>> = vec![None; scene.meshes.len()];
    let mut index_acc: Vec<Option<usize>> = vec![None; scene.meshes.len()];
    let mut meshes: Vec<Value> = Vec::new();
    let mut mesh_of: BTreeMap<MeshUse, usize> = BTreeMap::new();
    let mut nodes = Vec::with_capacity(scene.nodes.len());
    let mut lights = Vec::new();
    let mut light_of: BTreeMap<usize, usize> = BTreeMap::new();
    let mut cameras = Vec::new();
    let mut camera_of: BTreeMap<usize, usize> = BTreeMap::new();
    for n in &scene.nodes {
        let mut v = Map::new();
        v.insert("name".into(), json!(n.name));
        if let Some(m) = matrix_value(&n.local) {
            v.insert("matrix".into(), m);
        }
        let kids: Vec<usize> = n.children.iter().copied().filter(|c| *c < scene.nodes.len()).collect();
        if !kids.is_empty() {
            v.insert("children".into(), json!(kids));
        }
        if let Some(mi) = n.mesh.filter(|m| scene.meshes.get(*m).is_some_and(|m| m.indices.len() >= 3 && !m.positions.is_empty())) {
            let material = match n.material.filter(|m| *m < scene.materials.len()) {
                Some(m) => m,
                None => default_material.unwrap_or(0),
            };
            let mut maps: Vec<(usize, usize)> = n.variants.iter().copied().filter(|(var, m)| *var < scene.variants.len() && *m < scene.materials.len()).collect();
            maps.sort_unstable();
            maps.dedup_by_key(|p| p.0);
            let key = (mi, material, maps.clone());
            let gm = match mesh_of.get(&key) {
                Some(g) => *g,
                None => {
                    let src = generated.get(&mi).unwrap_or(&scene.meshes[mi]);
                    if attrs[mi].is_none() {
                        attrs[mi] = Some(attributes(&mut out.bin, src));
                        let mut idx = src.indices.clone();
                        idx.truncate(idx.len() / 3 * 3);
                        index_acc[mi] = Some(out.bin.indices(&idx));
                    }
                    let mut prim = json!({"attributes": attrs[mi].clone(), "indices": index_acc[mi], "material": material, "mode": 4});
                    if !maps.is_empty() {
                        let mut by_material: BTreeMap<usize, Vec<usize>> = BTreeMap::new();
                        for (var, m) in &maps {
                            by_material.entry(*m).or_default().push(*var);
                        }
                        let mappings: Vec<Value> = by_material.into_iter().map(|(m, vars)| json!({"material": m, "variants": vars})).collect();
                        prim["extensions"] = json!({"KHR_materials_variants": {"mappings": mappings}});
                        out.used.insert("KHR_materials_variants");
                    }
                    meshes.push(json!({"name": src.name, "primitives": [prim]}));
                    mesh_of.insert(key, meshes.len() - 1);
                    meshes.len() - 1
                }
            };
            v.insert("mesh".into(), json!(gm));
        }
        if let Some(ci) = n.camera.filter(|c| *c < scene.cameras.len()) {
            let g = *camera_of.entry(ci).or_insert_with(|| {
                cameras.push(camera_json(&scene.cameras[ci]));
                cameras.len() - 1
            });
            v.insert("camera".into(), json!(g));
        }
        let mut ext = Map::new();
        if let Some(li) = n.light.filter(|l| *l < scene.lights.len()) {
            let g = *light_of.entry(li).or_insert_with(|| {
                lights.push(light_json(&scene.lights[li], &n.world, opts.native));
                lights.len() - 1
            });
            ext.insert("KHR_lights_punctual".into(), json!({ "light": g }));
            out.used.insert("KHR_lights_punctual");
        }
        if !n.visible {
            ext.insert("KHR_node_visibility".into(), json!({"visible": false}));
            out.used.insert("KHR_node_visibility");
        }
        if !ext.is_empty() {
            v.insert("extensions".into(), Value::Object(ext));
        }
        let mut extras = Map::new();
        extras.insert("id".into(), json!(n.source_id.to_string()));
        if !n.metadata.is_empty() {
            extras.insert("metadata".into(), json!(n.metadata));
        }
        v.insert("extras".into(), json!({ "formshot": Value::Object(extras) }));
        nodes.push(Value::Object(v));
    }
    let roots: Vec<usize> = scene.nodes.iter().enumerate().filter(|(_, n)| n.parent.is_none_or(|p| p >= scene.nodes.len())).map(|(i, _)| i).collect();

    let mut asset = Map::new();
    asset.insert("version".into(), json!("2.0"));
    asset.insert("generator".into(), json!(if scene.generator.is_empty() { "FormShot" } else { scene.generator.as_str() }));
    if !scene.copyright.is_empty() {
        asset.insert("copyright".into(), json!(scene.copyright));
    }
    let mut doc = Map::new();
    doc.insert("asset".into(), Value::Object(asset));
    doc.insert("scene".into(), json!(0));
    doc.insert("scenes".into(), json!([{"name": scene.name, "nodes": roots}]));
    if !nodes.is_empty() {
        doc.insert("nodes".into(), Value::Array(nodes));
    }
    if !meshes.is_empty() {
        doc.insert("meshes".into(), Value::Array(meshes));
    }
    if !materials.is_empty() {
        doc.insert("materials".into(), Value::Array(materials));
    }
    if !out.textures.is_empty() {
        doc.insert("textures".into(), Value::Array(std::mem::take(&mut out.textures)));
        doc.insert("samplers".into(), Value::Array(std::mem::take(&mut out.samplers)));
    }
    if !out.images.is_empty() {
        doc.insert("images".into(), Value::Array(std::mem::take(&mut out.images)));
    }
    if !cameras.is_empty() {
        doc.insert("cameras".into(), Value::Array(cameras));
    }
    let mut root_ext = Map::new();
    if !lights.is_empty() {
        root_ext.insert("KHR_lights_punctual".into(), json!({ "lights": lights }));
    }
    if out.used.contains("KHR_materials_variants") {
        let names: Vec<Value> = scene.variants.iter().map(|n| json!({ "name": n })).collect();
        root_ext.insert("KHR_materials_variants".into(), json!({ "variants": names }));
    }
    if !root_ext.is_empty() {
        doc.insert("extensions".into(), Value::Object(root_ext));
    }
    if !out.used.is_empty() {
        doc.insert("extensionsUsed".into(), json!(out.used.iter().collect::<Vec<_>>()));
    }
    let mut bin = std::mem::take(&mut out.bin);
    while !bin.data.len().is_multiple_of(4) {
        bin.data.push(0);
    }
    if !bin.data.is_empty() {
        doc.insert("accessors".into(), Value::Array(bin.accessors));
        doc.insert("bufferViews".into(), Value::Array(bin.views));
        doc.insert("buffers".into(), json!([{"byteLength": bin.data.len()}]));
    }
    let mut text = serde_json::to_vec(&Value::Object(doc)).map_err(|e| IoError::Io(e.to_string()))?;
    while !text.len().is_multiple_of(4) {
        text.push(b' ');
    }
    let bin_chunk = if bin.data.is_empty() { 0 } else { 8 + bin.data.len() };
    let total = 12 + 8 + text.len() + bin_chunk;
    if total > u32::MAX as usize {
        return Err(IoError::Unsupported("a GLB larger than 4 GiB".into()));
    }
    let mut glb = Vec::with_capacity(total);
    glb.extend_from_slice(b"glTF");
    glb.extend_from_slice(&2u32.to_le_bytes());
    glb.extend_from_slice(&(total as u32).to_le_bytes());
    glb.extend_from_slice(&(text.len() as u32).to_le_bytes());
    glb.extend_from_slice(&0x4E4F_534Au32.to_le_bytes());
    glb.extend_from_slice(&text);
    if !bin.data.is_empty() {
        glb.extend_from_slice(&(bin.data.len() as u32).to_le_bytes());
        glb.extend_from_slice(&0x004E_4942u32.to_le_bytes());
        glb.extend_from_slice(&bin.data);
    }
    Ok(glb)
}
