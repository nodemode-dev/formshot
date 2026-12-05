use super::draft::{clamp_params, type_for, MapBinding, MaterialDraft};
use super::graph::{Bound, Image, Val};
use crate::convert::{surface_params, EMISSIVE_NITS_PER_UNIT};
use crate::raw::RawMaterial;
use fsh_core::Rgb;
use fsh_scene::{Channel, MapProjection, MaterialInput, SurfaceParams, TextureRole, TextureSlot};
use std::collections::BTreeMap;

/// The four surface models read, by MaterialX node category.
pub(super) const MODELS: [&str; 4] = ["open_pbr_surface", "standard_surface", "UsdPreviewSurface", "gltf_pbr"];

/// A shader's inputs by name.
pub(super) type Inputs = BTreeMap<String, Bound>;

enum FieldRef<'p> {
    F(&'p mut f32),
    C(&'p mut Rgb),
    B(&'p mut bool),
}

fn field_mut<'p>(p: &'p mut SurfaceParams, name: &str) -> Option<FieldRef<'p>> {
    use FieldRef::{B, C, F};
    Some(match name {
        "base_weight" => F(&mut p.base_weight),
        "base_color" => C(&mut p.base_color),
        "base_metalness" => F(&mut p.base_metalness),
        "base_diffuse_roughness" => F(&mut p.base_diffuse_roughness),
        "specular_weight" => F(&mut p.specular_weight),
        "specular_color" => C(&mut p.specular_color),
        "specular_roughness" => F(&mut p.specular_roughness),
        "specular_ior" => F(&mut p.specular_ior),
        "specular_roughness_anisotropy" => F(&mut p.specular_roughness_anisotropy),
        "transmission_weight" => F(&mut p.transmission_weight),
        "transmission_color" => C(&mut p.transmission_color),
        "transmission_depth" => F(&mut p.transmission_depth),
        "transmission_scatter" => C(&mut p.transmission_scatter),
        "transmission_scatter_anisotropy" => F(&mut p.transmission_scatter_anisotropy),
        "transmission_dispersion_scale" => F(&mut p.transmission_dispersion_scale),
        "transmission_dispersion_abbe_number" => F(&mut p.transmission_dispersion_abbe_number),
        "subsurface_weight" => F(&mut p.subsurface_weight),
        "subsurface_color" => C(&mut p.subsurface_color),
        "subsurface_radius" => F(&mut p.subsurface_radius),
        "subsurface_radius_scale" => C(&mut p.subsurface_radius_scale),
        "subsurface_scatter_anisotropy" => F(&mut p.subsurface_scatter_anisotropy),
        "fuzz_weight" => F(&mut p.fuzz_weight),
        "fuzz_color" => C(&mut p.fuzz_color),
        "fuzz_roughness" => F(&mut p.fuzz_roughness),
        "coat_weight" => F(&mut p.coat_weight),
        "coat_color" => C(&mut p.coat_color),
        "coat_roughness" => F(&mut p.coat_roughness),
        "coat_ior" => F(&mut p.coat_ior),
        "coat_darkening" => F(&mut p.coat_darkening),
        "thin_film_weight" => F(&mut p.thin_film_weight),
        "thin_film_thickness" => F(&mut p.thin_film_thickness),
        "thin_film_ior" => F(&mut p.thin_film_ior),
        "emission_luminance" => F(&mut p.emission_luminance),
        "emission_color" => C(&mut p.emission_color),
        "geometry_opacity" => F(&mut p.geometry_opacity),
        "geometry_thin_walled" => B(&mut p.geometry_thin_walled),
        _ => return None,
    })
}

fn aces(c: [f32; 3]) -> Rgb {
    Rgb::from_linear_srgb(c)
}

fn rgb_of(v: &[f32]) -> [f32; 3] {
    [v[0], v.get(1).copied().unwrap_or(v[0]), v.get(2).copied().unwrap_or(v[0])]
}

