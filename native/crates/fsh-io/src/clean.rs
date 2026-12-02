use crate::error::{IoError, Result};
use crate::raw::{RawMesh, RawScene, UpAxis};
use crate::watch::{Stage, Watch};
use crate::tangents::mikktspace;
use fsh_core::{Aabb, LengthUnit, Mat4, Vec3, Vec4};
use std::collections::HashMap;

/// Choices for the clean-up pass.
#[derive(Clone, Debug)]
pub struct CleanOptions {
    /// Unit to assume; overrides what the file declares.
    pub unit: Option<LengthUnit>,
    /// Up axis to assume; overrides what the file declares (Y when neither says).
    pub up_axis: Option<UpAxis>,
    /// Faces meeting at less than this angle share a smooth normal, in degrees.
    pub smoothing_angle_deg: f32,
    /// Merge vertices whose every attribute is bit-identical.
    pub weld: bool,
    /// Fill normals for meshes that have none.
    pub generate_normals: bool,
    /// Fill MikkTSpace tangents for meshes with UVs and normals but no tangents.
    pub generate_tangents: bool,
    /// Replace duplicate meshes by instances of one mesh.
    pub detect_instances: bool,
    /// Lift the model so its lowest point is at height 0.
    pub stand_on_floor: bool,
    /// Move the model's footprint centre to the origin.
    pub centre: bool,
}

impl Default for CleanOptions {
    fn default() -> Self {
        Self {
            unit: None,
            up_axis: None,
            smoothing_angle_deg: 30.0,
            weld: true,
            generate_normals: true,
            generate_tangents: true,
            detect_instances: true,
            stand_on_floor: true,
            centre: false,
        }
    }
}

/// What the clean-up pass did.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct CleanReport {
    /// Degenerate (repeated index or zero area) triangles removed.
    pub triangles_dropped: usize,
    /// Duplicate vertices merged by welding.
    pub vertices_welded: usize,
    /// Vertices no triangle used, removed.
    pub unused_vertices_removed: usize,
    /// Meshes that received generated normals.
    pub meshes_given_normals: usize,
    /// Meshes that received generated tangents.
    pub meshes_given_tangents: usize,
    /// Meshes replaced by an instance of an equal mesh.
    pub instances_found: usize,
    /// Unit applied.
    pub unit: LengthUnit,
    /// True when the unit came from the bounding-box guess.
    pub unit_guessed: bool,
    /// Unit the file declares, if any (applied unless an option overrode it).
    pub unit_declared: Option<LengthUnit>,
    /// How sure the unit choice is, 0..1: 1 when given or declared, lower near a guess threshold.
    pub unit_confidence: f32,
    /// Units worth offering when asking, most likely first (the applied unit included).
    pub unit_candidates: Vec<LengthUnit>,
    /// Up axis that was turned to Y.
    pub up_axis: UpAxis,
    /// Reader warnings followed by clean-up warnings.
    pub warnings: Vec<String>,
}

/// A unit chosen from a model's size when the file does not say.
#[derive(Clone, Debug, PartialEq)]
pub struct UnitGuess {
    /// The unit the rule picks: diagonal under 0.5 is metres, under 50 centimetres, else millimetres.
    pub unit: LengthUnit,
    /// 0.5 at a threshold, rising to 0.95 one decade or more away from it.
    pub confidence: f32,
    /// Units that give a plausible object size (5 mm to 20 m), closest to a 25 cm object first; `unit` is always in.
    pub candidates: Vec<LengthUnit>,
}

