//! The bodies: Blender Studio's posable base meshes, MHR and MPFB2, at rest with eyes, mouth, brows, lashes, hair and
//! skin colours, and the skeleton a pose or an idle moves them with. The method follows FormCraft 0.19.0 (`fcb-core`).

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;
use std::sync::Arc;

use form3d_export::mouth::{add_mouth, add_mouth_morphs, mouth_surfaces};
use form3d_export::rigged::influences;
use form3d_export::Character;
use frg_basemesh::{BaseMesh, Rigged, Role, Style};
use frg_body::{BodyModel, Evaluated, Options, Pose, Shape, SliderTable, SliderValues};
use frg_core::{Mesh, Morph, SkinSet};
use frg_facesolve::{EyeOpening, FaceInput, FaceRig};
use frg_groom::{lids, Head};
use frg_motion::{idle, solved, Clip, IdleOptions, NameMap, Playback};
use frg_mouth::{Dentition, GumLook, Jaw, MouthOpening, Placement, PlacementParams, ShadowParams, TeethLook, TeethParams, Tongue, TongueLook, TongueParams};
use frg_pose::{Category, FacePose, Hands, Limits, PoseLibrary, PoseState, Skeleton, Solved};
use glam::{Mat3, Mat4, Vec3};

use crate::hair::{hair, tone, Wanted};
use crate::marks::{face_marks, groom_head, weld, Marks};
use crate::garment::{wear, Dressed};
use crate::layer::{layer, only, Layer};
use crate::{look, read, Base, Kind, Packs, Paint, Piece, Placed, Recipe, Source};

const RINGS: usize = 24;
const TURNS: usize = 32;
const RADIUS_M: f32 = 0.0118;
const COVER_M: f32 = 0.0004;
const SET: f32 = 1.05;
const BEHIND_M: f32 = 0.0008;
const STILL_M: f32 = 1e-5;

/// Idles made on the body's own skeleton: id, name, stance, amount.
pub const IDLES: &[(&str, &str, &str, f32)] = &[("idle:relaxed", "Idle, relaxed", "relaxed", 1.0), ("idle:lively", "Idle, lively", "relaxed", 1.8)];

enum Rig {
    Mesh(Box<Rigged>),
    Body { model: Box<BodyModel>, shape: Shape, options: Options },
}

pub struct Body {
    character: Character,
    inverse_bind: Vec<Mat4>,
    skel: Skeleton,
    rig: Rig,
    dressed: Option<Dressed>,
    pub pieces: Vec<Piece>,
    pub height_m: f32,
    pub age_years: Option<f32>,
    pub limited: BTreeMap<String, f32>,
}

pub fn table(packs: &Packs) -> Result<SliderTable, String> {
    SliderTable::from_bytes(&read(&packs.need("bodies")?.join("sliders.json"))?)
}

pub fn poses(packs: &Packs) -> Result<PoseLibrary, String> {
    PoseLibrary::from_bytes(&read(&packs.need("poses")?.join("poses.json"))?)
}

fn rigid(count: usize, joint: usize) -> Vec<SkinSet> {
    vec![SkinSet { joints: vec![[joint as u16, 0, 0, 0]; count], weights: vec![[1.0, 0.0, 0.0, 0.0]; count] }]
}

fn ball(place: Mat4, radius: f32) -> Mesh {
    let mut out = Mesh::default();
    for i in 0..=RINGS {
        let a = std::f32::consts::PI * i as f32 / RINGS as f32;
        for k in 0..=TURNS {
            let b = std::f32::consts::TAU * k as f32 / TURNS as f32;
            let d = Vec3::new(a.sin() * b.cos(), a.sin() * b.sin(), a.cos());
            out.positions.push(place.transform_point3(d * radius).to_array());
            out.normals.push(place.transform_vector3(d).normalize_or(Vec3::Z).to_array());
            let r = a / std::f32::consts::PI;
            out.uvs.push([0.5 + b.cos() * r, 0.5 - b.sin() * r]);
        }
    }
    let row = TURNS as u32 + 1;
    for i in 0..RINGS as u32 {
        for k in 0..TURNS as u32 {
            let (a, b) = (i * row + k, (i + 1) * row + k);
            out.indices.extend([a, b, a + 1, a + 1, b, b + 1]);
        }
    }
    out
}

