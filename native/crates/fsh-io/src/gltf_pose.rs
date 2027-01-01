use crate::error::{malformed, IoError, Result};
use crate::gltf::{arr, floats, idx, need, vec3s, Reader};
use fsh_core::{Mat4, Quat, Vec3, Vec4};
use serde_json::Value;
use std::collections::HashMap;

/// The clip and the moment a model is read in; the pose the file's nodes stand in when there is none.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Moment {
    /// A clip's name, in any case, or its number from 0.
    pub clip: String,
    /// Seconds into the clip.
    pub time: f32,
}

#[derive(Clone, Copy)]
struct Trs {
    t: Vec3,
    r: Quat,
    s: Vec3,
}

pub(crate) struct Pose {
    local: Vec<Mat4>,
    world: Vec<Mat4>,
    weights: HashMap<usize, Vec<f32>>,
    skins: Vec<Option<Vec<Mat4>>>,
}

/// How one node shapes the mesh it draws.
#[derive(Default)]
pub(crate) struct Shape {
    pub weights: Vec<f32>,
    pub joints: Option<Vec<Mat4>>,
}

fn quat(r: [f32; 4]) -> Quat {
    Quat::new(r[0], r[1], r[2], r[3]).normalize()
}

fn clip_of<'a>(json: &'a Value, clip: &str) -> Result<&'a Value> {
    let clips = arr(json, "animations");
    let name = |a: &Value| a.get("name").and_then(Value::as_str).unwrap_or("").to_string();
    let found = clips
        .iter()
        .find(|a| name(a) == clip)
        .or_else(|| clips.iter().find(|a| name(a).eq_ignore_ascii_case(clip)))
        .or_else(|| clip.parse::<usize>().ok().and_then(|i| clips.get(i)));
    found.ok_or_else(|| {
        let names: Vec<String> = clips.iter().map(name).collect();
        IoError::Unsupported(if names.is_empty() { format!("the clip {clip:?}: the file has no clips") } else { format!("the clip {clip:?}: the file's clips are {}", names.join(", ")) })
    })
}

struct Track {
    times: Vec<f32>,
    values: Vec<f32>,
    width: usize,
    step: bool,
    cubic: bool,
}

impl Track {
    fn at(&self, time: f32) -> Vec<f32> {
        let last = self.times.len() - 1;
        let t = time.clamp(self.times[0], self.times[last]);
        let b = self.times.partition_point(|x| *x <= t).min(last);
        let a = b.saturating_sub(1);
        let span = self.times[b] - self.times[a];
        let f = if b == a || span <= 0.0 { 0.0 } else { ((t - self.times[a]) / span).clamp(0.0, 1.0) };
        let w = self.width;
        let key = |k: usize, part: usize| -> &[f32] {
            let row = if self.cubic { k * 3 + part } else { k };
            &self.values[row * w..(row + 1) * w]
        };
        let (p, q) = (key(a, 1), key(b, 1));
        if self.step {
            return if f >= 1.0 { q.to_vec() } else { p.to_vec() };
        }
        if self.cubic {
            let (m, n) = (key(a, 2), key(b, 0));
            let (f2, f3) = (f * f, f * f * f);
            return (0..w).map(|i| (2.0 * f3 - 3.0 * f2 + 1.0) * p[i] + (f3 - 2.0 * f2 + f) * span * m[i] + (3.0 * f2 - 2.0 * f3) * q[i] + (f3 - f2) * span * n[i]).collect();
        }
        if w == 4 {
            let turned = quat([p[0], p[1], p[2], p[3]]).slerp(quat([q[0], q[1], q[2], q[3]]), f);
            return vec![turned.x, turned.y, turned.z, turned.w];
        }
        p.iter().zip(q).map(|(x, y)| x + (y - x) * f).collect()
    }

    fn each(&self, time: f32) -> Vec<f32> {
        let one = |k: usize| Track { times: self.times.clone(), values: self.values.chunks_exact(self.width).map(|row| row[k]).collect(), width: 1, step: self.step, cubic: self.cubic };
        (0..self.width).map(|k| one(k).at(time)[0]).collect()
    }
}

