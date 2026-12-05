//! USD materials to raw materials: UsdPreviewSurface networks with UsdUVTexture, UsdTransform2d and primvar readers,
//! OpenPBR and Standard Surface MaterialX shaders, and the FormShot JSON a FormShot export keeps in customData.

use super::{absolute, attr_value, note, scalar, Assets, Reader, View};
use crate::error::IoError;
use crate::usd::{PropertyKind, Value};
use crate::{RawMaterial, RawMaterialExtra, RawSlot, RawTexture, EMISSIVE_NITS_PER_UNIT};
use fsh_scene::fsh_materials::{ColourSpace, Wrap};
use fsh_scene::{Channel, MapProjection, MaterialInput, SurfaceParams, TextureRole, TextureSlot, UvTransform};

enum In<'a> {
    Value(&'a Value),
    Link(View<'a>, String),
    Missing,
}

struct Tex {
    index: usize,
    slot: TextureSlot,
    scale: [f32; 4],
    bias: [f32; 4],
}

fn id<'a>(v: &View<'a>) -> &'a str {
    v.token("info:id").unwrap_or("")
}

fn colour(v: &Value) -> Option<[f32; 3]> {
    match v {
        Value::Float3(c) => Some(*c),
        Value::Double3(c) => Some(c.map(|x| x as f32)),
        Value::Float4(c) => Some([c[0], c[1], c[2]]),
        v => scalar(v).map(|s| [s; 3]),
    }
}

fn four(v: Option<&Value>, fallback: [f32; 4]) -> [f32; 4] {
    match v {
        Some(Value::Float4(c)) => *c,
        Some(Value::Float3(c)) => [c[0], c[1], c[2], fallback[3]],
        _ => fallback,
    }
}

fn channel_of(output: &str) -> (Channel, usize) {
    match output {
        "r" => (Channel::R, 0),
        "g" => (Channel::G, 1),
        "b" => (Channel::B, 2),
        "a" => (Channel::A, 3),
        _ => (Channel::Rgb, 0),
    }
}

fn wrap_of(t: Option<&str>) -> Wrap {
    match t {
        Some("mirror") => Wrap::Mirror,
        Some("clamp") | Some("black") => Wrap::Clamp,
        _ => Wrap::Repeat,
    }
}

fn unit(v: f32) -> f32 {
    if v.is_finite() {
        v
    } else {
        0.0
    }
}

