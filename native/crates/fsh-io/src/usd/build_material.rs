//! Export materials as USD: a UsdPreviewSurface network for every reader and AR, an OpenPBR MaterialX shader beside
//! it, and the FormShot JSON in the Material's customData.

use super::{attr, connect, identifier, output, uniform, with_meta, Names};
use crate::export::{ExportAlpha, ExportMap, ExportMaterial, ExportScene, ExportValue, ExportWrap};
use crate::gltf_texture_transform;
use crate::usd::{Files, Prim, Property, Value};
use std::collections::HashMap;

/// Opacity a fully transmissive material gets on the preview surface (glass as tinted transparency).
pub(super) const GLASS_OPACITY: f32 = 0.15;

pub(super) struct Materials<'a> {
    scene: &'a ExportScene,
    ar: bool,
    images: HashMap<usize, String>,
    taken: Names,
    pub(super) files: Files,
}

struct Net<'n> {
    path: String,
    shaders: &'n mut Vec<Prim>,
    names: Names,
    readers: HashMap<usize, String>,
}

fn wrap(w: ExportWrap, mx: bool) -> &'static str {
    match (w, mx) {
        (ExportWrap::Repeat, false) => "repeat",
        (ExportWrap::Clamp, false) => "clamp",
        (ExportWrap::Mirror, false) => "mirror",
        (ExportWrap::Repeat, true) => "periodic",
        (ExportWrap::Clamp, true) => "clamp",
        (ExportWrap::Mirror, true) => "mirror",
    }
}

fn shader(name: &str, id: &str) -> Prim {
    let mut p = Prim::new("Shader", name);
    p.properties.push(uniform("info:id", "token", Value::Token(id.into())));
    p
}

/// The glass approximation of the preview surface: opacity left after transmission.
pub(super) fn glass_factor(m: &ExportMaterial) -> f32 {
    let t = if m.transmission.is_finite() { m.transmission.clamp(0.0, 1.0) } else { 0.0 };
    1.0 - (1.0 - GLASS_OPACITY) * t
}

fn tint(m: &ExportMaterial) -> [f32; 3] {
    let b = [m.base_colour[0], m.base_colour[1], m.base_colour[2]];
    if m.transmission <= 0.0 || !m.attenuation_distance.is_finite() || m.attenuation_distance <= 0.0 {
        return b;
    }
    let k = (0.1 / m.attenuation_distance).clamp(0.0, 1.0);
    let a = m.attenuation_colour;
    [0, 1, 2].map(|i| b[i] * (1.0 - k + k * a[i]))
}

/// True when the material has no maps at all.
pub(super) fn plain(m: &ExportMaterial) -> bool {
    [
        &m.base_colour_map,
        &m.metallic_roughness_map,
        &m.occlusion_map,
        &m.normal_map,
        &m.emissive_map,
        &m.clearcoat_map,
        &m.clearcoat_roughness_map,
    ]
    .iter()
    .all(|x| x.is_none())
}

impl<'a> Materials<'a> {
    pub(super) fn new(scene: &'a ExportScene, ar: bool) -> Self {
        Self { scene, ar, images: HashMap::new(), taken: Names::default(), files: Vec::new() }
    }

