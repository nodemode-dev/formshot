//! Ellie from the form3d-ellie pack: every surface, texture, morph and clip of her file, posed here because FormShot
//! draws still meshes. Her clothes are the pack's own; nothing of her is locked.

use std::collections::BTreeMap;
use std::path::Path;

use form3d_export::glb::split;
use frg_core::{Mesh, Morph, SkinSet};
use glam::{Mat4, Quat, Vec3, Vec4};
use serde_json::{json, Value};

use crate::{read, Kind, Paint, Piece};

/// The clip a still Ellie shows when none is asked for.
pub const REST_CLIP: &str = "Ellie full relaxed";

struct Channel {
    node: usize,
    path: String,
    times: Vec<f32>,
    values: Vec<Vec<f32>>,
}

struct Clip {
    name: String,
    seconds: f32,
    channels: Vec<Channel>,
}

struct Local {
    parent: Option<usize>,
    translation: Vec3,
    rotation: Quat,
    scale: Vec3,
}

pub struct Ellie {
    nodes: Vec<Local>,
    order: Vec<usize>,
    joints: Vec<usize>,
    inverse_bind: Vec<Mat4>,
    clips: Vec<Clip>,
    /// The mesh node and default morph weights of each piece.
    owners: Vec<(usize, Vec<f32>)>,
    pub pieces: Vec<Piece>,
    materials: Vec<Option<usize>>,
    shared: Value,
    images: Vec<Vec<u8>>,
    pub garments: Value,
    pub clip_rows: Value,
    pub credit: String,
}

fn bad() -> String {
    "the character file does not read; install the Ellie pack again".into()
}

pub(crate) struct File<'a> {
    pub json: Value,
    pub bin: &'a [u8],
}

impl File<'_> {
    fn view(&self, index: &Value) -> Result<(usize, usize, Option<usize>), String> {
        let v = index.as_u64().and_then(|i| self.json["bufferViews"].get(i as usize)).ok_or_else(bad)?;
        Ok((v["byteOffset"].as_u64().unwrap_or(0) as usize, v["byteLength"].as_u64().unwrap_or(0) as usize, v["byteStride"].as_u64().map(|s| s as usize)))
    }

    fn numbers(&self, view: &Value, offset: u64, kind: &Value, count: usize, width: usize) -> Result<Vec<f32>, String> {
        let (start, _, stride) = self.view(view)?;
        let size = match kind.as_u64() {
            Some(5121) => 1,
            Some(5123) => 2,
            Some(5125 | 5126) => 4,
            _ => return Err(bad()),
        };
        let real = kind.as_u64() == Some(5126);
        let (start, stride) = (start + offset as usize, stride.unwrap_or(width * size));
        let mut out = Vec::with_capacity(count * width);
        for i in 0..count {
            let row = self.bin.get(start + i * stride..start + i * stride + width * size).ok_or_else(bad)?;
            for c in row.chunks_exact(size) {
                let n = c.iter().rev().fold(0u32, |n, b| (n << 8) | u32::from(*b));
                out.push(if real { f32::from_bits(n) } else { n as f32 });
            }
        }
        Ok(out)
    }

    pub fn flat(&self, accessor: &Value) -> Result<(Vec<f32>, usize), String> {
        let a = accessor.as_u64().and_then(|i| self.json["accessors"].get(i as usize)).ok_or_else(bad)?;
        let width = match a["type"].as_str() {
            Some("SCALAR") => 1,
            Some("VEC2") => 2,
            Some("VEC3") => 3,
            Some("VEC4") => 4,
            Some("MAT4") => 16,
            _ => return Err(bad()),
        };
        let count = a["count"].as_u64().unwrap_or(0) as usize;
        let mut out = match &a["bufferView"] {
            Value::Null => vec![0.0; count * width],
            view => self.numbers(view, a["byteOffset"].as_u64().unwrap_or(0), &a["componentType"], count, width)?,
        };
        let s = &a["sparse"];
        if s.is_object() {
            let n = s["count"].as_u64().unwrap_or(0) as usize;
            let at = self.numbers(&s["indices"]["bufferView"], s["indices"]["byteOffset"].as_u64().unwrap_or(0), &s["indices"]["componentType"], n, 1)?;
            let to = self.numbers(&s["values"]["bufferView"], s["values"]["byteOffset"].as_u64().unwrap_or(0), &a["componentType"], n, width)?;
            for (i, row) in at.iter().zip(to.chunks_exact(width)) {
                out.get_mut(*i as usize * width..(*i as usize + 1) * width).ok_or_else(bad)?.copy_from_slice(row);
            }
        }
        Ok((out, width))
    }

    pub fn triples(&self, accessor: &Value) -> Result<Vec<[f32; 3]>, String> {
        let (v, w) = self.flat(accessor)?;
        if w != 3 {
            return Err(bad());
        }
        Ok(v.as_chunks::<3>().0.to_vec())
    }
}

