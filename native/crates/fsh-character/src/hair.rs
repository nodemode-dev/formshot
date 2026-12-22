//! Hair, brows and lashes from the groom pack as strands, in the colours frg-groom's pigment gives them, and the
//! shade they leave on the skin.

use std::collections::BTreeMap;
use std::path::Path;

use form3d_export::rigged::pack;
use form3d_export::Character;
use frg_core::Mesh;
use frg_groom::{fibres_on, replay, scalp_shade, Context, FibreOptions, Fibres, Groom, GroomFile, Head, Pigment};
use frg_motion::NameMap;
use glam::Vec3;

use crate::{read, Dial, Kind, Paint, Piece};

const SAMPLES: usize = 24;
/// Most strands a head of hair is drawn with; past it the level of detail drops and frg-groom widens the strands.
const MAX_STRANDS: f32 = 60_000.0;
const BROW_DEPTH: f32 = 0.5;
const BROW_SOFT_M: f32 = 0.0016;

pub const DIALS: &[Dial] = &[
    Dial { id: "depth", name: "Depth", low: "Blond", high: "Black", default: 62.0 },
    Dial { id: "red", name: "Red", low: "Ash", high: "Copper", default: 18.0 },
    Dial { id: "grey", name: "Grey", low: "None", high: "White", default: 0.0 },
];

pub const COLOURS: &[(&str, &str, [f32; 3])] = &[
    ("black", "Black", [96.0, 8.0, 0.0]),
    ("dark_brown", "Dark brown", [76.0, 14.0, 0.0]),
    ("brown", "Brown", [62.0, 18.0, 0.0]),
    ("light_brown", "Light brown", [44.0, 16.0, 0.0]),
    ("blond", "Blond", [24.0, 12.0, 0.0]),
    ("copper", "Copper", [42.0, 78.0, 0.0]),
    ("silver", "Silver", [60.0, 8.0, 80.0]),
];

/// Depth, red and grey, each 0 to 1, of a named colour with dials over it.
pub fn tone(name: &str, over: &BTreeMap<String, f32>) -> Result<[f32; 3], String> {
    let base = COLOURS.iter().find(|c| c.0 == name).ok_or_else(|| format!("there is no hair colour {name}; the colours are {}", COLOURS.iter().map(|c| c.0).collect::<Vec<_>>().join(", ")))?.2;
    crate::dialled(DIALS, base, over, "hair")
}

fn pigment([depth, red, _]: [f32; 3]) -> Pigment {
    Pigment::new(depth, red)
}

/// The colour a tone reads as, linear.
pub fn shown(v: [f32; 3]) -> [f32; 3] {
    let (hair, grey) = (pigment(v).colour(), frg_groom::GREY);
    [0, 1, 2].map(|k| (hair[k] + (grey[k] - hair[k]) * v[2]).clamp(0.0, 1.0))
}

fn style(packed: &Path, folder: &str, id: &str) -> Result<GroomFile, String> {
    if id.is_empty() || !id.chars().all(|c| c.is_ascii_alphanumeric() || c == '_') {
        return Err(format!("{id} is not a style name"));
    }
    GroomFile::from_bytes(&read(&packed.join(folder).join(format!("{id}.fgroom")))?)
}

fn grow(packed: &Path, id: &str, v: [f32; 3], head: &Head) -> Result<Groom, String> {
    let file = style(packed, "hair", id)?;
    let mut recipe = file.recipe.ok_or_else(|| format!("{id} holds no hairstyle"))?;
    recipe.pigment = pigment(v);
    recipe.grey = v[2];
    replay(&recipe.grow(head)?, &file.edits, &Context::of(head))
}

struct Ride {
    head: u16,
    neck: u16,
    chest: u16,
    neck_y: f32,
    chest_y: f32,
}

impl Ride {
    fn new(character: &Character, map: &NameMap) -> Result<Ride, String> {
        let bind = character.bind_world();
        let joint = |slot: &str, last: bool| {
            let chain = map.get(slot)?;
            character.joint(if last { chain.last()? } else { chain.first()? })
        };
        let need = |slot: &str, last: bool| joint(slot, last).ok_or_else(|| format!("this body has no {slot} joint"));
        let (head, neck, chest) = (need("head", false)?, need("neck", false)?, need("spine", true)?);
        let shoulder = joint("upperarm_l", false).map_or(bind[neck].w_axis.y, |j| bind[j].w_axis.y);
        Ok(Ride { head: head as u16, neck: neck as u16, chest: chest as u16, neck_y: 0.5 * (bind[head].w_axis.y + bind[neck].w_axis.y), chest_y: shoulder - 0.02 })
    }

    fn weights(&self, y: f32) -> Vec<(u16, f32)> {
        let smooth = |a: f32, b: f32| {
            let t = ((a - y) / (a - b).max(1e-4)).clamp(0.0, 1.0);
            t * t * (3.0 - 2.0 * t)
        };
        let low = smooth(self.neck_y + 0.03, self.neck_y - 0.03);
        let chest = smooth(self.neck_y - 0.02, self.chest_y);
        [(self.head, 1.0 - low), (self.neck, low * (1.0 - chest)), (self.chest, low * chest)].into_iter().filter(|e| e.1 > 1e-4).collect()
    }
}

