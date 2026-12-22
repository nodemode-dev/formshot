//! The base layer of form3d-basemeshes' two stylized female bodies on objects that arrive over a live link: a sender
//! that passes on form3d's plain document sends them in one colour, so their layer is cut out here into an opaque part
//! under the body. Known by their faces and, since other bodies of the pack share those, by their edge lengths.

use super::look::Look;
use super::wire::{SentMaterial, Upsert};
use crate::error::Result;
use fsh_core::{Rgb, Vec2, Vec3};
use fsh_scene::{Mesh, SurfaceParams};
use serde::Deserialize;
use std::collections::BTreeMap;
use std::sync::OnceLock;

/// Ends the key of a layer's part; the rest is its body's key.
pub(super) const LAYER: &str = "#base-layer";
/// How far edge lengths may stray from hers, as a ratio, on a body made of volumes that do not bend.
const STRAY: f32 = 0.01;

#[derive(Deserialize)]
struct Row {
    points: usize,
    triangles: usize,
    faces: String,
    /// First triangle and count of each stretch of the layer.
    runs: Vec<[u32; 2]>,
    /// Two points and their distance at rest on her and, where another body can be told apart by it, on that one.
    edges: Vec<Vec<f32>>,
}

#[derive(Deserialize)]
struct Table {
    colour: [f32; 3],
    rows: Vec<Row>,
}

fn table() -> &'static Table {
    static TABLE: OnceLock<Table> = OnceLock::new();
    TABLE.get_or_init(|| serde_json::from_str(include_str!("base_layer.json")).unwrap_or(Table { colour: [0.3; 3], rows: Vec::new() }))
}

fn faces(indices: &[u32]) -> String {
    let h = indices.iter().flat_map(|v| v.to_le_bytes()).fold(0xcbf2_9ce4_8422_2325u64, |h, b| (h ^ u64::from(b)).wrapping_mul(0x0100_0000_01b3));
    format!("{h:016x}")
}

/// The middle distance of a body's edges from the lengths in column `k`, as a ratio, its own scale taken out.
fn stray(mesh: &Mesh, row: &Row, k: usize) -> Option<f32> {
    let middle = |v: &mut Vec<f32>| {
        v.sort_by(f32::total_cmp);
        v.get(v.len() / 2).copied()
    };
    let mut ratios: Vec<f32> = row
        .edges
        .iter()
        .filter_map(|e| {
            let at = |i: usize| mesh.positions.get(*e.get(i)? as usize).copied();
            let r = (at(0)? - at(1)?).length() / e.get(k)?;
            (r.is_finite() && r > 0.0).then(|| r.ln())
        })
        .collect();
    let scale = middle(&mut ratios)?;
    let mut off: Vec<f32> = ratios.iter().map(|r| (r - scale).abs()).collect();
    middle(&mut off)
}

fn find(mesh: &Mesh) -> Option<&'static Row> {
    let mut mark: Option<String> = None;
    table().rows.iter().find(|r| {
        r.points == mesh.positions.len()
            && r.triangles * 3 == mesh.indices.len()
            && *mark.get_or_insert_with(|| faces(&mesh.indices)) == r.faces
            && match (stray(mesh, r, 2), stray(mesh, r, 3)) {
                (Some(her), Some(other)) => her <= other,
                (Some(her), None) => her < STRAY,
                _ => false,
            }
    })
}

fn only(mesh: &Mesh, name: &str, keep: impl Fn(u32) -> bool) -> Result<Mesh> {
    let mut of: BTreeMap<u32, u32> = BTreeMap::new();
    let mut used: Vec<usize> = Vec::new();
    let mut indices = Vec::new();
    for (_, t) in mesh.indices.as_chunks::<3>().0.iter().enumerate().filter(|(f, _)| keep(*f as u32)) {
        for v in t {
            indices.push(*of.entry(*v).or_insert_with(|| {
                used.push(*v as usize);
                used.len() as u32 - 1
            }));
        }
    }
    let points = |from: &[Vec3]| -> Vec<Vec3> { used.iter().filter_map(|v| from.get(*v).copied()).collect() };
    let mut out = Mesh::new(name, points(&mesh.positions), indices)?;
    out.normals = points(&mesh.normals);
    out.uvs = mesh.uvs.iter().map(|set| used.iter().filter_map(|v| set.get(*v).copied()).collect::<Vec<Vec2>>()).collect();
    out.validate()?;
    Ok(out)
}

fn cloth() -> SentMaterial {
    let params = SurfaceParams { base_color: Rgb::from_linear_srgb(table().colour), specular_roughness: 0.85, ..SurfaceParams::default() };
    SentMaterial { name: "Base layer".into(), look: Look { type_id: "generic".into(), params, graph: None, textures: Vec::new() } }
}

/// Cuts the layer out of every body of a sync that has one: into a part under the body or, where all of an object is
/// the layer, by giving the object the layer's material.
pub(super) fn dress(upserts: &mut Vec<Upsert>) -> Result<()> {
    let mut layers = Vec::new();
    for u in upserts.iter_mut() {
        let Some(mesh) = &u.mesh else { continue };
        let Some(row) = find(mesh) else { continue };
        let on = |f: u32| row.runs.iter().any(|[first, n]| (*first..first + n).contains(&f));
        if row.runs.iter().map(|r| r[1] as usize).sum::<usize>() == row.triangles {
            u.material = Some(cloth());
            continue;
        }
        let mut whole = mesh.clone();
        if !whole.has_normals() {
            whole.compute_normals();
        }
        let layer = only(&whole, "Base layer", on)?;
        u.mesh = Some(only(&whole, &whole.name, |f| !on(f))?);
        layers.push(Upsert {
            key: format!("{}{LAYER}", u.key),
            name: Some("Base layer".into()),
            parent: Some(Some(u.key.clone())),
            matrix: u.matrix,
            mesh: Some(layer),
            material: Some(cloth()),
            metadata: BTreeMap::new(),
            motion: None,
        });
    }
    layers.retain(|l| !upserts.iter().any(|u| u.key == l.key));
    upserts.extend(layers);
    Ok(())
}
