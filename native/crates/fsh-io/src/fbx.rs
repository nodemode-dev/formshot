use crate::error::{IoError, Result};
use crate::obj::roughness_from_phong;
use crate::paths::Siblings;
use crate::raw::{RawMaterial, RawMesh, RawNode, RawScene, RawTexture, UpAxis};
use crate::watch::{Stage, Watch};
use fsh_core::{srgb_decode, LengthUnit, Mat4, Vec2, Vec3, Vec4};
use fsh_scene::TextureRole;
use std::collections::HashMap;

const MEMORY_LIMIT: usize = 3 << 30;

fn unit_of(m: f64) -> (LengthUnit, f32) {
    let known = [
        (0.001, LengthUnit::Millimetre),
        (0.01, LengthUnit::Centimetre),
        (1.0, LengthUnit::Metre),
        (0.0254, LengthUnit::Inch),
        (0.3048, LengthUnit::Foot),
    ];
    if !(m.is_finite() && m > 0.0) {
        return (LengthUnit::Centimetre, 1.0);
    }
    for (v, u) in known {
        if ((m - v) / v).abs() < 1e-4 {
            return (u, 1.0);
        }
    }
    (LengthUnit::Metre, m as f32)
}

fn matrix(m: &ufbx::Matrix, scale: f32) -> Mat4 {
    let f = |v: f64| v as f32;
    Mat4::from_rows([
        [f(m.m00), f(m.m01), f(m.m02), f(m.m03) * scale],
        [f(m.m10), f(m.m11), f(m.m12), f(m.m13) * scale],
        [f(m.m20), f(m.m21), f(m.m22), f(m.m23) * scale],
        [0.0, 0.0, 0.0, 1.0],
    ])
}

fn map_value(m: &ufbx::MaterialMap, default: f32) -> f32 {
    if m.has_value {
        let v = m.value_vec4.x as f32;
        if v.is_finite() {
            return v;
        }
    }
    default
}

fn map_colour(m: &ufbx::MaterialMap, default: [f32; 3]) -> [f32; 3] {
    if m.has_value {
        let c = [m.value_vec4.x as f32, m.value_vec4.y as f32, m.value_vec4.z as f32];
        if c.iter().all(|v| v.is_finite()) {
            return c;
        }
    }
    default
}

fn texture_uri(t: &ufbx::Texture, siblings: &Siblings) -> Option<String> {
    let rel: &str = &t.relative_filename;
    let abs: &str = &t.filename;
    let base = abs.rsplit(['/', '\\']).next().unwrap_or("");
    for c in [rel, base] {
        if c.is_empty() {
            continue;
        }
        if let Ok(p) = siblings.resolve(c) {
            return Some(p.to_string_lossy().into_owned());
        }
    }
    [rel, abs].into_iter().find(|s| !s.is_empty()).map(str::to_string)
}