/// The eye map's front-hemisphere projection on an authored eyeball looking along +z.
fn project(mesh: &mut Mesh) {
    let (lo, hi) = mesh.positions.iter().fold((Vec3::MAX, Vec3::MIN), |(a, b), p| (a.min(Vec3::from(*p)), b.max(Vec3::from(*p))));
    let centre = 0.5 * (lo + hi);
    mesh.uvs = mesh
        .positions
        .iter()
        .map(|p| {
            let d = (Vec3::from(*p) - centre).normalize_or(Vec3::Z);
            let flat = d.truncate().normalize_or_zero();
            let r = d.z.clamp(-1.0, 1.0).acos() / std::f32::consts::PI;
            [(0.5 + flat.x * r).clamp(0.0, 1.0), (0.5 - flat.y * r).clamp(0.0, 1.0)]
        })
        .collect();
}

fn behind_lids(head: &Head, height_m: f32) -> Vec<Mesh> {
    let radius = RADIUS_M * height_m.clamp(1.4, 2.2) / 1.7 + COVER_M;
    (0..2)
        .map(|side| {
            let lids = lids(head, side);
            let mean = |of: &[[f32; 3]]| of.iter().map(|p| Vec3::from(*p)).sum::<Vec3>() / of.len().max(1) as f32;
            let at = if lids.upper.is_empty() || lids.lower.is_empty() {
                Vec3::from(head.anchors.eye[side]) - Vec3::Z * (radius * SET)
            } else {
                let (up, low) = (mean(&lids.upper), mean(&lids.lower));
                let half = 0.5 * (up.y - low.y);
                0.5 * (up + low) - Vec3::Z * ((radius * radius - half * half).max(0.0).sqrt() + BEHIND_M)
            };
            ball(Mat4::from_translation(head.origin + at), radius)
        })
        .collect()
}

/// Teeth, gums and tongue; on a base with expressions the lips part over a mouth bag. Answers the skin triangles
/// that make room.
fn mouth(out: &mut Vec<Piece>, character: &Character, model: &BodyModel, rig: &FaceRig, shape: &Shape, options: &Options, rest: &Evaluated) -> Result<Vec<u32>, String> {
    let dentition = Dentition::build(&TeethParams::default())?;
    let shade = frg_mouth::shadow(&dentition, &ShadowParams::default());
    let tints = frg_mouth::tints(&dentition, &TeethLook::default(), &GumLook::default(), Some(&shade));
    let tongue = Tongue::fit(&dentition, &TongueParams::default())?;
    let tongue_tint = frg_mouth::tongue_tint(&tongue, &TongueLook::default());
    let opening = if rig.has_expressions() { Some(MouthOpening::find(model, shape, options)?) } else { None };
    let skip = opening.as_ref().map(|o| o.removed.clone()).unwrap_or_default();
    let mut placement = Placement::fit(model, shape, options, &PlacementParams { labial_reach: dentition.labial_reach(), ..PlacementParams::default() })?;
    placement.seat_inside(&[(rest, Jaw::default())], &skip, &dentition);
    let mut c = Character { joints: character.joints.clone(), ..Character::default() };
    let surfaces = mouth_surfaces(&mut c);
    let parts = add_mouth(&mut c, &dentition, &tints, Some((&tongue, &tongue_tint)), &placement, surfaces)?;
    if opening.is_some() {
        let motions = placement.control_motions(model, shape, options, &dentition, &skip)?;
        add_mouth_morphs(&mut c, &parts, &motions, &BTreeMap::new())?;
    }
    for k in parts {
        let p = &c.parts[k];
        let roughness = p.surface.and_then(|s| c.surfaces.get(s)).map_or(0.4, |s| s.roughness);
        out.push(Piece { colours: p.colors.clone(), ..Piece::new(Kind::Mouth, p.mesh.clone(), Paint { colour: [0.7, 0.6, 0.55], roughness }) });
    }
    if let Some(opening) = opening {
        let bag = opening.bag(rest);
        let count = bag.positions.len();
        let mut mesh = Mesh { name: "mouth inside".into(), positions: bag.positions, normals: bag.normals, indices: bag.indices, skin: rigid(count, placement.head), ..Mesh::default() };
        for control in rig.controls() {
            let input = FaceInput { expression: BTreeMap::from([(control.id.clone(), 1.0)]), ..FaceInput::default() };
            let moved = opening.bag(&rig.evaluate(model, shape, &Pose::default(), options, &input, None)?);
            let positions: Vec<[f32; 3]> = moved.positions.iter().zip(&mesh.positions).map(|(a, b)| [a[0] - b[0], a[1] - b[1], a[2] - b[2]]).collect();
            if positions.len() == count && positions.iter().flatten().any(|v| v.abs() > STILL_M) {
                mesh.morphs.push(Morph { name: control.id.clone(), positions, normals: Vec::new() });
            }
        }
        out.push(Piece::new(Kind::Mouth, mesh, Paint { colour: [0.18, 0.035, 0.035], roughness: 0.6 }));
    }
    Ok(skip)
}

