//! FormShot materials as glTF style metallic-roughness materials with maps a writer can carry directly.

use fsh_core::{srgb_decode, srgb_encode, Rgb, TextureKey};
use fsh_io::export::{BakeReason, ExportImage, ExportMap, ExportMaterial, ExportValue, ExportWrap};
use fsh_io::{decode_image, detect_image, ImageFormat, ImagePixels, Picture, Samples};
use fsh_scene::fsh_materials::{ColourSpace, Filter, Wrap};
use fsh_scene::{Channel, MapProjection, Material, MaterialInput, SurfaceParams, TextureRef, TextureSlot};
use std::collections::{BTreeMap, BTreeSet};
use std::rc::Rc;

/// Luminance in nits of an emissive colour of 1 at strength 1 (the glTF reader's scale).
const NITS_PER_UNIT: f32 = fsh_io::EMISSIVE_NITS_PER_UNIT;

struct Raw {
    width: u32,
    height: u32,
    pixels: ImagePixels,
    direct: bool,
}

impl Raw {
    fn at(&self, i: usize) -> [f32; 4] {
        match &self.pixels {
            ImagePixels::Rgba8(v) => [0, 1, 2, 3].map(|c| v[i * 4 + c] as f32 / 255.0),
            ImagePixels::Rgba16(v) => [0, 1, 2, 3].map(|c| v[i * 4 + c] as f32 / 65535.0),
            ImagePixels::RgbaF32(v) => [0, 1, 2, 3].map(|c| v[i * 4 + c]),
        }
    }

    fn integer(&self) -> bool {
        !matches!(self.pixels, ImagePixels::RgbaF32(_))
    }

    fn sample(&self, x: u32, y: u32, w: u32, h: u32) -> [f32; 4] {
        let sx = ((x as u64 * self.width as u64) / w.max(1) as u64).min(self.width.saturating_sub(1) as u64) as usize;
        let sy = ((y as u64 * self.height as u64) / h.max(1) as u64).min(self.height.saturating_sub(1) as u64) as usize;
        self.at(sy * self.width as usize + sx)
    }
}

/// One slot read the way the material program reads it.
struct Src<'a> {
    input: MaterialInput,
    slot: &'a TextureSlot,
    space: ColourSpace,
    raw: Rc<Raw>,
}

impl Src<'_> {
    fn shaded(&self, t: [f32; 4]) -> [f32; 4] {
        let mut v = t;
        if self.raw.integer() && self.space == ColourSpace::Srgb {
            for c in v.iter_mut().take(3) {
                *c = srgb_decode(*c);
            }
        }
        self.space.to_shading(v)
    }

    fn scalar_of(t: [f32; 4], ch: Channel) -> f32 {
        match ch {
            Channel::R => t[0],
            Channel::G => t[1],
            Channel::B => t[2],
            Channel::A => t[3],
            Channel::Rgb | Channel::Luminance => Rgb::new(t[0], t[1], t[2]).luminance(),
        }
    }

    fn colour(&self, t: [f32; 4]) -> [f32; 3] {
        let s = self.shaded(t);
        let mut v = match self.slot.channel {
            Channel::Rgb => [s[0], s[1], s[2]],
            ch => [Self::scalar_of(s, ch); 3],
        };
        if self.slot.invert {
            v = v.map(|x| 1.0 - x);
        }
        Rgb::new(v[0], v[1], v[2]).to_linear_srgb()
    }

    fn scalar(&self, t: [f32; 4]) -> f32 {
        let mut v = Self::scalar_of(self.shaded(t), self.slot.channel);
        if self.slot.invert {
            v = 1.0 - v;
        }
        if self.slot.range != [0.0, 1.0] {
            v = self.slot.range[0] + v * (self.slot.range[1] - self.slot.range[0]);
        }
        v
    }

    fn direct_colour(&self) -> bool {
        self.raw.direct && self.space == ColourSpace::Srgb && self.slot.channel == Channel::Rgb && !self.slot.invert
    }

    fn direct_scalar(&self, ch: Channel) -> bool {
        let stored = ch == Channel::A || matches!(self.space, ColourSpace::Data | ColourSpace::Acescg);
        self.raw.direct && stored && self.slot.channel == ch && self.slot.range == [0.0, 1.0] && !self.slot.invert
    }
}

