//! A head ready for frg-groom on any skinned body: welding, face marks read off the profile, the scalp and the
//! distance fields hair rests on. From FormCraft 0.19.0 (`fcb-core`), the same method.

use std::collections::{BTreeMap, HashMap};

use frg_core::Mesh;
use frg_groom::{chart_centre, hairline_density, vertex_normals, Anchors, Field, Head, Scalp};
use glam::Vec3;

const FIELD_CELL: f32 = 0.004;
const BODY_CELL: f32 = 0.008;
const MARGIN: f32 = 0.05;
const REACH: f32 = 0.06;
const REAL_HEAD_M: f32 = 0.225;
const BODY_LOW: Vec3 = Vec3::new(-0.42, -0.96, -0.36);
const BODY_HIGH: Vec3 = Vec3::new(0.42, 0.08, 0.32);

pub type Marks = BTreeMap<String, Vec3>;

pub struct Welded {
    pub points: Vec<Vec3>,
    pub triangles: Vec<[u32; 3]>,
    pub of: Vec<u32>,
}

pub fn weld(mesh: &Mesh) -> Welded {
    let mut seen: HashMap<[i32; 3], u32> = HashMap::new();
    let mut points = Vec::new();
    let of: Vec<u32> = mesh
        .positions
        .iter()
        .map(|p| {
            *seen.entry(p.map(|v| (v * 100_000.0).round() as i32)).or_insert_with(|| {
                points.push(Vec3::from(*p));
                points.len() as u32 - 1
            })
        })
        .collect();
    let triangles = mesh.indices.as_chunks::<3>().0.iter().map(|t| t.map(|v| of[v as usize])).filter(|t| t[0] != t[1] && t[1] != t[2] && t[2] != t[0]).collect();
    Welded { points, triangles, of }
}

fn front(points: &[Vec3], near: &[[u32; 3]], x: f32, y: f32) -> Option<f32> {
    let mut best: Option<f32> = None;
    for t in near {
        let [a, b, c] = t.map(|v| points[v as usize]);
        let d = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y);
        if d.abs() < 1e-12 {
            continue;
        }
        let u = ((x - a.x) * (c.y - a.y) - (c.x - a.x) * (y - a.y)) / d;
        let v = ((b.x - a.x) * (y - a.y) - (x - a.x) * (b.y - a.y)) / d;
        if u >= -1e-6 && v >= -1e-6 && u + v <= 1.0 + 1e-6 {
            let z = a.z + (b.z - a.z) * u + (c.z - a.z) * v;
            best = Some(best.map_or(z, |m| m.max(z)));
        }
    }
    best
}