impl Pose {
    pub fn read(r: &Reader, moment: Option<&Moment>) -> Result<Pose> {
        let json = r.json;
        let nodes = arr(json, "nodes");
        let mut trs: Vec<Trs> = Vec::with_capacity(nodes.len());
        for n in nodes {
            trs.push(Trs {
                t: Vec3::from(floats::<3>(n, "translation")?.unwrap_or([0.0; 3])),
                r: quat(floats::<4>(n, "rotation")?.unwrap_or([0.0, 0.0, 0.0, 1.0])),
                s: Vec3::from(floats::<3>(n, "scale")?.unwrap_or([1.0; 3])),
            });
        }
        let mut weights = HashMap::new();
        let mut moved = vec![false; nodes.len()];
        if let Some(m) = moment {
            let clip = clip_of(json, &m.clip)?;
            let samplers = arr(clip, "samplers");
            for ch in arr(clip, "channels") {
                let Some(target) = ch.get("target") else { continue };
                let Some(node) = idx(target, "node")?.filter(|n| *n < nodes.len()) else { continue };
                let path = target.get("path").and_then(Value::as_str).unwrap_or("");
                let s = samplers.get(need(ch, "sampler", "a clip's channel")?).ok_or_else(|| IoError::Malformed("a clip's channel names a missing sampler".into()))?;
                let (times, _) = r.floats(need(s, "input", "a clip's sampler")?)?;
                let (values, _) = r.floats(need(s, "output", "a clip's sampler")?)?;
                if times.is_empty() {
                    continue;
                }
                let way = s.get("interpolation").and_then(Value::as_str).unwrap_or("LINEAR");
                let rows = times.len() * if way == "CUBICSPLINE" { 3 } else { 1 };
                let width = values.len() / rows;
                let right = match path {
                    "translation" | "scale" => width == 3,
                    "rotation" => width == 4,
                    "weights" => width > 0,
                    _ => continue,
                };
                if !right || values.len() != rows * width {
                    return malformed(format!("a clip's {path} has the wrong number of values"));
                }
                let track = Track { times, values, width, step: way == "STEP", cubic: way == "CUBICSPLINE" };
                let v = if path == "weights" { track.each(m.time) } else { track.at(m.time) };
                match path {
                    "translation" => trs[node].t = Vec3::new(v[0], v[1], v[2]),
                    "scale" => trs[node].s = Vec3::new(v[0], v[1], v[2]),
                    "rotation" => trs[node].r = quat([v[0], v[1], v[2], v[3]]),
                    _ => {
                        weights.insert(node, v);
                    }
                }
                moved[node] = true;
            }
        }
        let mut local = Vec::with_capacity(nodes.len());
        for (i, n) in nodes.iter().enumerate() {
            local.push(match floats::<16>(n, "matrix")? {
                Some(m) if !moved[i] => Mat4::from_cols_array(&m),
                _ => Mat4::from_trs(trs[i].t, trs[i].r, trs[i].s),
            });
        }
        let mut above = vec![usize::MAX; nodes.len()];
        for (i, n) in nodes.iter().enumerate() {
            for c in arr(n, "children").iter().filter_map(Value::as_u64) {
                if let Some(a) = above.get_mut(c as usize) {
                    *a = i;
                }
            }
        }
        let world = (0..nodes.len())
            .map(|i| {
                let (mut m, mut at, mut steps) = (local[i], above[i], 0);
                while at != usize::MAX && steps < nodes.len() {
                    m = local[at] * m;
                    at = above[at];
                    steps += 1;
                }
                m
            })
            .collect();
        let skins = vec![None; arr(json, "skins").len()];
        Ok(Pose { local, world, weights, skins })
    }

    pub fn local(&self, node: usize) -> Mat4 {
        self.local[node]
    }

    fn skin(&mut self, r: &Reader, skin: usize) -> Result<Vec<Mat4>> {
        if let Some(Some(held)) = self.skins.get(skin) {
            return Ok(held.clone());
        }
        let Some(s) = arr(r.json, "skins").get(skin) else {
            return malformed(format!("a node names missing skin {skin}"));
        };
        let binds: Vec<Mat4> = match idx(s, "inverseBindMatrices")? {
            None => Vec::new(),
            Some(i) => {
                let (f, c) = r.floats(i)?;
                if c != 16 {
                    return malformed("a skin's bind matrices must be MAT4");
                }
                f.as_chunks::<16>().0.iter().map(Mat4::from_cols_array).collect()
            }
        };
        let mut out = Vec::new();
        for (k, j) in arr(s, "joints").iter().enumerate() {
            let j = j.as_u64().map(|j| j as usize).filter(|j| *j < self.world.len()).ok_or_else(|| IoError::Malformed("a skin names a missing joint".into()))?;
            out.push(binds.get(k).map_or(self.world[j], |b| self.world[j] * *b));
        }
        self.skins[skin] = Some(out.clone());
        Ok(out)
    }

    pub fn shape(&mut self, r: &Reader, node: usize, mesh: &Value) -> Result<Shape> {
        let n = &arr(r.json, "nodes")[node];
        let given = |v: &Value| -> Vec<f32> { arr(v, "weights").iter().filter_map(Value::as_f64).map(|w| w as f32).filter(|w| w.is_finite()).collect() };
        let weights = match self.weights.get(&node) {
            Some(w) => w.clone(),
            None if n.get("weights").is_some() => given(n),
            None => given(mesh),
        };
        let joints = idx(n, "skin")?.map(|s| self.skin(r, s)).transpose()?;
        Ok(Shape { weights, joints })
    }
}