/// What one packed map holds: a colour in RGB, scalars in single channels.
struct Pack<'a> {
    name: String,
    rgb: Option<MaterialInput>,
    srgb: bool,
    channels: Vec<(usize, MaterialInput)>,
    reads: [bool; 4],
    factor_zero: [bool; 4],
    normal: bool,
    slots: &'a BTreeMap<MaterialInput, TextureSlot>,
}

/// Reads a texture's file bytes (embedded member or file on disk).
type Loader<'a> = dyn Fn(&TextureRef) -> Option<Vec<u8>> + 'a;

/// Pictures gathered for one export: the source pictures of the document's textures and the pictures packed for maps.
pub(crate) struct Pictures<'a> {
    load: Box<Loader<'a>>,
    refs: &'a BTreeMap<TextureKey, TextureRef>,
    pub(crate) images: Vec<ExportImage>,
    original: BTreeMap<TextureKey, Option<usize>>,
    decoded: BTreeMap<TextureKey, Option<Rc<Raw>>>,
    names: BTreeSet<String>,
    pub(crate) warnings: Vec<String>,
}

fn file_stem(path: &str) -> String {
    let base = path.rsplit(['/', '\\', ':']).next().unwrap_or(path);
    let stem = base.rsplit_once('.').map(|(s, _)| s).unwrap_or(base);
    let clean: String = stem.chars().map(|c| if c.is_ascii_alphanumeric() || c == '-' || c == '_' { c } else { '_' }).collect();
    if clean.is_empty() {
        "texture".into()
    } else {
        clean
    }
}

fn wrap_of(w: Wrap) -> ExportWrap {
    match w {
        Wrap::Repeat => ExportWrap::Repeat,
        Wrap::Clamp => ExportWrap::Clamp,
        Wrap::Mirror => ExportWrap::Mirror,
    }
}

/// A slot's transform (`uv' = R(r) (uv * s) + o` on uvs whose v grows upwards) as glTF texture transform values on
/// uvs whose v grows downwards; the inverse of `fsh_io::gltf_texture_transform`.
pub(crate) fn gltf_transform(slot: &TextureSlot) -> ([f32; 2], [f32; 2], f32) {
    let t = slot.transform;
    let (s, c) = t.rotation.sin_cos();
    let offset = [t.offset[0] - t.scale[1] * s, 1.0 - t.offset[1] - t.scale[1] * c];
    let clean = |v: f32| if v.abs() < 1.0e-7 { 0.0 } else { v };
    (offset.map(clean), t.scale, t.rotation)
}

fn same_mapping(a: &TextureSlot, b: &TextureSlot) -> bool {
    a.projection == b.projection && a.transform == b.transform && a.wrap == b.wrap && (a.filter == Filter::Nearest) == (b.filter == Filter::Nearest)
}

impl<'a> Pictures<'a> {
    pub(crate) fn new(refs: &'a BTreeMap<TextureKey, TextureRef>, load: impl Fn(&TextureRef) -> Option<Vec<u8>> + 'a) -> Self {
        Self {
            load: Box::new(load),
            refs,
            images: Vec::new(),
            original: BTreeMap::new(),
            decoded: BTreeMap::new(),
            names: BTreeSet::new(),
            warnings: Vec::new(),
        }
    }

    pub(crate) fn texture_ref(&self, key: TextureKey) -> Option<&TextureRef> {
        self.refs.get(&key)
    }

