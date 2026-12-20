//! Alembic (Ogawa) curves as strands: every Curves object becomes a strand mesh with its points, a radius per point
//! (from its widths, else an `arbGeomParams` radius or width, else 0.05 mm) and colours from `arbGeomParams` colour,
//! read at the first sample through the ogawa-rs crate. Polygon meshes and Xform placements are not read.

use crate::error::{IoError, Result};
use crate::raw::{RawMesh, RawNode, RawScene};
use crate::watch::{Stage, Watch};
use fsh_core::{LengthUnit, Mat4, Vec3, Vec4};
use ogawa_rs::{Archive, ArchiveReader, CurveType, CurvesSchema, ObjectReader, PodArray, PropertyReader, Schema};
use std::io::{Cursor, Read, Seek, SeekFrom};

/// Radius given to strands that carry none, in metres.
const DEFAULT_RADIUS: f32 = 5.0e-5;
/// Deepest object nesting followed.
const MAX_DEPTH: usize = 64;

struct Bytes(Cursor<Vec<u8>>, u64);

impl Read for Bytes {
    fn read(&mut self, buf: &mut [u8]) -> std::io::Result<usize> {
        self.0.read(buf)
    }
}

impl Seek for Bytes {
    fn seek(&mut self, pos: SeekFrom) -> std::io::Result<u64> {
        self.0.seek(pos)
    }
}

impl ArchiveReader for Bytes {
    fn size(&self) -> u64 {
        self.1
    }
}

fn floats(p: PodArray) -> Option<Vec<f32>> {
    match p {
        PodArray::F32(v) => Some(v),
        PodArray::F64(v) => Some(v.into_iter().map(|x| x as f32).collect()),
        PodArray::F16(v) => Some(v.into_iter().map(f32::from).collect()),
        _ => None,
    }
}

/// An array property of the curves' `arbGeomParams` (or of the geometry itself) by any of `names`, first sample.
fn arb(object: &ObjectReader, names: &[&str], reader: &mut Bytes, archive: &Archive) -> Option<Vec<f32>> {
    let top = object.properties()?;
    let Ok(PropertyReader::Compound(geom)) = top.load_sub_property(0, reader, archive) else { return None };
    let arb = match geom.load_sub_property_by_name(".arbGeomParams", reader, archive) {
        Ok(Some(PropertyReader::Compound(c))) => Some(c),
        _ => None,
    };
    for place in [arb.as_ref(), Some(&geom)].into_iter().flatten() {
        for n in names {
            let found = match place.load_sub_property_by_name(n, reader, archive).ok().flatten() {
                Some(PropertyReader::Array(a)) => a.load_sample(0, reader).ok().and_then(floats),
                Some(PropertyReader::Compound(c)) => match c.load_sub_property_by_name(".vals", reader, archive).ok().flatten() {
                    Some(PropertyReader::Array(a)) => a.load_sample(0, reader).ok().and_then(floats),
                    _ => None,
                },
                _ => None,
            };
            if found.is_some() {
                return found;
            }
        }
    }
    None
}

fn per_point(values: &[f32], points: usize, strands: &[u32], extent: usize) -> Option<Vec<f32>> {
    if values.len() == points * extent {
        return Some(values.to_vec());
    }
    if values.len() == strands.len() * extent {
        let mut out = Vec::with_capacity(points * extent);
        for (s, n) in strands.iter().enumerate() {
            for _ in 0..*n {
                out.extend_from_slice(&values[s * extent..(s + 1) * extent]);
            }
        }
        return Some(out);
    }
    if values.len() == extent {
        return Some(values.iter().copied().cycle().take(points * extent).collect());
    }
    None
}