impl Shape {
    pub fn is_plain(&self) -> bool {
        self.joints.is_none() && self.weights.iter().all(|w| *w == 0.0)
    }

    #[allow(clippy::too_many_arguments)]
    pub fn apply(&self, r: &Reader, p: &Value, name: &str, triangles: &[u32], positions: &mut [Vec3], normals: &mut [Vec3], tangents: &mut [Vec4]) -> Result<()> {
        let attrs = p.get("attributes").unwrap_or(&Value::Null);
        let n = positions.len();
        if self.weights.iter().any(|w| *w != 0.0) {
            let before = (!normals.is_empty()).then(|| faces(positions, triangles));
            for (t, w) in arr(p, "targets").iter().zip(&self.weights).filter(|(_, w)| **w != 0.0) {
                if let Some(i) = idx(t, "POSITION")? {
                    let (f, c) = r.floats(i)?;
                    let moves = vec3s(&f, c, "a face shape's POSITION")?;
                    if moves.len() != n {
                        return malformed(format!("{name}: a face shape has the wrong number of points"));
                    }
                    for (at, by) in positions.iter_mut().zip(moves) {
                        *at += by * *w;
                    }
                }
            }
            if let Some(before) = before {
                for ((n, b), a) in normals.iter_mut().zip(before).zip(faces(positions, triangles)) {
                    *n = unit(*n + a - b, a);
                }
            }
        }
        let Some(joints) = &self.joints else { return Ok(()) };
        let mut moved = vec![([0.0f32; 12], 0.0f32); n];
        let rows: Vec<[f32; 16]> = joints.iter().map(Mat4::to_rows_array).collect();
        let mut set = 0;
        while let (Some(ji), Some(wi)) = (idx(attrs, &format!("JOINTS_{set}"))?, idx(attrs, &format!("WEIGHTS_{set}"))?) {
            let ((j, jc), (w, wc)) = (r.floats(ji)?, r.floats(wi)?);
            if jc != 4 || wc != 4 || j.len() != n * 4 || w.len() != n * 4 {
                return malformed(format!("{name}: the joints and weights do not match its points"));
            }
            for (k, (j, w)) in j.iter().zip(&w).enumerate().filter(|(_, (_, w))| **w > 0.0) {
                let Some(m) = rows.get(*j as usize) else {
                    return malformed(format!("{name}: a point names a missing joint"));
                };
                let (sum, all) = &mut moved[k / 4];
                for (s, v) in sum.iter_mut().zip(m) {
                    *s += v * w;
                }
                *all += w;
            }
            set += 1;
        }
        for (i, (m, all)) in moved.iter().enumerate().filter(|(_, (_, all))| *all > 1.0e-6) {
            let turn = |v: Vec3| Vec3::new(m[0] * v.x + m[1] * v.y + m[2] * v.z, m[4] * v.x + m[5] * v.y + m[6] * v.z, m[8] * v.x + m[9] * v.y + m[10] * v.z);
            positions[i] = (turn(positions[i]) + Vec3::new(m[3], m[7], m[11])) * (1.0 / all);
            if let Some(v) = normals.get_mut(i) {
                *v = unit(turn(*v), *v);
            }
            if let Some(t) = tangents.get_mut(i) {
                let v = unit(turn(Vec3::new(t.x, t.y, t.z)), Vec3::new(t.x, t.y, t.z));
                *t = Vec4::new(v.x, v.y, v.z, t.w);
            }
        }
        Ok(())
    }
}

fn unit(v: Vec3, other: Vec3) -> Vec3 {
    let l = v.length();
    if l > 1.0e-12 && l.is_finite() { v * (1.0 / l) } else { other }
}

fn faces(positions: &[Vec3], triangles: &[u32]) -> Vec<Vec3> {
    let mut same: HashMap<[u32; 3], usize> = HashMap::new();
    let at: Vec<usize> = positions
        .iter()
        .enumerate()
        .map(|(i, p)| *same.entry([p.x.to_bits(), p.y.to_bits(), p.z.to_bits()]).or_insert(i))
        .collect();
    let mut sums = vec![Vec3::ZERO; positions.len()];
    for t in triangles.as_chunks::<3>().0 {
        let [a, b, c] = t.map(|v| positions.get(v as usize).copied().unwrap_or(Vec3::ZERO));
        let n = (b - a).cross(c - a);
        for v in t {
            if let Some(s) = at.get(*v as usize).and_then(|k| sums.get_mut(*k)) {
                *s += n;
            }
        }
    }
    at.iter().map(|k| unit(sums[*k], Vec3::ZERO)).collect()
}
