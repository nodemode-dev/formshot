use crate::inputs::SurfaceInputs;
use crate::procedural::{procedural, ProcKind};
use crate::program::{input, Field, Filter, Instr, Op, Program, Wrap, LABEL_ONE_SIDED, MAX_UV_SETS, REGISTERS};
use crate::texture::TextureSampler;
use fsh_core::color::ACESCG_LUMINANCE;
use fsh_core::math::{smoothstep, INV_PI, TWO_PI};
use fsh_core::{orthonormal_basis, Rgb, Vec2, Vec3};

/// Everything a program may read at one shading point.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct HitContext {
    /// World position (metres).
    pub p: Vec3,
    /// Object-space position (metres).
    pub p_object: Vec3,
    /// Unit geometric normal, world space.
    pub ng: Vec3,
    /// Unit shading normal, world space.
    pub ns: Vec3,
    /// Unit shading normal, object space.
    pub n_object: Vec3,
    /// Uv sets (unused entries zero).
    pub uv: [Vec2; MAX_UV_SETS],
    /// Uv sets the mesh has.
    pub uv_count: u32,
    /// World dP/du of uv set 0; an orthonormal frame around `ns` when the mesh has no uvs.
    pub dpdu: Vec3,
    /// World dP/dv of uv set 0.
    pub dpdv: Vec3,
    /// Object-space dP/du.
    pub dpdu_object: Vec3,
    /// Object-space dP/dv.
    pub dpdv_object: Vec3,
    /// Unit mesh tangent, world space; zero when the mesh has none.
    pub tangent: Vec3,
    /// Handedness of the mesh tangent frame (+1 or -1).
    pub tangent_sign: f32,
    /// World width of the pixel footprint at the hit (metres).
    pub footprint: f32,
}

impl Default for HitContext {
    fn default() -> Self {
        Self {
            p: Vec3::ZERO,
            p_object: Vec3::ZERO,
            ng: Vec3::Z,
            ns: Vec3::Z,
            n_object: Vec3::Z,
            uv: [Vec2::ZERO; MAX_UV_SETS],
            uv_count: 0,
            dpdu: Vec3::X,
            dpdv: Vec3::Y,
            dpdu_object: Vec3::X,
            dpdv_object: Vec3::Y,
            tangent: Vec3::ZERO,
            tangent_sign: 1.0,
            footprint: 0.0,
        }
    }
}

/// What a program produced at one shading point.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Shaded {
    /// Sanitised surface inputs.
    pub inputs: SurfaceInputs,
    /// Shading normal to use (the incoming one when the program leaves it).
    pub normal: Vec3,
    /// True when the program wrote the normal.
    pub normal_changed: bool,
    /// Displacement in metres (not applied per hit).
    pub displacement: f32,
}

type V4 = [f32; 4];

fn v3(v: V4) -> Vec3 {
    Vec3::new(v[0], v[1], v[2])
}

fn v4(v: Vec3, w: f32) -> V4 {
    [v.x, v.y, v.z, w]
}

fn zip(a: V4, b: V4, f: impl Fn(f32, f32) -> f32) -> V4 {
    [f(a[0], b[0]), f(a[1], b[1]), f(a[2], b[2]), f(a[3], b[3])]
}

fn map(a: V4, f: impl Fn(f32) -> f32) -> V4 {
    [f(a[0]), f(a[1]), f(a[2]), f(a[3])]
}

fn konst(consts: &[f32], at: u32, n: usize) -> &[f32] {
    let s = (at as usize).min(consts.len());
    &consts[s..(s + n).min(consts.len())]
}

