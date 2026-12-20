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
    /// Meshes whose vertex colours were all white and were dropped.
    pub white_colours_dropped: usize,
    /// Meshes that keep vertex colours (their parts are flagged with [`crate::VERTEX_COLOURS_KEY`]).
    pub meshes_with_vertex_colours: usize,
    /// Meshes replaced by an instance of an equal mesh.
    pub instances_found: usize,
    /// Of those, instances that are rotated or mirrored copies rather than moved ones.
    pub instances_turned: usize,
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
    for m in &mut scene.meshes {
        if m.colours.is_empty() {
            continue;
        }
        if m.colours.iter().all(|c| c.x >= 0.999 && c.y >= 0.999 && c.z >= 0.999 && c.w >= 0.999) {
            m.colours = Vec::new();
            rep.white_colours_dropped += 1;
        } else {
            rep.meshes_with_vertex_colours += 1;
        }
    }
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
        for (i, (m, t)) in scene.meshes.iter_mut().zip(tans.iter_mut()).enumerate() {
            watch.step(Stage::Welding, i as f32 / n as f32)?;
            let (welded, unused) = weld(m, t, watch)?;
            rep.vertices_welded += welded;
            rep.unused_vertices_removed += unused;
        }
    }
    if opts.generate_normals {
        let cos = opts.smoothing_angle_deg.clamp(0.0, 180.0).to_radians().cos();
        for (i, (m, t)) in scene.meshes.iter_mut().zip(tans.iter_mut()).enumerate() {
            watch.step(Stage::Normals, i as f32 / n as f32)?;
            if m.normals.is_empty() && !m.indices.is_empty() {
                smooth_normals(m, cos, watch)?;
                t.clear();
                rep.meshes_given_normals += 1;
            }
        }
    }
    if opts.generate_tangents {
        for (i, (m, t)) in scene.meshes.iter_mut().zip(tans.iter_mut()).enumerate() {
            watch.step(Stage::Tangents, i as f32 / n as f32)?;
            if t.is_empty() && !m.uvs.is_empty() && !m.normals.is_empty() && !m.indices.is_empty() {
                *t = mikktspace(m);
                rep.meshes_given_tangents += 1;
            }
        }
    }
    scene.tangents = tans;
    if opts.detect_instances {
        rep.instances_found = find_instances(scene, watch, &mut rep.instances_turned)?;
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
                *off = c * *off * c_inv;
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
    scene.extras.truncate(nmat);
    for x in &mut scene.extras {
        x.slots.retain(|s| s.texture < ntex && s.input.slottable());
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
        if !m.strands.is_empty() {
            let total: u64 = m.strands.iter().map(|c| u64::from(*c)).sum();
            let fits = total == n as u64
                && m.radii.len() == n
                && m.indices.is_empty()
                && m.strands.iter().all(|c| (2..=fsh_scene::MAX_STRAND_POINTS).contains(c))
                && m.radii.iter().all(|r| r.is_finite() && *r >= 0.0);
            if !fits {
                rep.warnings.push(format!("{:?}: its strands do not match their points and were left out", m.name));
                m.strands.clear();
                m.radii.clear();
                m.positions.clear();
                m.colours.clear();
                m.uvs.clear();
                m.normals.clear();
            }
            continue;
        }
        let before = m.indices.len() / 3;
        let pos = &m.positions;
        let mut kept = Vec::with_capacity(m.indices.len());
        for (k, t) in m.indices.as_chunks::<3>().0.iter().enumerate() {
            watch.poll(k)?;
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

fn weld(m: &mut RawMesh, t: &mut Vec<Vec4>, watch: &Watch) -> Result<(usize, usize)> {
    let n = m.positions.len();
    if n == 0 || !m.strands.is_empty() {
        return Ok((0, 0));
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
        watch.poll(v)?;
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
    Ok((welded, unused))
}

const BUSY_VERTEX: usize = 256;
const MAX_CLUSTERS: usize = 64;

fn smooth_normals(m: &mut RawMesh, cos_limit: f32, watch: &Watch) -> Result<()> {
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
    let mut busy: HashMap<usize, Vec<(Vec3, Vec3)>> = HashMap::new();
    for p in 0..np {
        let list = &inc[start[p] as usize..start[p + 1] as usize];
        if list.len() <= BUSY_VERTEX {
            continue;
        }
        watch.poll(0)?;
        let mut clusters: Vec<(Vec3, Vec3)> = Vec::new();
        let mut last = u32::MAX;
        for &g in list {
            if g == last {
                continue;
            }
            last = g;
            let (u, f) = (unit[g as usize], face[g as usize]);
            let near = clusters.iter().position(|c| c.0.dot(u) >= 0.9999);
            match near {
                Some(i) => clusters[i].1 += f,
                None if clusters.len() < MAX_CLUSTERS => clusters.push((u, f)),
                None => {
                    let best = (0..clusters.len()).max_by(|&a, &b| clusters[a].0.dot(u).total_cmp(&clusters[b].0.dot(u))).unwrap_or(0);
                    clusters[best].1 += f;
                }
            }
        }
        busy.insert(p, clusters);
    }
    let mut map: HashMap<(u32, [u32; 3]), u32> = HashMap::new();
    let mut order: Vec<u32> = Vec::new();
    let mut normals: Vec<Vec3> = Vec::new();
    let mut new_idx = Vec::with_capacity(m.indices.len());
    for (k, &v) in m.indices.iter().enumerate() {
        watch.poll(k)?;
        let t = k / 3;
        let p = pid[v as usize] as usize;
        let mut sum = Vec3::ZERO;
        if let Some(clusters) = busy.get(&p) {
            for c in clusters {
                if unit[t].dot(c.0) >= cos_limit {
                    sum += c.1;
                }
            }
        } else {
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
    Ok(())
}

fn mesh_hash(m: &RawMesh, indices: &[u32]) -> u64 {
    let mut h = 0xcbf2_9ce4_8422_2325u64;
    h = fnv(h, m.positions.len() as u32);
    h = fnv(h, m.normals.len() as u32);
    h = fnv(h, m.uvs.len() as u32);
    h = fnv(h, m.colours.len() as u32);
    for &i in indices {
        h = fnv(h, i);
    }
    h
}

/// Vertices relabelled by first appearance, reading each triangle as written or with its winding reversed;
/// returns the relabelled index list and, for each new label, the old vertex.
fn canonical(indices: &[u32], vertices: usize, flip: bool) -> (Vec<u32>, Vec<u32>) {
    let mut label = vec![u32::MAX; vertices];
    let mut order = Vec::with_capacity(vertices);
    let mut out = Vec::with_capacity(indices.len());
    for t in indices.as_chunks::<3>().0 {
        let t = if flip { [t[0], t[2], t[1]] } else { *t };
        for v in t {
            let l = &mut label[v as usize];
            if *l == u32::MAX {
                *l = order.len() as u32;
                order.push(v);
            }
            out.push(*l);
        }
    }
    (out, order)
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

type D3 = [f64; 3];

fn sub(a: D3, b: D3) -> D3 {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

fn dot(a: D3, b: D3) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

fn cross(a: D3, b: D3) -> D3 {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

fn unit(a: D3) -> Option<D3> {
    let l = dot(a, a).sqrt();
    (l > 0.0 && l.is_finite()).then(|| [a[0] / l, a[1] / l, a[2] / l])
}

fn d3(p: Vec3) -> D3 {
    [p.x as f64, p.y as f64, p.z as f64]
}

fn frame_vertices(a: &[Vec3], c: D3) -> Option<[usize; 3]> {
    let far = |from: D3| {
        a.iter().enumerate().map(|(i, p)| (dot(sub(d3(*p), from), sub(d3(*p), from)), i)).max_by(|x, y| x.0.total_cmp(&y.0)).map(|x| x.1)
    };
    let i0 = far(c)?;
    let i1 = far(d3(a[i0]))?;
    let e = sub(d3(a[i1]), d3(a[i0]));
    let i2 = a
        .iter()
        .enumerate()
        .map(|(i, p)| {
            let x = cross(e, sub(d3(*p), d3(a[i0])));
            (dot(x, x), i)
        })
        .max_by(|x, y| x.0.total_cmp(&y.0))?
        .1;
    let span = dot(e, e);
    let x = cross(e, sub(d3(a[i2]), d3(a[i0])));
    (span > 0.0 && dot(x, x) > 1.0e-12 * span * span).then_some([i0, i1, i2])
}

fn basis(p: &[Vec3], f: [usize; 3]) -> Option<[D3; 3]> {
    let u = unit(sub(d3(p[f[1]]), d3(p[f[0]])))?;
    let w = unit(cross(u, sub(d3(p[f[2]]), d3(p[f[0]]))))?;
    Some([u, cross(w, u), w])
}

fn rigid_candidates(a: &RawMesh, b: &RawMesh, ca: D3) -> Vec<[D3; 3]> {
    let Some(f) = frame_vertices(&a.positions, ca) else { return Vec::new() };
    let (Some(fa), Some(fb)) = (basis(&a.positions, f), basis(&b.positions, f)) else { return Vec::new() };
    let rot = |fb: [D3; 3]| -> [D3; 3] {
        let mut r = [[0.0; 3]; 3];
        for (i, row) in r.iter_mut().enumerate() {
            for (j, v) in row.iter_mut().enumerate() {
                *v = (0..3).map(|k| fb[k][i] * fa[k][j]).sum();
            }
        }
        r
    };
    let mirrored = [fb[0], fb[1], [-fb[2][0], -fb[2][1], -fb[2][2]]];
    vec![rot(fb), rot(mirrored)]
}

fn apply(r: &[D3; 3], v: D3) -> D3 {
    [dot(r[0], v), dot(r[1], v), dot(r[2], v)]
}

fn same_shape(a: &RawMesh, b: &RawMesh, flipped: bool) -> Option<(Mat4, bool)> {
    if a.indices != b.indices
        || a.positions.len() != b.positions.len()
        || a.normals.len() != b.normals.len()
        || a.uvs != b.uvs
        || a.colours != b.colours
    {
        return None;
    }
    let (ca, cb) = (centroid64(a), centroid64(b));
    let size = Aabb::from_points(&a.positions).diagonal().length() as f64;
    let far = ca.iter().chain(cb.iter()).fold(0.0f64, |m, v| m.max(v.abs()));
    if !flipped {
        if let Some(off) = translated_copy(a, b, ca, cb, size, far) {
            return Some((Mat4::translation(off), false));
        }
    }
    let tol = 1.0e-5 * size + 2.0e-6 * far + 1.0e-9;
    'cand: for (k, r) in rigid_candidates(a, b, ca).into_iter().enumerate() {
        if flipped != (k == 1) {
            continue;
        }
        for (pa, pb) in a.positions.iter().zip(&b.positions) {
            let d = sub(apply(&r, sub(d3(*pa), ca)), sub(d3(*pb), cb));
            if d.iter().any(|x| x.abs() > tol) {
                continue 'cand;
            }
        }
        for (na, nb) in a.normals.iter().zip(&b.normals) {
            let d = sub(apply(&r, d3(*na)), d3(*nb));
            if d.iter().any(|x| x.abs() > 1.0e-3) {
                continue 'cand;
            }
        }
        let t = sub(cb, apply(&r, ca));
        let f = |v: f64| v as f32;
        let m = Mat4::from_rows([
            [f(r[0][0]), f(r[0][1]), f(r[0][2]), f(t[0])],
            [f(r[1][0]), f(r[1][1]), f(r[1][2]), f(t[1])],
            [f(r[2][0]), f(r[2][1]), f(r[2][2]), f(t[2])],
            [0.0, 0.0, 0.0, 1.0],
        ]);
        return Some((m, true));
    }
    None
}

fn translated_copy(a: &RawMesh, b: &RawMesh, ca: D3, cb: D3, size: f64, far: f64) -> Option<Vec3> {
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

fn find_instances(scene: &mut RawScene, watch: &Watch, rotated: &mut usize) -> Result<usize> {
    let mut buckets: HashMap<u64, Vec<usize>> = HashMap::new();
    let mut found = 0;
    let n = scene.meshes.len();
    for j in 0..n {
        watch.step(Stage::Instancing, j as f32 / n.max(1) as f32 * 0.3)?;
        let m = &mut scene.meshes[j];
        if m.instance_of.is_some() || m.indices.is_empty() {
            continue;
        }
        let (idx, order) = canonical(&m.indices, m.positions.len(), false);
        m.indices = idx;
        remap(m, &order);
        if let Some(t) = scene.tangents.get_mut(j).filter(|t| !t.is_empty()) {
            *t = order.iter().map(|&o| t[o as usize]).collect();
        }
    }
    for j in 0..n {
        watch.step(Stage::Instancing, 0.3 + j as f32 / n.max(1) as f32 * 0.7)?;
        if scene.meshes[j].instance_of.is_some() || scene.meshes[j].indices.is_empty() {
            continue;
        }
        let h = mesh_hash(&scene.meshes[j], &scene.meshes[j].indices);
        let same_tangents = |i: usize| scene.tangents.get(i).map(Vec::len) == scene.tangents.get(j).map(Vec::len);
        let mut hit = None;
        for &i in buckets.get(&h).map(Vec::as_slice).unwrap_or(&[]) {
            if same_tangents(i) {
                if let Some(found) = same_shape(&scene.meshes[i], &scene.meshes[j], false) {
                    hit = Some((i, found));
                    break;
                }
            }
        }
        if hit.is_none() {
            let mj = &scene.meshes[j];
            let (idx, order) = canonical(&mj.indices, mj.positions.len(), true);
            let hf = mesh_hash(mj, &idx);
            if let Some(list) = buckets.get(&hf) {
                let mut flipped = mj.clone();
                flipped.indices = idx;
                remap(&mut flipped, &order);
                for &i in list {
                    if same_tangents(i) {
                        if let Some(found) = same_shape(&scene.meshes[i], &flipped, true) {
                            hit = Some((i, found));
                            break;
                        }
                    }
                }
            }
        }
        if let Some((_, (_, true))) = hit {
            *rotated += 1;
        }
        let hit = hit.map(|(i, (off, _))| (i, off));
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
            None => buckets.entry(h).or_default().push(j),
        }
    }
    Ok(found)
}

/// Local bounds of a mesh, following an instance link.
pub(crate) fn mesh_bounds(scene: &RawScene, mi: usize) -> (Aabb, Mat4) {
    match scene.meshes.get(mi).and_then(|m| m.instance_of) {
        Some((src, off)) => (scene.meshes.get(src).map(|m| Aabb::from_points(&m.positions)).unwrap_or(Aabb::EMPTY), off),
        None => (scene.meshes.get(mi).map(|m| Aabb::from_points(&m.positions)).unwrap_or(Aabb::EMPTY), Mat4::IDENTITY),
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
            let m = w * off;
            let axis_aligned = (0..3).all(|c| (0..3).filter(|&r| m.m[r][c].abs() > 1.0e-7).count() <= 1);
            let src = scene.meshes[mi].instance_of.map(|(s, _)| s).unwrap_or(mi);
            match scene.meshes.get(src).filter(|_| !axis_aligned) {
                Some(sm) => {
                    for p in &sm.positions {
                        out = out.union_point(m.transform_point(*p));
                    }
                }
                None => {
                    for k in 0..8 {
                        out = out.union_point(m.transform_point(b.corner(k)));
                    }
                }
            }
        }
    }
    out
}