/// Sets an OpenPBR parameter from numbers (colours in linear Rec.709); false when FormShot has no such field.
fn set(p: &mut SurfaceParams, name: &str, v: &[f32]) -> bool {
    if v.is_empty() {
        return false;
    }
    match field_mut(p, name) {
        Some(FieldRef::F(f)) => *f = v[0],
        Some(FieldRef::C(c)) => *c = aces(rgb_of(v)),
        Some(FieldRef::B(b)) => *b = v[0] != 0.0,
        None => return false,
    }
    true
}

fn lobe_off(p: &SurfaceParams, name: &str) -> bool {
    (name.starts_with("subsurface_") && p.subsurface_weight == 0.0)
        || (name.starts_with("coat_") && p.coat_weight == 0.0)
        || (name.starts_with("fuzz_") && p.fuzz_weight == 0.0)
        || (name.starts_with("transmission_") && p.transmission_weight == 0.0)
        || (name.starts_with("thin_film_") && p.thin_film_weight == 0.0)
        || (name.starts_with("emission_") && p.emission_luminance == 0.0)
}

fn role_for(input: MaterialInput) -> TextureRole {
    match input {
        MaterialInput::BaseColor => TextureRole::BaseColour,
        MaterialInput::SpecularRoughness | MaterialInput::CoatRoughness => TextureRole::Roughness,
        MaterialInput::BaseMetalness => TextureRole::Metalness,
        MaterialInput::Normal => TextureRole::Normal,
        MaterialInput::Bump | MaterialInput::Displacement => TextureRole::Bump,
        MaterialInput::GeometryOpacity => TextureRole::Opacity,
        MaterialInput::EmissionColor => TextureRole::Emission,
        _ => TextureRole::Other,
    }
}

struct Build<'s> {
    d: MaterialDraft,
    inputs: &'s Inputs,
}

impl<'s> Build<'s> {
    fn new(name: &str, model: &str, inputs: &'s Inputs) -> Self {
        let d = MaterialDraft {
            name: name.to_string(),
            model: model.to_string(),
            type_id: "generic".into(),
            params: SurfaceParams::default(),
            given: Vec::new(),
            maps: Vec::new(),
            warnings: Vec::new(),
        };
        Self { d, inputs }
    }

    fn warn(&mut self, w: String) {
        if !self.d.warnings.contains(&w) {
            self.d.warnings.push(w);
        }
    }

    fn num(&self, name: &str, default: f32) -> f32 {
        match self.inputs.get(name) {
            Some(Bound::Value(Val::Num(v))) => v[0],
            Some(Bound::Value(Val::Bool(b))) => *b as u8 as f32,
            _ => default,
        }
    }

    fn col(&self, name: &str, default: [f32; 3]) -> [f32; 3] {
        match self.inputs.get(name) {
            Some(Bound::Value(Val::Num(v))) => rgb_of(v),
            _ => default,
        }
    }

    fn flag(&self, name: &str, default: bool) -> bool {
        match self.inputs.get(name) {
            Some(Bound::Value(Val::Bool(b))) => *b,
            Some(Bound::Value(Val::Num(v))) => v[0] != 0.0,
            _ => default,
        }
    }