fn ramp(x: f32, consts: &[f32], at: u32, mode: u8) -> V4 {
    let n = consts.get(at as usize).copied().unwrap_or(0.0).max(0.0) as usize;
    let stops = konst(consts, at + 1, n * 5);
    let n = stops.len() / 5;
    if n == 0 {
        return [0.0; 4];
    }
    let stop = |i: usize| -> (f32, V4) { (stops[i * 5], [stops[i * 5 + 1], stops[i * 5 + 2], stops[i * 5 + 3], stops[i * 5 + 4]]) };
    let x = if x.is_finite() { x } else { 0.0 };
    if x <= stop(0).0 {
        return stop(0).1;
    }
    for i in 1..n {
        let (p1, c1) = stop(i);
        if x < p1 {
            let (p0, c0) = stop(i - 1);
            if mode == 1 {
                return c0;
            }
            let span = p1 - p0;
            let t = if span > 0.0 { (x - p0) / span } else { 1.0 };
            let t = if mode == 2 { smoothstep(0.0, 1.0, t) } else { t };
            return zip(c0, c1, |a, b| a + (b - a) * t);
        }
    }
    stop(n - 1).1
}

fn xform2(a: V4, k: &[f32]) -> V4 {
    if k.len() < 6 {
        return a;
    }
    let (sx, sy, c, s, ox, oy) = (k[0], k[1], k[2], k[3], k[4], k[5]);
    let (u, v) = (a[0] * sx, a[1] * sy);
    [c * u - s * v + ox, s * u + c * v + oy, a[2] * sx.abs().max(sy.abs()), a[3]]
}

fn project(a: V4, kind: u8) -> V4 {
    let (x, y, z, w) = (a[0], a[1], a[2], a[3]);
    match kind {
        1 => {
            let r = (x * x + z * z).sqrt().max(1.0e-3);
            [x.atan2(z) / TWO_PI + 0.5, y, w * (1.0 / (TWO_PI * r)).max(1.0), 0.0]
        }
        2 => {
            let len = (x * x + y * y + z * z).sqrt();
            let v = if len > 0.0 { (y / len).clamp(-1.0, 1.0).acos() * INV_PI } else { 0.5 };
            [x.atan2(z) / TWO_PI + 0.5, v, w * INV_PI / len.max(1.0e-3), 0.0]
        }
        _ => [x, y, w, 0.0],
    }
}

fn label(a: V4, c: V4, k: &[f32], flags: u8) -> V4 {
    if k.len() < 12 {
        return [0.0; 4];
    }
    let d = Vec3::new(a[0] - k[0], a[1] - k[1], a[2] - k[2]);
    let (right, up, normal) = (Vec3::new(k[3], k[4], k[5]), Vec3::new(k[6], k[7], k[8]), Vec3::new(k[9], k[10], k[11]));
    let u = d.dot(right) + 0.5;
    let v = d.dot(up) + 0.5;
    let w = d.dot(normal);
    let fu = a[3] * right.length().max(up.length());
    let inside = (0.0..=1.0).contains(&u) && (0.0..=1.0).contains(&v) && (-1.0..=1.0).contains(&w);
    let facing = flags & LABEL_ONE_SIDED == 0 || v3(c).dot(normal.try_normalize().unwrap_or(Vec3::ZERO)) > 0.0;
    [u, v, fu, if inside && facing { 1.0 } else { 0.0 }]
}