fn material(m: &ufbx::Material, scene: &mut RawScene, siblings: &Siblings) -> RawMaterial {
    let mut r = RawMaterial { name: m.element.name.to_string(), ..Default::default() };
    if r.name.trim().is_empty() {
        r.name = "Material".into();
    }
    let classic = matches!(m.shader_type, ufbx::ShaderType::FbxLambert | ufbx::ShaderType::FbxPhong | ufbx::ShaderType::Unknown | ufbx::ShaderType::BlenderPhong);
    let p = &m.pbr;
    if classic && !m.features.pbr.enabled {
        let d = map_colour(&m.fbx.diffuse_color, [0.8; 3]);
        let k = map_value(&m.fbx.diffuse_factor, 1.0);
        r.base_colour = d.map(|v| (v * k).clamp(0.0, 1.0));
        if m.shader_type == ufbx::ShaderType::FbxLambert {
            r.roughness = 0.9;
            r.specular = 0.5;
        } else {
            r.roughness = roughness_from_phong(map_value(&m.fbx.specular_exponent, 20.0));
            let s = map_colour(&m.fbx.specular_color, [0.2; 3]);
            r.specular = (s[0].max(s[1]).max(s[2]) * map_value(&m.fbx.specular_factor, 1.0)).clamp(0.0, 1.0);
        }
        let e = map_colour(&m.fbx.emission_color, [0.0; 3]);
        let ek = map_value(&m.fbx.emission_factor, 1.0);
        r.emissive = e.map(|v| (v * ek).max(0.0));
    } else {
        let b = map_colour(&p.base_color, [0.8; 3]);
        let k = map_value(&p.base_factor, 1.0);
        r.base_colour = b.map(|v| (v * k).clamp(0.0, 1.0));
        r.metallic = map_value(&p.metalness, 0.0).clamp(0.0, 1.0);
        let rough = map_value(&p.roughness, 0.5);
        r.roughness = if m.features.roughness_as_glossiness.enabled { 1.0 - rough } else { rough }.clamp(0.0, 1.0);
        r.specular = map_value(&p.specular_factor, 1.0).clamp(0.0, 1.0);
        r.ior = map_value(&p.specular_ior, 1.5);
        r.transmission = map_value(&p.transmission_factor, 0.0).clamp(0.0, 1.0);
        r.clearcoat = map_value(&p.coat_factor, 0.0).clamp(0.0, 1.0);
        r.clearcoat_roughness = map_value(&p.coat_roughness, 0.0).clamp(0.0, 1.0);
        let e = map_colour(&p.emission_color, [0.0; 3]);
        let ek = map_value(&p.emission_factor, 1.0);
        r.emissive = e.map(|v| (v * ek).max(0.0));
    }
    r.opacity = map_value(&p.opacity, 1.0).clamp(0.0, 1.0);
    r.double_sided = m.features.double_sided.enabled;
    let slots: [(&ufbx::MaterialMap, &ufbx::MaterialMap, TextureRole, &'static str); 6] = [
        (&p.base_color, &m.fbx.diffuse_color, TextureRole::BaseColour, "srgb"),
        (&p.roughness, &p.glossiness, TextureRole::Roughness, "linear"),
        (&p.metalness, &p.metalness, TextureRole::Metalness, "linear"),
        (&p.normal_map, &m.fbx.normal_map, TextureRole::Normal, "linear"),
        (&p.emission_color, &m.fbx.emission_color, TextureRole::Emission, "srgb"),
        (&p.opacity, &m.fbx.transparency_factor, TextureRole::Opacity, "linear"),
    ];
    for (a, b, role, space) in slots {
        let Some(t) = a.texture.as_ref().or(b.texture.as_ref()) else { continue };
        match texture_uri(t, siblings) {
            Some(uri) => {
                scene.textures.push(RawTexture { uri, role, uv_set: 0, colour_space: space });
                r.textures.push(scene.textures.len() - 1);
            }
            None => scene.warnings.push(format!("{}: a texture without a file name was skipped", r.name)),
        }
    }
    if let Some(t) = m.fbx.bump.texture.as_ref().filter(|_| p.normal_map.texture.is_none() && m.fbx.normal_map.texture.is_none()) {
        if let Some(uri) = texture_uri(t, siblings) {
            scene.textures.push(RawTexture { uri, role: TextureRole::Bump, uv_set: 0, colour_space: "linear" });
            r.textures.push(scene.textures.len() - 1);
        }
    }
    r
}

struct Builder<'a> {
    scene: RawScene,
    siblings: &'a Siblings,
    watch: &'a Watch,
    scale: f32,
    materials: HashMap<u32, usize>,
    meshes: HashMap<(u32, u32, Option<usize>), usize>,
    tris: usize,
    total_tris: usize,
}