/// Face marks of a head that comes with only a few of its own (nose, chin, eyes, brows, mouth corners), found on its
/// midline profile and its outline. `lips` is how far out the lips end, in the given mouth marks.
pub fn face_marks(body: &Welded, head_joint: Vec3, given: &Marks, lips: f32) -> Result<Marks, String> {
    let need = |name: &str| given.get(name).copied().ok_or_else(|| format!("this head has no {name} mark"));
    let (nose, chin, top, eye, brow, corner) = (need("nose")?, need("chin")?, need("head_top")?, need("eye_l")?, need("brow_l")?, need("mouth_l")?);
    let tall = top.y - chin.y;
    let near: Vec<[u32; 3]> = body
        .triangles
        .iter()
        .filter(|t| {
            let p = t.map(|v| body.points[v as usize]);
            p.iter().all(|q| q.z > head_joint.z) && p.iter().any(|q| q.y > chin.y - 0.05) && p.iter().any(|q| q.x <= 0.004) && p.iter().any(|q| q.x >= -0.004)
        })
        .copied()
        .collect();
    let extreme = |lo: f32, hi: f32, out: bool| -> Option<Vec3> {
        let rows = (0..=60).filter_map(|k| {
            let y = lo + (hi - lo) * k as f32 / 60.0;
            front(&body.points, &near, 0.0, y).map(|z| Vec3::new(0.0, y, z))
        });
        if out {
            rows.max_by(|a, b| a.z.total_cmp(&b.z))
        } else {
            rows.min_by(|a, b| a.z.total_cmp(&b.z))
        }
    };
    let found = |v: Option<Vec3>, what: &str| v.ok_or_else(|| format!("this head has no {what} on its profile"));
    let bridge = found(extreme(nose.y + 0.35 * (eye.y - nose.y), 0.5 * (eye.y + brow.y), false), "nose bridge")?;
    let forehead = found(extreme(brow.y + 0.02 * tall, brow.y + 0.24 * tall, true), "forehead")?;
    let gap = nose.y - corner.y;
    let base = found(extreme(corner.y + 0.42 * gap, nose.y - 0.12 * gap, false), "nose base")?;
    let upper = found(extreme(corner.y + 0.02 * gap, corner.y + 0.4 * gap, true), "upper lip")?;
    let lower = found(extreme(corner.y - 0.5 * gap, corner.y - 0.06 * gap, true), "lower lip")?;
    let mouth = found(extreme(lower.y, upper.y, false), "mouth line")?;
    let side = |y: f32, half: f32, back: f32| {
        body.points.iter().filter(|p| p.y > chin.y - 0.02 && (p.y - y).abs() < half && p.z > back && p.x > 0.0 && p.x < 0.6 * tall).max_by(|a, b| a.x.total_cmp(&b.x)).copied()
    };
    let ear = found(side(0.5 * (eye.y + nose.y), 0.06 * tall, f32::MIN), "ear")?;
    let jaw = found(side(0.5 * (mouth.y + chin.y), 0.04 * tall, head_joint.z - 0.1 * tall), "jaw")?;
    let around = |centre: Vec3, reach: f32| -> Vec<[u32; 3]> { body.triangles.iter().filter(|t| t.iter().any(|v| body.points[*v as usize].distance(centre) < reach)).copied().collect() };
    let near_eye = around(brow, 0.06);
    let cheek = Vec3::new(1.45 * eye.x, 0.5 * (eye.y + nose.y), front(&body.points, &near_eye, 1.45 * eye.x, 0.5 * (eye.y + nose.y)).unwrap_or(eye.z));
    let lid = front(&body.points, &near_eye, eye.x, eye.y + 0.012).unwrap_or(eye.z + 0.012);
    let mut out: Marks = [("head_top", top), ("forehead", forehead), ("nose_bridge", bridge), ("nose_tip", nose), ("nose_base", base), ("lip_upper", upper), ("mouth", mouth), ("lip_lower", lower), ("chin", chin)]
        .into_iter()
        .map(|(n, p)| (n.to_string(), p))
        .collect();
    let wide = lips * corner.x;
    let edge = Vec3::new(wide, mouth.y, front(&body.points, &around(corner, 0.04), wide, mouth.y).unwrap_or(corner.z - 0.006));
    for (name, p) in [("eye", Vec3::new(eye.x, eye.y, lid)), ("brow", brow), ("mouth", edge), ("ear", ear), ("jaw", jaw), ("cheek", cheek)] {
        out.insert(format!("{name}_l"), p);
        out.insert(format!("{name}_r"), given.get(&format!("{name}_r")).copied().filter(|_| name == "brow").unwrap_or(Vec3::new(-p.x, p.y, p.z)));
    }
    Ok(out)
}

fn anchors(marks: &Marks, origin: Vec3) -> Result<Anchors, String> {
    let at = |name: &str| marks.get(name).map(|p| (*p - origin).to_array()).ok_or_else(|| format!("this head has no {name} mark"));
    let pair = |name: &str| -> Result<[[f32; 3]; 2], String> { Ok([at(&format!("{name}_l"))?, at(&format!("{name}_r"))?]) };
    Ok(Anchors {
        top: at("head_top")?,
        forehead: at("forehead")?,
        bridge: at("nose_bridge")?,
        nose_base: at("nose_base")?,
        mouth: at("mouth")?,
        chin: at("chin")?,
        eye: pair("eye")?,
        brow: pair("brow")?,
        ear: pair("ear")?,
        jaw: pair("jaw")?,
    })
}

fn reach_top(points: &[Vec3], triangles: &[[u32; 3]], density: &mut [f32]) {
    let Some(top) = (0..points.len()).filter(|v| density[*v] > 0.0).max_by(|a, b| points[*a].y.total_cmp(&points[*b].y)) else { return };
    let mut joined: Vec<Vec<u32>> = vec![Vec::new(); points.len()];
    for t in triangles {
        for k in 0..3 {
            let (a, b) = (t[k], t[(k + 1) % 3]);
            if density[a as usize] > 0.0 && density[b as usize] > 0.0 {
                joined[a as usize].push(b);
                joined[b as usize].push(a);
            }
        }
    }
    let mut held = vec![false; points.len()];
    held[top] = true;
    let mut todo = vec![top];
    while let Some(v) = todo.pop() {
        for u in &joined[v] {
            if !std::mem::replace(&mut held[*u as usize], true) {
                todo.push(*u as usize);
            }
        }
    }
    for (d, h) in density.iter_mut().zip(held) {
        if !h {
            *d = 0.0;
        }
    }
}