/// Guesses the unit of a model from its bounding-box diagonal in file units.
pub fn guess_unit(diagonal: f32) -> UnitGuess {
    let d = diagonal as f64;
    if !d.is_finite() || d <= 0.0 {
        return UnitGuess { unit: LengthUnit::Metre, confidence: 0.0, candidates: vec![LengthUnit::Metre] };
    }
    let unit = if d < 0.5 {
        LengthUnit::Metre
    } else if d < 50.0 {
        LengthUnit::Centimetre
    } else {
        LengthUnit::Millimetre
    };
    let decades = [0.5f64, 50.0].iter().map(|t| (d / t).log10().abs()).fold(f64::INFINITY, f64::min);
    let confidence = (0.5 + 0.45 * decades.min(1.0)) as f32;
    let all = [LengthUnit::Millimetre, LengthUnit::Centimetre, LengthUnit::Inch, LengthUnit::Foot, LengthUnit::Metre];
    let mut scored: Vec<(f64, LengthUnit)> = all
        .iter()
        .map(|&u| (d * u.to_metres(), u))
        .filter(|(m, u)| (0.005..=20.0).contains(m) || *u == unit)
        .map(|(m, u)| ((m / 0.25).log10().abs(), u))
        .collect();
    scored.sort_by(|a, b| a.0.total_cmp(&b.0));
    let mut candidates: Vec<LengthUnit> = vec![unit];
    candidates.extend(scored.into_iter().map(|(_, u)| u).filter(|u| *u != unit));
    UnitGuess { unit, confidence, candidates }
}

fn bad(msg: String) -> IoError {
    IoError::InvalidData(msg)
}

/// Runs validate, weld, normals, instancing, units, up axis and placement, in that order.
pub fn clean(scene: &mut RawScene, opts: &CleanOptions, watch: &Watch) -> Result<CleanReport> {
    let mut rep = CleanReport { warnings: std::mem::take(&mut scene.warnings), ..Default::default() };
    scene.add_nodes_for_loose_meshes();
    validate(scene, &mut rep, watch)?;
    let mut tans = std::mem::take(&mut scene.tangents);
    tans.resize(scene.meshes.len(), Vec::new());
    for (m, t) in scene.meshes.iter().zip(tans.iter_mut()) {
        if !t.is_empty() && (t.len() != m.positions.len() || m.normals.is_empty() || t.iter().any(|v| !v.is_finite())) {
            rep.warnings.push(format!("{:?}: tangents did not match the vertices and were regenerated", m.name));
            t.clear();
        }
    }
    let n = scene.meshes.len().max(1);
    if opts.weld {
        for i in 0..scene.meshes.len() {
            watch.step(Stage::Welding, i as f32 / n as f32)?;
            let (welded, unused) = weld(&mut scene.meshes[i], &mut tans[i]);
            rep.vertices_welded += welded;
            rep.unused_vertices_removed += unused;
        }
    }
    if opts.generate_normals {
        let cos = opts.smoothing_angle_deg.clamp(0.0, 180.0).to_radians().cos();
        for i in 0..scene.meshes.len() {
            watch.step(Stage::Normals, i as f32 / n as f32)?;
            let m = &mut scene.meshes[i];
            if m.normals.is_empty() && !m.indices.is_empty() {
                smooth_normals(m, cos);
                tans[i].clear();
                rep.meshes_given_normals += 1;
            }
        }
    }
    if opts.generate_tangents {
        for i in 0..scene.meshes.len() {
            watch.step(Stage::Tangents, i as f32 / n as f32)?;
            let m = &mut scene.meshes[i];
            if tans[i].is_empty() && !m.uvs.is_empty() && !m.normals.is_empty() && !m.indices.is_empty() {
                tans[i] = mikktspace(m);
                rep.meshes_given_tangents += 1;
            }
        }
    }
    scene.tangents = tans;
    if opts.detect_instances {
        rep.instances_found = find_instances(scene, watch)?;
    }
    watch.step(Stage::Placing, 0.0)?;
    let declared = scene.unit.filter(|u| *u != LengthUnit::Unspecified);
    rep.unit_declared = declared;
    let (unit, guessed) = match (opts.unit, declared) {
        (Some(u), _) => (u, false),
        (None, Some(u)) => (u, false),
        (None, None) => {
            let g = guess_unit(world_bounds(scene).diagonal().length());
            rep.unit_confidence = g.confidence;
            rep.unit_candidates = g.candidates;
            (g.unit, true)
        }
    };
    if !guessed {
        rep.unit_confidence = 1.0;
        rep.unit_candidates = vec![unit];
    }
    rep.unit = unit;
    rep.unit_guessed = guessed;
    if guessed {
        rep.warnings.push(format!("the file does not say its unit; guessed {} from its size", unit.as_str()));
    }
    let up = opts.up_axis.or(scene.up_axis).unwrap_or(UpAxis::Y);
    rep.up_axis = up;
    let f = unit.to_metres_f32();
    let r = up.to_y_up();
    if f != 1.0 || up != UpAxis::Y {
        let c = r * Mat4::scale(Vec3::splat(f));
        let c_inv = Mat4::scale(Vec3::splat(1.0 / f)) * r.transpose();
        for m in &mut scene.meshes {
            for p in &mut m.positions {
                *p = c.transform_point(*p);
            }
            for nrm in &mut m.normals {
                *nrm = r.transform_vector(*nrm).normalize_or(Vec3::Y);
            }
        }
        for t in scene.tangents.iter_mut().flatten() {
            let v = r.transform_vector(Vec3::new(t.x, t.y, t.z));
            *t = Vec4::new(v.x, v.y, v.z, t.w);
        }
        for m in &mut scene.meshes {
            if let Some((_, off)) = &mut m.instance_of {
                *off = c.transform_vector(*off);
            }
        }
        for node in &mut scene.nodes {
            node.transform = c * node.transform * c_inv;
        }
    }
    watch.step(Stage::Placing, 0.5)?;
    if opts.stand_on_floor || opts.centre {
        let b = world_bounds(scene);
        if !b.is_empty() && b.min.is_finite() && b.max.is_finite() {
            let c = b.centroid();
            let t = Vec3::new(
                if opts.centre { -c.x } else { 0.0 },
                if opts.stand_on_floor { -b.min.y } else { 0.0 },
                if opts.centre { -c.z } else { 0.0 },
            );
            let tm = Mat4::translation(t);
            for node in &mut scene.nodes {
                if node.parent.is_none() {
                    node.transform = tm * node.transform;
                }
            }
        }
    }
    watch.step(Stage::Placing, 1.0)?;
    Ok(rep)
}

