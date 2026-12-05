//! IFC building models in the ISO 10303-21 text form (0.12.0): storeys as groups, tessellated and extruded
//! geometry, mapped items as instances, surface styles as materials, property sets as metadata.

mod classes;
mod geom;
mod math;
mod nurbs;
mod profile;
mod step;
mod style;
mod tess;
mod tree;
mod units;

use crate::error::Result;
use crate::raw::UpAxis;
use crate::watch::Stage;
use crate::{RawScene, Watch};
use fsh_core::LengthUnit;

pub use tree::Meta;

/// An IFC file read to a raw scene, with each node's metadata (class, GlobalId, name, property sets) indexed like
/// `scene.nodes`.
#[derive(Clone, Debug, Default)]
pub struct IfcRead {
    /// The scene: spatial structure as groups, elements as parts, Z up.
    pub scene: RawScene,
    /// Metadata per node, indexed like `scene.nodes`.
    pub node_metadata: Vec<Meta>,
}

/// True when the bytes are an ISO 10303-21 file whose header names an IFC schema.
pub fn is_ifc(bytes: &[u8]) -> bool {
    let head = &bytes[..bytes.len().min(8192)];
    let start = head.iter().position(|b| !b.is_ascii_whitespace()).map(|i| &head[i..]).unwrap_or(&[]);
    if !start.starts_with(b"ISO-10303-21;") {
        return false;
    }
    let Some(at) = head.windows(11).position(|w| w.eq_ignore_ascii_case(b"FILE_SCHEMA")) else { return false };
    let rest = &head[at + 11..];
    let Some(q) = rest.iter().position(|&c| c == b'\'' || c == b';') else { return false };
    rest[q] == b'\'' && rest.get(q + 1..q + 4).is_some_and(|s| s.eq_ignore_ascii_case(b"IFC"))
}

/// Reads an IFC file.
pub fn read_ifc(bytes: &[u8], name: &str, watch: &Watch) -> Result<RawScene> {
    let IfcRead { mut scene, node_metadata } = read_ifc_full(bytes, name, watch)?;
    for (i, meta) in node_metadata.into_iter().enumerate() {
        if !meta.is_empty() && i < scene.nodes.len() {
            scene.node_extra_mut(i).metadata.extend(meta);
        }
    }
    Ok(scene)
}

fn known_unit(metres: f64) -> Option<LengthUnit> {
    [LengthUnit::Millimetre, LengthUnit::Centimetre, LengthUnit::Metre, LengthUnit::Inch, LengthUnit::Foot]
        .into_iter()
        .find(|u| (u.to_metres() / metres - 1.0).abs() < 1e-6)
}

/// Reads an IFC file with the metadata of every node.
pub fn read_ifc_full(bytes: &[u8], name: &str, watch: &Watch) -> Result<IfcRead> {
    watch.step(Stage::Reading, 0.0)?;
    let model = step::Model::index(bytes, watch)?;
    let (length, angle) = units::units(&model);
    let metre = length.unwrap_or(1.0);
    let mut ctx = geom::Ctx::new(&model, angle, metre);
    let built = tree::build(&mut ctx, name, watch)?;
    let mut scene = built.scene;
    let mut warnings = Vec::new();
    if !model.schema.is_empty() && !["IFC2X3", "IFC4"].iter().any(|s| model.schema.starts_with(s)) {
        warnings.push(format!("schema {} is read as IFC4", model.schema));
    }
    if model.truncated {
        warnings.push("the file ends before its DATA section closes; everything before that point was read".into());
    }
    if model.skipped > 0 {
        warnings.push(format!("{} damaged entity instances were skipped", model.skipped));
    }
    for (what, n) in &ctx.notes {
        warnings.push(if *n > 1 { format!("{what} ({n} times)") } else { what.clone() });
    }
    warnings.append(&mut scene.warnings);
    scene.warnings = warnings;
    scene.up_axis = Some(UpAxis::Z);
    scene.unit = match length {
        None => None,
        Some(f) => match known_unit(f) {
            Some(u) => Some(u),
            None => {
                let s = f as f32;
                for m in &mut scene.meshes {
                    for p in &mut m.positions {
                        *p *= s;
                    }
                }
                for n in &mut scene.nodes {
                    for r in 0..3 {
                        n.transform.m[r][3] *= s;
                    }
                }
                scene.warnings.push(format!("the length unit is {f} m; the model was scaled to metres"));
                Some(LengthUnit::Metre)
            }
        },
    };
    if scene.meshes.is_empty() {
        scene.warnings.push("the file holds no geometry FormShot can draw".into());
    }
    watch.set(Stage::Reading, 1.0);
    Ok(IfcRead { scene, node_metadata: built.meta })
}