/// Result of a pure instruction on known operand values, or `None` when the instruction depends on the hit.
pub fn fold(i: &Instr, a: V4, b: V4, c: V4, consts: &[f32]) -> Option<V4> {
    Some(match i.op {
        Op::Nop => return None,
        Op::Const => {
            let k = konst(consts, i.a, 4);
            [k.first().copied().unwrap_or(0.0), k.get(1).copied().unwrap_or(0.0), k.get(2).copied().unwrap_or(0.0), k.get(3).copied().unwrap_or(0.0)]
        }
        Op::Swizzle => {
            let s = |n: u32| a[((i.flags as u32 >> (2 * n)) & 3) as usize];
            [s(0), s(1), s(2), s(3)]
        }
        Op::Combine => [a[0], b[0], c[0], 0.0],
        Op::Add => zip(a, b, |x, y| x + y),
        Op::Sub => zip(a, b, |x, y| x - y),
        Op::Mul => zip(a, b, |x, y| x * y),
        Op::Div => zip(a, b, |x, y| if y == 0.0 { 0.0 } else { x / y }),
        Op::Min => zip(a, b, f32::min),
        Op::Max => zip(a, b, f32::max),
        Op::Pow => zip(a, b, |x, y| {
            let r = x.max(0.0).powf(y);
            if r.is_finite() {
                r
            } else {
                0.0
            }
        }),
        Op::Lerp => zip(a, b, |x, y| x + (y - x) * c[0]),
        Op::Clamp => [0, 1, 2, 3].map(|n| a[n].max(b[n]).min(c[n])),
        Op::Invert => map(a, |x| 1.0 - x),
        Op::Luminance => {
            let l = a[0] * ACESCG_LUMINANCE[0] + a[1] * ACESCG_LUMINANCE[1] + a[2] * ACESCG_LUMINANCE[2];
            [l; 4]
        }
        Op::Ramp => ramp(a[0], consts, i.b, i.flags),
        Op::Xform2 => xform2(a, konst(consts, i.b, 6)),
        Op::Project => project(a, i.flags),
        Op::Label => label(a, c, konst(consts, i.b, 12), i.flags),
        Op::Input | Op::Tex | Op::TexBox | Op::NormalMap | Op::Bump | Op::Proc => return None,
    })
}

fn bump_step(ctx: &HitContext) -> (f32, f32) {
    let eps = (0.5 * ctx.footprint).clamp(1.0e-6, 1.0e-2);
    let lu = ctx.dpdu.length();
    let lv = ctx.dpdv.length();
    let du = if lu > 0.0 && lu.is_finite() { eps / lu } else { 0.0 };
    let dv = if lv > 0.0 && lv.is_finite() { eps / lv } else { 0.0 };
    (du, dv)
}

fn uv_footprint(ctx: &HitContext) -> f32 {
    let area = ctx.dpdu.cross(ctx.dpdv).length();
    if area > 0.0 && area.is_finite() {
        ctx.footprint / area.sqrt()
    } else {
        0.0
    }
}

fn read_input(ctx: &HitContext, which: u8, offset: u8, set: u32) -> V4 {
    let (du, dv) = bump_step(ctx);
    let (su, sv) = match offset {
        input::OFFSET_U => (du, 0.0),
        input::OFFSET_V => (0.0, dv),
        _ => (0.0, 0.0),
    };
    let fp = ctx.footprint;
    match which {
        input::POSITION => v4(ctx.p + ctx.dpdu * su + ctx.dpdv * sv, fp),
        input::POSITION_OBJECT => v4(ctx.p_object + ctx.dpdu_object * su + ctx.dpdv_object * sv, fp),
        input::NORMAL => v4(ctx.ns, 0.0),
        input::GEOMETRIC_NORMAL => v4(ctx.ng, 0.0),
        input::NORMAL_OBJECT => v4(ctx.n_object, 0.0),
        input::UV => {
            let set = if set >= ctx.uv_count { 0 } else { set };
            let uv = ctx.uv.get(set as usize).copied().unwrap_or(Vec2::ZERO);
            [uv.x + su, uv.y + sv, uv_footprint(ctx), 0.0]
        }
        input::TANGENT => v4(ctx.tangent, ctx.tangent_sign),
        input::FOOTPRINT => [fp, 0.0, 0.0, 0.0],
        _ => [0.0; 4],
    }
}

fn tangent_frame(ctx: &HitContext, n: Vec3) -> (Vec3, Vec3) {
    let raw = if ctx.tangent.length_squared() > 0.0 { ctx.tangent } else { ctx.dpdu };
    let t = (raw - n * n.dot(raw)).try_normalize().filter(|t| t.is_finite()).unwrap_or_else(|| orthonormal_basis(n).0);
    let sign = if ctx.tangent.length_squared() > 0.0 {
        if ctx.tangent_sign < 0.0 {
            -1.0
        } else {
            1.0
        }
    } else if n.cross(t).dot(ctx.dpdv) < 0.0 {
        -1.0
    } else {
        1.0
    };
    (t, n.cross(t) * sign)
}