fn validate(scene: &mut RawScene, rep: &mut CleanReport, watch: &Watch) -> Result<()> {
    let nm = scene.meshes.len();
    for (i, node) in scene.nodes.iter().enumerate() {
        if node.parent.is_some_and(|p| p >= i) {
            return Err(bad(format!("node {:?} comes before its parent", node.name)));
        }
        if node.transform.m.iter().flatten().any(|v| !v.is_finite()) {
            return Err(bad(format!("node {:?} has a transform that is not finite", node.name)));
        }
        if let Some(&m) = node.meshes.iter().find(|&&m| m >= nm) {
            return Err(bad(format!("node {:?} names mesh {m}, which does not exist", node.name)));
        }
    }
    let nmat = scene.materials.len();
    let ntex = scene.textures.len();
    for mat in &mut scene.materials {
        mat.textures.retain(|&t| t < ntex);
    }
    for (mi, m) in scene.meshes.iter_mut().enumerate() {
        watch.step(Stage::Validating, mi as f32 / nm.max(1) as f32)?;
        let n = m.positions.len();
        if n > u32::MAX as usize {
            return Err(bad(format!("{:?} has too many vertices", m.name)));
        }
        let lens_ok = (m.normals.is_empty() || m.normals.len() == n)
            && (m.colours.is_empty() || m.colours.len() == n)
            && m.uvs.iter().all(|s| s.len() == n);
        if !lens_ok {
            return Err(bad(format!("{:?}: an attribute's length differs from the vertex count", m.name)));
        }
        if m.positions.iter().any(|p| !p.is_finite())
            || m.normals.iter().any(|p| !p.is_finite())
            || m.colours.iter().any(|p| !p.is_finite())
            || m.uvs.iter().flatten().any(|p| !p.is_finite())
        {
            return Err(bad(format!("{:?} holds NaN or infinite values", m.name)));
        }
        if !m.indices.len().is_multiple_of(3) {
            return Err(bad(format!("{:?}: index count is not a multiple of 3", m.name)));
        }
        if let Some(&i) = m.indices.iter().find(|&&i| i as usize >= n) {
            return Err(bad(format!("{:?}: index {i} is out of range for {n} vertices", m.name)));
        }
        if m.material.is_some_and(|x| x >= nmat) {
            rep.warnings.push(format!("{:?} named a missing material; the default is used", m.name));
            m.material = None;
        }
        let before = m.indices.len() / 3;
        let pos = &m.positions;
        let mut kept = Vec::with_capacity(m.indices.len());
        for t in m.indices.as_chunks::<3>().0 {
            let (a, b, c) = (t[0], t[1], t[2]);
            if a == b || b == c || a == c {
                continue;
            }
            let (pa, pb, pc) = (pos[a as usize], pos[b as usize], pos[c as usize]);
            let e = [(pb - pa).length_squared(), (pc - pb).length_squared(), (pa - pc).length_squared()];
            let emax = e[0].max(e[1]).max(e[2]);
            let area2 = (pb - pa).cross(pc - pa).length();
            if area2 <= 1.0e-10 * emax {
                continue;
            }
            kept.extend_from_slice(t);
        }
        rep.triangles_dropped += before - kept.len() / 3;
        m.indices = kept;
    }
    Ok(())
}