    fn unique(&mut self, stem: &str, ext: &str) -> String {
        let mut name = format!("{stem}.{ext}");
        let mut n = 2;
        while self.names.contains(&name) {
            name = format!("{stem}_{n}.{ext}");
            n += 1;
        }
        self.names.insert(name.clone());
        name
    }

    fn bytes(&mut self, key: TextureKey) -> Option<(String, Vec<u8>)> {
        let r = self.refs.get(&key)?;
        match (self.load)(r) {
            Some(b) => Some((r.path.clone(), b)),
            None => {
                self.warnings.push(format!("texture {} could not be read and was left out", r.path));
                None
            }
        }
    }

    /// The document texture as a picture of the export (PNG and JPEG as they are; HDR and EXR as 16-bit PNG,
    /// sRGB encoded when the texture is read as sRGB).
    pub(crate) fn original(&mut self, key: TextureKey) -> Option<usize> {
        if let Some(i) = self.original.get(&key) {
            return *i;
        }
        let out = self.make_original(key);
        self.original.insert(key, out);
        out
    }

    fn make_original(&mut self, key: TextureKey) -> Option<usize> {
        let (path, bytes) = self.bytes(key)?;
        let stem = file_stem(&path);
        match detect_image(&path, &bytes) {
            Some(ImageFormat::Png) | Some(ImageFormat::Jpeg) => {
                if let Some(same) = self.images.iter().position(|im| im.bytes == bytes) {
                    return Some(same);
                }
                let d = decode_image(&path, &bytes).ok()?;
                let png = detect_image(&path, &bytes) == Some(ImageFormat::Png);
                let name = self.unique(&stem, if png { "png" } else { "jpg" });
                self.images.push(ExportImage {
                    name,
                    mime: if png { "image/png" } else { "image/jpeg" }.into(),
                    bytes,
                    width: d.width,
                    height: d.height,
                });
            }
            _ => {
                let d = match decode_image(&path, &bytes) {
                    Ok(d) => d,
                    Err(e) => {
                        self.warnings.push(format!("texture {path} could not be decoded ({e}) and was left out"));
                        return None;
                    }
                };
                let srgb = self.refs.get(&key).and_then(|r| r.colour_space.as_deref()).and_then(ColourSpace::parse).unwrap_or(ColourSpace::Srgb) == ColourSpace::Srgb;
                let raw = Raw { width: d.width, height: d.height, pixels: d.pixels, direct: false };
                let n = (d.width as usize) * (d.height as usize);
                let mut samples = Vec::with_capacity(n * 4);
                for i in 0..n {
                    let t = raw.at(i);
                    for (c, v) in t.iter().enumerate() {
                        let v = if c < 3 && srgb && !raw.integer() { srgb_encode(v.max(0.0)) } else { *v };
                        samples.push((v.clamp(0.0, 1.0) * 65535.0).round() as u16);
                    }
                }
                let png = Picture::new(d.width, d.height, 4, Samples::U16(samples)).and_then(|p| fsh_io::write_png(&p));
                let Ok(png) = png else {
                    self.warnings.push(format!("texture {path} could not be written as PNG and was left out"));
                    return None;
                };
                let name = self.unique(&stem, "png");
                self.warnings.push(format!("texture {path} was converted to a 16-bit PNG ({name}); values above 1 are clipped"));
                self.images.push(ExportImage { name, mime: "image/png".into(), bytes: png, width: d.width, height: d.height });
            }
        }
        Some(self.images.len() - 1)
    }

    fn raw(&mut self, key: TextureKey) -> Option<Rc<Raw>> {
        if let Some(r) = self.decoded.get(&key) {
            return r.clone();
        }
        let out = self.bytes(key).and_then(|(path, bytes)| {
            let direct = matches!(detect_image(&path, &bytes), Some(ImageFormat::Png | ImageFormat::Jpeg));
            match decode_image(&path, &bytes) {
                Ok(d) => Some(Rc::new(Raw { width: d.width, height: d.height, pixels: d.pixels, direct })),
                Err(e) => {
                    self.warnings.push(format!("texture {path} could not be decoded ({e}) and was left out"));
                    None
                }
            }
        });
        self.decoded.insert(key, out.clone());
        out
    }