impl Builder<'_> {
    fn material_slot(&mut self, m: &ufbx::Material) -> usize {
        let id = m.element.element_id;
        if let Some(&s) = self.materials.get(&id) {
            return s;
        }
        let r = material(m, &mut self.scene, self.siblings);
        self.scene.materials.push(r);
        let s = self.scene.materials.len() - 1;
        self.materials.insert(id, s);
        s
    }

    fn part(&mut self, mesh: &ufbx::Mesh, part: &ufbx::MeshPart, mat: Option<usize>) -> Result<Option<usize>> {
        if let Some(&i) = self.meshes.get(&key_of(mesh, part, mat)) {
            return Ok(Some(i));
        }
        if part.num_triangles == 0 {
            return Ok(None);
        }
        let mut out = RawMesh { name: mesh.element.name.to_string(), material: mat, ..Default::default() };
        if out.name.trim().is_empty() {
            out.name = "Mesh".into();
        }
        let has_n = mesh.vertex_normal.exists;
        let has_c = mesh.vertex_color.exists;
        let sets: Vec<&ufbx::UvSet> = mesh.uv_sets.iter().filter(|s| s.vertex_uv.exists).collect();
        out.uvs = vec![Vec::new(); sets.len()];
        let mut map: HashMap<Vec<u32>, u32> = HashMap::new();
        let mut key = Vec::with_capacity(3 + sets.len());
        let mut corners = vec![0u32; mesh.max_face_triangles.max(1) * 3];
        let ni = mesh.num_indices;
        for (fi, &face_ix) in part.face_indices.iter().enumerate() {
            if fi % 16384 == 0 {
                let f = self.tris as f32 / self.total_tris.max(1) as f32;
                self.watch.step(Stage::Reading, 0.6 + 0.4 * f.min(1.0))?;
            }
            let Some(&face) = mesh.faces.get(face_ix as usize) else { continue };
            if face.num_indices < 3 {
                continue;
            }
            let n = mesh.triangulate_face(&mut corners, face) as usize;
            self.tris += n;
            for &ix in &corners[..n * 3] {
                let ix = ix as usize;
                if ix >= ni {
                    return Err(IoError::InvalidData(format!("{}: corner {ix} is out of range", out.name)));
                }
                key.clear();
                key.push(mesh.vertex_position.indices[ix]);
                if has_n {
                    key.push(mesh.vertex_normal.indices[ix]);
                }
                for s in &sets {
                    key.push(s.vertex_uv.indices[ix]);
                }
                if has_c {
                    key.push(mesh.vertex_color.indices[ix]);
                }
                let next = out.positions.len() as u32;
                let id = match map.get(&key) {
                    Some(&id) => id,
                    None => {
                        let p = mesh.vertex_position[ix];
                        out.positions.push(Vec3::new(p.x as f32, p.y as f32, p.z as f32) * self.scale);
                        if has_n {
                            let v = mesh.vertex_normal[ix];
                            out.normals.push(Vec3::new(v.x as f32, v.y as f32, v.z as f32).normalize_or(Vec3::Y));
                        }
                        for (k, s) in sets.iter().enumerate() {
                            let t = s.vertex_uv[ix];
                            out.uvs[k].push(Vec2::new(t.x as f32, 1.0 - t.y as f32));
                        }
                        if has_c {
                            let c = mesh.vertex_color[ix];
                            let lin = |v: f64| srgb_decode((v as f32).clamp(0.0, 1.0));
                            out.colours.push(Vec4::new(lin(c.x), lin(c.y), lin(c.z), (c.w as f32).clamp(0.0, 1.0)));
                        }
                        map.insert(key.clone(), next);
                        next
                    }
                };
                out.indices.push(id);
            }
        }
        if out.indices.is_empty() {
            return Ok(None);
        }
        self.scene.meshes.push(out);
        let i = self.scene.meshes.len() - 1;
        self.meshes.insert(key_of(mesh, part, mat), i);
        Ok(Some(i))
    }

    fn node(&mut self, n: &ufbx::Node, parent: Option<usize>) -> Result<usize> {
        let mut meshes = Vec::new();
        if let Some(mesh) = n.mesh.as_ref() {
            for part in mesh.material_parts.iter() {
                let m = n.materials.get(part.index as usize).or_else(|| mesh.materials.get(part.index as usize));
                let mat = m.map(|m| self.material_slot(m));
                if let Some(i) = self.part(mesh, part, mat)? {
                    meshes.push(i);
                }
            }
        }
        let name = if n.element.name.trim().is_empty() { "Node".to_string() } else { n.element.name.to_string() };
        let mut raw = RawNode::new(name, parent, meshes);
        raw.transform = matrix(&n.node_to_parent, self.scale);
        self.scene.nodes.push(raw);
        Ok(self.scene.nodes.len() - 1)
    }
}

fn key_of(mesh: &ufbx::Mesh, part: &ufbx::MeshPart, mat: Option<usize>) -> (u32, u32, Option<usize>) {
    (mesh.element.element_id, part.index, mat)
}

