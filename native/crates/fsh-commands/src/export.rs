use crate::error::Result;
use fsh_core::{MaterialKey, MeshKey, NodeId};
use fsh_io::{RawMaterial, RawMesh, RawNode, RawScene};
use fsh_scene::{Document, Material, NodeKind};
use std::collections::BTreeMap;

fn raw_material(m: &Material) -> RawMaterial {
    let p = &m.params;
    let emissive = if p.emission_luminance > 0.0 {
        let c = p.emission_color.to_linear_srgb();
        let k = p.emission_luminance / fsh_io::EMISSIVE_NITS_PER_UNIT;
        [c[0] * k, c[1] * k, c[2] * k]
    } else {
        [0.0; 3]
    };
    let base = (p.base_color * p.base_weight).to_linear_srgb();
    RawMaterial {
        name: m.name.clone(),
        base_colour: [base[0].clamp(0.0, 1.0), base[1].clamp(0.0, 1.0), base[2].clamp(0.0, 1.0)],
        opacity: p.geometry_opacity,
        metallic: p.base_metalness,
        roughness: p.specular_roughness,
        specular: p.specular_weight,
        emissive,
        emissive_strength: 1.0,
        transmission: p.transmission_weight,
        ior: p.specular_ior,
        clearcoat: p.coat_weight,
        clearcoat_roughness: p.coat_roughness,
        double_sided: p.geometry_thin_walled,
        textures: Vec::new(),
    }
}

struct Out<'a> {
    doc: &'a Document,
    scene: RawScene,
    meshes: BTreeMap<(MeshKey, Option<MaterialKey>), usize>,
    materials: BTreeMap<Option<MaterialKey>, usize>,
}

impl Out<'_> {
    fn material(&mut self, key: Option<MaterialKey>) -> usize {
        if let Some(i) = self.materials.get(&key) {
            return *i;
        }
        let m = key.and_then(|k| self.doc.material(k)).map(raw_material).unwrap_or_default();
        self.scene.materials.push(m);
        let i = self.scene.materials.len() - 1;
        self.materials.insert(key, i);
        i
    }

    fn mesh(&mut self, mesh: MeshKey, material: Option<MaterialKey>) -> Option<usize> {
        if let Some(i) = self.meshes.get(&(mesh, material)) {
            return Some(*i);
        }
        let src = self.doc.mesh(mesh)?;
        let mat = self.material(material);
        self.scene.meshes.push(RawMesh {
            name: src.name.clone(),
            positions: src.positions.clone(),
            normals: src.normals.clone(),
            uvs: src.uvs.clone(),
            colours: src.colours.clone(),
            indices: src.indices.clone(),
            strands: src.strands.clone(),
            radii: src.radii.clone(),
            material: Some(mat),
            instance_of: None,
        });
        let i = self.scene.meshes.len() - 1;
        self.meshes.insert((mesh, material), i);
        Some(i)
    }

    fn node(&mut self, id: NodeId, parent: Option<usize>) -> Result<()> {
        let Some(n) = self.doc.node(id) else { return Ok(()) };
        if !n.visible {
            return Ok(());
        }
        let meshes = match &n.kind {
            NodeKind::Part { mesh, material } => self.mesh(*mesh, *material).into_iter().collect(),
            NodeKind::Group => Vec::new(),
            NodeKind::Light { .. } | NodeKind::Cutaway { .. } => return Ok(()),
        };
        let mut raw = RawNode::new(n.name.clone(), parent, meshes);
        raw.transform = n.transform.to_transform()?.m;
        self.scene.nodes.push(raw);
        let me = self.scene.nodes.len() - 1;
        for c in &n.children {
            self.node(*c, Some(me))?;
        }
        Ok(())
    }
}

/// The visible parts and groups of a document as a raw scene (lights and cutaways are left out), ready for `write_glb`.
pub fn raw_scene(doc: &Document) -> Result<RawScene> {
    let mut out = Out { doc, scene: RawScene::named(doc.info().name.clone()), meshes: BTreeMap::new(), materials: BTreeMap::new() };
    for r in doc.roots() {
        out.node(*r, None)?;
    }
    out.scene.unit = Some(fsh_core::LengthUnit::Metre);
    Ok(out.scene)
}