fn strands(kind: Kind, name: &str, f: &Fibres, head: &Head, ride: Option<&Ride>, joint: u16, roughness: f32) -> Piece {
    let mut mesh = Mesh { name: name.into(), ..Mesh::default() };
    let (mut counts, mut radii, mut colours, mut lists) = (Vec::new(), Vec::new(), Vec::new(), Vec::new());
    for i in (0..f.count()).filter(|i| !f.is_guide[*i]) {
        let r = i * f.samples..(i + 1) * f.samples;
        counts.push(f.samples as u32);
        radii.extend_from_slice(&f.radius[r.clone()]);
        colours.extend(f.colour[r.clone()].iter().map(|c| [c[0], c[1], c[2], 1.0]));
        for p in &f.points[r] {
            let at = Vec3::from(*p) + head.origin;
            lists.push(ride.map_or_else(|| vec![(joint, 1.0)], |r| r.weights(at.y)));
            mesh.positions.push(at.to_array());
        }
    }
    mesh.skin = pack(&lists, 1);
    Piece { counts, radii, colours: Some(colours), ..Piece::new(kind, mesh, Paint { colour: [0.5; 3], roughness }) }
}

/// The skin under the brows: a few hundred fine hairs a side do not cover it.
fn brow_shade(hairs: &[Vec<[f32; 3]>], colour: [f32; 3], origin: Vec3, points: &[[f32; 3]]) -> Vec<[f32; 3]> {
    let marks: Vec<Vec3> = hairs.iter().flat_map(|h| [h.first(), h.get(h.len() / 2)]).flatten().map(|p| Vec3::from(*p) + origin).collect();
    let (lo, hi) = marks.iter().fold((Vec3::MAX, Vec3::MIN), |(a, b), p| (a.min(*p), b.max(*p)));
    points
        .iter()
        .map(|p| {
            let p = Vec3::from(*p);
            if p.cmplt(lo - 0.01).any() || p.cmpgt(hi + 0.01).any() {
                return [1.0; 3];
            }
            let near: f32 = marks.iter().map(|m| (-m.distance_squared(p) / (2.0 * BROW_SOFT_M * BROW_SOFT_M)).exp()).sum();
            let k = BROW_DEPTH * (1.0 - (-near / 3.0).exp());
            colour.map(|c| 1.0 - k * (1.0 - c.clamp(0.0, 1.0)))
        })
        .collect()
}

pub struct Wanted<'a> {
    pub pack: &'a Path,
    pub hair: &'a str,
    pub brows: &'a str,
    pub lashes: &'a str,
    pub tone: [f32; 3],
    pub density: f32,
}

/// Grows what is wanted on `head`; answers the pieces and the colour to multiply each skin vertex by.
pub fn hair(want: &Wanted, head: &Head, character: &Character, map: &NameMap, skin: &[[f32; 3]]) -> Result<(Vec<Piece>, Vec<[f32; 3]>), String> {
    let ride = Ride::new(character, map)?;
    let v = want.tone;
    let mut out = Vec::new();
    let mut shade = vec![[1.0f32; 3]; skin.len()];
    if !want.hair.is_empty() {
        let groom = grow(want.pack, want.hair, v, head)?;
        let full = fibres_on(&groom, head, &FibreOptions { samples: 2, lod: 0.02, guides: false }).count().max(1) as f32 / 0.02;
        let lod = want.density.min(MAX_STRANDS / full).clamp(0.01, 1.0);
        let f = fibres_on(&groom, head, &FibreOptions { samples: SAMPLES, lod, guides: false });
        out.push(strands(Kind::Hair, "Hair", &f, head, Some(&ride), ride.head, 0.28));
        shade = scalp_shade(&groom, head, skin);
    }
    if !want.brows.is_empty() {
        let mut brow = style(want.pack, "brows", want.brows)?.brow.ok_or_else(|| format!("{} is not a brow style", want.brows))?;
        brow.pigment = Pigment::new((0.25 + 0.6 * v[0]).min(0.95), v[1] * 0.6);
        let colour = brow.pigment.coarse_colour();
        let grown = brow.grow(head)?;
        for (s, u) in shade.iter_mut().zip(brow_shade(&grown.hairs, colour, head.origin, skin)) {
            *s = [0, 1, 2].map(|k| s[k] * u[k]);
        }
        out.push(strands(Kind::Brows, "Brows", &grown.fibres(), head, None, ride.head, 0.35));
    }
    if !want.lashes.is_empty() {
        let mut lash = style(want.pack, "lashes", want.lashes)?.lash.ok_or_else(|| format!("{} is not a lash style", want.lashes))?;
        lash.pigment = Pigment::new(0.9, 0.05);
        out.push(strands(Kind::Lashes, "Lashes", &lash.grow(head)?.fibres(), head, None, ride.head, 0.3));
    }
    out.retain(|p| !p.counts.is_empty());
    Ok((out, shade))
}