fn unit_or(v: Vec3, d: Vec3) -> Vec3 {
    v.try_normalize().filter(|n| n.is_finite()).unwrap_or(d)
}

fn normal_map(ctx: &HitContext, c: V4, strength: f32, flip_y: bool) -> V4 {
    let n = ctx.ns;
    let (t, b) = tangent_frame(ctx, n);
    let mut x = (2.0 * c[0] - 1.0) * strength;
    let mut y = (2.0 * c[1] - 1.0) * strength;
    let z = 2.0 * c[2] - 1.0;
    if flip_y {
        y = -y;
    }
    if !x.is_finite() || !y.is_finite() {
        x = 0.0;
        y = 0.0;
    }
    v4(unit_or(t * x + b * y + n * z.max(0.0), n), 0.0)
}

fn bump(ctx: &HitContext, base: V4, h: V4) -> V4 {
    let n = unit_or(v3(base), ctx.ns);
    let (du, dv) = bump_step(ctx);
    let dhdu = if du > 0.0 { (h[1] - h[0]) / du } else { 0.0 };
    let dhdv = if dv > 0.0 { (h[2] - h[0]) / dv } else { 0.0 };
    let r1 = ctx.dpdv.cross(n);
    let r2 = n.cross(ctx.dpdu);
    let det = ctx.dpdu.dot(r1);
    let grad = (r1 * dhdu + r2 * dhdv) * if det < 0.0 { -1.0 } else { 1.0 };
    v4(unit_or(n * det.abs() - grad, n), 0.0)
}

fn tex_box(ctx: &HitContext, i: &Instr, a: V4, k: &[f32], tex: &dyn TextureSampler) -> V4 {
    let fallback = [k[0], k[1], k[2], k[3]];
    let (sx, sy, c, s, ox, oy, blend) = (k[4], k[5], k[6], k[7], k[8], k[9], k[10]);
    let n = if i.flags & 16 != 0 { ctx.ns } else { ctx.n_object };
    let raw = [n.x.abs(), n.y.abs(), n.z.abs()].map(|v| (v - blend.clamp(0.0, 1.0) * 0.5).max(0.0).powi(4));
    let sum: f32 = raw.iter().sum();
    let w = if sum > 0.0 && sum.is_finite() {
        raw.map(|v| v / sum)
    } else {
        let mut d = [0.0; 3];
        d[Vec3::new(n.x.abs(), n.y.abs(), n.z.abs()).max_dimension()] = 1.0;
        d
    };
    let planes = [[a[2], a[1]], [a[0], a[2]], [a[0], a[1]]];
    let wrap = Wrap::from_code(i.flags);
    let filter = Filter::from_code(i.flags >> 2);
    let mut out = [0.0; 4];
    for axis in 0..3 {
        if w[axis] <= 0.0 {
            continue;
        }
        let uv = xform2([planes[axis][0], planes[axis][1], a[3], 0.0], &[sx, sy, c, s, ox, oy]);
        let v = tex.sample(i.b, Vec2::new(uv[0], uv[1]), uv[2], wrap, filter, fallback);
        out = zip(out, v, |o, x| o + x * w[axis]);
    }
    out
}