    fn src<'s>(&mut self, input: MaterialInput, slot: &'s TextureSlot) -> Option<Src<'s>> {
        let hint = self.refs.get(&slot.texture).and_then(|r| r.colour_space.clone());
        let raw = self.raw(slot.texture)?;
        Some(Src { input, slot, space: slot.colour_space_for(input, hint.as_deref()), raw })
    }

    fn map_of(&self, slot: &TextureSlot, image: usize) -> ExportMap {
        let (offset, scale, rotation) = gltf_transform(slot);
        let uv_set = match slot.projection {
            MapProjection::Uv { set } => set as usize,
            _ => 0,
        };
        ExportMap { image, uv_set, offset, scale, rotation, wrap_s: wrap_of(slot.wrap), wrap_t: wrap_of(slot.wrap), nearest: slot.filter == Filter::Nearest }
    }

    fn pack(&mut self, p: &Pack) -> Result<Option<ExportMap>, BakeReason> {
        let mut inputs: Vec<MaterialInput> = p.rgb.into_iter().collect();
        inputs.extend(p.channels.iter().map(|c| c.1));
        let slots: Vec<(MaterialInput, &TextureSlot)> = inputs.iter().filter_map(|i| p.slots.get(i).map(|s| (*i, s))).collect();
        let Some(first) = slots.first().map(|s| s.1) else { return Ok(None) };
        if slots.iter().any(|(_, s)| !matches!(s.projection, MapProjection::Uv { .. })) {
            return Err(BakeReason::Projection);
        }
        if slots.iter().any(|(_, s)| !same_mapping(s, first)) {
            return Err(BakeReason::MapSettings);
        }
        let mut srcs = Vec::new();
        for (i, s) in &slots {
            match self.src(*i, s) {
                Some(src) => srcs.push(src),
                None => return Ok(None),
            }
        }
        let rgb_src = p.rgb.and_then(|i| srcs.iter().position(|s| s.input == i));
        let chan_src: Vec<(usize, usize)> = p.channels.iter().filter_map(|(c, i)| srcs.iter().position(|s| s.input == *i).map(|k| (*c, k))).collect();
        let one_texture = srcs.iter().all(|s| s.slot.texture == first.texture);
        let names = [Channel::R, Channel::G, Channel::B, Channel::A];
        let mut covered = [false; 4];
        let mut direct = one_texture;
        if let Some(k) = rgb_src {
            covered[0] = true;
            covered[1] = true;
            covered[2] = true;
            direct &= if p.normal { srcs[k].raw.direct && matches!(srcs[k].space, ColourSpace::Data | ColourSpace::Acescg) && !srcs[k].slot.flip_y } else { srcs[k].direct_colour() };
        }
        for (c, k) in &chan_src {
            covered[*c] = true;
            direct &= srcs[*k].direct_scalar(names[*c]);
        }
        direct &= (0..4).all(|c| !p.reads[c] || covered[c] || p.factor_zero[c]);
        if direct {
            let Some(image) = self.original(first.texture) else { return Ok(None) };
            return Ok(Some(self.map_of(first, image)));
        }
        let w = srcs.iter().map(|s| s.raw.width).max().unwrap_or(1).max(1);
        let h = srcs.iter().map(|s| s.raw.height).max().unwrap_or(1).max(1);
        let mut out = vec![255u8; w as usize * h as usize * 4];
        let q = |v: f32| (v.clamp(0.0, 1.0) * 255.0).round() as u8;
        for y in 0..h {
            for x in 0..w {
                let o = (y as usize * w as usize + x as usize) * 4;
                if let Some(k) = rgb_src {
                    let s = &srcs[k];
                    let t = s.raw.sample(x, y, w, h);
                    let v = if p.normal {
                        let mut n = [t[0], t[1], t[2]];
                        if s.slot.flip_y {
                            n[1] = 1.0 - n[1];
                        }
                        n
                    } else {
                        s.colour(t)
                    };
                    for c in 0..3 {
                        out[o + c] = q(if p.srgb { srgb_encode(v[c].max(0.0)) } else { v[c] });
                    }
                }
                for (c, k) in &chan_src {
                    let s = &srcs[*k];
                    out[o + c] = q(s.scalar(s.raw.sample(x, y, w, h)));
                }
            }
        }
        let png = fsh_io::write_png_rgba8(w, h, &out).map_err(|_| BakeReason::MapSettings)?;
        let name = self.unique(&p.name, "png");
        self.images.push(ExportImage { name, mime: "image/png".into(), bytes: png, width: w, height: h });
        Ok(Some(self.map_of(first, self.images.len() - 1)))
    }
}