fn floats<const N: usize>(v: &Value, or: [f32; N]) -> [f32; N] {
    let mut out = or;
    for (o, x) in out.iter_mut().zip(v.as_array().into_iter().flatten()) {
        *o = x.as_f64().unwrap_or(0.0) as f32;
    }
    out
}

impl Ellie {
    /// Reads one of the pack's characters (`ellie` or `ellie_short_hair`).
    pub fn open(pack: &Path, id: &str) -> Result<Ellie, String> {
        let index: Value = serde_json::from_slice(&read(&pack.join("index.json"))?).map_err(|_| bad())?;
        let row = index["characters"].as_array().and_then(|c| c.iter().find(|c| c["id"] == id)).ok_or_else(|| format!("the Ellie pack has no {id}"))?;
        let bytes = read(&pack.join(row["file"].as_str().ok_or_else(bad)?))?;
        let (json, bin) = split(&bytes)?;
        let f = File { json, bin };
        let list = |k: &str| f.json[k].as_array().cloned().unwrap_or_default();
        let raw = list("nodes");
        let mut nodes: Vec<Local> = raw
            .iter()
            .map(|n| Local {
                parent: None,
                translation: Vec3::from(floats(&n["translation"], [0.0; 3])),
                rotation: Quat::from_array(floats(&n["rotation"], [0.0, 0.0, 0.0, 1.0])),
                scale: Vec3::from(floats(&n["scale"], [1.0; 3])),
            })
            .collect();
        for (i, n) in raw.iter().enumerate() {
            for c in n["children"].as_array().into_iter().flatten().filter_map(Value::as_u64) {
                nodes.get_mut(c as usize).ok_or_else(bad)?.parent = Some(i);
            }
        }
        let depth = |mut i: usize| {
            let mut d = 0;
            while let Some(p) = nodes[i].parent.filter(|_| d <= nodes.len()) {
                i = p;
                d += 1;
            }
            d
        };
        let mut order: Vec<usize> = (0..nodes.len()).collect();
        order.sort_by_key(|i| depth(*i));
        let skin = &f.json["skins"][0];
        let joints: Vec<usize> = skin["joints"].as_array().ok_or_else(bad)?.iter().filter_map(|j| j.as_u64().map(|j| j as usize)).collect();
        let inverse_bind: Vec<Mat4> = f.flat(&skin["inverseBindMatrices"])?.0.chunks_exact(16).map(Mat4::from_cols_slice).collect();
        if joints.is_empty() || joints.len() != inverse_bind.len() || joints.iter().any(|j| *j >= nodes.len()) {
            return Err(bad());
        }
        let (mut pieces, mut owners, mut materials) = (Vec::new(), Vec::new(), Vec::new());
        for (at, n) in raw.iter().enumerate() {
            let Some(m) = n["mesh"].as_u64() else { continue };
            let mesh = &f.json["meshes"][m as usize];
            let name = mesh["name"].as_str().unwrap_or("Ellie");
            let weights: Vec<f32> = mesh["weights"].as_array().into_iter().flatten().map(|w| w.as_f64().unwrap_or(0.0) as f32).collect();
            for (k, prim) in mesh["primitives"].as_array().into_iter().flatten().enumerate() {
                let a = &prim["attributes"];
                let whole = |v: &Value| -> Result<Vec<[f32; 4]>, String> { Ok(f.flat(v)?.0.as_chunks::<4>().0.to_vec()) };
                let positions = f.triples(&a["POSITION"])?;
                let mut morphs = Vec::new();
                for t in prim["targets"].as_array().into_iter().flatten() {
                    let normals = if t["NORMAL"].is_null() { Vec::new() } else { f.triples(&t["NORMAL"])? };
                    morphs.push(Morph { name: String::new(), positions: f.triples(&t["POSITION"])?, normals });
                }
                let set = SkinSet { joints: whole(&a["JOINTS_0"])?.iter().map(|j| j.map(|v| v as u16)).collect(), weights: whole(&a["WEIGHTS_0"])? };
                if set.joints.iter().flatten().any(|j| *j as usize >= joints.len()) || set.joints.len() != positions.len() || set.weights.len() != positions.len() {
                    return Err(bad());
                }
                let made = Mesh {
                    name: format!("{name}.{k}"),
                    normals: f.triples(&a["NORMAL"])?,
                    uvs: f.flat(&a["TEXCOORD_0"])?.0.as_chunks::<2>().0.to_vec(),
                    indices: f.flat(&prim["indices"])?.0.iter().map(|i| *i as u32).collect(),
                    skin: vec![set],
                    morphs,
                    positions,
                    ..Mesh::default()
                };
                materials.push(prim["material"].as_u64().map(|m| m as usize));
                pieces.push(Piece::new(Kind::Model, made, Paint { colour: [0.8; 3], roughness: 0.5 }));
                owners.push((at, weights.clone()));
            }
        }
        let mut clips = Vec::new();
        for a in list("animations") {
            let mut channels = Vec::new();
            for c in a["channels"].as_array().into_iter().flatten() {
                let s = c["sampler"].as_u64().and_then(|i| a["samplers"].get(i as usize)).ok_or_else(bad)?;
                let times = f.flat(&s["input"])?.0;
                let values = f.flat(&s["output"])?.0;
                let node = c["target"]["node"].as_u64().map(|n| n as usize).filter(|n| *n < nodes.len()).ok_or_else(bad)?;
                if times.is_empty() || !values.len().is_multiple_of(times.len()) {
                    return Err(bad());
                }
                let per = values.len() / times.len();
                channels.push(Channel { node, path: c["target"]["path"].as_str().unwrap_or_default().into(), values: values.chunks(per.max(1)).map(<[f32]>::to_vec).collect(), times });
            }
            let seconds = channels.iter().filter_map(|c| c.times.last()).fold(0.0f32, |m, t| m.max(*t));
            clips.push(Clip { name: a["name"].as_str().unwrap_or_default().into(), seconds, channels });
        }
        let images = list("images")
            .iter()
            .map(|i| {
                let (start, length, _) = f.view(&i["bufferView"])?;
                f.bin.get(start..start + length).map(<[u8]>::to_vec).ok_or_else(bad)
            })
            .collect::<Result<_, String>>()?;
        let shared = json!({"materials": f.json["materials"], "textures": f.json["textures"], "samplers": f.json["samplers"], "images": f.json["images"], "asset": f.json["asset"], "extensionsUsed": f.json["extensionsUsed"]});
        Ok(Ellie {
            nodes,
            order,
            joints,
            inverse_bind,
            clips,
            owners,
            pieces,
            materials,
            shared,
            images,
            garments: index["garments"].clone(),
            clip_rows: row["clips"].clone(),
            credit: index["credit"]["line"].as_str().unwrap_or_default().into(),
        })
    }