fn fnv(h: u64, v: u32) -> u64 {
    let mut h = h;
    for b in v.to_le_bytes() {
        h ^= b as u64;
        h = h.wrapping_mul(0x0100_0000_01b3);
    }
    h
}

fn vertex_key(m: &RawMesh, t: &[Vec4], v: usize, out: &mut Vec<u32>) {
    out.clear();
    let p = m.positions[v];
    out.extend_from_slice(&[p.x.to_bits(), p.y.to_bits(), p.z.to_bits()]);
    if let Some(n) = m.normals.get(v) {
        out.extend_from_slice(&[n.x.to_bits(), n.y.to_bits(), n.z.to_bits()]);
    }
    for s in &m.uvs {
        out.extend_from_slice(&[s[v].x.to_bits(), s[v].y.to_bits()]);
    }
    if let Some(c) = m.colours.get(v) {
        out.extend_from_slice(&[c.x.to_bits(), c.y.to_bits(), c.z.to_bits(), c.w.to_bits()]);
    }
    if let Some(c) = t.get(v) {
        out.extend_from_slice(&[c.x.to_bits(), c.y.to_bits(), c.z.to_bits(), c.w.to_bits()]);
    }
}

pub(crate) fn remap(m: &mut RawMesh, order: &[u32]) {
    m.positions = order.iter().map(|&o| m.positions[o as usize]).collect();
    if !m.normals.is_empty() {
        m.normals = order.iter().map(|&o| m.normals[o as usize]).collect();
    }
    for s in &mut m.uvs {
        *s = order.iter().map(|&o| s[o as usize]).collect();
    }
    if !m.colours.is_empty() {
        m.colours = order.iter().map(|&o| m.colours[o as usize]).collect();
    }
}

fn weld(m: &mut RawMesh, t: &mut Vec<Vec4>) -> (usize, usize) {
    let n = m.positions.len();
    if n == 0 {
        return (0, 0);
    }
    let mut used = vec![false; n];
    for &i in &m.indices {
        used[i as usize] = true;
    }
    let unused = used.iter().filter(|u| !**u).count();
    let mut heads: HashMap<u64, u32> = HashMap::new();
    let mut chain: Vec<u32> = Vec::new();
    let mut keys: Vec<Vec<u32>> = Vec::new();
    let mut new_of = vec![u32::MAX; n];
    let mut order: Vec<u32> = Vec::new();
    let mut key = Vec::new();
    for v in 0..n {
        if !used[v] {
            continue;
        }
        vertex_key(m, t, v, &mut key);
        let h = key.iter().fold(0xcbf2_9ce4_8422_2325u64, |h, &x| fnv(h, x));
        let mut found = u32::MAX;
        let mut cur = heads.get(&h).copied().unwrap_or(u32::MAX);
        while cur != u32::MAX {
            if keys[cur as usize] == key {
                found = cur;
                break;
            }
            cur = chain[cur as usize];
        }
        if found == u32::MAX {
            found = order.len() as u32;
            order.push(v as u32);
            keys.push(key.clone());
            chain.push(heads.get(&h).copied().unwrap_or(u32::MAX));
            heads.insert(h, found);
        }
        new_of[v] = found;
    }
    let welded = n - unused - order.len();
    for i in &mut m.indices {
        *i = new_of[*i as usize];
    }
    remap(m, &order);
    if !t.is_empty() {
        *t = order.iter().map(|&o| t[o as usize]).collect();
    }
    (welded, unused)
}