fn srgb_of(c: Rgb) -> [f32; 3] {
    c.to_linear_srgb().map(|v| match v {
        v if !v.is_finite() || v < 1.0e-6 => 0.0,
        v if (v - 1.0).abs() < 1.0e-6 => 1.0,
        v => v,
    })
}

fn clamp3(c: [f32; 3]) -> [f32; 3] {
    c.map(|v| v.clamp(0.0, 1.0))
}

fn worse(a: Option<BakeReason>, b: BakeReason) -> Option<BakeReason> {
    let rank = |r: &BakeReason| match r {
        BakeReason::Graph => 0,
        BakeReason::Labels => 1,
        BakeReason::Projection => 2,
        BakeReason::MapSettings => 3,
    };
    match a {
        Some(x) if rank(&x) <= rank(&b) => Some(x),
        _ => Some(b),
    }
}

/// Every OpenPBR parameter of a surface by its OpenPBR name, colours in linear sRGB.
pub(crate) fn openpbr(p: &SurfaceParams) -> BTreeMap<String, ExportValue> {
    let f = |v: f32| ExportValue::Float(v);
    let c = |v: Rgb| ExportValue::Colour(v.to_linear_srgb());
    [
        ("base_weight", f(p.base_weight)),
        ("base_color", c(p.base_color)),
        ("base_metalness", f(p.base_metalness)),
        ("base_diffuse_roughness", f(p.base_diffuse_roughness)),
        ("specular_weight", f(p.specular_weight)),
        ("specular_color", c(p.specular_color)),
        ("specular_roughness", f(p.specular_roughness)),
        ("specular_ior", f(p.specular_ior)),
        ("specular_roughness_anisotropy", f(p.specular_roughness_anisotropy)),
        ("transmission_weight", f(p.transmission_weight)),
        ("transmission_color", c(p.transmission_color)),
        ("transmission_depth", f(p.transmission_depth)),
        ("transmission_scatter", c(p.transmission_scatter)),
        ("transmission_scatter_anisotropy", f(p.transmission_scatter_anisotropy)),
        ("transmission_dispersion_scale", f(p.transmission_dispersion_scale)),
        ("transmission_dispersion_abbe_number", f(p.transmission_dispersion_abbe_number)),
        ("subsurface_weight", f(p.subsurface_weight)),
        ("subsurface_color", c(p.subsurface_color)),
        ("subsurface_radius", f(p.subsurface_radius)),
        ("subsurface_radius_scale", ExportValue::Colour([p.subsurface_radius_scale.r, p.subsurface_radius_scale.g, p.subsurface_radius_scale.b])),
        ("subsurface_scatter_anisotropy", f(p.subsurface_scatter_anisotropy)),
        ("coat_weight", f(p.coat_weight)),
        ("coat_color", c(p.coat_color)),
        ("coat_roughness", f(p.coat_roughness)),
        ("coat_ior", f(p.coat_ior)),
        ("coat_darkening", f(p.coat_darkening)),
        ("fuzz_weight", f(p.fuzz_weight)),
        ("fuzz_color", c(p.fuzz_color)),
        ("fuzz_roughness", f(p.fuzz_roughness)),
        ("thin_film_weight", f(p.thin_film_weight)),
        ("thin_film_thickness", f(p.thin_film_thickness)),
        ("thin_film_ior", f(p.thin_film_ior)),
        ("emission_luminance", f(p.emission_luminance)),
        ("emission_color", c(p.emission_color)),
        ("geometry_opacity", f(p.geometry_opacity)),
        ("geometry_thin_walled", ExportValue::Bool(p.geometry_thin_walled)),
    ]
    .into_iter()
    .map(|(k, v)| (k.to_string(), v))
    .collect()
}

