//! Skin and eye looks: presets over frg-look's pigment model, its region modifiers on every skin vertex, and the lips.

use std::collections::BTreeMap;

use form3d_export::Character;
use frg_core::Mesh;
use frg_look::eye::EyeLook;
use frg_look::{color, regions::evaluate_all, Anchor, Anchors, LookRecord, Modifiers, Pigment, Role, SkinLook};
use frg_motion::NameMap;
use glam::Vec3;

use crate::marks::Marks;
use crate::Dial;

pub const DIALS: &[Dial] = &[
    Dial { id: "tone", name: "Tone", low: "Light", high: "Deep", default: 32.0 },
    Dial { id: "warmth", name: "Undertone", low: "Neutral", high: "Golden", default: 60.0 },
    Dial { id: "flush", name: "Flush", low: "Pale", high: "Ruddy", default: 35.0 },
    Dial { id: "sun", name: "Sun", low: "None", high: "Tanned", default: 20.0 },
    Dial { id: "freckles", name: "Freckles", low: "None", high: "Many", default: 0.0 },
    Dial { id: "shine", name: "Shine", low: "Matte", high: "Wet", default: 35.0 },
    Dial { id: "lips", name: "Lips", low: "Bare", high: "Rosy", default: 50.0 },
];

pub const PRESETS: &[(&str, &str, [f32; 7])] = &[
    ("porcelain", "Porcelain", [8.0, 45.0, 40.0, 5.0, 0.0, 35.0, 50.0]),
    ("fair", "Fair", [20.0, 60.0, 45.0, 15.0, 35.0, 35.0, 50.0]),
    ("light", "Light", [32.0, 60.0, 35.0, 20.0, 0.0, 35.0, 50.0]),
    ("golden", "Golden", [44.0, 90.0, 30.0, 25.0, 0.0, 40.0, 45.0]),
    ("olive", "Olive", [52.0, 45.0, 20.0, 30.0, 0.0, 40.0, 45.0]),
    ("brown", "Brown", [66.0, 70.0, 30.0, 20.0, 0.0, 45.0, 40.0]),
    ("dark", "Dark", [82.0, 60.0, 30.0, 15.0, 0.0, 50.0, 40.0]),
    ("deep", "Deep", [98.0, 45.0, 30.0, 10.0, 0.0, 55.0, 40.0]),
];

/// The skin detail tiles of the looks pack and the side of one tile, metres.
pub const DETAILS: &[(&str, &str, f32)] = &[
    ("face-fine", "Fine", 0.04),
    ("face-coarse", "Coarse", 0.04),
    ("nose-oily", "Oily", 0.04),
    ("body", "Body", 0.06),
    ("aged", "Aged", 0.05),
    ("dry", "Dry", 0.06),
];

type EyeColour = (&'static str, &'static str, [f32; 2], [f32; 2], f32);

pub const EYES: &[EyeColour] = &[
    ("dark_brown", "Dark brown", [1.0, 0.18], [0.92, 0.3], 1.0),
    ("brown", "Brown", [0.96, 0.4], [0.8, 0.5], 1.0),
    ("hazel", "Hazel", [0.62, 0.52], [0.92, 0.42], 1.0),
    ("green", "Green", [0.34, 0.55], [0.62, 0.5], 1.0),
    ("blue", "Blue", [0.02, 0.62], [0.14, 0.48], 1.1),
    ("grey", "Grey", [0.0, 0.58], [0.1, 0.45], 0.45),
];

pub fn eye_look(id: &str) -> Result<EyeLook, String> {
    let (_, _, primary, secondary, saturation) = EYES.iter().find(|c| c.0 == id).ok_or_else(|| format!("there is no eye colour {id}; the colours are {}", EYES.iter().map(|c| c.0).collect::<Vec<_>>().join(", ")))?;
    let mut eyes = EyeLook { seed: 3, ..EyeLook::default() };
    eyes.iris.primary = *primary;
    eyes.iris.secondary = *secondary;
    eyes.iris.saturation = *saturation;
    eyes.cornea.size = 0.182;
    eyes.sclera.tint = [0.56, 0.52, 0.49];
    eyes.sclera.vascularity = 0.5;
    Ok(eyes.clamped())
}

/// The colour an eye preset reads as, linear.
pub fn eye_shown(primary: [f32; 2], saturation: f32) -> [f32; 3] {
    let c = frg_look::eye::palette(primary[0], primary[1]);
    let grey = (c[0] + c[1] + c[2]) / 3.0;
    c.map(|v| grey + (v - grey) * saturation.min(1.0))
}

pub fn values(preset: &str, over: &BTreeMap<String, f32>) -> Result<[f32; 7], String> {
    let base = PRESETS.iter().find(|p| p.0 == preset).ok_or_else(|| format!("there is no skin preset {preset}; the presets are {}", PRESETS.iter().map(|p| p.0).collect::<Vec<_>>().join(", ")))?.2;
    crate::dialled(DIALS, base, over, "skin")
}

