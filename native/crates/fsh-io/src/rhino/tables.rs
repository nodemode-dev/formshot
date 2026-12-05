use super::archive::{children, Cursor, Uuid, TC_ANON, TC_MODEL_ATTRIBUTES, TC_OPENNURBS_VERSION, TC_UNITS_AND_TOLERANCES};
use super::geometry::{userdata_item, ClassObject};
use crate::error::{malformed, Result};
use fsh_core::LengthUnit;

const CLASS_PBR: Uuid = Uuid::parse("5694E1AC-40E6-44F4-9CA9-3B6D0E8C4440");

/// What the reader needs to know about the archive that wrote the tables.
#[derive(Clone, Copy, Debug)]
pub struct Archive {
    /// 1 to 5, then 50, 60, 70, 80.
    pub version: u32,
    /// The openNURBS version number of the writer (a date-like number before V6).
    pub opennurbs: u64,
}

/// Unit and tolerances from the settings table.
#[derive(Clone, Debug, Default)]
pub struct Units {
    /// The unit system number as stored.
    pub system: u32,
    /// Metres per unit for custom units.
    pub metres_per_unit: f64,
    /// Name of a custom unit.
    pub custom_name: String,
    /// Absolute tolerance in model units.
    pub tolerance: f64,
    /// Angle tolerance in radians.
    pub angle_tolerance: f64,
}

impl Units {
    /// The FormShot unit and the factor that turns file units into it; `None` when the file has no unit.
    pub fn to_formshot(&self) -> Option<(LengthUnit, f64, String)> {
        use LengthUnit::*;
        let (u, s, name): (LengthUnit, f64, &str) = match self.system {
            1 => (Millimetre, 1e-3, "microns"),
            2 => (Millimetre, 1.0, "millimetres"),
            3 => (Centimetre, 1.0, "centimetres"),
            4 => (Metre, 1.0, "metres"),
            5 => (Metre, 1e3, "kilometres"),
            6 => (Inch, 1e-6, "microinches"),
            7 => (Inch, 1e-3, "mils"),
            8 => (Inch, 1.0, "inches"),
            9 => (Foot, 1.0, "feet"),
            10 => (Foot, 5280.0, "miles"),
            12 => (Millimetre, 1e-7, "angstroms"),
            13 => (Millimetre, 1e-6, "nanometres"),
            14 => (Centimetre, 10.0, "decimetres"),
            15 => (Metre, 10.0, "dekametres"),
            16 => (Metre, 100.0, "hectometres"),
            17 => (Metre, 1e6, "megametres"),
            18 => (Metre, 1e9, "gigametres"),
            19 => (Foot, 3.0, "yards"),
            20 => (Inch, 1.0 / 72.0, "printer points"),
            21 => (Inch, 1.0 / 6.0, "printer picas"),
            22 => (Metre, 1852.0, "nautical miles"),
            23 => (Metre, 1.495_978_707e11, "astronomical units"),
            24 => (Metre, 9.460_730_472_580_8e15, "light years"),
            25 => (Metre, 3.085_677_581_49e16, "parsecs"),
            11 if self.metres_per_unit.is_finite() && self.metres_per_unit > 0.0 => {
                return Some((Metre, self.metres_per_unit, format!("custom units ({})", self.custom_name)));
            }
            _ => return None,
        };
        Some((u, s, name.to_string()))
    }
}

/// Reads the openNURBS version from the properties table body.
pub fn read_properties(body: &[u8], big: bool) -> Result<u64> {
    for c in children(body, big)? {
        if c.tc == TC_OPENNURBS_VERSION {
            return Ok(c.value as u64 & 0xFFFF_FFFF);
        }
    }
    Ok(0)
}

/// Reads the unit system and tolerances from the settings table body.
pub fn read_settings(body: &[u8], big: bool) -> Result<Option<Units>> {
    for c in children(body, big)? {
        if c.tc != TC_UNITS_AND_TOLERANCES || !c.crc_ok {
            continue;
        }
        let mut d = Cursor::new(c.body, big);
        let v = d.i32()?;
        if !(100..200).contains(&v) {
            return Ok(None);
        }
        let mut u = Units { system: d.u32()?, ..Default::default() };
        u.tolerance = d.f64()?;
        u.angle_tolerance = d.f64()?;
        let _relative = d.f64()?;
        if v >= 101 {
            d.skip(8, "the display settings")?;
            if v >= 102 {
                u.metres_per_unit = d.f64()?;
                u.custom_name = d.wstring()?;
            }
        }
        return Ok(Some(u));
    }
    Ok(None)
}