fn smooth_normals(m: &mut RawMesh, cos_limit: f32) {
    let tris = m.indices.len() / 3;
    let mut face = Vec::with_capacity(tris);
    let mut unit = Vec::with_capacity(tris);
    for t in m.indices.as_chunks::<3>().0 {
        let (a, b, c) = (m.positions[t[0] as usize], m.positions[t[1] as usize], m.positions[t[2] as usize]);
        let f = (b - a).cross(c - a);
        face.push(f);
        unit.push(f.normalize_or(Vec3::Y));
    }
    let mut pid_of: HashMap<[u32; 3], u32> = HashMap::new();
    let pid: Vec<u32> = m
        .positions
        .iter()
        .map(|p| {
            let k = [p.x.to_bits(), p.y.to_bits(), p.z.to_bits()];
            let next = pid_of.len() as u32;
            *pid_of.entry(k).or_insert(next)
        })
        .collect();
    let np = pid_of.len();
    let mut start = vec![0u32; np + 1];
    for &v in &m.indices {
        start[pid[v as usize] as usize + 1] += 1;
    }
    for i in 0..np {
        start[i + 1] += start[i];
    }
    let mut fill = start.clone();
    let mut inc = vec![0u32; m.indices.len()];
    for (k, &v) in m.indices.iter().enumerate() {
        let p = pid[v as usize] as usize;
        inc[fill[p] as usize] = (k / 3) as u32;
        fill[p] += 1;
    }
    let mut map: HashMap<(u32, [u32; 3]), u32> = HashMap::new();
    let mut order: Vec<u32> = Vec::new();
    let mut normals: Vec<Vec3> = Vec::new();
    let mut new_idx = Vec::with_capacity(m.indices.len());
    for (k, &v) in m.indices.iter().enumerate() {
        let t = k / 3;
        let p = pid[v as usize] as usize;
        let mut sum = Vec3::ZERO;
        let mut last = u32::MAX;
        for &g in &inc[start[p] as usize..start[p + 1] as usize] {
            if g == last {
                continue;
            }
            last = g;
            if unit[t].dot(unit[g as usize]) >= cos_limit {
                sum += face[g as usize];
            }
        }
        let n = sum.normalize_or(unit[t]);
        let key = (v, [n.x.to_bits(), n.y.to_bits(), n.z.to_bits()]);
        let next = order.len() as u32;
        let id = *map.entry(key).or_insert_with(|| {
            order.push(v);
            normals.push(n);
            next
        });
        new_idx.push(id);
    }
    m.indices = new_idx;
    m.normals = Vec::new();
    remap(m, &order);
    m.normals = normals;
}

fn mesh_hash(m: &RawMesh) -> u64 {
    let mut h = 0xcbf2_9ce4_8422_2325u64;
    h = fnv(h, m.positions.len() as u32);
    h = fnv(h, m.normals.len() as u32);
    h = fnv(h, m.uvs.len() as u32);
    h = fnv(h, m.colours.len() as u32);
    for &i in &m.indices {
        h = fnv(h, i);
    }
    h
}

fn centroid64(m: &RawMesh) -> [f64; 3] {
    let mut c = [0.0f64; 3];
    for p in &m.positions {
        c[0] += p.x as f64;
        c[1] += p.y as f64;
        c[2] += p.z as f64;
    }
    let n = m.positions.len().max(1) as f64;
    [c[0] / n, c[1] / n, c[2] / n]
}