fn pigment([tone, warmth, flush, ..]: &[f32; 7]) -> Pigment {
    Pigment { melanin: 0.01 + 0.44 * tone * tone, eumelanin: 1.0 - 0.9 * warmth, epidermis_um: 60.0, hemoglobin: 0.004 + 0.04 * flush, oxygenation: 0.88 }.clamped()
}

fn tint(p: &Pigment) -> [f32; 3] {
    color(p).linear_srgb.map(|v| v.clamp(0.0, 1.0))
}

pub fn shown(v: &[f32; 7]) -> [f32; 3] {
    tint(&pigment(v))
}

/// The look record a path tracer's skin comes from: the pigment with its diffusion profile and lobes.
pub fn record(v: &[f32; 7]) -> LookRecord {
    let p = pigment(v);
    let mut skin = SkinLook { pigment: p, reference: p, ..SkinLook::default() };
    skin.specular.broad_roughness = 0.62 - 0.3 * v[5];
    skin.specular.oil_weight = 0.4 * v[5];
    LookRecord { skin, ..LookRecord::default() }
}

/// How much of each point is lip, 0 to 1: inside a bow between the mouth's corners, as high as the lips stand out on
/// the midline.
fn lips(marks: &Marks, positions: &[[f32; 3]]) -> Vec<f32> {
    let at = |name: &str| marks.get(name).copied();
    let (Some(l), Some(r), Some(mid), Some(up), Some(low)) = (at("mouth_l"), at("mouth_r"), at("mouth"), at("lip_upper"), at("lip_lower")) else { return vec![0.0; positions.len()] };
    let half = 0.5 * (l.x - r.x).abs() * 1.04;
    let centre = 0.5 * (l.x + r.x);
    let corner = 0.5 * (l.y + r.y);
    let (rise, fall) = (1.7 * (up.y - mid.y).max(0.002), 1.75 * (mid.y - low.y).max(0.002));
    let back = 0.5 * (l.z + r.z) - 0.012;
    positions
        .iter()
        .map(|p| {
            let x = (p[0] - centre) / half;
            if x.abs() >= 1.0 || p[2] < back {
                return 0.0;
            }
            let y = p[1] - (mid.y + (corner - mid.y) * x * x);
            let bow = 1.0 - x * x;
            let reach = if y >= 0.0 { rise * bow.powf(0.75) * (1.0 - 0.18 * (-(x * x) / 0.012).exp()) } else { fall * bow.powf(0.6) };
            let t = ((reach - y.abs()) / 0.0014).clamp(0.0, 1.0);
            t * t * (3.0 - 2.0 * t)
        })
        .collect()
}

fn anchors(marks: &Marks, character: &Character, map: &NameMap) -> Anchors {
    let at = |name: &str| marks.get(name).copied();
    let unit = at("eye_l").zip(at("eye_r")).map_or(0.065, |(l, r)| l.distance(r));
    let mut out = Anchors::default();
    let mut add = |role: Role, p: Option<Vec3>, radius: f32| {
        if let Some(p) = p {
            out.anchors.push(Anchor { role, position: p.to_array(), radius });
        }
    };
    let bind = character.bind_world();
    let joint = |slot: String| map.get(&slot).and_then(|chain| character.joint(chain.first()?)).map(|j| bind[j].w_axis.truncate());
    for side in ["l", "r"] {
        add(Role::Cheek, at(&format!("cheek_{side}")), unit * 0.55);
        add(Role::UnderEye, at(&format!("eye_{side}")).map(|p| p - Vec3::Y * unit * 0.25), unit * 0.25);
        add(Role::Ear, at(&format!("ear_{side}")), unit * 0.5);
        add(Role::Elbow, joint(format!("lowerarm_{side}")), 0.07);
        add(Role::Knee, joint(format!("shin_{side}")), 0.09);
        add(Role::Knuckles, joint(format!("middle_{side}")), 0.045);
    }
    add(Role::Nose, at("nose_tip"), unit * 0.35);
    add(Role::Forehead, at("forehead"), unit * 0.7);
    add(Role::Chin, at("chin"), unit * 0.4);
    add(Role::UpperLip, at("lip_upper"), unit * 0.25);
    out
}

/// The skin's linear colour at every vertex, `shade` (hair, brows) taken in.
pub fn skin(v: &[f32; 7], marks: &Marks, character: &Character, map: &NameMap, mesh: &Mesh, shade: &[[f32; 3]]) -> Vec<[f32; 4]> {
    let [_, _, flush, sun, freckles, _, lip] = *v;
    let modifiers = Modifiers { flush, joint_redness: 0.2 + 0.5 * flush, sun, patches: freckles, ..Modifiers::default() };
    let points = evaluate_all(&pigment(v), &modifiers, &anchors(marks, character, map), &mesh.positions, &mesh.normals);
    let red = [0.82, 0.38, 0.40];
    points
        .iter()
        .zip(lips(marks, &mesh.positions))
        .zip(shade)
        .map(|((p, k), s)| {
            let t = tint(&p.pigment);
            let k = k * (0.25 + 0.75 * lip);
            let c = [0, 1, 2].map(|i| t[i] * (1.0 + (red[i] - 1.0) * k) * s[i]);
            [c[0], c[1], c[2], 1.0]
        })
        .collect()
}