/// Lays the unit tiles a mesh's uvs are spread over side by side in one, so one texture can hold them all.
fn one_tile(mesh: &mut Mesh) {
    if mesh.uvs.len() != mesh.positions.len() {
        return;
    }
    let mut tile: Vec<Option<[i32; 2]>> = vec![None; mesh.uvs.len()];
    for t in mesh.indices.as_chunks::<3>().0 {
        let middle = [0, 1].map(|k| (t.iter().map(|v| mesh.uvs[*v as usize][k]).sum::<f32>() / 3.0).floor() as i32);
        t.iter().for_each(|v| tile[*v as usize] = Some(middle));
    }
    let used: BTreeSet<[i32; 2]> = tile.iter().flatten().copied().collect();
    if used.len() < 2 {
        return;
    }
    let side = (used.len() as f32).sqrt().ceil();
    let place: BTreeMap<[i32; 2], [f32; 2]> = used.into_iter().enumerate().map(|(i, t)| (t, [(i % side as usize) as f32, (i / side as usize) as f32])).collect();
    for (uv, t) in mesh.uvs.iter_mut().zip(&tile) {
        let t = t.unwrap_or_else(|| uv.map(|x| x.floor() as i32));
        let at = place.get(&t).copied().unwrap_or_default();
        *uv = [0, 1].map(|k| (at[k] + (uv[k] - t[k] as f32).clamp(0.0, 1.0)) / side);
    }
}

fn leave_out(mesh: &mut Mesh, gone: &[u32]) {
    let gone: BTreeSet<u32> = gone.iter().copied().collect();
    if !gone.is_empty() {
        mesh.indices = mesh.indices.as_chunks::<3>().0.iter().enumerate().filter(|(f, _)| !gone.contains(&(*f as u32))).flat_map(|(_, t)| *t).collect();
    }
}

fn head_of(skin: &Mesh, character: &Character, map: &NameMap, marks: &Marks, open: &[u32]) -> Result<Head, String> {
    let joint = |slot: &str| map.get(slot).and_then(|c| character.joint(c.first()?)).ok_or_else(|| format!("this body has no {slot} joint"));
    let (neck, head) = (joint("neck")?, joint("head")?);
    let mut above = vec![false; character.joints.len()];
    for (i, j) in character.joints.iter().enumerate() {
        above[i] = i == neck || j.parent.is_some_and(|p| above[p]);
    }
    let welded = weld(skin);
    let mut share = vec![0.0f32; welded.points.len()];
    for (v, w) in welded.of.iter().enumerate() {
        share[*w as usize] = influences(&skin.skin, v).iter().filter(|(j, _)| above[*j as usize]).map(|e| e.1).sum();
    }
    let mut seen = Mesh { positions: skin.positions.clone(), indices: skin.indices.clone(), ..Mesh::default() };
    leave_out(&mut seen, open);
    groom_head(&welded, &weld(&seen).triangles, &share, character.bind_world()[head].w_axis.truncate(), marks)
}

