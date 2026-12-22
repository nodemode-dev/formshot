//! Real garments: sewn and draped in FormFabric, with their own two-layer mesh, skin weights and a clearance per
//! point, worn on the one base they passed the collision gate on. After skinning, `settle` moves every point that is
//! closer to the posed body than its clearance out of it; the body never moves.

use std::collections::BTreeMap;
use std::path::Path;

use form3d_export::glb::split;
use form3d_export::Character;
use frg_core::{Mesh, SkinSet};
use frg_motion::NameMap;
use glam::Vec3;
use serde::Deserialize;

use crate::ellie::File;
use crate::marks::{weld, Welded};
use crate::settle::{across, Shell, Surface, ARM, FORE, LEG, SHIN, TRUNK};
use crate::{read, Base, Kind, Paint, Piece, Placed, Recipe};

/// How far undrawn skin may stand outside the cloth, millimetres, as the gate has it.
const OUT_MM: f32 = 5.0;
/// Metres a cloth triangle that skin still cuts moves out by at a time, and how often at most.
const STEP: f32 = 0.0015;
const STEPS: usize = 6;
/// Metres between a garment and the one worn under it.
const APART: f32 = 0.0015;

#[derive(Clone, Debug, Deserialize)]
struct Row {
    folder: String,
    garment: String,
    drawn_crossings: u32,
    visible_skin: u32,
    hidden_skin_out_mm: f32,
    #[serde(default)]
    sliders: BTreeMap<String, f32>,
}

/// The body triangles a garment covers in every pose of its gate, in the base's own order at level 0.
#[derive(Deserialize)]
struct Mask {
    base_triangles: usize,
    runs: Vec<[usize; 2]>,
}

#[derive(Deserialize)]
struct Table {
    passed: Vec<Row>,
}

/// The garments offered for a base, as the gate's table has them: on a body with sliders, only at the values the
/// garment was fitted and tried at.
fn rows(folder: &Path, base: &Base, sliders: &BTreeMap<String, f32>) -> Result<Vec<Row>, String> {
    let table: Table = serde_json::from_slice(&read(&folder.join("passed.json"))?).map_err(|e| format!("the garment table does not read ({e})"))?;
    let family = base.file.split('-').next().unwrap_or(base.file);
    Ok(table
        .passed
        .into_iter()
        .filter(|r| r.drawn_crossings == 0 && r.visible_skin == 0 && r.hidden_skin_out_mm <= OUT_MM)
        .filter(|r| r.folder == base.file || (!r.sliders.is_empty() && r.folder.split('-').next() == Some(family) && r.sliders == *sliders))
        .collect())
}

pub fn offered(folder: &Path, base: &Base, sliders: &BTreeMap<String, f32>) -> Result<Vec<String>, String> {
    Ok(rows(folder, base, sliders)?.into_iter().map(|r| r.garment).collect())
}

/// The body as the garments meet it: texture seams joined, each point with the part of the body it belongs to.
pub struct Dressed {
    body: Welded,
    first: Vec<usize>,
    zones: Vec<u16>,
    across: Vec<[u32; 3]>,
    shells: Vec<(usize, Shell)>,
    layers: Vec<Layer>,
    undrawn: Vec<bool>,
    /// Skin triangles that are not drawn under the garments worn, in the body's own order.
    pub hidden: Vec<u32>,
}

/// A garment as another one lies over it, or it over another: the triangles of its outer layer, and how far each of
/// its points stays off the outer layer of what is under it.
struct Layer {
    outer: Vec<[u32; 3]>,
    across: Vec<[u32; 3]>,
    gap: Vec<f32>,
}

impl Layer {
    fn of(mesh: &Mesh, shell: &Shell, rest: &Surface) -> Layer {
        let outer: Vec<[u32; 3]> = mesh
            .indices
            .as_chunks::<3>()
            .0
            .iter()
            .filter(|t| {
                let [a, b, c] = t.map(|v| Vec3::from(mesh.positions[v as usize]));
                rest.nearest((a + b + c) / 3.0, shell.parts[t[0] as usize]).is_some_and(|n| n.2.dot((b - a).cross(c - a)) > 0.0)
            })
            .copied()
            .collect();
        let inner = shell.clearance.iter().copied().fold(f32::MAX, f32::min);
        Layer { across: across(&outer), outer, gap: shell.clearance.iter().map(|c| APART + c - inner).collect() }
    }
}