fn curves(object: &ObjectReader, reader: &mut Bytes, archive: &Archive, warnings: &mut Vec<String>) -> Option<RawMesh> {
    let name = object.header.name.clone();
    let schema = match CurvesSchema::new_from_object_reader(object, reader, archive) {
        Ok(s) => s,
        Err(e) => {
            warnings.push(format!("{name}: its curves could not be read ({e})"));
            return None;
        }
    };
    if let Ok((kind, _, _)) = schema.load_curve_type_sample(0, reader) {
        if kind != CurveType::Linear {
            warnings.push(format!("{name}: cubic curves are drawn through their control points"));
        }
    }
    let points = schema.load_positions_sample(0, reader).ok()?;
    let counts = schema.load_n_vertices_sample(0, reader).ok()?;
    let mut strands = Vec::with_capacity(counts.len());
    let mut positions = Vec::with_capacity(points.len());
    let mut at = 0usize;
    let mut kept_points = Vec::with_capacity(points.len());
    for c in counts {
        let n = usize::try_from(c).unwrap_or(0);
        let range = at..at + n;
        at += n;
        if n < 2 || range.end > points.len() || n > fsh_scene::MAX_STRAND_POINTS as usize {
            continue;
        }
        strands.push(n as u32);
        kept_points.extend(range.clone());
        positions.extend(points[range].iter().map(|p| Vec3::new(p[0], p[1], p[2])));
    }
    if strands.is_empty() {
        warnings.push(format!("{name}: no strand with two points or more"));
        return None;
    }
    let total = points.len();
    let all_counts: Vec<u32> = strands.clone();
    let pick = |v: Vec<f32>, extent: usize| -> Option<Vec<f32>> {
        if v.len() == total * extent {
            Some(kept_points.iter().flat_map(|&i| v[i * extent..(i + 1) * extent].to_vec()).collect())
        } else {
            per_point(&v, positions.len(), &all_counts, extent)
        }
    };
    let widths = schema.load_widths_sample(0, reader).ok().flatten().and_then(|w| pick(w, 1)).map(|w| w.into_iter().map(|x| 0.5 * x).collect::<Vec<_>>());
    let radii = widths
        .or_else(|| arb(object, &["radius", "radii"], reader, archive).and_then(|r| pick(r, 1)))
        .or_else(|| arb(object, &["width", "widths"], reader, archive).and_then(|w| pick(w, 1)).map(|w| w.into_iter().map(|x| 0.5 * x).collect()));
    let radii = match radii {
        Some(r) => r.into_iter().map(|x| if x.is_finite() { x.max(0.0) } else { 0.0 }).collect(),
        None => {
            warnings.push(format!("{name}: no widths, so its strands are {} mm thick", 2.0 * DEFAULT_RADIUS * 1000.0));
            vec![DEFAULT_RADIUS; positions.len()]
        }
    };
    let colours = arb(object, &["color", "colour", "Cs", "displayColor", "rootColor"], reader, archive)
        .and_then(|c| pick(c, 3))
        .map(|c| c.as_chunks::<3>().0.iter().map(|v| Vec4::new(v[0], v[1], v[2], 1.0)).collect())
        .unwrap_or_default();
    Some(RawMesh { name, positions, strands, radii, colours, ..RawMesh::default() })
}

fn visit(object: &ObjectReader, parent: Option<usize>, depth: usize, reader: &mut Bytes, archive: &Archive, scene: &mut RawScene, watch: &Watch) -> Result<()> {
    if depth > MAX_DEPTH {
        return Ok(());
    }
    let is_curves = depth > 0 && matches!(Schema::parse(object, reader, archive), Ok(Schema::Curves(_)));
    let mut node = RawNode { name: if depth == 0 { scene.name.clone() } else { object.header.name.clone() }, parent, transform: Mat4::IDENTITY, meshes: Vec::new() };
    if is_curves {
        let mut warnings = Vec::new();
        if let Some(m) = curves(object, reader, archive, &mut warnings) {
            scene.meshes.push(m);
            node.meshes.push(scene.meshes.len() - 1);
        }
        scene.warnings.extend(warnings);
    }
    scene.nodes.push(node);
    let me = scene.nodes.len() - 1;
    for i in 0..object.child_count() {
        watch.poll(i)?;
        let child = object
            .load_child(i, reader, &archive.indexed_meta_data, &archive.time_samplings)
            .map_err(|e| IoError::Malformed(format!("Alembic object: {e}")))?;
        visit(&child, Some(me), depth + 1, reader, archive, scene, watch)?;
    }
    Ok(())
}

fn read(bytes: &[u8], name: &str, watch: &Watch) -> Result<RawScene> {
    let mut reader = Bytes(Cursor::new(bytes.to_vec()), bytes.len() as u64);
    let archive = Archive::new(&mut reader).map_err(|e| IoError::Malformed(format!("not a readable Alembic (Ogawa) file: {e}")))?;
    let root = archive.load_root_object(&mut reader).map_err(|e| IoError::Malformed(format!("Alembic: {e}")))?;
    let mut scene = RawScene::named(name);
    scene.unit = Some(LengthUnit::Metre);
    watch.step(Stage::Reading, 0.0)?;
    visit(&root, None, 0, &mut reader, &archive, &mut scene, watch)?;
    if scene.meshes.is_empty() {
        return Err(IoError::Unsupported("the Alembic file holds no curves FormShot can read (only curves are read)".into()));
    }
    if !scene.warnings.iter().any(|w| w.contains("Xform")) && scene.nodes.len() > 1 {
        scene.warnings.push("Alembic placements (Xform) are not read; curves keep the points as stored".into());
    }
    Ok(scene)
}

/// Reads an Alembic file's curves. The reader is a third-party crate, so a panic inside it is turned into an error.
pub fn read_alembic(bytes: &[u8], name: &str, watch: &Watch) -> Result<RawScene> {
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| read(bytes, name, watch)))
        .unwrap_or_else(|_| Err(IoError::Malformed("the Alembic reader stopped on a damaged or unexpected file".into())))
}