impl Body {
    /// Builds a body at rest from its packs.
    pub fn new(packs: &Packs, base: &Base, recipe: &Recipe) -> Result<Body, String> {
        let map = NameMap::builtin(base.motion).ok_or_else(|| format!("{} has no joint name map", base.name))?;
        let mut pieces: Vec<Piece> = Vec::new();
        let mut open: Vec<u32> = Vec::new();
        let mut coarse: Option<Mesh> = None;
        let mut based: Option<Layer> = None;
        let (character, skel, rig, skin, marks, eyes, height_m, age_years, limited);
        if base.source == Source::Meshes {
            if !recipe.sliders.is_empty() {
                return Err(format!("{} has no body sliders", base.name));
            }
            let mesh = BaseMesh::from_bytes(&read(&packs.need("basemeshes")?.join("meshes").join(format!("{}.f3base", base.file)))?)?;
            based = layer(packs.need("basemeshes")?, &mesh, recipe.level)?;
            let rigged = mesh.rigged(recipe.level, None)?;
            let mut c = Character::from_document(&rigged.document)?;
            if recipe.level > 0 && packs.0.contains_key("garments") {
                coarse = Some(Character::from_document(&mesh.rigged(0, None)?.document)?.parts.swap_remove(0).mesh);
            }
            let given: Marks = mesh.markers(None)?.into_iter().map(|m| (m.id, Vec3::from(m.position))).collect();
            let head = c.joint("head").map(|j| c.bind_world()[j].w_axis.truncate()).ok_or("this body has no head joint")?;
            let lips = if mesh.style == Style::Realistic { 1.45 } else { 0.92 };
            marks = face_marks(&weld(&c.parts[0].mesh), head, &given, lips)?;
            let mut balls = Vec::new();
            for (k, p) in mesh.parts.iter().enumerate().skip(1) {
                if matches!(p.role, Role::Eye | Role::Iris) {
                    let mut m = c.parts[k].mesh.clone();
                    project(&mut m);
                    balls.push((usize::from(p.side == Some('r')), m));
                }
            }
            eyes = balls;
            let mut whole = c.parts.swap_remove(0).mesh;
            one_tile(&mut whole);
            skin = whole;
            c.parts.clear();
            c.morph_weights.clear();
            character = c;
            skel = rigged.skeleton.clone();
            rig = Rig::Mesh(Box::new(rigged));
            (height_m, age_years, limited) = (mesh.height, None, BTreeMap::new());
        } else {
            let model = BodyModel::from_bytes(&read(&packs.need("bodies")?.join("bodies").join(format!("{}.f3body", base.file)))?)?;
            let faces = FaceRig::new(&model)?;
            let table = table(packs)?;
            let mut values = SliderValues::default();
            for (key, v) in &recipe.sliders {
                let id = key.split_once('.').map_or(key.as_str(), |(id, _)| id);
                let def = table.slider(id).ok_or_else(|| format!("there is no body slider called {id}"))?;
                values.values.insert(key.clone(), def.from_display(*v));
            }
            let made = table.apply(&model, &values)?;
            let options = made.options();
            let mut doc = model.rigged(&made.shape, &options)?;
            if faces.has_expressions() {
                faces.write_morphs(&model, &made.shape, &options, &FaceInput::default(), &mut doc)?;
            }
            let rest = model.evaluate(&made.shape, &Pose::default(), &options)?;
            let mut c = Character::from_document(&doc)?;
            let seams = model.seam_map();
            marks = faces.landmarks.iter().filter_map(|l| seams.iter().position(|s| s.0 == l.vertex).map(|i| (l.name.clone(), Vec3::from(c.parts[0].mesh.positions[i])))).collect();
            skin = c.parts.swap_remove(0).mesh;
            c.parts.clear();
            c.morph_weights.clear();
            eyes = if faces.has_expressions() {
                let opening = EyeOpening::find(&model, &made.shape, &options)?;
                open.extend(&opening.removed);
                (0..2).map(|k| (k, ball(opening.ball(&rest, k), opening.seats[k].radius))).collect()
            } else {
                behind_lids(&head_of(&skin, &c, &map, &marks, &[])?, made.height_m).into_iter().enumerate().collect()
            };
            open.extend(mouth(&mut pieces, &c, &model, &faces, &made.shape, &options, &rest)?);
            let mut s = Skeleton::from_body(&model, &made.shape, &options)?;
            s.abduction = made.abduction.into();
            skel = s;
            character = c;
            (height_m, age_years) = (made.height_m, Some(made.age_years));
            limited = made.limited.iter().filter_map(|(id, v)| table.slider(id).map(|d| (id.clone(), d.to_display(*v)))).collect();
            rig = Rig::Body { model: Box::new(model), shape: made.shape, options };
        }
        for (side, mut mesh) in eyes {
            let slot = ["eye_l", "eye_r"][side];
            let own = |slot: &str| map.get(slot).and_then(|c| character.joint(c.first()?));
            mesh.skin = rigid(mesh.positions.len(), own(slot).or_else(|| own("head")).ok_or("this body has no head joint")?);
            mesh.name = ["Eye left", "Eye right"][side].into();
            pieces.push(Piece { side, ..Piece::new(Kind::Eye, mesh, Paint { colour: [0.7; 3], roughness: 0.2 }) });
        }
        let mut shade = vec![[1.0f32; 3]; skin.positions.len()];
        if !(recipe.hair.is_empty() && recipe.brows.is_empty() && recipe.lashes.is_empty()) {
            let head = head_of(&skin, &character, &map, &marks, &open)?;
            let want = Wanted {
                pack: packs.need("groom")?,
                hair: &recipe.hair,
                brows: &recipe.brows,
                lashes: &recipe.lashes,
                tone: tone(&recipe.hair_colour, &recipe.hair_values)?,
                density: recipe.hair_density,
            };
            let (grown, s) = hair(&want, &head, &character, &map, &skin.positions)?;
            pieces.extend(grown);
            shade = s;
        }
        let v = look::values(&recipe.skin, &recipe.skin_values)?;
        let colours = look::skin(&v, &marks, &character, &map, &skin, &shade);
        let mut shown = skin.clone();
        leave_out(&mut shown, &open);
        shown.name = "Body".into();
        pieces.insert(0, Piece { colours: Some(colours), ..Piece::new(Kind::Skin, shown, Paint { colour: look::shown(&v), roughness: 0.5 }) });
        let dressed = match packs.0.get("garments") {
            Some(folder) => wear(folder, base, recipe, &character, &map, &skin, coarse.as_ref(), &mut pieces)?,
            None if recipe.wear.as_ref().is_some_and(|w| !w.is_empty()) => return Err("FormShot's garments were not found; install it again".into()),
            None => None,
        };
        open.extend(dressed.iter().flat_map(|d| &d.hidden));
        if let Some(l) = &based {
            let under: BTreeSet<u32> = open.iter().copied().collect();
            let mesh = only(&skin, "base layer", |f| l.triangles[0].contains(&f) && !under.contains(&f));
            pieces.push(Piece::new(Kind::Cloth, mesh, Paint { colour: l.colour, roughness: 0.85 }));
            open.extend(&l.triangles[0]);
        }
        pieces[0].mesh.indices.clone_from(&skin.indices);
        leave_out(&mut pieces[0].mesh, &open);
        let inverse_bind = character.joints.iter().map(|j| j.inverse_bind).collect();
        Ok(Body { character, inverse_bind, skel, rig, dressed, pieces, height_m, age_years, limited })
    }