    fn image(&mut self, index: usize) -> Option<String> {
        if let Some(p) = self.images.get(&index) {
            return Some(p.clone());
        }
        let img = self.scene.images.get(index)?;
        let clean: String = img
            .name
            .chars()
            .map(|c| if c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_') { c } else { '_' })
            .collect();
        let ext = if img.mime == "image/jpeg" { "jpg" } else { "png" };
        let stem = clean.rsplit_once('.').map(|(s, _)| s.to_string()).unwrap_or(clean);
        let stem = if stem.trim_matches('_').is_empty() { format!("image{index}") } else { stem };
        let file = self.taken.unique_file(&stem, ext);
        let path = format!("textures/{file}");
        self.files.push((path.clone(), img.bytes.clone()));
        self.images.insert(index, path.clone());
        Some(path)
    }

    /// The Material prim at `path` (its parent scope's path plus `name`).
    pub(super) fn prim(&mut self, m: &ExportMaterial, name: &str, path: &str) -> Prim {
        let mut mat = Prim::new("Material", name);
        let mut shaders = Vec::new();
        let mut net = Net { path: path.to_string(), shaders: &mut shaders, names: Names::default(), readers: HashMap::new() };
        net.names.take("PreviewSurface");
        net.names.take("OpenPBR");
        let preview = self.preview(m, &mut net);
        mat.properties.push(connect("outputs:surface", "token", format!("{path}/PreviewSurface.outputs:surface")));
        let mut children = vec![preview];
        if !self.ar {
            let pbr = self.openpbr(m, &mut net);
            mat.properties.push(connect("outputs:mtlx:surface", "token", format!("{path}/OpenPBR.outputs:surface")));
            children.push(pbr);
            if let Some(json) = &m.native {
                mat.metadata.push((
                    "customData".into(),
                    Value::Dictionary(vec![("formshotMaterial".into(), Value::String(json.clone()))]),
                ));
            }
        }
        children.append(&mut shaders);
        mat.children = children;
        mat
    }

    fn reader(&mut self, net: &mut Net, set: usize) -> String {
        if let Some(p) = net.readers.get(&set) {
            return p.clone();
        }
        let varname = if set == 0 { "st".to_string() } else { format!("st{set}") };
        let name = net.names.unique(&format!("Read_{varname}"));
        let mut r = shader(&name, "UsdPrimvarReader_float2");
        r.properties.push(attr("inputs:varname", "string", Value::String(varname)));
        r.properties.push(output("outputs:result", "float2"));
        net.shaders.push(r);
        let out = format!("{}/{name}.outputs:result", net.path);
        net.readers.insert(set, out.clone());
        out
    }

    /// A UsdUVTexture for a map; returns the texture's path, or `None` when its image is missing.
    #[allow(clippy::too_many_arguments)]
    fn texture(
        &mut self,
        net: &mut Net,
        purpose: &str,
        map: &ExportMap,
        srgb: bool,
        scale: [f32; 4],
        bias: [f32; 4],
        outputs: &[(&str, &str)],
    ) -> Option<String> {
        let file = self.image(map.image)?;
        let mut st = self.reader(net, map.uv_set);
        if !map.untransformed() {
            let t = gltf_texture_transform(map.offset, map.rotation, map.scale);
            let name = net.names.unique(&format!("{purpose}Transform"));
            let mut x = shader(&name, "UsdTransform2d");
            x.properties.push(connect("inputs:in", "float2", st));
            x.properties.push(attr("inputs:rotation", "float", Value::Float(t.rotation.to_degrees())));
            x.properties.push(attr("inputs:scale", "float2", Value::Float2(t.scale)));
            x.properties.push(attr("inputs:translation", "float2", Value::Float2(t.offset)));
            x.properties.push(output("outputs:result", "float2"));
            net.shaders.push(x);
            st = format!("{}/{name}.outputs:result", net.path);
        }
        let name = net.names.unique(&format!("{purpose}Texture"));
        let mut t = shader(&name, "UsdUVTexture");
        t.properties.push(attr("inputs:file", "asset", Value::Asset(file)));
        t.properties.push(connect("inputs:st", "float2", st));
        t.properties.push(attr("inputs:wrapS", "token", Value::Token(wrap(map.wrap_s, false).into())));
        t.properties.push(attr("inputs:wrapT", "token", Value::Token(wrap(map.wrap_t, false).into())));
        t.properties.push(attr("inputs:sourceColorSpace", "token", Value::Token(if srgb { "sRGB" } else { "raw" }.into())));
        if scale != [1.0; 4] {
            t.properties.push(attr("inputs:scale", "float4", Value::Float4(scale)));
        }
        if bias != [0.0; 4] {
            t.properties.push(attr("inputs:bias", "float4", Value::Float4(bias)));
        }
        for (o, ty) in outputs {
            t.properties.push(output(&format!("outputs:{o}"), ty));
        }
        net.shaders.push(t);
        Some(format!("{}/{name}", net.path))
    }

    fn preview(&mut self, m: &ExportMaterial, net: &mut Net) -> Prim {
        let mut s = shader("PreviewSurface", "UsdPreviewSurface");
        let mut inputs: Vec<Property> = Vec::new();
        let glass = glass_factor(m);
        let alpha = m.base_colour[3];
        let uses_alpha = !matches!(m.alpha, ExportAlpha::Opaque);
        let base_map = m.base_colour_map.as_ref().and_then(|map| {
            let c = tint(m);
            let a = if uses_alpha { alpha * glass } else { 1.0 };
            self.texture(net, "BaseColor", map, true, [c[0], c[1], c[2], a], [0.0; 4], &[("rgb", "float3"), ("a", "float")])
        });
        match &base_map {
            Some(t) => inputs.push(connect("inputs:diffuseColor", "color3f", format!("{t}.outputs:rgb"))),
            None => inputs.push(attr("inputs:diffuseColor", "color3f", Value::Float3(tint(m)))),
        }
        let emissive = m.emissive.map(|e| e * if m.emissive_strength.is_finite() { m.emissive_strength.max(0.0) } else { 1.0 });
        let em_map = m.emissive_map.as_ref().and_then(|map| {
            self.texture(net, "Emissive", map, true, [emissive[0], emissive[1], emissive[2], 1.0], [0.0; 4], &[("rgb", "float3")])
        });
        match em_map {
            Some(t) => inputs.push(connect("inputs:emissiveColor", "color3f", format!("{t}.outputs:rgb"))),
            None if emissive != [0.0; 3] => inputs.push(attr("inputs:emissiveColor", "color3f", Value::Float3(emissive))),
            None => {}
        }
        let mr = m.metallic_roughness_map.as_ref().and_then(|map| {
            self.texture(net, "MetallicRoughness", map, false, [1.0, m.roughness, m.metallic, 1.0], [0.0; 4], &[("g", "float"), ("b", "float")])
        });
        match mr {
            Some(t) => {
                inputs.push(connect("inputs:metallic", "float", format!("{t}.outputs:b")));
                inputs.push(connect("inputs:roughness", "float", format!("{t}.outputs:g")));
            }
            None => {
                inputs.push(attr("inputs:metallic", "float", Value::Float(m.metallic)));
                inputs.push(attr("inputs:roughness", "float", Value::Float(m.roughness)));
            }
        }
        match (&base_map, uses_alpha) {
            (Some(t), true) => inputs.push(connect("inputs:opacity", "float", format!("{t}.outputs:a"))),
            (_, true) => inputs.push(attr("inputs:opacity", "float", Value::Float(alpha * glass))),
            (_, false) if glass < 1.0 => inputs.push(attr("inputs:opacity", "float", Value::Float(glass))),
            _ => {}
        }
        if let ExportAlpha::Mask(c) = m.alpha {
            inputs.push(attr("inputs:opacityThreshold", "float", Value::Float(c)));
        }
        inputs.push(attr("inputs:ior", "float", Value::Float(m.ior)));
        if m.clearcoat > 0.0 || m.clearcoat_map.is_some() {
            let cc = m.clearcoat_map.as_ref().and_then(|map| {
                self.texture(net, "Clearcoat", map, false, [m.clearcoat, 1.0, 1.0, 1.0], [0.0; 4], &[("r", "float")])
            });
            match cc {
                Some(t) => inputs.push(connect("inputs:clearcoat", "float", format!("{t}.outputs:r"))),
                None => inputs.push(attr("inputs:clearcoat", "float", Value::Float(m.clearcoat))),
            }
            let cr = m.clearcoat_roughness_map.as_ref().and_then(|map| {
                self.texture(net, "ClearcoatRoughness", map, false, [1.0, m.clearcoat_roughness, 1.0, 1.0], [0.0; 4], &[("g", "float")])
            });
            match cr {
                Some(t) => inputs.push(connect("inputs:clearcoatRoughness", "float", format!("{t}.outputs:g"))),
                None => inputs.push(attr("inputs:clearcoatRoughness", "float", Value::Float(m.clearcoat_roughness))),
            }
        }
        if let Some(map) = &m.normal_map {
            let n = if m.normal_scale.is_finite() { m.normal_scale } else { 1.0 };
            if let Some(t) = self.texture(net, "Normal", map, false, [2.0 * n, 2.0 * n, 2.0, 1.0], [-n, -n, -1.0, 0.0], &[("rgb", "float3")]) {
                inputs.push(connect("inputs:normal", "normal3f", format!("{t}.outputs:rgb")));
            }
        }
        if let Some(map) = &m.occlusion_map {
            let k = if m.occlusion_strength.is_finite() { m.occlusion_strength.clamp(0.0, 1.0) } else { 1.0 };
            if let Some(t) = self.texture(net, "Occlusion", map, false, [k, k, k, 1.0], [1.0 - k, 1.0 - k, 1.0 - k, 0.0], &[("r", "float")]) {
                inputs.push(connect("inputs:occlusion", "float", format!("{t}.outputs:r")));
            }
        }
        inputs.push(attr("inputs:useSpecularWorkflow", "int", Value::Int(0)));
        s.properties.extend(inputs);
        s.properties.push(output("outputs:surface", "token"));
        s
    }

    fn openpbr(&mut self, m: &ExportMaterial, net: &mut Net) -> Prim {
        let mut s = shader("OpenPBR", "ND_open_pbr_surface_surfaceshader");
        let mut values: Vec<(String, ExportValue)> = m.openpbr.iter().map(|(k, v)| (k.clone(), v.clone())).collect();
        if values.is_empty() {
            values = derived_openpbr(m);
        }
        let colour_map = m.base_colour_map.as_ref().filter(|map| map.untransformed());
        for (k, v) in values {
            if !super::super::usda::is_identifier(&k) {
                continue;
            }
            let name = format!("inputs:{k}");
            if k == "base_color" {
                if let Some(map) = colour_map {
                    if let Some(p) = self.mx_base_colour(m, map, net) {
                        s.properties.push(connect(&name, "color3f", p));
                        continue;
                    }
                }
            }
            s.properties.push(match v {
                ExportValue::Float(f) => attr(&name, "float", Value::Float(f)),
                ExportValue::Bool(b) => attr(&name, "bool", Value::Bool(b)),
                ExportValue::Colour(c) if k.contains("color") => attr(&name, "color3f", Value::Float3(c)),
                ExportValue::Colour(c) => attr(&name, "float3", Value::Float3(c)),
            });
        }
        s.properties.push(output("outputs:surface", "token"));
        s
    }

    fn mx_base_colour(&mut self, m: &ExportMaterial, map: &ExportMap, net: &mut Net) -> Option<String> {
        let file = self.image(map.image)?;
        let tc = net.names.unique("MxTexcoord");
        let mut g = shader(&tc, "ND_geompropvalue_vector2");
        let varname = if map.uv_set == 0 { "st".to_string() } else { format!("st{}", map.uv_set) };
        g.properties.push(attr("inputs:geomprop", "string", Value::String(varname)));
        g.properties.push(output("outputs:out", "float2"));
        net.shaders.push(g);
        let im = net.names.unique("MxBaseColor");
        let mut i = shader(&im, "ND_image_color3");
        i.properties.push(with_meta(
            attr("inputs:file", "asset", Value::Asset(file)),
            "colorSpace",
            Value::Token("srgb_texture".into()),
        ));
        i.properties.push(connect("inputs:texcoord", "float2", format!("{}/{tc}.outputs:out", net.path)));
        i.properties.push(attr("inputs:uaddressmode", "string", Value::String(wrap(map.wrap_s, true).into())));
        i.properties.push(attr("inputs:vaddressmode", "string", Value::String(wrap(map.wrap_t, true).into())));
        i.properties.push(output("outputs:out", "color3f"));
        net.shaders.push(i);
        let image_out = format!("{}/{im}.outputs:out", net.path);
        let c = [m.base_colour[0], m.base_colour[1], m.base_colour[2]];
        if c == [1.0; 3] {
            return Some(image_out);
        }
        let mul = net.names.unique("MxBaseColorFactor");
        let mut x = shader(&mul, "ND_multiply_color3");
        x.properties.push(connect("inputs:in1", "color3f", image_out));
        x.properties.push(attr("inputs:in2", "color3f", Value::Float3(c)));
        x.properties.push(output("outputs:out", "color3f"));
        net.shaders.push(x);
        Some(format!("{}/{mul}.outputs:out", net.path))
    }
}

/// OpenPBR parameters derived from the metallic-roughness fields when the scene gives none.
fn derived_openpbr(m: &ExportMaterial) -> Vec<(String, ExportValue)> {
    use ExportValue::{Bool, Colour, Float};
    let strength = if m.emissive_strength.is_finite() { m.emissive_strength.max(0.0) } else { 1.0 };
    let peak = m.emissive.iter().copied().fold(0.0f32, f32::max);
    let mut v = vec![
        ("base_color", Colour([m.base_colour[0], m.base_colour[1], m.base_colour[2]])),
        ("base_metalness", Float(m.metallic)),
        ("specular_weight", Float(m.specular)),
        ("specular_color", Colour(m.specular_colour)),
        ("specular_roughness", Float(m.roughness)),
        ("specular_ior", Float(m.ior)),
        ("specular_roughness_anisotropy", Float(m.anisotropy)),
        ("transmission_weight", Float(m.transmission)),
        ("coat_weight", Float(m.clearcoat)),
        ("coat_roughness", Float(m.clearcoat_roughness)),
        ("geometry_opacity", Float(if matches!(m.alpha, ExportAlpha::Opaque) { 1.0 } else { m.base_colour[3] })),
        ("geometry_thin_walled", Bool(m.transmission > 0.0 && m.thickness <= 0.0)),
    ];
    if m.transmission > 0.0 && m.attenuation_distance.is_finite() {
        v.push(("transmission_color", Colour(m.attenuation_colour)));
        v.push(("transmission_depth", Float(m.attenuation_distance)));
    }
    if m.sheen_colour.iter().any(|&c| c > 0.0) {
        let p = m.sheen_colour.iter().copied().fold(0.0f32, f32::max);
        v.push(("fuzz_weight", Float(p.min(1.0))));
        v.push(("fuzz_color", Colour(m.sheen_colour.map(|c| c / p))));
        v.push(("fuzz_roughness", Float(m.sheen_roughness)));
    }
    if m.iridescence > 0.0 {
        v.push(("thin_film_weight", Float(m.iridescence)));
        v.push(("thin_film_ior", Float(m.iridescence_ior)));
        v.push(("thin_film_thickness", Float(m.iridescence_thickness / 1000.0)));
    }
    if peak > 0.0 {
        v.push(("emission_color", Colour(m.emissive.map(|e| e / peak))));
        v.push(("emission_luminance", Float(peak * strength * crate::EMISSIVE_NITS_PER_UNIT)));
    }
    v.into_iter().map(|(k, x)| (k.to_string(), x)).collect()
}

impl Names {
    fn unique_file(&mut self, stem: &str, ext: &str) -> String {
        let base = identifier(stem, "image");
        let mut n = 0;
        loop {
            let candidate = if n == 0 { format!("{base}.{ext}") } else { format!("{base}_{n}.{ext}") };
            if self.take(&candidate) {
                return candidate;
            }
            n += 1;
        }
    }
}