    /// The skinning matrix of every joint and the morph weights of every piece at `time` of a clip, over the base
    /// clip's first frame so a hand or face pose stands on a whole body.
    pub fn at(&self, clip: &str, time: f32, looped: bool) -> Result<(Vec<Mat4>, Vec<Vec<f32>>), String> {
        let find = |name: &str| self.clips.iter().find(|c| c.name == name).ok_or_else(|| format!("Ellie has no clip called {name}"));
        let mut t: Vec<Vec3> = self.nodes.iter().map(|n| n.translation).collect();
        let mut r: Vec<Quat> = self.nodes.iter().map(|n| n.rotation).collect();
        let mut s: Vec<Vec3> = self.nodes.iter().map(|n| n.scale).collect();
        let mut w: BTreeMap<usize, Vec<f32>> = BTreeMap::new();
        for (clip, time) in [(find(REST_CLIP)?, 0.0), (find(clip)?, time)] {
            let time = if looped && clip.seconds > 0.0 { time.rem_euclid(clip.seconds) } else { time.clamp(0.0, clip.seconds) };
            for c in &clip.channels {
                let k = c.times.partition_point(|x| *x <= time);
                let (a, b) = (k.saturating_sub(1), k.min(c.times.len() - 1));
                let span = c.times[b] - c.times[a];
                let x = if span > 0.0 { ((time - c.times[a]) / span).clamp(0.0, 1.0) } else { 0.0 };
                let mix = |i: usize| c.values[a][i] + (c.values[b][i] - c.values[a][i]) * x;
                match (c.path.as_str(), c.values[a].len()) {
                    ("translation", 3) => t[c.node] = Vec3::new(mix(0), mix(1), mix(2)),
                    ("scale", 3) => s[c.node] = Vec3::new(mix(0), mix(1), mix(2)),
                    ("rotation", 4) => {
                        let q = |v: &[f32]| Quat::from_vec4(Vec4::new(v[0], v[1], v[2], v[3])).normalize();
                        r[c.node] = q(&c.values[a]).slerp(q(&c.values[b]), x);
                    }
                    ("weights", n) => {
                        w.insert(c.node, (0..n).map(mix).collect());
                    }
                    _ => return Err(bad()),
                }
            }
        }
        let mut world = vec![Mat4::IDENTITY; self.nodes.len()];
        for i in &self.order {
            let own = Mat4::from_scale_rotation_translation(s[*i], r[*i], t[*i]);
            world[*i] = self.nodes[*i].parent.map_or(own, |p| world[p] * own);
        }
        let palette = self.joints.iter().zip(&self.inverse_bind).map(|(j, b)| world[*j] * *b).collect();
        let weights = self.owners.iter().map(|(node, rest)| w.get(node).unwrap_or(rest).clone()).collect();
        Ok((palette, weights))
    }