const CARRIED: [MaterialInput; 13] = [
    MaterialInput::BaseColor,
    MaterialInput::GeometryOpacity,
    MaterialInput::SpecularRoughness,
    MaterialInput::BaseMetalness,
    MaterialInput::Normal,
    MaterialInput::EmissionColor,
    MaterialInput::SpecularWeight,
    MaterialInput::SpecularColor,
    MaterialInput::TransmissionWeight,
    MaterialInput::CoatWeight,
    MaterialInput::CoatRoughness,
    MaterialInput::FuzzColor,
    MaterialInput::FuzzRoughness,
];

fn run(pics: &mut Pictures, pack: Pack, bake: &mut Option<BakeReason>) -> Option<ExportMap> {
    match pics.pack(&pack) {
        Ok(m) => m,
        Err(r) => {
            *bake = worse(bake.take(), r);
            None
        }
    }
}

fn safe_name(s: &str) -> String {
    file_stem(&format!("{s}.x"))
}

/// Maps a FormShot material onto an export material; `thickness` is the volume thickness in metres to declare for
/// a transmissive solid.
pub(crate) fn export_material(pics: &mut Pictures, m: &Material, source_key: u64, thickness: f32) -> ExportMaterial {
    let p = &m.params;
    let slots = &m.slots;
    let has = |i: MaterialInput| slots.contains_key(&i);
    let mult = |i: MaterialInput| slots.get(&i).is_none_or(|s| s.multiply);
    let stem = safe_name(&m.name);
    let mut e = ExportMaterial { name: m.name.clone(), source_key, openpbr: openpbr(p), ..ExportMaterial::default() };
    let mut bake: Option<BakeReason> = None;
    if m.graph.as_ref().is_some_and(|g| !g.outputs.is_empty()) {
        bake = worse(bake, BakeReason::Graph);
    }
    if !m.labels.is_empty() {
        bake = worse(bake, BakeReason::Labels);
    }
    for (input, slot) in slots {
        if !matches!(slot.projection, MapProjection::Uv { .. }) {
            bake = worse(bake, BakeReason::Projection);
        } else if *input == MaterialInput::Displacement {
            pics.warnings.push(format!("material {}: its displacement map is left out", m.name));
        } else if !CARRIED.contains(input) {
            bake = worse(bake, BakeReason::MapSettings);
        }
    }

    let weight = p.base_weight.clamp(0.0, 1.0);
    let base = srgb_of(p.base_color);
    let tint = srgb_of(p.transmission_color);
    let glass_tint = p.transmission_weight >= 1.0 && p.transmission_depth <= 0.0 && tint != [1.0; 3] && !has(MaterialInput::BaseColor);
    let rgb = if glass_tint {
        clamp3(tint)
    } else if has(MaterialInput::BaseColor) {
        let f = if mult(MaterialInput::BaseColor) { base } else { [1.0; 3] };
        clamp3(f.map(|v| v * weight))
    } else {
        clamp3(base.map(|v| v * weight))
    };
    let opacity = p.geometry_opacity.clamp(0.0, 1.0);
    let alpha = if has(MaterialInput::GeometryOpacity) && !mult(MaterialInput::GeometryOpacity) { 1.0 } else { opacity };
    e.base_colour = [rgb[0], rgb[1], rgb[2], alpha];
    e.alpha = if opacity < 1.0 || has(MaterialInput::GeometryOpacity) { fsh_io::export::ExportAlpha::Blend } else { fsh_io::export::ExportAlpha::Opaque };
    let blend = e.alpha != fsh_io::export::ExportAlpha::Opaque;
    let scalar = |input: MaterialInput, constant: f32| if mult(input) { constant } else { 1.0 };

    e.base_colour_map = run(
        pics,
        Pack {
            name: format!("{stem}_base"),
            rgb: has(MaterialInput::BaseColor).then_some(MaterialInput::BaseColor),
            srgb: true,
            channels: if blend { vec![(3, MaterialInput::GeometryOpacity)] } else { Vec::new() },
            reads: [true, true, true, blend],
            factor_zero: [false; 4],
            normal: false,
            slots,
        },
        &mut bake,
    );

    e.metallic = if has(MaterialInput::BaseMetalness) { scalar(MaterialInput::BaseMetalness, p.base_metalness) } else { p.base_metalness };
    e.roughness = if has(MaterialInput::SpecularRoughness) { scalar(MaterialInput::SpecularRoughness, p.specular_roughness) } else { p.specular_roughness };
    e.metallic_roughness_map = run(
        pics,
        Pack {
            name: format!("{stem}_metal_rough"),
            rgb: None,
            srgb: false,
            channels: vec![(1, MaterialInput::SpecularRoughness), (2, MaterialInput::BaseMetalness)],
            reads: [false, true, true, false],
            factor_zero: [false, e.roughness == 0.0, e.metallic == 0.0, false],
            normal: false,
            slots,
        },
        &mut bake,
    );

    if let Some(s) = slots.get(&MaterialInput::Normal) {
        e.normal_scale = s.strength;
    }
    e.normal_map = run(
        pics,
        Pack { name: format!("{stem}_normal"), rgb: has(MaterialInput::Normal).then_some(MaterialInput::Normal), srgb: false, channels: Vec::new(), reads: [true, true, true, false], factor_zero: [false; 4], normal: true, slots },
        &mut bake,
    );

    if p.emission_luminance > 0.0 {
        let c = if has(MaterialInput::EmissionColor) && !mult(MaterialInput::EmissionColor) { [1.0; 3] } else { srgb_of(p.emission_color) };
        let peak = c[0].max(c[1]).max(c[2]);
        if peak > 0.0 {
            e.emissive = c.map(|v| v / peak);
            e.emissive_strength = p.emission_luminance / NITS_PER_UNIT * peak;
            e.emissive_map = run(
                pics,
                Pack { name: format!("{stem}_emission"), rgb: has(MaterialInput::EmissionColor).then_some(MaterialInput::EmissionColor), srgb: true, channels: Vec::new(), reads: [true, true, true, false], factor_zero: [false; 4], normal: false, slots },
                &mut bake,
            );
        }
    }

    e.double_sided = p.geometry_thin_walled || p.transmission_weight <= 0.0;
    e.ior = p.specular_ior;
    e.specular = if has(MaterialInput::SpecularWeight) { scalar(MaterialInput::SpecularWeight, p.specular_weight) } else { p.specular_weight };
    e.specular_colour = if has(MaterialInput::SpecularColor) && !mult(MaterialInput::SpecularColor) { [1.0; 3] } else { srgb_of(p.specular_color) };
    e.specular_map = run(
        pics,
        Pack { name: format!("{stem}_specular"), rgb: None, srgb: false, channels: vec![(3, MaterialInput::SpecularWeight)], reads: [false, false, false, true], factor_zero: [false; 4], normal: false, slots },
        &mut bake,
    );
    e.specular_colour_map = run(
        pics,
        Pack { name: format!("{stem}_specular_colour"), rgb: has(MaterialInput::SpecularColor).then_some(MaterialInput::SpecularColor), srgb: true, channels: Vec::new(), reads: [true, true, true, false], factor_zero: [false; 4], normal: false, slots },
        &mut bake,
    );

    e.transmission = if has(MaterialInput::TransmissionWeight) { scalar(MaterialInput::TransmissionWeight, p.transmission_weight) } else { p.transmission_weight };
    e.transmission_map = run(
        pics,
        Pack { name: format!("{stem}_transmission"), rgb: None, srgb: false, channels: vec![(0, MaterialInput::TransmissionWeight)], reads: [true, false, false, false], factor_zero: [false; 4], normal: false, slots },
        &mut bake,
    );
    if p.transmission_weight > 0.0 && !p.geometry_thin_walled {
        e.thickness = if thickness.is_finite() && thickness > 0.0 { thickness } else { 0.01 };
    }
    if p.transmission_depth > 0.0 {
        e.attenuation_distance = p.transmission_depth;
        e.attenuation_colour = clamp3(tint);
    }
    if p.transmission_dispersion_scale > 0.0 && p.transmission_dispersion_abbe_number > 0.0 {
        e.dispersion = 20.0 * p.transmission_dispersion_scale / p.transmission_dispersion_abbe_number;
    }

    e.clearcoat = if has(MaterialInput::CoatWeight) { scalar(MaterialInput::CoatWeight, p.coat_weight) } else { p.coat_weight };
    e.clearcoat_roughness = if has(MaterialInput::CoatRoughness) { scalar(MaterialInput::CoatRoughness, p.coat_roughness) } else { p.coat_roughness };
    e.clearcoat_map = run(
        pics,
        Pack { name: format!("{stem}_coat"), rgb: None, srgb: false, channels: vec![(0, MaterialInput::CoatWeight)], reads: [true, false, false, false], factor_zero: [false; 4], normal: false, slots },
        &mut bake,
    );
    e.clearcoat_roughness_map = run(
        pics,
        Pack { name: format!("{stem}_coat_rough"), rgb: None, srgb: false, channels: vec![(1, MaterialInput::CoatRoughness)], reads: [false, true, false, false], factor_zero: [false; 4], normal: false, slots },
        &mut bake,
    );

    let fuzz = srgb_of(p.fuzz_color).map(|v| v * p.fuzz_weight.clamp(0.0, 1.0));
    e.sheen_colour = if has(MaterialInput::FuzzColor) && !mult(MaterialInput::FuzzColor) { [p.fuzz_weight.clamp(0.0, 1.0); 3] } else { clamp3(fuzz) };
    e.sheen_roughness = if has(MaterialInput::FuzzRoughness) { scalar(MaterialInput::FuzzRoughness, p.fuzz_roughness) } else { p.fuzz_roughness };
    if p.fuzz_weight > 0.0 {
        e.sheen_colour_map = run(
            pics,
            Pack { name: format!("{stem}_sheen"), rgb: has(MaterialInput::FuzzColor).then_some(MaterialInput::FuzzColor), srgb: true, channels: Vec::new(), reads: [true, true, true, false], factor_zero: [false; 4], normal: false, slots },
            &mut bake,
        );
        e.sheen_roughness_map = run(
            pics,
            Pack { name: format!("{stem}_sheen_rough"), rgb: None, srgb: false, channels: vec![(3, MaterialInput::FuzzRoughness)], reads: [false, false, false, true], factor_zero: [false; 4], normal: false, slots },
            &mut bake,
        );
    }

    e.iridescence = p.thin_film_weight.clamp(0.0, 1.0);
    e.iridescence_ior = p.thin_film_ior;
    e.iridescence_thickness = p.thin_film_thickness * 1000.0;
    e.anisotropy = p.specular_roughness_anisotropy.clamp(0.0, 1.0);
    e.bake = bake;
    e
}