/// The skin triangles `mask` leaves undrawn: its own numbers on the mesh it was made for; on a finer level those
/// whose middle lies nearer to a masked triangle of the level 0 mesh than to any other.
fn masked(mask: &Mask, skin: &Mesh, coarse: Option<&Mesh>) -> Option<Vec<u32>> {
    let on = |count: usize| {
        let mut on = vec![false; count];
        for [first, n] in &mask.runs {
            on.get_mut(*first..first.checked_add(*n)?)?.fill(true);
        }
        Some(on)
    };
    let triangles = skin.indices.as_chunks::<3>().0;
    let of = |mesh: &Mesh| mesh.indices.len() / 3 == mask.base_triangles;
    if of(skin) {
        return Some(on(triangles.len())?.iter().enumerate().filter(|(_, m)| **m).map(|(f, _)| f as u32).collect());
    }
    let coarse = coarse.filter(|m| of(m))?;
    let on = on(mask.base_triangles)?;
    let points: Vec<Vec3> = coarse.positions.iter().map(|p| Vec3::from(*p)).collect();
    let (under, rest): (Vec<_>, Vec<_>) = coarse.indices.as_chunks::<3>().0.iter().zip(&on).partition(|(_, m)| **m);
    let [under, rest] = [under, rest].map(|l| l.into_iter().map(|(t, _)| *t).collect::<Vec<[u32; 3]>>());
    let zones = vec![TRUNK; points.len()];
    let [under, rest] = [&under, &rest].map(|t| Surface::new(&points, t, &across(t), &zones));
    let far = |s: &Surface, p: Vec3| s.nearest(p, TRUNK).map_or(f32::MAX, |n| n.0.abs());
    let middle = |t: &[u32; 3]| t.iter().map(|v| Vec3::from(skin.positions[*v as usize])).sum::<Vec3>() / 3.0;
    Some(triangles.iter().enumerate().filter(|(_, t)| { let p = middle(t); far(&under, p) < far(&rest, p) }).map(|(f, _)| f as u32).collect())
}

fn part_of(character: &Character, map: &NameMap) -> Vec<u16> {
    let slots = [("lowerarm_l", FORE[0]), ("lowerarm_r", FORE[1]), ("upperarm_l", ARM[0]), ("upperarm_r", ARM[1]), ("shin_l", SHIN[0]), ("shin_r", SHIN[1]), ("thigh_l", LEG[0]), ("thigh_r", LEG[1])];
    let marked: Vec<(usize, u16)> = slots.iter().filter_map(|(s, bit)| Some((character.joint(map.get(s)?.first()?)?, *bit))).collect();
    let mut out: Vec<u16> = Vec::with_capacity(character.joints.len());
    for (i, j) in character.joints.iter().enumerate() {
        let own = marked.iter().find(|m| m.0 == i).map(|m| m.1);
        out.push(own.unwrap_or_else(|| j.parent.map_or(TRUNK, |p| out[p])));
    }
    out
}