    /// Her file with every surface standing still where `placed` puts it: a node a surface, no skeleton, morphs or
    /// clips, the materials and textures as the pack has them.
    pub fn still(&self, placed: &[(Vec<[f32; 3]>, Vec<[f32; 3]>)]) -> Result<Vec<u8>, String> {
        let mut bin: Vec<u8> = Vec::new();
        let (mut views, mut accessors, mut meshes, mut nodes) = (Vec::new(), Vec::new(), Vec::new(), Vec::new());
        let mut store = |bin: &mut Vec<u8>, bytes: &[u8]| {
            bin.resize(bin.len().next_multiple_of(4), 0);
            views.push(json!({"buffer": 0, "byteOffset": bin.len(), "byteLength": bytes.len()}));
            bin.extend_from_slice(bytes);
            views.len() - 1
        };
        let mut out = self.shared.clone();
        for (k, bytes) in self.images.iter().enumerate() {
            out["images"][k]["bufferView"] = json!(store(&mut bin, bytes));
        }
        let raw = |v: &mut dyn Iterator<Item = f32>| v.flat_map(f32::to_le_bytes).collect::<Vec<u8>>();
        for ((p, (positions, normals)), material) in self.pieces.iter().zip(placed).zip(&self.materials) {
            let n = positions.len();
            let (lo, hi) = positions.iter().fold(([f32::MAX; 3], [f32::MIN; 3]), |(a, b), p| ([0, 1, 2].map(|k| a[k].min(p[k])), [0, 1, 2].map(|k| b[k].max(p[k]))));
            let mut add = |view: usize, kind: &str, component: u32, count: usize| {
                accessors.push(json!({"bufferView": view, "componentType": component, "count": count, "type": kind}));
                accessors.len() - 1
            };
            let at = add(store(&mut bin, &raw(&mut positions.iter().flatten().copied())), "VEC3", 5126, n);
            let normal = add(store(&mut bin, &raw(&mut normals.iter().flatten().copied())), "VEC3", 5126, n);
            let uv = add(store(&mut bin, &raw(&mut p.mesh.uvs.iter().flatten().copied())), "VEC2", 5126, n);
            let faces: Vec<u8> = p.mesh.indices.iter().flat_map(|i| i.to_le_bytes()).collect();
            let indices = add(store(&mut bin, &faces), "SCALAR", 5125, p.mesh.indices.len());
            accessors[at]["min"] = json!(lo);
            accessors[at]["max"] = json!(hi);
            let mut prim = json!({"attributes": {"POSITION": at, "NORMAL": normal, "TEXCOORD_0": uv}, "indices": indices});
            if let Some(m) = material {
                prim["material"] = json!(m);
            }
            nodes.push(json!({"name": p.mesh.name, "mesh": meshes.len()}));
            meshes.push(json!({"name": p.mesh.name, "primitives": [prim]}));
        }
        bin.resize(bin.len().next_multiple_of(4), 0);
        out["scene"] = json!(0);
        out["scenes"] = json!([{"nodes": (0..nodes.len()).collect::<Vec<_>>()}]);
        out["nodes"] = json!(nodes);
        out["meshes"] = json!(meshes);
        out["accessors"] = json!(accessors);
        out["bufferViews"] = json!(views);
        out["buffers"] = json!([{"byteLength": bin.len()}]);
        if let Value::Object(o) = &mut out {
            o.retain(|_, v| !v.is_null());
        }
        let mut text = serde_json::to_vec(&out).map_err(|e| e.to_string())?;
        text.resize(text.len().next_multiple_of(4), b' ');
        let mut glb = Vec::with_capacity(28 + text.len() + bin.len());
        for word in [0x4654_6C67u32, 2, (28 + text.len() + bin.len()) as u32, text.len() as u32, 0x4E4F_534A] {
            glb.extend(word.to_le_bytes());
        }
        glb.extend(text);
        glb.extend((bin.len() as u32).to_le_bytes());
        glb.extend(0x004E_4942u32.to_le_bytes());
        glb.extend(bin);
        Ok(glb)
    }
}