    fn image(&self, name: &str) -> Option<&'s Image> {
        match self.inputs.get(name) {
            Some(Bound::Image(i)) => Some(i),
            _ => None,
        }
    }

    fn written(&self, name: &str) -> bool {
        matches!(self.inputs.get(name), Some(Bound::Value(_) | Bound::Image(_)))
    }

    fn broken(&mut self) {
        let list: Vec<(String, String)> = self
            .inputs
            .iter()
            .filter_map(|(k, b)| match b {
                Bound::Broken(why) => Some((k.clone(), why.clone())),
                _ => None,
            })
            .collect();
        for (k, why) in list {
            self.warn(format!("{k} is driven by {why}, which FormShot does not follow; the input's default value is used"));
        }
    }

    /// Binds an image to a slottable input (a factor sets the input's constant and multiplies); `None` input keeps
    /// the image with the material.
    fn bind(&mut self, input: Option<MaterialInput>, from: &str, img: &Image) {
        for n in &img.notes {
            self.warn(n.clone());
        }
        let mut slot = TextureSlot {
            projection: MapProjection::Uv { set: img.uv_set },
            transform: img.transform,
            wrap: img.wrap,
            filter: img.filter,
            colour_space: Some(img.colour_space),
            channel: img.channel,
            ..TextureSlot::default()
        };
        if let Some(i) = input {
            slot.strength = TextureSlot::for_input(i, fsh_core::TextureKey::NONE).strength;
            if !i.is_colour() && i != MaterialInput::Normal && slot.channel == Channel::Rgb {
                slot.channel = Channel::R;
            }
            if i == MaterialInput::Normal {
                slot.strength = img.normal.unwrap_or(1.0);
                slot.colour_space = Some(fsh_scene::fsh_materials::ColourSpace::Data);
                slot.channel = Channel::Rgb;
            } else if img.normal.is_some() {
                self.warn(format!("{from}: a normal map drives an input that is not a normal; it was read as an image"));
            }
            if let Some(k) = &img.factor {
                if set(&mut self.d.params, i.name(), k) {
                    slot.multiply = true;
                }
            }
        }
        let role = input.map(role_for).unwrap_or(TextureRole::Other);
        self.d.maps.push(MapBinding { input, source: img.source.clone(), file: img.file.clone(), role, colour_space: img.colour_space, slot });
    }

    /// Binds the image of a source input to a FormShot input when a slot can carry it, else warns (unless the
    /// lobe it belongs to is off).
    fn bind_or_warn(&mut self, from: &str, openpbr: &str, input: Option<MaterialInput>) {
        let Some(img) = self.image(from) else { return };
        let weight = openpbr.ends_with("_weight") || openpbr == "emission_luminance";
        if !weight && lobe_off(&self.d.params, openpbr) {
            return;
        }
        match input.filter(|i| i.slottable()) {
            Some(i) => {
                self.bind(Some(i), from, img);
                self.d.give(openpbr);
            }
            None => self.warn(format!("{from}: an image drives it, which a FormShot texture slot cannot; its value is used")),
        }
    }

    fn finish(mut self) -> MaterialDraft {
        self.broken();
        let p = &mut self.d.params;
        clamp_params(p);
        self.d.type_id = type_for(p).to_string();
        self.d
    }
}

fn open_pbr(name: &str, inputs: &Inputs) -> MaterialDraft {
    let mut b = Build::new(name, "open_pbr_surface", inputs);
    for (k, bound) in inputs {
        let v = match bound {
            Bound::Value(Val::Num(v)) => v.clone(),
            Bound::Value(Val::Bool(t)) => vec![*t as u8 as f32],
            _ => continue,
        };
        if set(&mut b.d.params, k, &v) {
            b.d.give(k);
        } else if !k.starts_with("geometry_") && v.iter().any(|x| *x != 0.0) {
            b.warn(format!("{k} has no FormShot counterpart and was left out"));
        }
    }
    for k in inputs.keys() {
        match k.as_str() {
            "geometry_normal" => b.bind_or_warn(k, "normal", Some(MaterialInput::Normal)),
            "geometry_coat_normal" | "geometry_tangent" | "geometry_coat_tangent" => {
                if b.image(k).is_some() && !(k.contains("coat") && b.d.params.coat_weight == 0.0) {
                    b.warn(format!("{k}: an image drives it, which FormShot does not read"));
                }
            }
            other => b.bind_or_warn(other, other, MaterialInput::parse(other)),
        }
    }
    b.finish()
}