/// Puts the wanted garments on `skin`, the whole body at rest, as pieces from `pieces.len()` on.
/// `coarse` is the same body at level 0 when `skin` is a finer one: the masks count its triangles.
#[allow(clippy::too_many_arguments)]
pub fn wear(folder: &Path, base: &Base, recipe: &Recipe, character: &Character, map: &NameMap, skin: &Mesh, coarse: Option<&Mesh>, pieces: &mut Vec<Piece>) -> Result<Option<Dressed>, String> {
    let on_offer = rows(folder, base, &recipe.sliders)?;
    let wanted: Vec<&Row> = match &recipe.wear {
        None => on_offer.iter().collect(),
        Some(list) => list
            .iter()
            .map(|id| on_offer.iter().find(|r| r.garment == *id).ok_or_else(|| format!("{id} is not offered for {}: only garments that passed the collision check on a body are", base.name)))
            .collect::<Result<_, String>>()?,
    };
    if wanted.is_empty() {
        return Ok(None);
    }
    let body = weld(skin);
    let mut first = vec![usize::MAX; body.points.len()];
    for (v, w) in body.of.iter().enumerate().rev() {
        first[*w as usize] = v;
    }
    let part = part_of(character, map);
    let zones: Vec<u16> = first
        .iter()
        .map(|v| form3d_export::rigged::influences(&skin.skin, *v).into_iter().max_by(|a, b| a.1.total_cmp(&b.1)).map_or(TRUNK, |(j, _)| part[j as usize]))
        .collect();
    let mut shells = Vec::new();
    let mut hidden = std::collections::BTreeSet::new();
    for row in wanted {
        let bytes = read(&folder.join(&row.folder).join(format!("{}.glb", row.garment)))?;
        let (json, bin) = split(&bytes)?;
        let f = File { json, bin };
        let bad = || format!("the garment {} does not read", row.garment);
        let mask = Mask::deserialize(&f.json["meshes"][0]["extras"]["hide_skin"]).map_err(|e| format!("the garment {} does not say which skin it covers ({e})", row.garment))?;
        hidden.extend(masked(&mask, skin, coarse).ok_or_else(|| format!("the garment {} was made for another body", row.garment))?);
        let prim = &f.json["meshes"][0]["primitives"][0];
        let a = &prim["attributes"];
        let joints: Vec<u16> = f.json["skins"][0]["joints"]
            .as_array()
            .ok_or_else(bad)?
            .iter()
            .map(|n| n.as_u64().and_then(|n| character.joint(f.json["nodes"][n as usize]["name"].as_str()?)).map(|j| j as u16).ok_or_else(|| format!("the garment {} was made for another skeleton", row.garment)))
            .collect::<Result<_, String>>()?;
        let four = |k: &str| -> Result<Vec<[f32; 4]>, String> { Ok(f.flat(&a[k])?.0.as_chunks::<4>().0.to_vec()) };
        let bound = four("JOINTS_0")?.iter().map(|r| r.map(|j| joints.get(j as usize).copied())).map(|r| Some([r[0]?, r[1]?, r[2]?, r[3]?])).collect::<Option<Vec<_>>>().ok_or_else(bad)?;
        let indices: Vec<u32> = f.flat(&prim["indices"])?.0.iter().map(|i| *i as u32).collect();
        let mesh = Mesh {
            name: row.garment.clone(),
            positions: f.triples(&a["POSITION"])?,
            normals: f.triples(&a["NORMAL"])?,
            skin: vec![SkinSet { joints: bound, weights: four("WEIGHTS_0")? }],
            indices,
            ..Mesh::default()
        };
        let clearance = f.flat(&a["_CLEARANCE"])?.0;
        let parts: Vec<u16> = f.flat(&a["_PARTS"])?.0.iter().map(|p| *p as u16).collect();
        let n = mesh.positions.len();
        if [mesh.normals.len(), clearance.len(), parts.len(), mesh.skin[0].joints.len(), mesh.skin[0].weights.len()].iter().any(|k| *k != n) || mesh.indices.iter().any(|i| *i as usize >= n) {
            return Err(bad());
        }
        let pbr = &f.json["materials"][0]["pbrMetallicRoughness"];
        let value = |v: &serde_json::Value, or: f32| v.as_f64().map_or(or, |v| v as f32);
        let colour = [0, 1, 2].map(|k| value(&pbr["baseColorFactor"][k], 0.5));
        let roughness = value(&pbr["roughnessFactor"], 0.85);
        shells.push((pieces.len(), Shell::new(mesh.indices.as_chunks::<3>().0, clearance, parts)));
        pieces.push(Piece::new(Kind::Cloth, mesh, Paint { colour, roughness }));
    }
    let across = across(&body.triangles);
    let layers = {
        let rest = Surface::new(&body.points, &body.triangles, &across, &zones);
        shells.iter().map(|(at, shell)| Layer::of(&pieces[*at].mesh, shell, &rest)).collect()
    };
    let whole = |t: &[u32; 3]| { let t = t.map(|v| body.of[v as usize]); t[0] != t[1] && t[1] != t[2] && t[2] != t[0] };
    let undrawn = skin.indices.as_chunks::<3>().0.iter().enumerate().filter(|(_, t)| whole(t)).map(|(f, _)| hidden.contains(&(f as u32))).collect();
    Ok(Some(Dressed { body, first, zones, across, shells, layers, undrawn, hidden: hidden.into_iter().collect() }))
}