impl<'a> Reader<'a, '_> {
    fn input(&mut self, shader: &View<'a>, name: &str) -> In<'a> {
        let mut owner = shader.clone();
        let mut prop = format!("inputs:{name}");
        for _ in 0..16 {
            let conn = owner.layers.iter().filter_map(|l| l.property(&prop)).find_map(|p| match &p.kind {
                PropertyKind::Attribute { connections, .. } if !connections.is_empty() => Some(connections[0].clone()),
                _ => None,
            });
            let Some(conn) = conn else {
                return match owner.layers.iter().filter_map(|l| l.property(&prop)).find_map(attr_value) {
                    Some(v) => In::Value(v),
                    None => In::Missing,
                };
            };
            let target = absolute(&owner.path, &conn);
            let Some((prim, pname)) = target.rsplit_once('.') else { return In::Missing };
            let Some(v) = self.layer.view(prim, &mut self.notes) else { return In::Missing };
            if v.type_name() == "Shader" {
                return In::Link(v, pname.strip_prefix("outputs:").unwrap_or(pname).to_string());
            }
            owner = v;
            prop = pname.to_string();
        }
        In::Missing
    }

    fn input_value(&mut self, shader: &View<'a>, name: &str) -> Option<&'a Value> {
        match self.input(shader, name) {
            In::Value(v) => Some(v),
            _ => None,
        }
    }

    fn image_uri(&mut self, file: &str) -> Option<String> {
        if let Some(u) = self.images.get(file) {
            return u.clone();
        }
        let uri = if file.contains("<UDIM>") {
            note(&mut self.notes, format!("UDIM texture {file} was left out"));
            None
        } else {
            match self.assets {
                Assets::None => {
                    note(&mut self.notes, format!("texture {file} was left out: the layer was read without its files"));
                    None
                }
                Assets::Package(files) => {
                    let inner = file.rsplit_once('[').map(|(_, r)| r.trim_end_matches(']')).unwrap_or(file);
                    let want = inner.trim_start_matches("./").trim_start_matches('/').replace('\\', "/");
                    let found = files
                        .iter()
                        .find(|(n, _)| *n == want)
                        .or_else(|| files.iter().find(|(n, _)| n.eq_ignore_ascii_case(&want)));
                    match found {
                        Some((n, bytes)) => {
                            let n = n.clone();
                            let bytes = bytes.clone();
                            Some(self.scene.add_image(n, bytes))
                        }
                        None => {
                            note(&mut self.notes, format!("texture {file} is not in the package"));
                            None
                        }
                    }
                }
                Assets::Folder(siblings) => match siblings.resolve(file) {
                    Ok(p) => Some(p.to_string_lossy().into_owned()),
                    Err(IoError::OutsideFolder(_)) => {
                        note(&mut self.notes, format!("texture file {file} lies outside the model's folder and was not read"));
                        Some(file.to_string())
                    }
                    Err(_) => {
                        note(&mut self.notes, format!("texture file {file} was not found beside the model"));
                        Some(file.to_string())
                    }
                },
            }
        };
        self.images.insert(file.to_string(), uri.clone());
        uri
    }

    fn register(&mut self, uri: String, role: TextureRole, uv_set: u32, srgb: bool) -> usize {
        let space: &'static str = if srgb { "srgb" } else { "linear" };
        let key = (uri.clone(), role as u8, uv_set, space);
        if let Some(&i) = self.textures.get(&key) {
            return i;
        }
        self.scene.textures.push(RawTexture { uri, role, uv_set, colour_space: space });
        let i = self.scene.textures.len() - 1;
        self.textures.insert(key, i);
        i
    }

    fn uv_source(&mut self, start: In<'a>) -> (String, UvTransform) {
        let mut varname = "st".to_string();
        let mut transform = UvTransform::default();
        let In::Link(mut v, _) = start else { return (varname, transform) };
        for _ in 0..8 {
            match id(&v) {
                "UsdTransform2d" => {
                    let rot = self.input_value(&v, "rotation").and_then(scalar).unwrap_or(0.0);
                    let scale = match self.input_value(&v, "scale") {
                        Some(Value::Float2(s)) => *s,
                        _ => [1.0, 1.0],
                    };
                    let offset = match self.input_value(&v, "translation") {
                        Some(Value::Float2(t)) => *t,
                        _ => [0.0, 0.0],
                    };
                    transform = UvTransform { offset, scale, rotation: unit(rot).to_radians(), ..UvTransform::default() };
                    match self.input(&v, "in") {
                        In::Link(n, _) => v = n,
                        _ => break,
                    }
                }
                i if i.starts_with("UsdPrimvarReader") || i.starts_with("ND_geompropvalue") => {
                    let key = if i.starts_with("ND_") { "geomprop" } else { "varname" };
                    if let Some(Value::String(s) | Value::Token(s)) = self.input_value(&v, key) {
                        varname = s.clone();
                    }
                    break;
                }
                "ND_texcoord_vector2" => break,
                _ => {
                    note(&mut self.notes, format!("texture coordinates through {} were read as st", id(&v)));
                    break;
                }
            }
        }
        (varname, transform)
    }

    fn texture(&mut self, tex: &View<'a>, output: &str, role: TextureRole, colour_input: bool) -> Option<Tex> {
        let kind = id(tex);
        let mx = kind.starts_with("ND_image_") || kind.starts_with("ND_tiledimage_");
        if kind != "UsdUVTexture" && !mx {
            note(&mut self.notes, format!("shader {kind:?} feeding a material input was not read"));
            return None;
        }
        let file = match self.input_value(tex, "file") {
            Some(Value::Asset(s) | Value::String(s)) if !s.is_empty() => s.clone(),
            _ => return None,
        };
        let st = self.input(tex, if mx { "texcoord" } else { "st" });
        let (varname, transform) = self.uv_source(st);
        let (wrap, srgb, scale, bias) = if mx {
            let srgb = tex
                .prop("inputs:file")
                .and_then(|p| p.metadata.iter().find(|(k, _)| k == "colorSpace"))
                .map(|(_, v)| matches!(v, Value::Token(s) | Value::String(s) if s.contains("srgb")))
                .unwrap_or(colour_input);
            let mode = match self.input_value(tex, "uaddressmode") {
                Some(Value::String(s) | Value::Token(s)) if s == "clamp" || s == "constant" => Some("clamp"),
                Some(Value::String(s) | Value::Token(s)) if s == "mirror" => Some("mirror"),
                _ => None,
            };
            (wrap_of(mode), srgb, [1.0; 4], [0.0; 4])
        } else {
            let s = self.input_value(tex, "wrapS").and_then(|v| if let Value::Token(t) | Value::String(t) = v { Some(t.as_str()) } else { None });
            let t = self.input_value(tex, "wrapT").and_then(|v| if let Value::Token(t) | Value::String(t) = v { Some(t.as_str()) } else { None });
            if s != t {
                note(&mut self.notes, "a texture wraps differently along s and t; its s wrapping is used for both");
            }
            if s == Some("black") || t == Some("black") {
                note(&mut self.notes, "black texture wrapping was read as clamping");
            }
            let space = self.input_value(tex, "sourceColorSpace").and_then(|v| if let Value::Token(t) | Value::String(t) = v { Some(t.as_str()) } else { None });
            let srgb = match space {
                Some("raw") => false,
                Some("sRGB") => true,
                _ => colour_input,
            };
            let scale = four(self.input_value(tex, "scale"), [1.0; 4]);
            let bias = four(self.input_value(tex, "bias"), [0.0; 4]);
            (wrap_of(s), srgb, scale, bias)
        };
        let uri = self.image_uri(&file)?;
        let set = self.uv_set(&varname);
        let index = self.register(uri, role, set, srgb);
        let (channel, _) = channel_of(output);
        let slot = TextureSlot {
            projection: MapProjection::Uv { set },
            transform,
            wrap,
            channel,
            colour_space: Some(if srgb { ColourSpace::Srgb } else { ColourSpace::Data }),
            multiply: true,
            ..TextureSlot::default()
        };
        Some(Tex { index, slot, scale, bias })
    }

    fn attach(&mut self, m: &mut RawMaterial, x: &mut RawMaterialExtra, input: Option<MaterialInput>, t: &Tex) {
        if !m.textures.contains(&t.index) {
            m.textures.push(t.index);
        }
        if let Some(input) = input {
            x.slots.push(RawSlot { input, texture: t.index, slot: t.slot.clone() });
        }
    }

    fn scalar_input(
        &mut self,
        s: &View<'a>,
        name: &str,
        input: MaterialInput,
        role: TextureRole,
        m: &mut RawMaterial,
        x: &mut RawMaterialExtra,
    ) -> Option<f32> {
        match self.input(s, name) {
            In::Value(v) => scalar(v),
            In::Link(t, out) => {
                let tex = self.texture(&t, &out, role, false)?;
                let (_, k) = channel_of(&out);
                if tex.bias[k] != 0.0 {
                    note(&mut self.notes, "texture bias on material inputs other than normals and occlusion was ignored");
                }
                self.attach(m, x, Some(input), &tex);
                Some(tex.scale[k])
            }
            In::Missing => None,
        }
    }

    fn preview(&mut self, s: &View<'a>, m: &mut RawMaterial, x: &mut RawMaterialExtra) {
        let mut alpha_textured = false;
        match self.input(s, "diffuseColor") {
            In::Value(v) => m.base_colour = colour(v).unwrap_or(m.base_colour),
            In::Link(t, out) => {
                if let Some(tex) = self.texture(&t, &out, TextureRole::BaseColour, true) {
                    m.base_colour = [tex.scale[0], tex.scale[1], tex.scale[2]];
                    self.attach(m, x, Some(MaterialInput::BaseColor), &tex);
                }
            }
            In::Missing => {}
        }
        match self.input(s, "opacity") {
            In::Value(v) => m.opacity = scalar(v).unwrap_or(1.0),
            In::Link(t, out) => {
                if let Some(mut tex) = self.texture(&t, &out, TextureRole::Opacity, false) {
                    let (_, k) = channel_of(&out);
                    m.opacity = tex.scale[k];
                    tex.slot.colour_space = Some(ColourSpace::Data);
                    self.attach(m, x, Some(MaterialInput::GeometryOpacity), &tex);
                    alpha_textured = true;
                }
            }
            In::Missing => {}
        }
        if let Some(c) = self.input_value(s, "opacityThreshold").and_then(scalar).filter(|c| *c > 0.0) {
            x.alpha_cutoff = Some(c);
            if !alpha_textured {
                m.opacity = if m.opacity >= c { 1.0 } else { 0.0 };
            }
        }
        if let Some(v) = self.scalar_input(s, "metallic", MaterialInput::BaseMetalness, TextureRole::Metalness, m, x) {
            m.metallic = v;
        }
        if let Some(v) = self.scalar_input(s, "roughness", MaterialInput::SpecularRoughness, TextureRole::Roughness, m, x) {
            m.roughness = v;
        }
        match self.input(s, "emissiveColor") {
            In::Value(v) => m.emissive = colour(v).unwrap_or([0.0; 3]),
            In::Link(t, out) => {
                if let Some(tex) = self.texture(&t, &out, TextureRole::Emission, true) {
                    m.emissive = [tex.scale[0], tex.scale[1], tex.scale[2]];
                    self.attach(m, x, Some(MaterialInput::EmissionColor), &tex);
                }
            }
            In::Missing => {}
        }
        if let In::Link(t, out) = self.input(s, "normal") {
            if let Some(mut tex) = self.texture(&t, &out, TextureRole::Normal, false) {
                tex.slot.multiply = false;
                tex.slot.channel = Channel::Rgb;
                tex.slot.strength = if (tex.scale[0] - 1.0).abs() > 1e-6 && tex.scale[0] > 0.0 { tex.scale[0] * 0.5 } else { 1.0 };
                self.attach(m, x, Some(MaterialInput::Normal), &tex);
            }
        }
        if let In::Link(t, out) = self.input(s, "occlusion") {
            if let Some(tex) = self.texture(&t, &out, TextureRole::Other, false) {
                self.attach(m, x, None, &tex);
            }
        }
        if let Some(v) = self.scalar_input(s, "clearcoat", MaterialInput::CoatWeight, TextureRole::Other, m, x) {
            m.clearcoat = v;
            x.coat_ior = Some(1.5);
        }
        if let Some(v) = self.scalar_input(s, "clearcoatRoughness", MaterialInput::CoatRoughness, TextureRole::Roughness, m, x) {
            m.clearcoat_roughness = v;
        }
        if let Some(v) = self.input_value(s, "ior").and_then(scalar) {
            m.ior = v;
        }
        if self.input_value(s, "useSpecularWorkflow").and_then(scalar).is_some_and(|v| v != 0.0) {
            x.specular_colour = self.input_value(s, "specularColor").and_then(colour);
            m.metallic = 0.0;
            note(&mut self.notes, "specular-workflow preview surfaces were read as dielectrics with a specular tint");
        }
        if !matches!(self.input(s, "displacement"), In::Missing) {
            note(&mut self.notes, "displacement was ignored");
        }
    }

    fn mtlx(&mut self, s: &View<'a>, standard: bool, full: bool, m: &mut RawMaterial, x: &mut RawMaterialExtra) {
        let names: [&str; 26] = if standard {
            [
                "base", "base_color", "metalness", "specular", "specular_color", "specular_roughness", "specular_IOR",
                "specular_anisotropy", "transmission", "transmission_color", "transmission_depth", "coat", "coat_roughness",
                "coat_IOR", "sheen", "sheen_color", "sheen_roughness", "emission", "emission_color", "thin_film_thickness",
                "thin_film_IOR", "opacity", "thin_walled", "transmission_dispersion", "", "",
            ]
        } else {
            [
                "base_weight", "base_color", "base_metalness", "specular_weight", "specular_color", "specular_roughness",
                "specular_ior", "specular_roughness_anisotropy", "transmission_weight", "transmission_color",
                "transmission_depth", "coat_weight", "coat_roughness", "coat_ior", "fuzz_weight", "fuzz_color",
                "fuzz_roughness", "emission_luminance", "emission_color", "thin_film_thickness", "thin_film_ior",
                "geometry_opacity", "geometry_thin_walled", "transmission_dispersion_abbe_number", "thin_film_weight",
                "transmission_dispersion_scale",
            ]
        };
        let f = |r: &mut Self, i: usize, d: f32| r.input_value(s, names[i]).and_then(scalar).unwrap_or(d);
        let weight = f(self, 0, if standard { 0.8 } else { 1.0 });
        let specular = f(self, 3, 1.0);
        let transmission = f(self, 8, 0.0);
        let depth = f(self, 10, 0.0);
        let coat_ior = f(self, 13, 1.5);
        let fuzz = f(self, 14, 0.0);
        let fuzz_rough = f(self, 16, if standard { 0.3 } else { 0.5 });
        let film_thick = f(self, 19, if standard { 0.0 } else { 0.5 });
        let film_ior = f(self, 20, if standard { 1.5 } else { 1.4 });
        let film_weight = if standard { (film_thick > 0.0) as u8 as f32 } else { f(self, 24, 0.0) };
        let abbe = f(self, 23, if standard { 0.0 } else { 20.0 });
        let dispersion = if standard { abbe } else { f(self, 25, 0.0) };
        let aniso = f(self, 7, 0.0);
        let c = |r: &mut Self, i: usize, d: [f32; 3]| r.input_value(s, names[i]).and_then(colour).unwrap_or(d);
        let spec_colour = c(self, 4, [1.0; 3]);
        let trans_colour = c(self, 9, [1.0; 3]);
        let fuzz_colour = c(self, 15, [1.0; 3]);
        x.specular_colour = Some(spec_colour);
        m.specular = specular;
        m.transmission = transmission;
        if transmission > 0.0 {
            m.opacity = 1.0;
            x.attenuation = Some((trans_colour, if depth > 0.0 { depth } else { f32::INFINITY }));
        }
        x.coat_ior = Some(coat_ior);
        if fuzz > 0.0 {
            x.sheen = Some((fuzz_colour.map(|v| v * fuzz), fuzz_rough));
        }
        if film_weight > 0.0 && film_thick > 0.0 {
            let micrometres = if standard { film_thick / 1000.0 } else { film_thick };
            x.thin_film = Some([film_weight, film_ior, micrometres]);
        }
        if dispersion > 0.0 && abbe > 0.0 {
            x.abbe = Some(abbe);
        }
        if aniso > 0.0 {
            x.anisotropy = Some(aniso);
        }
        if let Some(Value::Bool(b)) = self.input_value(s, names[22]) {
            x.thin_walled = Some(*b);
        } else if transmission > 0.0 {
            x.thin_walled = Some(depth <= 0.0);
        }
        if !full {
            if transmission > 0.0 && !x.slots.iter().any(|sl| sl.input == MaterialInput::BaseColor) {
                if let Some(b) = self.input_value(s, names[1]).and_then(colour) {
                    m.base_colour = b.map(|v| v * weight);
                }
            }
            return;
        }
        let base = match self.input(s, names[1]) {
            In::Value(v) => colour(v).unwrap_or([0.8; 3]),
            In::Link(t, out) => self.mx_colour_map(&t, &out, m, x).unwrap_or([0.8; 3]),
            In::Missing => {
                if standard {
                    [1.0; 3]
                } else {
                    [0.8; 3]
                }
            }
        };
        m.base_colour = base.map(|v| v * weight);
        m.metallic = f(self, 2, 0.0);
        m.roughness = f(self, 5, if standard { 0.2 } else { 0.3 });
        m.ior = f(self, 6, 1.5);
        m.clearcoat = f(self, 11, 0.0);
        m.clearcoat_roughness = f(self, 12, 0.0);
        let emission = f(self, 17, 0.0);
        let em_colour = c(self, 18, [1.0; 3]);
        if emission > 0.0 {
            m.emissive = em_colour;
            m.emissive_strength = if standard { emission } else { emission / EMISSIVE_NITS_PER_UNIT };
        }
        m.opacity = match self.input_value(s, names[21]) {
            Some(v) => colour(v).map(|c| (c[0] + c[1] + c[2]) / 3.0).unwrap_or(1.0),
            None => 1.0,
        };
        for name in names.iter().enumerate().filter(|(i, n)| !n.is_empty() && ![1, 21, 22].contains(i)).map(|(_, n)| n) {
            if matches!(self.input(s, name), In::Link(..)) {
                note(&mut self.notes, format!("MaterialX connections other than base colour images were not read ({name})"));
            }
        }
    }

    fn mx_colour_map(&mut self, t: &View<'a>, out: &str, m: &mut RawMaterial, x: &mut RawMaterialExtra) -> Option<[f32; 3]> {
        let (image, factor) = if id(t).starts_with("ND_multiply_color3") {
            match (self.input(t, "in1"), self.input(t, "in2")) {
                (In::Link(i, o), In::Value(v)) | (In::Value(v), In::Link(i, o)) => ((i, o), colour(v).unwrap_or([1.0; 3])),
                _ => return None,
            }
        } else {
            ((t.clone(), out.to_string()), [1.0; 3])
        };
        let tex = self.texture(&image.0, &image.1, TextureRole::BaseColour, true)?;
        self.attach(m, x, Some(MaterialInput::BaseColor), &tex);
        Some(factor)
    }

    fn native(&mut self, json: &str, m: &mut RawMaterial, x: &mut RawMaterialExtra) {
        let Ok(mat) = serde_json::from_str::<fsh_scene::Material>(json) else {
            note(&mut self.notes, "a FormShot material in customData could not be read; its USD shaders were used");
            return;
        };
        let p: &SurfaceParams = &mat.params;
        m.name = mat.name.clone();
        m.base_colour = p.base_color.to_linear_srgb().map(|v| v * p.base_weight);
        m.metallic = p.base_metalness;
        m.roughness = p.specular_roughness;
        m.specular = p.specular_weight;
        m.ior = p.specular_ior;
        m.transmission = p.transmission_weight;
        m.clearcoat = p.coat_weight;
        m.clearcoat_roughness = p.coat_roughness;
        m.opacity = p.geometry_opacity;
        m.emissive = [0.0; 3];
        m.emissive_strength = 1.0;
        if p.emission_luminance > 0.0 {
            m.emissive = p.emission_color.to_linear_srgb();
            m.emissive_strength = p.emission_luminance / EMISSIVE_NITS_PER_UNIT;
        }
        x.specular_colour = Some(p.specular_color.to_linear_srgb());
        x.coat_ior = Some(p.coat_ior);
        x.sheen = (p.fuzz_weight > 0.0).then(|| (p.fuzz_color.to_linear_srgb().map(|v| v * p.fuzz_weight), p.fuzz_roughness));
        x.attenuation = (p.transmission_depth > 0.0).then(|| (p.transmission_color.to_linear_srgb(), p.transmission_depth));
        x.thin_walled = Some(p.geometry_thin_walled);
        x.thin_film = (p.thin_film_weight > 0.0).then_some([p.thin_film_weight, p.thin_film_ior, p.thin_film_thickness]);
        x.abbe = (p.transmission_dispersion_scale > 0.0).then_some(p.transmission_dispersion_abbe_number);
        x.anisotropy = (p.specular_roughness_anisotropy > 0.0).then_some(p.specular_roughness_anisotropy);
        note(&mut self.notes, "FormShot materials kept in the file were restored from their parameters; their maps come from the preview surface");
    }

    fn surface(&mut self, mat: &View<'a>, output: &str) -> Option<View<'a>> {
        let p = mat.prop(output)?;
        let PropertyKind::Attribute { connections, .. } = &p.kind else { return None };
        let target = absolute(&mat.path, connections.first()?);
        let (prim, _) = target.rsplit_once('.')?;
        let mut v = self.layer.view(prim, &mut self.notes)?;
        for _ in 0..8 {
            if v.type_name() == "Shader" {
                return Some(v);
            }
            let PropertyKind::Attribute { connections, .. } = &v.prop("outputs:surface").or_else(|| v.prop("outputs:out"))?.kind else {
                return None;
            };
            let target = absolute(&v.path, connections.first()?);
            v = self.layer.view(target.rsplit_once('.')?.0, &mut self.notes)?;
        }
        None
    }

    /// The raw material for a Material prim's path, read once.
    pub(super) fn material(&mut self, path: &str) -> Option<usize> {
        if let Some(m) = self.materials.get(path) {
            return *m;
        }
        self.materials.insert(path.to_string(), None);
        let view = self.layer.view(path, &mut self.notes)?;
        if view.type_name() != "Material" {
            note(&mut self.notes, format!("a material binding names {path}, which is not a Material"));
            return None;
        }
        let mut m = RawMaterial { name: view.name.clone(), base_colour: [0.18; 3], ..RawMaterial::default() };
        let mut x = RawMaterialExtra::default();
        let preview = self.surface(&view, "outputs:surface").filter(|s| id(s) == "UsdPreviewSurface");
        let mx = self.surface(&view, "outputs:mtlx:surface").filter(|s| {
            let i = id(s);
            i.starts_with("ND_open_pbr_surface") || i.starts_with("ND_standard_surface")
        });
        if let Some(p) = &preview {
            self.preview(p, &mut m, &mut x);
        }
        if let Some(s) = &mx {
            let standard = id(s).starts_with("ND_standard_surface");
            self.mtlx(s, standard, preview.is_none(), &mut m, &mut x);
        }
        if preview.is_none() && mx.is_none() {
            note(&mut self.notes, format!("material {} has no preview surface or MaterialX surface FormShot reads", view.name));
        }
        let native = view.meta("customData").and_then(|d| match d {
            Value::Dictionary(e) => e.iter().find(|(k, _)| k == "formshotMaterial").map(|(_, v)| v),
            _ => None,
        });
        if let Some(Value::String(json)) = native {
            self.native(json, &mut m, &mut x);
        }
        self.scene.materials.push(m);
        let i = self.scene.materials.len() - 1;
        *self.scene.extra_mut(i) = x;
        self.materials.insert(path.to_string(), Some(i));
        Some(i)
    }
}