fn standard_surface(name: &str, inputs: &Inputs) -> MaterialDraft {
    let mut b = Build::new(name, "standard_surface", inputs);
    let base = b.num("base", 0.8);
    let base_color = b.col("base_color", [1.0; 3]);
    let metalness = b.num("metalness", 0.0);
    let specular = b.num("specular", 1.0);
    let spec_color = b.col("specular_color", [1.0; 3]);
    let coat = b.num("coat", 0.0);
    let coat_color = b.col("coat_color", [1.0; 3]);
    let tint = coat_color.map(|c| 1.0 + (c - 1.0) * coat);
    let film_um = b.num("thin_film_thickness", 0.0) * 0.001;
    let opacity = b.col("opacity", [1.0; 3]);
    let metal_coat = coat * metalness > 0.0;
    {
        let mut p = b.d.params;
        p.base_weight = base;
        p.base_color = aces([base_color[0] * tint[0], base_color[1] * tint[1], base_color[2] * tint[2]]);
        p.base_diffuse_roughness = b.num("diffuse_roughness", 0.0);
        p.base_metalness = metalness;
        p.specular_weight = if metalness > 0.0 { 1.0 } else { specular };
        p.specular_color = if spec_color.iter().sum::<f32>() == 0.0 { Rgb::WHITE } else { aces(spec_color) };
        p.specular_roughness = b.num("specular_roughness", 0.2);
        p.specular_ior = b.num("specular_IOR", 1.5);
        p.specular_roughness_anisotropy = b.num("specular_anisotropy", 0.0);
        p.transmission_weight = b.num("transmission", 0.0);
        p.transmission_color = aces(b.col("transmission_color", [1.0; 3]));
        p.transmission_depth = b.num("transmission_depth", 0.0);
        p.transmission_scatter = aces(b.col("transmission_scatter", [0.0; 3]));
        p.transmission_scatter_anisotropy = b.num("transmission_scatter_anisotropy", 0.0);
        p.transmission_dispersion_scale = b.num("transmission_dispersion", 0.0);
        p.subsurface_weight = b.num("subsurface", 0.0);
        p.subsurface_color = aces(b.col("subsurface_color", [1.0; 3]));
        p.subsurface_radius = b.num("subsurface_scale", 1.0);
        p.subsurface_radius_scale = aces(b.col("subsurface_radius", [1.0; 3]));
        p.subsurface_scatter_anisotropy = b.num("subsurface_anisotropy", 0.0);
        p.fuzz_weight = b.num("sheen", 0.0);
        p.fuzz_color = aces(b.col("sheen_color", [1.0; 3]));
        p.fuzz_roughness = b.num("sheen_roughness", 0.3).max(0.0).powf(0.4);
        p.coat_weight = if metal_coat { 0.0 } else { coat };
        p.coat_color = aces(coat_color);
        p.coat_roughness = b.num("coat_roughness", 0.1);
        p.coat_ior = b.num("coat_IOR", 1.5);
        p.coat_darkening = b.num("coat_affect_roughness", 0.0);
        p.thin_film_weight = if film_um > 0.0 { 1.0 } else { 0.0 };
        p.thin_film_thickness = film_um;
        p.thin_film_ior = b.num("thin_film_IOR", 1.5);
        p.emission_luminance = b.num("emission", 0.0) * EMISSIVE_NITS_PER_UNIT;
        p.emission_color = aces(b.col("emission_color", [1.0; 3]));
        p.geometry_opacity = opacity[0];
        p.geometry_thin_walled = b.flag("thin_walled", false);
        b.d.params = p;
    }
    const NAMES: [(&str, &str); 33] = [
        ("base", "base_weight"),
        ("base_color", "base_color"),
        ("diffuse_roughness", "base_diffuse_roughness"),
        ("metalness", "base_metalness"),
        ("specular", "specular_weight"),
        ("specular_color", "specular_color"),
        ("specular_roughness", "specular_roughness"),
        ("specular_IOR", "specular_ior"),
        ("specular_anisotropy", "specular_roughness_anisotropy"),
        ("transmission", "transmission_weight"),
        ("transmission_color", "transmission_color"),
        ("transmission_depth", "transmission_depth"),
        ("transmission_scatter", "transmission_scatter"),
        ("transmission_scatter_anisotropy", "transmission_scatter_anisotropy"),
        ("transmission_dispersion", "transmission_dispersion_scale"),
        ("subsurface", "subsurface_weight"),
        ("subsurface_color", "subsurface_color"),
        ("subsurface_scale", "subsurface_radius"),
        ("subsurface_radius", "subsurface_radius_scale"),
        ("subsurface_anisotropy", "subsurface_scatter_anisotropy"),
        ("sheen", "fuzz_weight"),
        ("sheen_color", "fuzz_color"),
        ("sheen_roughness", "fuzz_roughness"),
        ("coat", "coat_weight"),
        ("coat_color", "coat_color"),
        ("coat_roughness", "coat_roughness"),
        ("coat_IOR", "coat_ior"),
        ("coat_affect_roughness", "coat_darkening"),
        ("thin_film_thickness", "thin_film_thickness"),
        ("thin_film_IOR", "thin_film_ior"),
        ("emission", "emission_luminance"),
        ("emission_color", "emission_color"),
        ("opacity", "geometry_opacity"),
    ];
    for (ss, op) in NAMES {
        if b.written(ss) {
            b.d.give(op);
        }
    }
    if b.written("thin_walled") {
        b.d.give("geometry_thin_walled");
    }
    if b.written("thin_film_thickness") {
        b.d.give("thin_film_weight");
    }
    if b.written("coat_color") && coat > 0.0 {
        b.d.give("base_color");
    }
    for (k, d) in [("coat_anisotropy", 0.0), ("coat_rotation", 0.0), ("specular_rotation", 0.0), ("transmission_extra_roughness", 0.0), ("coat_affect_color", 0.0)] {
        if (b.num(k, d) - d).abs() > 1.0e-6 {
            b.warn(format!("{k} has no FormShot counterpart and was left out"));
        }
    }
    let tinted = tint.iter().any(|t| (t - 1.0).abs() > 1.0e-6);
    if let Some(img) = b.image("base_color") {
        let mut img = img.clone();
        if tinted {
            let k = img.factor.take().map(|f| rgb_of(&f)).unwrap_or([1.0; 3]);
            img.factor = Some(vec![k[0] * tint[0], k[1] * tint[1], k[2] * tint[2]]);
        }
        b.bind(Some(MaterialInput::BaseColor), "base_color", &img);
        if b.image("coat_color").is_some() && coat > 0.0 {
            b.warn("coat_color: an image tints the base colour, which FormShot cannot add to the base colour image; its value is used".into());
        }
    } else if let Some(img) = b.image("coat_color").filter(|_| coat > 0.0) {
        let mut img = img.clone();
        if (coat - 1.0).abs() > 1.0e-4 {
            b.warn("coat_color: an image partly tints the base colour (coat below 1); it was applied in full".into());
        }
        let k = img.factor.take().map(|f| rgb_of(&f)).unwrap_or([1.0; 3]);
        let f = [k[0] * base_color[0], k[1] * base_color[1], k[2] * base_color[2]];
        img.factor = f.iter().any(|v| (v - 1.0).abs() > 1.0e-6).then(|| f.to_vec());
        b.bind(Some(MaterialInput::BaseColor), "coat_color", &img);
    }
    b.bind_or_warn("metalness", "base_metalness", Some(MaterialInput::BaseMetalness));
    if metalness == 0.0 || b.image("metalness").is_some() {
        b.bind_or_warn("specular", "specular_weight", Some(MaterialInput::SpecularWeight));
    }
    b.bind_or_warn("specular_roughness", "specular_roughness", Some(MaterialInput::SpecularRoughness));
    if !metal_coat {
        b.bind_or_warn("coat", "coat_weight", Some(MaterialInput::CoatWeight));
        b.bind_or_warn("coat_roughness", "coat_roughness", Some(MaterialInput::CoatRoughness));
    }
    b.bind_or_warn("emission_color", "emission_color", Some(MaterialInput::EmissionColor));
    if let Some(img) = b.image("opacity") {
        let mut img = img.clone();
        if img.channel == Channel::Rgb {
            img.channel = Channel::R;
        }
        b.bind(Some(MaterialInput::GeometryOpacity), "opacity", &img);
        b.d.give("geometry_opacity");
    }
    b.bind_or_warn("normal", "normal", Some(MaterialInput::Normal));
    for (ss, op) in NAMES {
        if matches!(ss, "base_color" | "coat_color" | "metalness" | "specular" | "specular_roughness" | "coat" | "coat_roughness" | "emission_color" | "opacity") {
            continue;
        }
        b.bind_or_warn(ss, op, None);
    }
    if b.image("coat_normal").is_some() && b.d.params.coat_weight > 0.0 {
        b.warn("coat_normal: an image drives it, which FormShot does not read".into());
    }
    b.finish()
}