fn beside_large_ears(a: &Anchors, p: Vec3) -> f32 {
    let size = (a.top[1] - a.chin[1]) / REAL_HEAD_M;
    if size < 1.15 {
        return 1.0;
    }
    let bare = a.ear.iter().any(|e| {
        let (y, z) = ((p.y - e[1] + 0.008 * size) / (0.036 * size), (p.z - e[2] - 0.004 * size) / (0.023 * size));
        p.x * e[0] > 0.0 && y.hypot(z) < 1.0
    });
    if bare {
        0.0
    } else {
        1.0
    }
}

/// `share` is each welded point's weight on the neck joint and what hangs from it, `seen` the triangles left once
/// the eyes and lips part.
pub fn groom_head(body: &Welded, seen: &[[u32; 3]], share: &[f32], origin: Vec3, marks: &Marks) -> Result<Head, String> {
    let anchors = anchors(marks, origin)?;
    let all: Vec<Vec3> = body.points.iter().map(|p| *p - origin).collect();
    let mut index = vec![u32::MAX; all.len()];
    let vertices: Vec<u32> = (0..all.len() as u32).filter(|v| share[*v as usize] >= 0.5).collect();
    for (k, v) in vertices.iter().enumerate() {
        index[*v as usize] = k as u32;
    }
    let skin: Vec<Vec3> = vertices.iter().map(|v| all[*v as usize]).collect();
    let on_skin = |of: &[[u32; 3]]| -> Vec<[u32; 3]> { of.iter().map(|t| t.map(|v| index[v as usize])).filter(|t| t.iter().all(|v| *v != u32::MAX)).collect() };
    let skin_triangles = on_skin(&body.triangles);
    if skin_triangles.is_empty() {
        return Err("this body has no head to grow hair on".into());
    }
    let centre = chart_centre(&anchors);
    let normals = vertex_normals(&skin, &skin_triangles);
    let mut density: Vec<f32> = skin
        .iter()
        .zip(&normals)
        .map(|(p, n)| {
            let t = ((n.dot((*p - centre).normalize_or_zero()) - 0.1) / 0.3).clamp(0.0, 1.0);
            hairline_density(&anchors, centre, *p) * t * t * (3.0 - 2.0 * t) * beside_large_ears(&anchors, *p)
        })
        .collect();
    reach_top(&skin, &skin_triangles, &mut density);
    let scalp = Scalp::new(skin.clone(), skin_triangles.clone(), density, centre)?;
    let near = |lo: Vec3, hi: Vec3| -> Vec<[u32; 3]> {
        let (lo, hi) = (lo - Vec3::splat(REACH), hi + Vec3::splat(REACH));
        body.triangles.iter().filter(|t| t.iter().any(|v| all[*v as usize].cmpge(lo).all() && all[*v as usize].cmple(hi).all())).copied().collect()
    };
    let lo = skin.iter().fold(Vec3::splat(f32::MAX), |m, p| m.min(*p)) - Vec3::splat(MARGIN);
    let hi = skin.iter().fold(Vec3::splat(f32::MIN), |m, p| m.max(*p)) + Vec3::splat(MARGIN);
    let whole = Field::in_box_closed(&all, &near(lo, hi), &body.triangles, FIELD_CELL, lo, hi)?;
    let under: Vec<[u32; 3]> = near(BODY_LOW, BODY_HIGH).into_iter().filter(|t| !t.iter().all(|v| share[*v as usize] >= 0.5)).collect();
    let around = Field::in_box_closed(&all, &near(BODY_LOW, BODY_HIGH), &body.triangles, BODY_CELL, BODY_LOW, BODY_HIGH)?;
    let below = if under.is_empty() {
        around
    } else {
        let mut own = Field::in_box_closed(&all, &under, &body.triangles, BODY_CELL, BODY_LOW, BODY_HIGH)?;
        for (v, w) in own.values.iter_mut().zip(&around.values) {
            if w.abs() + 1e-6 < v.abs() {
                *v = v.abs();
            }
        }
        own
    };
    Ok(Head { origin, skin, skin_triangles: on_skin(seen), vertices, scalp, field: whole.clone(), body: below, capsules: Vec::new(), anchors, whole })
}