fn load_error(e: ufbx::Error) -> IoError {
    match e.type_ {
        ufbx::ErrorType::Cancelled => IoError::Cancelled,
        ufbx::ErrorType::OutOfMemory | ufbx::ErrorType::MemoryLimit | ufbx::ErrorType::AllocationLimit => {
            IoError::Unsupported(format!("the FBX file needs more memory than allowed ({})", e.description.as_ref() as &str))
        }
        ufbx::ErrorType::UnsupportedVersion | ufbx::ErrorType::FeatureDisabled => IoError::Unsupported(format!("FBX: {}", e.description.as_ref() as &str)),
        _ => {
            let info = e.info();
            let d: &str = e.description.as_ref();
            IoError::Malformed(if info.is_empty() { format!("FBX: {d}") } else { format!("FBX: {d} ({info})") })
        }
    }
}

/// Reads binary or ASCII FBX through ufbx: hierarchy, meshes split by material, normals, UV sets, vertex colours,
/// materials and texture paths; axes turned to Y up, the file's unit kept.
pub fn read_fbx(bytes: &[u8], name: &str, siblings: &Siblings, watch: &Watch) -> Result<RawScene> {
    watch.step(Stage::Reading, 0.0)?;
    let mut progress = |p: &ufbx::Progress| {
        let f = if p.bytes_total > 0 { p.bytes_read as f32 / p.bytes_total as f32 } else { 0.0 };
        watch.set(Stage::Reading, 0.6 * f.min(1.0));
        if watch.is_cancelled() {
            ufbx::ProgressResult::Cancel
        } else {
            ufbx::ProgressResult::Continue
        }
    };
    let mut refuse = |_: &str, _: &ufbx::OpenFileInfo| -> Option<ufbx::Stream> { None };
    let mut opts = ufbx::LoadOpts {
        ignore_animation: true,
        ignore_embedded: true,
        load_external_files: false,
        target_axes: ufbx::CoordinateAxes::right_handed_y_up(),
        space_conversion: ufbx::SpaceConversion::ModifyGeometry,
        geometry_transform_handling: ufbx::GeometryTransformHandling::ModifyGeometry,
        progress_cb: ufbx::ProgressCb::Mut(&mut progress),
        progress_interval_hint: 1 << 20,
        open_file_cb: ufbx::OpenFileCb::Mut(&mut refuse),
        ..Default::default()
    };
    opts.temp_allocator.memory_limit = MEMORY_LIMIT;
    opts.result_allocator.memory_limit = MEMORY_LIMIT;
    let fbx = ufbx::load_memory(bytes, opts).map_err(load_error)?;
    watch.step(Stage::Reading, 0.6)?;
    let (unit, scale) = unit_of(fbx.settings.unit_meters);
    let mut b = Builder {
        scene: RawScene::named(name),
        siblings,
        watch,
        scale,
        materials: HashMap::new(),
        meshes: HashMap::new(),
        tris: 0,
        total_tris: fbx.meshes.iter().map(|m| m.num_triangles).sum(),
    };
    b.scene.unit = Some(unit);
    b.scene.up_axis = Some(UpAxis::Y);
    let mut stack: Vec<(&ufbx::Node, Option<usize>)> = fbx.root_node.children.iter().rev().map(|c| (&**c, None)).collect();
    while let Some((n, parent)) = stack.pop() {
        let me = b.node(n, parent)?;
        for c in n.children.iter().rev() {
            stack.push((c, Some(me)));
        }
    }
    let skipped = [
        (fbx.cameras.len(), "cameras"),
        (fbx.lights.len(), "lights"),
        (fbx.skin_deformers.len(), "skins (meshes kept in their bind pose)"),
        (fbx.blend_deformers.len(), "blend shapes"),
        (fbx.nurbs_surfaces.len(), "NURBS surfaces"),
    ];
    for (n, what) in skipped {
        if n > 0 {
            b.scene.warnings.push(format!("{n} {what} ignored"));
        }
    }
    if fbx.textures.iter().any(|t| t.content.size > 0) {
        b.scene.warnings.push("textures embedded in the FBX file are not unpacked; their file names are used".into());
    }
    watch.step(Stage::Reading, 1.0)?;
    Ok(b.scene)
}