fn emission_map(b: &mut Build, from: &str, nits: f32) {
    if let Some(img) = b.image(from) {
        if b.d.params.emission_luminance == 0.0 {
            b.d.params.emission_luminance = nits;
            b.d.params.emission_color = Rgb::WHITE;
        }
        b.bind(Some(MaterialInput::EmissionColor), from, img);
        b.d.give("emission_color");
        b.d.give("emission_luminance");
    }
}

fn usd_preview(name: &str, inputs: &Inputs) -> MaterialDraft {
    let mut b = Build::new(name, "UsdPreviewSurface", inputs);
    let specular_flow = b.num("useSpecularWorkflow", 0.0) != 0.0;
    let ior = b.num("ior", 1.5);
    let raw = RawMaterial {
        name: name.to_string(),
        base_colour: b.col("diffuseColor", [0.18; 3]),
        opacity: b.num("opacity", 1.0),
        metallic: if specular_flow { 0.0 } else { b.num("metallic", 0.0) },
        roughness: b.num("roughness", 0.5),
        emissive: b.col("emissiveColor", [0.0; 3]),
        ior,
        clearcoat: b.num("clearcoat", 0.0),
        clearcoat_roughness: b.num("clearcoatRoughness", 0.01),
        ..RawMaterial::default()
    };
    b.d.params = surface_params(&raw);
    if raw.clearcoat > 0.0 {
        b.d.params.coat_ior = 1.5;
    }
    if specular_flow {
        let f0 = ((ior - 1.0) / (ior + 1.0)).powi(2).max(1.0e-4);
        let c = b.col("specularColor", [0.0; 3]).map(|v| (v / f0).clamp(0.0, 1.0));
        b.d.params.specular_color = aces(c);
        b.d.give("specular_color");
    }
    for (usd, op) in [
        ("diffuseColor", "base_color"),
        ("opacity", "geometry_opacity"),
        ("metallic", "base_metalness"),
        ("roughness", "specular_roughness"),
        ("emissiveColor", "emission_color"),
        ("ior", "specular_ior"),
        ("clearcoat", "coat_weight"),
        ("clearcoatRoughness", "coat_roughness"),
    ] {
        if b.written(usd) {
            b.d.give(op);
        }
    }
    if b.num("opacityThreshold", 0.0) > 0.0 {
        b.warn("opacityThreshold: coverage stays soft; the threshold is not applied".into());
    }
    b.bind_or_warn("diffuseColor", "base_color", Some(MaterialInput::BaseColor));
    if !specular_flow {
        b.bind_or_warn("metallic", "base_metalness", Some(MaterialInput::BaseMetalness));
    }
    b.bind_or_warn("roughness", "specular_roughness", Some(MaterialInput::SpecularRoughness));
    b.bind_or_warn("clearcoat", "coat_weight", Some(MaterialInput::CoatWeight));
    b.bind_or_warn("clearcoatRoughness", "coat_roughness", Some(MaterialInput::CoatRoughness));
    b.bind_or_warn("opacity", "geometry_opacity", Some(MaterialInput::GeometryOpacity));
    emission_map(&mut b, "emissiveColor", EMISSIVE_NITS_PER_UNIT);
    b.bind_or_warn("normal", "normal", Some(MaterialInput::Normal));
    b.bind_or_warn("displacement", "displacement", Some(MaterialInput::Displacement));
    if let Some(img) = b.image("occlusion") {
        b.bind(None, "occlusion", img);
    }
    for k in ["specularColor", "ior"] {
        if b.image(k).is_some() {
            b.warn(format!("{k}: an image drives it, which a FormShot texture slot cannot; its value is used"));
        }
    }
    b.finish()
}