/// One layer.
#[derive(Clone, Debug)]
pub struct Layer {
    pub name: String,
    pub index: i32,
    pub id: Uuid,
    pub parent: Uuid,
    pub colour: [u8; 4],
    pub visible: bool,
    pub material: i32,
}

/// Reads a layer's class data.
pub fn read_layer(d: &mut Cursor<'_>, a: &Archive, order: usize) -> Result<Layer> {
    let (major, minor) = d.version()?;
    if major != 1 {
        return malformed("a 3DM layer has an unknown version");
    }
    let mode = d.i32()?;
    let index = d.i32()?;
    let _iges = d.i32()?;
    let material = d.i32()?;
    let _obsolete = d.i32()?;
    let mut colour = d.colour()?;
    if colour[3] == 255 && a.version < 70 {
        colour[3] = 0;
    }
    d.skip(2 + 2 + 8 + 8, "a layer")?;
    let name = d.wstring()?;
    let mut l = Layer { name, index: if index >= 0 { index } else { order as i32 }, id: Uuid::NIL, parent: Uuid::NIL, colour, visible: mode != 1, material };
    if minor >= 1 {
        l.visible = d.bool()? && mode != 1;
    }
    if minor >= 2 {
        d.skip(4, "a layer")?;
    }
    if minor >= 3 {
        d.skip(4 + 8, "a layer")?;
    }
    if minor >= 4 {
        d.skip(1, "a layer")?;
    }
    if minor >= 5 {
        l.id = d.uuid()?;
        if minor >= 6 && a.opennurbs > 200_505_110 {
            l.parent = d.uuid()?;
        }
    }
    Ok(l)
}

/// One material as the file stores it.
#[derive(Clone, Debug)]
pub struct Material {
    pub name: String,
    pub index: i32,
    pub diffuse: [u8; 4],
    pub emission: [u8; 4],
    pub specular: [u8; 4],
    pub reflectivity: f64,
    pub ior: f64,
    pub shine: f64,
    pub transparency: f64,
    pub pbr: Option<Pbr>,
}

/// The physically based parameters a material may carry.
#[derive(Clone, Debug)]
pub struct Pbr {
    pub base: [f32; 4],
    pub subsurface: f64,
    pub metallic: f64,
    pub specular: f64,
    pub roughness: f64,
    pub anisotropic: f64,
    pub sheen: f64,
    pub sheen_tint: f64,
    pub clearcoat: f64,
    pub clearcoat_roughness: f64,
    pub opacity_ior: f64,
    pub opacity: f64,
    pub emission: [f32; 4],
    pub alpha: f64,
}

/// Reads a material's class data and its physically based user data.
pub fn read_material(obj: &ClassObject<'_>, a: &Archive, order: usize) -> Result<Material> {
    let mut d = obj.data;
    let mut m = if a.version >= 60 && a.opennurbs >= 2_348_833_910 {
        let (major, _, mut c) = d.versioned_chunk("a material")?;
        if major != 1 {
            return malformed("a 3DM material has an unknown version");
        }
        let (name, index) = component_attributes(&mut c)?;
        c.skip(16, "a material")?;
        colours_and_values(&mut c, name, index.unwrap_or(order as i32))?
    } else {
        let (major, minor) = d.version()?;
        match major {
            1 => {
                let ambient = d.colour()?;
                let diffuse = d.colour()?;
                let emission = d.colour()?;
                let specular = d.colour()?;
                let _ = ambient;
                let shine = d.f64()?;
                let transparency = d.f64()?;
                let _ = minor;
                Material { name: String::new(), index: order as i32, diffuse, emission, specular, reflectivity: 0.0, ior: 1.0, shine, transparency, pbr: None }
            }
            2 => {
                let (_, _, mut c) = d.versioned_chunk("a material")?;
                c.skip(16, "a material")?;
                let index = c.i32()?;
                let name = c.wstring()?;
                c.skip(16, "a material")?;
                colours_and_values(&mut c, name, if index >= 0 { index } else { order as i32 })?
            }
            _ => return malformed("a 3DM material has an unknown version"),
        }
    };
    for ud in &obj.userdata {
        let Ok((class, mut body)) = userdata_item(ud, d.big) else { continue };
        if class == CLASS_PBR {
            m.pbr = read_pbr(&mut body).ok().flatten();
        }
    }
    Ok(m)
}