fn same_shape(a: &RawMesh, b: &RawMesh) -> Option<Vec3> {
    if a.indices != b.indices
        || a.positions.len() != b.positions.len()
        || a.normals.len() != b.normals.len()
        || a.uvs.len() != b.uvs.len()
        || a.colours.len() != b.colours.len()
    {
        return None;
    }
    if a.uvs != b.uvs || a.colours != b.colours {
        return None;
    }
    let (ca, cb) = (centroid64(a), centroid64(b));
    let ba = Aabb::from_points(&a.positions);
    let size = ba.diagonal().length() as f64;
    let far = ca.iter().chain(cb.iter()).fold(0.0f64, |m, v| m.max(v.abs()));
    let tol = 1.0e-6 * size + 1.0e-6 * far + 1.0e-9;
    for (pa, pb) in a.positions.iter().zip(&b.positions) {
        let d = [
            (pb.x as f64 - cb[0]) - (pa.x as f64 - ca[0]),
            (pb.y as f64 - cb[1]) - (pa.y as f64 - ca[1]),
            (pb.z as f64 - cb[2]) - (pa.z as f64 - ca[2]),
        ];
        if d.iter().any(|x| x.abs() > tol) {
            return None;
        }
    }
    for (na, nb) in a.normals.iter().zip(&b.normals) {
        if (*na - *nb).abs().max_element() > 1.0e-4 {
            return None;
        }
    }
    Some(Vec3::new((cb[0] - ca[0]) as f32, (cb[1] - ca[1]) as f32, (cb[2] - ca[2]) as f32))
}

fn find_instances(scene: &mut RawScene, watch: &Watch) -> Result<usize> {
    let mut buckets: HashMap<u64, Vec<usize>> = HashMap::new();
    let mut found = 0;
    let n = scene.meshes.len();
    for j in 0..n {
        watch.step(Stage::Instancing, j as f32 / n.max(1) as f32)?;
        if scene.meshes[j].instance_of.is_some() || scene.meshes[j].indices.is_empty() {
            continue;
        }
        let h = mesh_hash(&scene.meshes[j]);
        let list = buckets.entry(h).or_default();
        let mut hit = None;
        for &i in list.iter() {
            if scene.tangents.get(i).map(Vec::len) != scene.tangents.get(j).map(Vec::len) {
                continue;
            }
            if let Some(off) = same_shape(&scene.meshes[i], &scene.meshes[j]) {
                hit = Some((i, off));
                break;
            }
        }
        match hit {
            Some((i, off)) => {
                let m = &mut scene.meshes[j];
                m.instance_of = Some((i, off));
                m.positions = Vec::new();
                m.normals = Vec::new();
                m.uvs = Vec::new();
                m.colours = Vec::new();
                m.indices = Vec::new();
                if let Some(t) = scene.tangents.get_mut(j) {
                    *t = Vec::new();
                }
                found += 1;
            }
            None => list.push(j),
        }
    }
    Ok(found)
}

/// Local bounds of a mesh, following an instance link.
pub(crate) fn mesh_bounds(scene: &RawScene, mi: usize) -> (Aabb, Vec3) {
    match scene.meshes.get(mi).and_then(|m| m.instance_of) {
        Some((src, off)) => (Aabb::from_points(&scene.meshes[src].positions), off),
        None => (scene.meshes.get(mi).map(|m| Aabb::from_points(&m.positions)).unwrap_or(Aabb::EMPTY), Vec3::ZERO),
    }
}

/// World-space bounds of everything the nodes draw.
pub fn world_bounds(scene: &RawScene) -> Aabb {
    let mut out = Aabb::EMPTY;
    for i in 0..scene.nodes.len() {
        if scene.nodes[i].meshes.is_empty() {
            continue;
        }
        let w = scene.world_matrix(i);
        for &mi in &scene.nodes[i].meshes {
            let (b, off) = mesh_bounds(scene, mi);
            if b.is_empty() {
                continue;
            }
            let m = w * Mat4::translation(off);
            for k in 0..8 {
                out = out.union_point(m.transform_point(b.corner(k)));
            }
        }
    }
    out
}