impl Dressed {
    /// Moves every garment of `placed` clear of the posed body, `skin` being the body's own posed points.
    pub fn settle(&self, pieces: &[Piece], skin: &[[f32; 3]], placed: &mut [Placed]) {
        let points: Vec<Vec3> = self.first.iter().map(|v| Vec3::from(skin[*v])).collect();
        let body = Surface::new(&points, &self.body.triangles, &self.across, &self.zones);
        for (k, (at, shell)) in self.shells.iter().enumerate() {
            let mut x: Vec<Vec3> = placed[*at].0.iter().map(|p| Vec3::from(*p)).collect();
            shell.settle(&body, &mut x);
            for (layer, (at, under)) in self.layers.iter().zip(&self.shells).take(k) {
                let worn: Vec<Vec3> = placed[*at].0.iter().map(|p| Vec3::from(*p)).collect();
                shell.over(&Surface::new(&worn, &layer.outer, &layer.across, &under.parts), &self.layers[k].gap, &mut x);
            }
            let mesh = &pieces[*at].mesh;
            self.clear(&body, shell, &mesh.indices, &mut x);
            let mut normals: Vec<Vec3> = placed[*at].1.iter().map(|n| Vec3::from(*n)).collect();
            crate::smooth(&mesh.positions, &x, &mesh.indices, &mut normals);
            placed[*at] = (x.iter().map(|p| p.to_array()).collect(), normals.iter().map(|n| n.to_array()).collect());
        }
    }

    /// Moves the points of cloth triangles that drawn skin still cuts out of the body in small steps: on a finer body
    /// than the garment was fitted to, a crease can stand between points that are each clear of it.
    fn clear(&self, body: &Surface, shell: &Shell, indices: &[u32], x: &mut [Vec3]) {
        let mut found = Vec::new();
        for _ in 0..STEPS {
            let mut cut: std::collections::BTreeSet<u32> = std::collections::BTreeSet::new();
            for t in indices.as_chunks::<3>().0 {
                let mask = t.iter().fold(0, |m, v| m | shell.parts[*v as usize]);
                found.clear();
                body.crossing(t.map(|v| x[v as usize]), mask, &mut found);
                if found.iter().any(|(f, _)| !self.undrawn[*f as usize]) {
                    cut.extend(t);
                }
            }
            if cut.is_empty() {
                return;
            }
            for v in cut {
                if let Some((_, _, out)) = body.nearest(x[v as usize], shell.parts[v as usize]) {
                    x[v as usize] += out * STEP;
                }
            }
        }
    }

    /// Body triangles that cut through each garment as it stands, for the parts the garment covers: those that are
    /// drawn, which the gate counts, and those under the mask. After them, for each garment over another, the triangles
    /// of the lower one that cut through the upper.
    pub fn crossings(&self, pieces: &[Piece], skin: &[[f32; 3]], placed: &[Placed]) -> Vec<(String, [usize; 2])> {
        let cloth: Vec<Vec<Vec3>> = self.shells.iter().map(|(at, _)| placed[*at].0.iter().map(|p| Vec3::from(*p)).collect()).collect();
        let pairs = (0..self.shells.len()).flat_map(|k| (0..k).map(move |u| (k, u))).map(|(k, u)| {
            let [over, under] = [k, u].map(|i| &pieces[self.shells[i].0].mesh);
            let tris = under.indices.as_chunks::<3>().0;
            let lower = Surface::new(&cloth[u], tris, &across(tris), &[]);
            let mut cut = std::collections::BTreeSet::new();
            let mut found = Vec::new();
            for t in over.indices.as_chunks::<3>().0 {
                found.clear();
                lower.crossing(t.map(|v| cloth[k][v as usize]), u16::MAX, &mut found);
                cut.extend(found.iter().map(|(f, _)| *f));
            }
            (format!("{} over {}", over.name, under.name), [cut.len(), 0])
        });
        let points: Vec<Vec3> = self.first.iter().map(|v| Vec3::from(skin[*v])).collect();
        let body = Surface::new(&points, &self.body.triangles, &self.across, &self.zones);
        self.shells
            .iter()
            .map(|(at, shell)| {
                let mesh = &pieces[*at].mesh;
                let mut cut = std::collections::BTreeSet::new();
                let mut found = Vec::new();
                for t in mesh.indices.as_chunks::<3>().0 {
                    let mask = t.iter().fold(0, |m, v| m | shell.parts[*v as usize]);
                    found.clear();
                    body.crossing(t.map(|v| Vec3::from(placed[*at].0[v as usize])), mask, &mut found);
                    cut.extend(found.iter().map(|(f, _)| *f));
                }
                let under = cut.iter().filter(|f| self.undrawn[**f as usize]).count();
                (mesh.name.clone(), [cut.len() - under, under])
            })
            .chain(pairs)
            .collect()
    }
}