fn colours_and_values(c: &mut Cursor<'_>, name: String, index: i32) -> Result<Material> {
    let _ambient = c.colour()?;
    let diffuse = c.colour()?;
    let emission = c.colour()?;
    let specular = c.colour()?;
    let _reflection = c.colour()?;
    let _transparent = c.colour()?;
    let ior = c.f64()?;
    let reflectivity = c.f64()?;
    let shine = c.f64()?;
    let transparency = c.f64()?;
    Ok(Material { name, index, diffuse, emission, specular, reflectivity, ior, shine, transparency, pbr: None })
}

fn colour4f(c: &mut Cursor<'_>) -> Result<[f32; 4]> {
    c.f32s::<4>()
}

fn read_pbr(body: &mut Cursor<'_>) -> Result<Option<Pbr>> {
    let (major, version, mut c) = body.versioned_chunk("physically based values")?;
    if major != 1 || !(1..=2).contains(&version) {
        return Ok(None);
    }
    let base = colour4f(&mut c)?;
    let _brdf = c.i32()?;
    let subsurface = c.f64()?;
    let _sss_colour = colour4f(&mut c)?;
    let _sss_radius = c.f64()?;
    let metallic = c.f64()?;
    let specular = c.f64()?;
    let _specular_tint = c.f64()?;
    let roughness = c.f64()?;
    let anisotropic = c.f64()?;
    let _rotation = c.f64()?;
    let sheen = c.f64()?;
    let sheen_tint = c.f64()?;
    let clearcoat = c.f64()?;
    let clearcoat_roughness = c.f64()?;
    let opacity_ior = c.f64()?;
    let opacity = c.f64()?;
    let _opacity_roughness = c.f64()?;
    let emission = colour4f(&mut c)?;
    let alpha = if version >= 2 { c.f64()? } else { 1.0 };
    if base.iter().take(3).any(|v| !v.is_finite() || *v < 0.0 || *v > 1e6) {
        return Ok(None);
    }
    Ok(Some(Pbr { base, subsurface, metallic, specular, roughness, anisotropic, sheen, sheen_tint, clearcoat, clearcoat_roughness, opacity_ior, opacity, emission, alpha }))
}

/// Reads a model component's attribute chunk (bits, then id, parent id, index, name, status) for name and index.
fn component_attributes(c: &mut Cursor<'_>) -> Result<(String, Option<i32>)> {
    let (major, _, mut a) = c.versioned_chunk("component attributes")?;
    if major != 1 {
        return Ok((String::new(), None));
    }
    let bits = a.u32()?;
    if bits & 1 != 0 {
        a.uuid()?;
    }
    if bits & 2 != 0 {
        a.uuid()?;
    }
    let index = if bits & 4 != 0 { Some(a.i32()?) } else { None };
    let name = if bits & 8 != 0 { a.wstring()? } else { String::new() };
    Ok((name, index))
}

/// Object attributes the import uses.
#[derive(Clone, Debug)]
pub struct Attributes {
    pub id: Uuid,
    pub name: String,
    pub layer: i32,
    pub material: i32,
    pub colour: [u8; 4],
    pub colour_source: u8,
    pub material_source: u8,
    pub visible: bool,
    /// 0 normal, 1 hidden, 2 locked, 3 part of a block definition.
    pub mode: u8,
}

impl Default for Attributes {
    fn default() -> Self {
        Self { id: Uuid::NIL, name: String::new(), layer: 0, material: -1, colour: [0, 0, 0, 0], colour_source: 0, material_source: 0, visible: true, mode: 0 }
    }
}