    pub fn has_expressions(&self) -> bool {
        self.pieces.iter().any(|p| p.kind == Kind::Skin && !p.mesh.morphs.is_empty())
    }

    pub fn has_correctives(&self) -> bool {
        matches!(&self.rig, Rig::Body { model, .. } if model.has_correctives())
    }

    fn locals(&self, solved: &Solved) -> Result<Vec<Mat4>, String> {
        match &self.rig {
            Rig::Mesh(r) => Ok(r.locals(solved)),
            Rig::Body { model, shape, .. } => Ok(frg_pose::evaluate(model, shape, &self.skel, solved, false)?.body.locals),
        }
    }

    fn solve(&self, recipe: &Recipe, packs: &Packs, time: f32) -> Result<(Solved, FacePose), String> {
        let (stances, limits) = (frg_pose::Library::builtin(), Limits::builtin(&self.skel));
        let mut face = FacePose::default();
        if let Some(id) = Some(recipe.clip.as_str()).filter(|c| !c.is_empty()) {
            let (_, _, stance, amount) = IDLES.iter().find(|i| i.0 == id).ok_or_else(|| format!("there is no motion called {id} for this body; it has {}", IDLES.iter().map(|i| i.0).collect::<Vec<_>>().join(", ")))?;
            let clip: Clip = idle(&self.skel, &stances, &IdleOptions { stance: stance.to_string(), amount: *amount, ..IdleOptions::default() })?;
            return Ok((solved(&self.skel, &clip.sample(time, Playback { wrap: true, in_place: true })), face));
        }
        let mut state = PoseState::default();
        if !(recipe.pose.is_empty() && recipe.hand.is_empty() && recipe.face.is_empty()) {
            let held = poses(packs)?;
            let amount = recipe.amount.clamp(0.0, 1.0);
            let want = |id: &str, kinds: &[Category]| {
                let row = held.get(id).ok_or_else(|| format!("there is no pose called {id}"))?;
                kinds.contains(&row.category).then_some(()).ok_or_else(|| format!("{id} is a {} pose", row.category.as_str()))
            };
            if !recipe.pose.is_empty() {
                want(&recipe.pose, &[Category::Full])?;
                state = held.full(&self.skel, &stances, &limits, &state, &recipe.pose, amount, recipe.mirrored)?;
            }
            if !recipe.hand.is_empty() {
                want(&recipe.hand, &[Category::Hands])?;
                let hands = match recipe.hands.as_str() {
                    "left" => Hands::Left,
                    "right" => Hands::Right,
                    _ => Hands::Both,
                };
                state = held.hand(&self.skel, &stances, &limits, &state, &recipe.hand, hands, amount)?;
            }
            if self.has_expressions() {
                for id in [&recipe.pose, &recipe.face].into_iter().filter(|p| !p.is_empty()) {
                    if held.get(id).is_some_and(|p| p.face.is_some()) {
                        face = held.face(id, &face, amount, recipe.mirrored)?;
                    }
                }
            } else if !recipe.face.is_empty() {
                return Err("this body has no expressions, so it takes no face poses".into());
            }
        }
        Ok((state.solve(&self.skel, &stances, &limits)?, face))
    }