fn gltf_pbr(name: &str, inputs: &Inputs) -> MaterialDraft {
    let mut b = Build::new(name, "gltf_pbr", inputs);
    let alpha_mode = b.num("alpha_mode", 0.0) as i32;
    let raw = RawMaterial {
        name: name.to_string(),
        base_colour: b.col("base_color", [1.0; 3]),
        opacity: if alpha_mode == 0 { 1.0 } else { b.num("alpha", 1.0) },
        metallic: b.num("metallic", 1.0),
        roughness: b.num("roughness", 1.0),
        specular: b.num("specular", 1.0),
        emissive: b.col("emissive", [0.0; 3]),
        emissive_strength: b.num("emissive_strength", 1.0),
        transmission: b.num("transmission", 0.0),
        ior: b.num("ior", 1.5),
        clearcoat: b.num("clearcoat", 0.0),
        clearcoat_roughness: b.num("clearcoat_roughness", 0.0),
        ..RawMaterial::default()
    };
    let mut p = surface_params(&raw);
    if b.written("specular_color") {
        p.specular_color = aces(b.col("specular_color", [1.0; 3]).map(|v| v.clamp(0.0, 1.0)));
    }
    if raw.clearcoat > 0.0 {
        p.coat_ior = 1.5;
    }
    let sheen = b.col("sheen_color", [0.0; 3]);
    let peak = sheen.iter().copied().fold(0.0f32, f32::max);
    if peak > 0.0 {
        p.fuzz_weight = peak.min(1.0);
        p.fuzz_color = aces(sheen.map(|v| v / peak));
        p.fuzz_roughness = b.num("sheen_roughness", 0.0).clamp(0.0, 1.0);
    }
    let thickness = b.num("thickness", 0.0);
    let distance = b.num("attenuation_distance", f32::INFINITY);
    if thickness > 0.0 && distance.is_finite() && distance > 0.0 {
        p.transmission_color = aces(b.col("attenuation_color", [1.0; 3]).map(|v| v.clamp(0.0, 1.0)));
        p.transmission_depth = distance;
    }
    p.geometry_thin_walled = thickness <= 0.0 && raw.transmission > 0.0;
    let iridescence = b.num("iridescence", 0.0);
    if iridescence > 0.0 {
        p.thin_film_weight = iridescence.clamp(0.0, 1.0);
        p.thin_film_ior = b.num("iridescence_ior", 1.3).clamp(1.0, 3.0);
        p.thin_film_thickness = (b.num("iridescence_thickness", 100.0) / 1000.0).clamp(0.0, 10.0);
    }
    let dispersion = b.num("dispersion", 0.0);
    if dispersion > 0.0 {
        p.transmission_dispersion_scale = 1.0;
        p.transmission_dispersion_abbe_number = (20.0 / dispersion).clamp(1.0, 200.0);
    }
    p.specular_roughness_anisotropy = b.num("anisotropy_strength", 0.0).clamp(0.0, 1.0);
    b.d.params = p;
    for (g, op) in [
        ("base_color", "base_color"),
        ("metallic", "base_metalness"),
        ("roughness", "specular_roughness"),
        ("specular", "specular_weight"),
        ("specular_color", "specular_color"),
        ("emissive", "emission_color"),
        ("transmission", "transmission_weight"),
        ("ior", "specular_ior"),
        ("clearcoat", "coat_weight"),
        ("clearcoat_roughness", "coat_roughness"),
        ("sheen_color", "fuzz_color"),
        ("sheen_roughness", "fuzz_roughness"),
        ("attenuation_color", "transmission_color"),
        ("attenuation_distance", "transmission_depth"),
        ("iridescence", "thin_film_weight"),
        ("iridescence_ior", "thin_film_ior"),
        ("iridescence_thickness", "thin_film_thickness"),
        ("dispersion", "transmission_dispersion_scale"),
        ("anisotropy_strength", "specular_roughness_anisotropy"),
    ] {
        if b.written(g) {
            b.d.give(op);
        }
    }
    if alpha_mode != 0 && b.written("alpha") {
        b.d.give("geometry_opacity");
    }
    if alpha_mode == 1 {
        b.warn("alpha_mode MASK: coverage stays soft; the cutoff is not applied".into());
    }
    b.bind_or_warn("base_color", "base_color", Some(MaterialInput::BaseColor));
    if alpha_mode != 0 {
        b.bind_or_warn("alpha", "geometry_opacity", Some(MaterialInput::GeometryOpacity));
    }
    b.bind_or_warn("metallic", "base_metalness", Some(MaterialInput::BaseMetalness));
    b.bind_or_warn("roughness", "specular_roughness", Some(MaterialInput::SpecularRoughness));
    b.bind_or_warn("specular", "specular_weight", Some(MaterialInput::SpecularWeight));
    b.bind_or_warn("clearcoat", "coat_weight", Some(MaterialInput::CoatWeight));
    b.bind_or_warn("clearcoat_roughness", "coat_roughness", Some(MaterialInput::CoatRoughness));
    let strength = b.num("emissive_strength", 1.0).max(0.0);
    emission_map(&mut b, "emissive", strength * EMISSIVE_NITS_PER_UNIT);
    b.bind_or_warn("normal", "normal", Some(MaterialInput::Normal));
    if let Some(img) = b.image("occlusion") {
        b.bind(None, "occlusion", img);
    }
    for k in ["specular_color", "transmission", "sheen_color", "sheen_roughness", "thickness", "iridescence", "iridescence_thickness", "clearcoat_normal", "anisotropy_strength", "anisotropy_rotation"] {
        if b.image(k).is_some() {
            b.warn(format!("{k}: an image drives it, which a FormShot texture slot cannot; its value is used"));
        }
    }
    b.finish()
}