/// Reads an object record's attributes.
pub fn read_attributes(d: &mut Cursor<'_>, a: &Archive) -> Result<Attributes> {
    let mut at = Attributes::default();
    let (major, minor) = d.version()?;
    if a.version >= 5 && a.opennurbs >= 200_712_190 && major == 2 {
        at.id = d.uuid()?;
        at.layer = d.i32()?;
        let mut item = d.u8()?;
        let next = |d: &mut Cursor<'_>| d.u8();
        while item != 0 && item <= 16 {
            match item {
                1 => at.name = d.wstring()?,
                2 => {
                    d.wstring()?;
                }
                3 => {
                    d.i32()?;
                }
                4 => at.material = d.i32()?,
                5 => {
                    d.chunk()?;
                }
                6 => at.colour = d.colour()?,
                7 => {
                    d.colour()?;
                }
                8 => {
                    d.f64()?;
                }
                9 => {
                    d.u8()?;
                }
                10 => {
                    d.i32()?;
                }
                11 => at.visible = d.bool()?,
                12 => at.mode = d.u8()?,
                13 => at.colour_source = d.u8()?,
                14 | 15 => {
                    d.u8()?;
                }
                _ => at.material_source = d.u8()?,
            }
            item = next(d)?;
        }
        return Ok(at);
    }
    if major != 1 {
        return malformed("3DM object attributes have an unknown version");
    }
    at.id = d.uuid()?;
    at.layer = d.i32()?;
    at.material = d.i32()?;
    at.colour = d.colour()?;
    d.skip(2 + 2 + 8 + 8 + 4, "object attributes")?;
    at.mode = d.u8()?;
    at.colour_source = d.u8()?;
    d.u8()?;
    at.material_source = d.u8()?;
    at.name = d.wstring()?;
    d.wstring()?;
    at.visible = at.mode != 1;
    if minor >= 1 {
        d.int_array()?;
        if minor >= 2 {
            at.visible = d.bool()?;
        }
    }
    Ok(at)
}

/// A block definition: its id, name and the ids of the objects it holds.
#[derive(Clone, Debug)]
pub struct Idef {
    pub id: Uuid,
    pub name: String,
    pub objects: Vec<Uuid>,
    /// 0 static, 1 static, 2 linked and embedded, 3 linked.
    pub kind: u32,
}

/// Reads a block definition's class data.
pub fn read_idef(d: &mut Cursor<'_>, a: &Archive) -> Result<Idef> {
    let peek_anon = {
        let mut p = *d;
        p.u32().map(|t| t == TC_ANON).unwrap_or(false)
    };
    let v6 = a.version >= 70 || (a.version == 60 && a.opennurbs > 2_348_834_153 && peek_anon) || (a.version > 60);
    if !v6 {
        let (major, _) = d.version()?;
        if major != 1 {
            return malformed("a 3DM block definition has an unknown version");
        }
        let id = d.uuid()?;
        let objects = d.uuid_array()?;
        let name = d.wstring()?;
        d.wstring()?;
        d.wstring()?;
        d.wstring()?;
        d.skip(48, "a block definition")?;
        let kind = d.u32().unwrap_or(0);
        return Ok(Idef { id, name, objects, kind });
    }
    let (major, _, mut c) = d.versioned_chunk("a block definition")?;
    if major != 1 {
        return malformed("a 3DM block definition has an unknown version");
    }
    let mut attrs = c.expect(TC_MODEL_ATTRIBUTES, "block definition attributes")?;
    let (amajor, mut id, mut name) = (attrs.i32()?, Uuid::NIL, String::new());
    attrs.i32()?;
    if amajor == 1 {
        if attrs.u8()? == 1 {
            attrs.skip(12, "attributes")?;
        }
        if attrs.u8()? == 1 {
            id = attrs.uuid()?;
        }
        if attrs.u8()? == 1 {
            attrs.skip(4, "attributes")?;
        }
        if attrs.u8()? == 1 {
            attrs.skip(4, "attributes")?;
        }
        if attrs.u8()? == 1 {
            name = attrs.wstring()?;
        }
    }
    let kind = c.u32()?;
    c.chunk()?;
    c.wstring()?;
    c.wstring()?;
    c.wstring()?;
    c.skip(48, "a block definition")?;
    let objects = if c.bool()? { c.uuid_array()? } else { Vec::new() };
    Ok(Idef { id, name, objects, kind })
}