    /// What frg-body's pose correction adds to each skin vertex, carried back to the rest body.
    fn corrected(&self, solved: &Solved) -> Result<Vec<Vec3>, String> {
        let Rig::Body { model, shape, options } = &self.rig else { return Ok(Vec::new()) };
        let with = frg_pose::evaluate(model, shape, &self.skel, solved, true)?.body;
        let without = frg_pose::evaluate(model, shape, &self.skel, solved, false)?.body;
        let rest = model.evaluate(shape, &Pose::default(), options)?;
        let turn: Vec<Mat3> = without.joints.iter().zip(&rest.joints).map(|(a, b)| Mat3::from_mat4(*a * b.inverse())).collect();
        let of: Vec<Vec3> = (0..with.positions.len())
            .map(|v| {
                let moved = Vec3::from(with.positions[v]) - Vec3::from(without.positions[v]);
                let mut mixed = Mat3::ZERO;
                for (j, w) in model.influences_of(v) {
                    mixed += turn[j] * w;
                }
                if mixed.determinant().abs() < 1e-3 {
                    Vec3::ZERO
                } else {
                    mixed.inverse() * moved
                }
            })
            .collect();
        Ok(model.seam_map().iter().map(|(v, _)| of[*v as usize]).collect())
    }

    /// Every piece where the recipe's pose, or its idle at `time`, puts it: positions and normals, metres.
    pub fn place(&self, recipe: &Recipe, packs: &Packs, time: f32, correctives: bool) -> Result<Vec<Placed>, String> {
        let (solved, face) = self.solve(recipe, packs, time)?;
        let world = self.character.world(&self.locals(&solved)?);
        let palette: Vec<Mat4> = world.iter().zip(&self.inverse_bind).map(|(w, b)| *w * *b).collect();
        let extra = if correctives && self.has_correctives() { self.corrected(&solved)? } else { Vec::new() };
        let mut placed: Vec<Placed> = self
            .pieces
            .iter()
            .map(|p| {
                let weights: Vec<f32> = p.mesh.morphs.iter().map(|m| face.controls.get(&m.name).copied().unwrap_or(0.0)).collect();
                let turn = face.gaze.filter(|_| p.kind == Kind::Eye).map(|g| g[p.side]);
                p.placed(&palette, &weights, if p.kind == Kind::Skin { &extra } else { &[] }, turn)
            })
            .collect();
        if let Some(d) = &self.dressed {
            let skin = std::mem::take(&mut placed[0].0);
            d.settle(&self.pieces, &skin, &mut placed);
            placed[0].0 = skin;
        }
        Ok(placed)
    }