fn set_field(m: &mut SurfaceInputs, f: Field, v: V4) {
    let c = Rgb::new(v[0], v[1], v[2]);
    match f {
        Field::BaseWeight => m.base_weight = v[0],
        Field::BaseColor => m.base_color = c,
        Field::BaseMetalness => m.base_metalness = v[0],
        Field::BaseDiffuseRoughness => m.base_diffuse_roughness = v[0],
        Field::SpecularWeight => m.specular_weight = v[0],
        Field::SpecularColor => m.specular_color = c,
        Field::SpecularRoughness => m.specular_roughness = v[0],
        Field::SpecularIor => m.specular_ior = v[0],
        Field::SpecularAnisotropy => m.specular_anisotropy = v[0],
        Field::TransmissionWeight => m.transmission_weight = v[0],
        Field::TransmissionColor => m.transmission_color = c,
        Field::CoatWeight => m.coat_weight = v[0],
        Field::CoatColor => m.coat_color = c,
        Field::CoatRoughness => m.coat_roughness = v[0],
        Field::CoatIor => m.coat_ior = v[0],
        Field::FuzzWeight => m.fuzz_weight = v[0],
        Field::FuzzColor => m.fuzz_color = c,
        Field::FuzzRoughness => m.fuzz_roughness = v[0],
        Field::Emission => m.emission = c,
        Field::Opacity => m.opacity = v[0],
        Field::SubsurfaceWeight => m.subsurface_weight = v[0],
        Field::SubsurfaceColor => m.subsurface_color = c,
        Field::SubsurfaceRadiusScale => m.subsurface_radius_scale = c,
        Field::Normal | Field::Displacement => {}
    }
}

impl Program {
    /// Runs the program at one hit. A constant program returns `base` and the incoming normal without running.
    pub fn evaluate(&self, ctx: &HitContext, tex: &dyn TextureSampler) -> Shaded {
        let mut out = Shaded { inputs: self.base, normal: ctx.ns, normal_changed: false, displacement: 0.0 };
        if self.is_constant() {
            return out;
        }
        let mut r = [[0.0f32; 4]; REGISTERS];
        let reg = |r: &[V4; REGISTERS], n: u32| r.get(n as usize).copied().unwrap_or([0.0; 4]);
        for i in &self.code {
            let (a, b, c) = (reg(&r, i.a), reg(&r, i.b), reg(&r, i.c));
            let v = match i.op {
                Op::Input => read_input(ctx, i.flags & 15, i.flags >> 4, i.a),
                Op::Tex => {
                    let k = konst(&self.consts, i.c, 4);
                    let fallback = [0, 1, 2, 3].map(|n| k.get(n).copied().unwrap_or(0.0));
                    let wrap = Wrap::from_code(i.flags);
                    let filter = Filter::from_code(i.flags >> 2);
                    tex.sample(i.b, Vec2::new(a[0], a[1]), a[2], wrap, filter, fallback)
                }
                Op::TexBox => {
                    let k = konst(&self.consts, i.c, 11);
                    if k.len() < 11 {
                        [0.0; 4]
                    } else {
                        tex_box(ctx, i, a, k, tex)
                    }
                }
                Op::NormalMap => normal_map(ctx, a, b[0], i.flags & 1 != 0),
                Op::Bump => bump(ctx, a, b),
                Op::Proc => {
                    let n = self.consts.get(i.a as usize).copied().unwrap_or(0.0).max(0.0) as usize;
                    let regs = konst(&self.consts, i.a + 1, n.min(16));
                    let mut args = [[0.0f32; 4]; 16];
                    for (slot, rn) in args.iter_mut().zip(regs) {
                        *slot = reg(&r, *rn as u32);
                    }
                    match ProcKind::from_u8(i.flags) {
                        Some(kind) => procedural(kind, i.b, &args[..regs.len()]),
                        None => [0.0; 4],
                    }
                }
                _ => fold(i, a, b, c, &self.consts).unwrap_or([0.0; 4]),
            };
            if let Some(d) = r.get_mut(i.dst as usize) {
                *d = v;
            }
        }
        for o in &self.outputs {
            let v = reg(&r, o.reg as u32);
            match o.field {
                Field::Normal => {
                    if let Some(n) = v3(v).try_normalize().filter(|n| n.is_finite()) {
                        out.normal = n;
                        out.normal_changed = true;
                    }
                }
                Field::Displacement => out.displacement = if v[0].is_finite() { v[0] } else { 0.0 },
                f => set_field(&mut out.inputs, f, v),
            }
        }
        out.inputs = out.inputs.sanitized();
        out
    }
}