/// A shader node's inputs as a draft of one of the four models.
pub(super) fn draft(model: &str, name: &str, inputs: &Inputs) -> Option<MaterialDraft> {
    Some(match model {
        "open_pbr_surface" => open_pbr(name, inputs),
        "standard_surface" => standard_surface(name, inputs),
        "UsdPreviewSurface" => usd_preview(name, inputs),
        "gltf_pbr" => gltf_pbr(name, inputs),
        _ => return None,
    })
}

/// Adds the image of a displacement shader as the displacement slot, at the shader's scale in metres per unit.
pub(super) fn displacement(d: &mut MaterialDraft, img: &Image, scale: f32) {
    let mut slot = TextureSlot {
        projection: MapProjection::Uv { set: img.uv_set },
        transform: img.transform,
        wrap: img.wrap,
        filter: img.filter,
        colour_space: Some(fsh_scene::fsh_materials::ColourSpace::Data),
        channel: if img.channel == Channel::Rgb { Channel::R } else { img.channel },
        ..TextureSlot::default()
    };
    slot.strength = if scale.is_finite() { scale.clamp(-1.0e3, 1.0e3) } else { 0.01 };
    d.maps.push(MapBinding {
        input: Some(MaterialInput::Displacement),
        source: img.source.clone(),
        file: img.file.clone(),
        role: TextureRole::Bump,
        colour_space: fsh_scene::fsh_materials::ColourSpace::Data,
        slot,
    });
    d.give("displacement");
}