    /// Body triangles through each garment of a placed character.
    pub fn crossings(&self, placed: &[Placed]) -> Vec<(String, [usize; 2])> {
        self.dressed.as_ref().map(|d| d.crossings(&self.pieces, &placed[0].0, placed)).unwrap_or_default()
    }
}

/// A library pose for a base: id, name, category, usable here.
pub type PoseRow = (String, String, &'static str, bool);

/// The poses with rotations or a face for a base, the pack's credit line and its licence address.
pub fn pose_rows(packs: &Packs, base: &Base) -> Result<(Vec<PoseRow>, String, String), String> {
    let held: Arc<PoseLibrary> = Arc::new(poses(packs)?);
    let faces = base.file == "mhr-lod1";
    let rows = held
        .poses
        .iter()
        .filter(|p| faces || matches!(p.category, Category::Full | Category::Hands))
        .map(|p| (p.id.clone(), p.name.clone(), p.category.as_str(), !matches!(p.category, Category::Full | Category::Hands) || held.targets.get(base.motion).is_some_and(|t| t.contains_key(&p.id))))
        .collect();
    Ok((rows, held.credit.line.clone(), held.credit.licence_url.clone()))
}

/// The entries of the base mesh pack, the bodies' own listing apart.
pub fn models(packs: &Path) -> Result<frg_basemesh::Index, String> {
    frg_basemesh::Index::from_bytes(&read(&packs.join("index.json"))?)
}

/// A mesh of a base mesh entry, with its colour (linear sRGB) when it is a base layer.
pub type ModelPart = (Mesh, Option<[f32; 3]>);

/// One base mesh entry's parts at a level with shape keys set, as triangles; a base layer comes as parts of its own.
pub fn model(pack: &Path, id: &str, level: u32, keys: &BTreeMap<String, f32>) -> Result<Vec<ModelPart>, String> {
    let index = models(pack)?;
    let entry = index.entry(id).ok_or_else(|| format!("there is no base mesh called {id}"))?;
    let base = BaseMesh::from_bytes(&read(&pack.join(&entry.file))?)?;
    if let Some(k) = keys.keys().find(|k| !entry.keys.contains(k)) {
        return Err(format!("{} has no shape called {k}", entry.name));
    }
    let keys: Vec<(&str, f32)> = keys.iter().map(|(k, v)| (k.as_str(), *v)).collect();
    let based = layer(pack, &base, level)?;
    let mut out = Vec::new();
    for (i, p) in base.parts.iter().enumerate() {
        let mesh = p.at_level(level, if i == 0 { &keys } else { &[] })?.to_mesh(&p.name).0;
        match based.as_ref().map(|l| (&l.triangles[i], l.colour)).filter(|l| !l.0.is_empty()) {
            None => out.push((mesh, None)),
            Some((cloth, colour)) => {
                let rest = only(&mesh, &p.name, |f| !cloth.contains(&f));
                if !rest.indices.is_empty() {
                    out.push((rest, None));
                }
                out.push((only(&mesh, &format!("{} base layer", p.name), |f| cloth.contains(&f)), Some(colour)));
            }
        }
    }
    Ok(out)
}
