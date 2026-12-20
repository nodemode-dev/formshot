use crate::error::{Result, SceneError};
use crate::graph::{GraphNode, GraphOp, MaterialGraph, MathOp, RampInterpolation, SocketType};
use crate::labels::Label;
use crate::material::{Material, SurfaceParams, TextureRef};
use crate::slots::{Channel, CoordSpace, MapProjection, MaterialInput, TextureSlot, UvTransform};
use crate::snapshot::{RenderTexture, SCENE_UNITS_PER_NIT};
use fsh_core::TextureKey;
use fsh_materials::program::{input, LABEL_ONE_SIDED, NEED_BUMP, NEED_NORMAL, NEED_PROCEDURAL, NEED_TANGENT, NEED_TEXTURES, NEED_UV0};
use fsh_materials::{fold, ColourSpace, Field, Filter, Instr, Op, Output, Program, SurfaceInputs, Wrap, REGISTERS};
use std::collections::BTreeMap;

/// Snapshot textures collected while compiling, deduplicated by (path, colour space).
#[derive(Clone, Debug)]
pub struct TextureTable<'d> {
    doc: &'d BTreeMap<TextureKey, TextureRef>,
    /// Textures in index order.
    pub list: Vec<RenderTexture>,
}

impl<'d> TextureTable<'d> {
    /// Empty table over a document's texture references.
    pub fn new(doc: &'d BTreeMap<TextureKey, TextureRef>) -> Self {
        Self { doc, list: Vec::new() }
    }

    fn hint(&self, key: TextureKey) -> Option<&'d str> {
        self.doc.get(&key).and_then(|t| t.colour_space.as_deref())
    }

    fn index(&mut self, key: TextureKey, colour_space: ColourSpace, filter: Filter) -> Option<u32> {
        let t = self.doc.get(&key)?;
        let mips = filter == Filter::Trilinear;
        if let Some(i) = self.list.iter().position(|r| r.path == t.path && r.colour_space == colour_space) {
            self.list[i].mipmaps |= mips;
            return Some(i as u32);
        }
        self.list.push(RenderTexture { key, path: t.path.clone(), colour_space, mipmaps: mips });
        Some(self.list.len() as u32 - 1)
    }
}

/// Constant surface inputs of a parameter block (emission in scene units), sanitised; the same values the CPU
/// renderer derives for an untextured material.
pub fn base_inputs(p: &SurfaceParams) -> SurfaceInputs {
    SurfaceInputs {
        base_weight: p.base_weight,
        base_color: p.base_color,
        base_metalness: p.base_metalness,
        base_diffuse_roughness: p.base_diffuse_roughness,
        specular_weight: p.specular_weight,
        specular_color: p.specular_color,
        specular_roughness: p.specular_roughness,
        specular_ior: p.specular_ior,
        specular_anisotropy: p.specular_roughness_anisotropy,
        transmission_weight: p.transmission_weight,
        transmission_color: p.transmission_color,
        coat_weight: p.coat_weight,
        coat_color: p.coat_color,
        coat_roughness: p.coat_roughness,
        coat_ior: p.coat_ior,
        fuzz_weight: p.fuzz_weight,
        fuzz_color: p.fuzz_color,
        fuzz_roughness: p.fuzz_roughness,
        subsurface_weight: p.subsurface_weight,
        subsurface_color: p.subsurface_color,
        subsurface_radius_scale: p.subsurface_radius_scale,
        emission: p.emission_color * (p.emission_luminance * SCENE_UNITS_PER_NIT),
        opacity: p.geometry_opacity,
        thin_walled: p.geometry_thin_walled,
    }
    .sanitized()
}

type V4 = [f32; 4];

#[derive(Clone, Copy, Debug, PartialEq)]
enum Val {
    K(V4),
    R(u32),
}

#[derive(Clone, Debug)]
struct VInstr {
    op: Op,
    dst: u32,
    flags: u8,
    a: u32,
    b: u32,
    c: u32,
    args: Vec<u32>,
}

fn reg_operands(op: Op) -> [bool; 3] {
    match op {
        Op::Nop | Op::Const | Op::Input | Op::Proc => [false; 3],
        Op::Swizzle | Op::Invert | Op::Luminance | Op::Project | Op::Ramp | Op::Xform2 | Op::Tex | Op::TexBox => {
            [true, false, false]
        }
        Op::Combine | Op::Lerp | Op::Clamp => [true; 3],
        Op::Label => [true, false, true],
        Op::Add | Op::Sub | Op::Mul | Op::Div | Op::Min | Op::Max | Op::Pow | Op::NormalMap | Op::Bump => {
            [true, true, false]
        }
    }
}

const SPLAT_X: u8 = 0;
const SPLAT_Y: u8 = 0b01_01_01_01;
const SPLAT_Z: u8 = 0b10_10_10_10;
const SPLAT_W: u8 = 0b11_11_11_11;

struct Emitter<'t, 'd> {
    code: Vec<VInstr>,
    consts: Vec<f32>,
    next: u32,
    kregs: BTreeMap<[u32; 4], u32>,
    needs: u32,
    table: &'t mut TextureTable<'d>,
    memo: BTreeMap<(u32, String, u8), (Val, SocketType)>,
}

fn splat(v: f32) -> V4 {
    [v; 4]
}

impl<'t, 'd> Emitter<'t, 'd> {
    fn pool(&mut self, vals: &[f32]) -> u32 {
        let at = self.consts.len() as u32;
        self.consts.extend_from_slice(vals);
        at
    }

    fn push(&mut self, op: Op, flags: u8, a: u32, b: u32, c: u32, args: Vec<u32>) -> Val {
        let dst = self.next;
        self.next += 1;
        self.code.push(VInstr { op, dst, flags, a, b, c, args });
        Val::R(dst)
    }

    fn reg(&mut self, v: Val) -> u32 {
        match v {
            Val::R(r) => r,
            Val::K(k) => {
                let bits = k.map(f32::to_bits);
                if let Some(r) = self.kregs.get(&bits) {
                    return *r;
                }
                let at = self.pool(&k);
                let Val::R(r) = self.push(Op::Const, 0, at, 0, 0, Vec::new()) else { unreachable!() };
                self.kregs.insert(bits, r);
                r
            }
        }
    }

    fn pure(&mut self, op: Op, flags: u8, a: Val, b: Val, c: Val, imm_b: Option<u32>) -> Val {
        if let (Val::K(x), Val::K(y), Val::K(z)) = (a, if imm_b.is_some() { Val::K([0.0; 4]) } else { b }, c) {
            let i = Instr::new(op, 0, flags, 0, imm_b.unwrap_or(0), 0);
            if let Some(v) = fold(&i, x, y, z, &self.consts) {
                return Val::K(v);
            }
        }
        let [ra, rb, rc] = reg_operands(op);
        let a = if ra { self.reg(a) } else { 0 };
        let b = match imm_b {
            Some(k) => k,
            None if rb => self.reg(b),
            None => 0,
        };
        let c = if rc { self.reg(c) } else { 0 };
        self.push(op, flags, a, b, c, Vec::new())
    }

    fn bin(&mut self, op: Op, a: Val, b: Val) -> Val {
        self.pure(op, 0, a, b, Val::K([0.0; 4]), None)
    }

    fn un(&mut self, op: Op, a: Val) -> Val {
        self.pure(op, 0, a, Val::K([0.0; 4]), Val::K([0.0; 4]), None)
    }

    fn tri(&mut self, op: Op, a: Val, b: Val, c: Val) -> Val {
        self.pure(op, 0, a, b, c, None)
    }

    fn swizzle(&mut self, a: Val, sel: u8) -> Val {
        self.pure(Op::Swizzle, sel, a, Val::K([0.0; 4]), Val::K([0.0; 4]), None)
    }

    fn input(&mut self, which: u8, offset: u8, set: u32) -> Val {
        match which {
            input::UV => self.needs |= NEED_UV0 << set.min(3),
            input::TANGENT => self.needs |= NEED_TANGENT,
            _ => {}
        }
        let offset = if matches!(which, input::POSITION | input::POSITION_OBJECT | input::UV) { offset } else { 0 };
        self.push(Op::Input, which | offset << 4, set, 0, 0, Vec::new())
    }

    fn convert(&mut self, v: Val, from: SocketType, to: SocketType) -> Val {
        match (from, to) {
            (SocketType::Colour | SocketType::Vector, SocketType::Float) => self.un(Op::Luminance, v),
            _ => v,
        }
    }

    fn xform(&mut self, coord: Val, t: &UvTransform) -> Val {
        if t.is_identity() {
            return coord;
        }
        let k = self.pool(&t.consts());
        self.pure(Op::Xform2, 0, coord, Val::K([0.0; 4]), Val::K([0.0; 4]), Some(k))
    }

    fn position(&mut self, space: CoordSpace, offset: u8) -> Val {
        let which = if space == CoordSpace::World { input::POSITION } else { input::POSITION_OBJECT };
        self.input(which, offset, 0)
    }

    fn coordinate(&mut self, projection: &MapProjection, t: &UvTransform, offset: u8) -> Val {
        let raw = match *projection {
            MapProjection::Uv { set } => self.input(input::UV, offset, set),
            MapProjection::Box { .. } => return self.position(t.space, offset),
            MapProjection::Planar => {
                let p = self.position(t.space, offset);
                self.pure(Op::Project, 0, p, Val::K([0.0; 4]), Val::K([0.0; 4]), None)
            }
            MapProjection::Cylindrical => {
                let p = self.position(t.space, offset);
                self.pure(Op::Project, 1, p, Val::K([0.0; 4]), Val::K([0.0; 4]), None)
            }
            MapProjection::Spherical => {
                let p = self.position(t.space, offset);
                self.pure(Op::Project, 2, p, Val::K([0.0; 4]), Val::K([0.0; 4]), None)
            }
        };
        self.xform(raw, t)
    }

    #[allow(clippy::too_many_arguments)]
    fn sample(
        &mut self,
        texture: Option<u32>,
        coord: Option<Val>,
        projection: &MapProjection,
        t: &UvTransform,
        wrap: Wrap,
        filter: Filter,
        fallback: V4,
        offset: u8,
    ) -> Val {
        let Some(index) = texture else { return Val::K(fallback) };
        self.needs |= NEED_TEXTURES;
        let flags = wrap.code() | filter.code() << 2;
        if let (MapProjection::Box { blend }, None) = (projection, coord) {
            let p = self.position(t.space, offset);
            let p = self.reg(p);
            let x = t.consts();
            let k = self.pool(&[fallback[0], fallback[1], fallback[2], fallback[3], x[0], x[1], x[2], x[3], x[4], x[5], *blend]);
            let world = if t.space == CoordSpace::World { 16 } else { 0 };
            return self.push(Op::TexBox, flags | world, p, index, k, Vec::new());
        }
        let coord = match coord {
            Some(c) => self.xform(c, t),
            None => self.coordinate(projection, t, offset),
        };
        let coord = self.reg(coord);
        let k = self.pool(&fallback);
        self.push(Op::Tex, flags, coord, index, k, Vec::new())
    }

    fn node_out(&mut self, g: &MaterialGraph, id: u32, socket: &str, offset: u8, depth: u32) -> Result<(Val, SocketType)> {
        let key = (id, socket.to_string(), offset);
        if let Some(v) = self.memo.get(&key) {
            return Ok(*v);
        }
        if depth > 512 {
            return Err(SceneError::value("graph", "is nested too deeply"));
        }
        let node = g.nodes.get(&id).ok_or_else(|| SceneError::value("graph", format!("names missing node {id}")))?;
        let ty = node.op.output_type(socket).ok_or_else(|| SceneError::value("graph", format!("node {id} has no output {socket}")))?;
        let v = self.eval_node(g, id, node, socket, offset, depth)?;
        self.memo.insert(key, (v, ty));
        Ok((v, ty))
    }

    fn node_in(&mut self, g: &MaterialGraph, id: u32, node: &GraphNode, socket: &str, offset: u8, depth: u32) -> Result<Val> {
        let want = node.op.input(socket).map(|s| s.ty).unwrap_or(SocketType::Float);
        if let Some(from) = g.link_into(id, socket) {
            let (v, ty) = self.node_out(g, from.0, &from.1, offset, depth + 1)?;
            return Ok(self.convert(v, ty, want));
        }
        Ok(match want {
            SocketType::Normal => self.input(input::NORMAL, 0, 0),
            SocketType::Float => Val::K(splat(node.input_value(socket)[0])),
            _ => Val::K(node.input_value(socket)),
        })
    }

    fn eval_node(&mut self, g: &MaterialGraph, id: u32, node: &GraphNode, socket: &str, offset: u8, depth: u32) -> Result<Val> {
        let inp = |e: &mut Self, s: &str| e.node_in(g, id, node, s, offset, depth);
        Ok(match &node.op {
            GraphOp::Constant { value } => Val::K(value.vec4()),
            GraphOp::Texture { texture, projection, transform, wrap, filter, colour_space, fallback } => {
                let cs = colour_space.or_else(|| texture.and_then(|t| self.table.hint(t)).and_then(ColourSpace::parse));
                let index = texture.and_then(|t| self.table.index(t, cs.unwrap_or(ColourSpace::Srgb), *filter));
                let coord = match g.link_into(id, "vector") {
                    Some(from) => Some(self.node_out(g, from.0, &from.1, offset, depth + 1)?.0),
                    None => None,
                };
                let v = self.sample(index, coord, projection, transform, *wrap, *filter, *fallback, offset);
                if socket == "alpha" {
                    self.swizzle(v, SPLAT_W)
                } else {
                    v
                }
            }
            GraphOp::Mapping { projection, transform } => self.coordinate(projection, transform, offset),
            GraphOp::Mix {} => {
                let (a, b, f) = (inp(self, "a")?, inp(self, "b")?, inp(self, "factor")?);
                self.tri(Op::Lerp, a, b, f)
            }
            GraphOp::Math { op } => {
                let (a, b, c) = (inp(self, "a")?, inp(self, "b")?, inp(self, "c")?);
                match op {
                    MathOp::Add => self.bin(Op::Add, a, b),
                    MathOp::Subtract => self.bin(Op::Sub, a, b),
                    MathOp::Multiply => self.bin(Op::Mul, a, b),
                    MathOp::Divide => self.bin(Op::Div, a, b),
                    MathOp::Minimum => self.bin(Op::Min, a, b),
                    MathOp::Maximum => self.bin(Op::Max, a, b),
                    MathOp::Power => self.bin(Op::Pow, a, b),
                    MathOp::Lerp => self.tri(Op::Lerp, a, b, c),
                    MathOp::Clamp => self.tri(Op::Clamp, a, b, c),
                    MathOp::Invert => self.un(Op::Invert, a),
                }
            }
            GraphOp::ColourRamp { stops, interpolation } => {
                let f = inp(self, "factor")?;
                let mut k = vec![stops.len() as f32];
                for s in stops {
                    k.extend_from_slice(&[s.position, s.colour[0], s.colour[1], s.colour[2], s.colour[3]]);
                }
                let at = self.pool(&k);
                let mode = match interpolation {
                    RampInterpolation::Linear => 0,
                    RampInterpolation::Constant => 1,
                    RampInterpolation::Smooth => 2,
                };
                let v = self.pure(Op::Ramp, mode, f, Val::K([0.0; 4]), Val::K([0.0; 4]), Some(at));
                if socket == "alpha" {
                    self.swizzle(v, SPLAT_W)
                } else {
                    v
                }
            }
            GraphOp::NormalMap { flip_y } => {
                let (c, s) = (inp(self, "colour")?, inp(self, "strength")?);
                self.normal_map(c, s, *flip_y)
            }
            GraphOp::Bump {} => {
                let n = inp(self, "normal")?;
                let s = inp(self, "strength")?;
                let mut h = [Val::K([0.0; 4]); 3];
                for (o, slot) in h.iter_mut().enumerate() {
                    *slot = self.node_in(g, id, node, "height", o as u8, depth)?;
                }
                self.bump(n, h, s)
            }
            op => {
                let kind = op.kind();
                let Some(proc_kind) = kind.procedural else { return Ok(Val::K([0.0; 4])) };
                self.needs |= NEED_PROCEDURAL;
                let mut args = Vec::with_capacity(kind.inputs.len() + 1);
                for spec in kind.inputs {
                    let v = if spec.name == "vector" && g.link_into(id, "vector").is_none() {
                        self.position(CoordSpace::Object, offset)
                    } else {
                        inp(self, spec.name)?
                    };
                    args.push(self.reg(v));
                }
                let settings = self.reg(Val::K(op.procedural_settings()));
                args.push(settings);
                let output = kind.outputs.iter().position(|o| o.name == socket).unwrap_or(0);
                let v = self.push(Op::Proc, proc_kind as u8, 0, output as u32, 0, args);
                if kind.outputs.get(output).is_some_and(|o| o.ty == SocketType::Normal) {
                    let half = Val::K(splat(0.5));
                    let scaled = self.bin(Op::Mul, v, half);
                    let colour = self.bin(Op::Add, scaled, half);
                    self.normal_map(colour, Val::K(splat(1.0)), false)
                } else {
                    v
                }
            }
        })
    }

    fn normal_map(&mut self, colour: Val, strength: Val, flip_y: bool) -> Val {
        self.needs |= NEED_TANGENT;
        let (c, s) = (self.reg(colour), self.reg(strength));
        self.push(Op::NormalMap, flip_y as u8, c, s, 0, Vec::new())
    }

    fn bump(&mut self, normal: Val, heights: [Val; 3], strength: Val) -> Val {
        if heights.iter().all(|h| matches!(h, Val::K(_))) {
            return normal;
        }
        self.needs |= NEED_BUMP | NEED_TANGENT;
        let scaled = heights.map(|h| self.bin(Op::Mul, h, strength));
        let packed = self.tri(Op::Combine, scaled[0], scaled[1], scaled[2]);
        let (n, p) = (self.reg(normal), self.reg(packed));
        self.push(Op::Bump, 0, n, p, 0, Vec::new())
    }

    fn slot_texel(&mut self, input: MaterialInput, slot: &TextureSlot, constant: V4, offset: u8) -> Val {
        let cs = slot.colour_space_for(input, self.table.hint(slot.texture));
        let index = self.table.index(slot.texture, cs, slot.filter);
        let fallback = slot.fallback.unwrap_or_else(|| fallback_texel(input, slot, constant));
        self.sample(index, None, &slot.projection, &slot.transform, slot.wrap, slot.filter, fallback, offset)
    }

    fn scalar(&mut self, v: Val, channel: Channel) -> Val {
        match channel {
            Channel::R => self.swizzle(v, SPLAT_X),
            Channel::G => self.swizzle(v, SPLAT_Y),
            Channel::B => self.swizzle(v, SPLAT_Z),
            Channel::A => self.swizzle(v, SPLAT_W),
            Channel::Rgb | Channel::Luminance => self.un(Op::Luminance, v),
        }
    }

    fn slot_value(&mut self, input: MaterialInput, slot: &TextureSlot, constant: V4) -> Val {
        let t = self.slot_texel(input, slot, constant, 0);
        if input.is_colour() {
            let v = match slot.channel {
                Channel::Rgb => t,
                ch => self.scalar(t, ch),
            };
            let v = if slot.invert { self.un(Op::Invert, v) } else { v };
            return if slot.multiply { self.bin(Op::Mul, v, Val::K(constant)) } else { v };
        }
        let v = self.scalar(t, slot.channel);
        let v = self.remap(v, slot);
        if slot.multiply {
            self.bin(Op::Mul, v, Val::K(splat(constant[0])))
        } else {
            v
        }
    }

    fn remap(&mut self, v: Val, slot: &TextureSlot) -> Val {
        let v = if slot.invert { self.un(Op::Invert, v) } else { v };
        if slot.range == [0.0, 1.0] {
            return v;
        }
        self.tri(Op::Lerp, Val::K(splat(slot.range[0])), Val::K(splat(slot.range[1])), v)
    }

    fn slot_height(&mut self, slot: &TextureSlot, input: MaterialInput, offset: u8) -> Val {
        let t = self.slot_texel(input, slot, [0.0, 0.0, 0.0, 1.0], offset);
        let v = self.scalar(t, slot.channel);
        self.remap(v, slot)
    }
}

fn fallback_texel(input: MaterialInput, slot: &TextureSlot, constant: V4) -> V4 {
    match input {
        MaterialInput::Normal => return [0.5, 0.5, 1.0, 1.0],
        MaterialInput::Bump | MaterialInput::Displacement => return [0.0, 0.0, 0.0, 0.0],
        _ => {}
    }
    if input.is_colour() {
        return if slot.multiply { [1.0; 4] } else { constant };
    }
    let target = if slot.multiply { 1.0 } else { constant[0] };
    let span = slot.range[1] - slot.range[0];
    let t = if span != 0.0 { (target - slot.range[0]) / span } else { 0.0 };
    let t = if slot.invert { 1.0 - t } else { t };
    splat(t)
}

fn set_base(m: &mut SurfaceInputs, f: Field, v: V4) {
    let c = fsh_core::Rgb::new(v[0], v[1], v[2]);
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

fn allocate(code: Vec<VInstr>, outputs: &[(Field, u32)], consts: &mut Vec<f32>) -> Result<(Vec<Instr>, Vec<Output>, u32)> {
    let mut live = vec![false; code.len()];
    let mut needed: std::collections::BTreeSet<u32> = outputs.iter().map(|o| o.1).collect();
    for (i, ins) in code.iter().enumerate().rev() {
        if !needed.contains(&ins.dst) {
            continue;
        }
        live[i] = true;
        let [ra, rb, rc] = reg_operands(ins.op);
        for (on, r) in [(ra, ins.a), (rb, ins.b), (rc, ins.c)] {
            if on {
                needed.insert(r);
            }
        }
        needed.extend(ins.args.iter().copied());
    }
    let code: Vec<VInstr> = code.into_iter().zip(live).filter(|(_, l)| *l).map(|(c, _)| c).collect();
    let mut last: BTreeMap<u32, usize> = BTreeMap::new();
    for (i, ins) in code.iter().enumerate() {
        let [ra, rb, rc] = reg_operands(ins.op);
        for (on, r) in [(ra, ins.a), (rb, ins.b), (rc, ins.c)] {
            if on {
                last.insert(r, i);
            }
        }
        for r in &ins.args {
            last.insert(*r, i);
        }
    }
    for (_, r) in outputs {
        last.insert(*r, usize::MAX);
    }
    let mut phys: BTreeMap<u32, u8> = BTreeMap::new();
    let mut free: Vec<u8> = (0..REGISTERS as u8).rev().collect();
    let mut used = 0u32;
    let mut out = Vec::with_capacity(code.len());
    for (i, ins) in code.iter().enumerate() {
        let map = |phys: &BTreeMap<u32, u8>, r: u32| phys.get(&r).copied().unwrap_or(0) as u32;
        let [ra, rb, rc] = reg_operands(ins.op);
        let a = if ra { map(&phys, ins.a) } else { ins.a };
        let b = if rb { map(&phys, ins.b) } else { ins.b };
        let c = if rc { map(&phys, ins.c) } else { ins.c };
        let a = if ins.op == Op::Proc {
            let mut list = vec![ins.args.len() as f32];
            list.extend(ins.args.iter().map(|r| map(&phys, *r) as f32));
            let at = consts.len() as u32;
            consts.extend(list);
            at
        } else {
            a
        };
        let mut operands: Vec<u32> = Vec::new();
        for (on, r) in [(ra, ins.a), (rb, ins.b), (rc, ins.c)] {
            if on {
                operands.push(r);
            }
        }
        operands.extend(ins.args.iter().copied());
        operands.sort_unstable();
        operands.dedup();
        for r in operands {
            if last.get(&r) == Some(&i) {
                if let Some(p) = phys.remove(&r) {
                    free.push(p);
                }
            }
        }
        let dst = free.pop().ok_or_else(|| {
            SceneError::value("graph", format!("needs more than {REGISTERS} registers; simplify the graph"))
        })?;
        used = used.max(dst as u32 + 1);
        if last.contains_key(&ins.dst) {
            phys.insert(ins.dst, dst);
        } else {
            free.push(dst);
        }
        out.push(Instr::new(ins.op, dst, ins.flags, a, b, c));
    }
    let outs = outputs.iter().map(|(f, r)| Output { field: *f, reg: phys.get(r).copied().unwrap_or(0) }).collect();
    Ok((out, outs, used))
}

fn label_layers(e: &mut Emitter, m: &Material, results: &mut Vec<(MaterialInput, Val)>) {
    let mut hit: Option<(u32, u32)> = None;
    for l in m.labels.iter().filter(|l| l.active()) {
        let Some(key) = l.texture else { continue };
        let cs = l.colour_space.or_else(|| e.table.hint(key).and_then(ColourSpace::parse)).unwrap_or(ColourSpace::Srgb);
        let Some(index) = e.table.index(key, cs, Filter::Trilinear) else { continue };
        e.needs |= NEED_TEXTURES;
        let (p, n) = match hit {
            Some(h) => h,
            None => {
                let (p, n) = (e.input(input::POSITION_OBJECT, 0, 0), e.input(input::NORMAL_OBJECT, 0, 0));
                let h = (e.reg(p), e.reg(n));
                hit = Some(h);
                h
            }
        };
        let k = e.pool(&l.consts());
        let flags = if l.two_sided { 0 } else { LABEL_ONE_SIDED };
        let uvm = e.push(Op::Label, flags, p, k, n, Vec::new());
        let at = e.reg(uvm);
        let fallback = e.pool(&[0.0; 4]);
        let texel = e.push(Op::Tex, Wrap::Clamp.code() | Filter::Trilinear.code() << 2, at, index, fallback, Vec::new());
        let alpha = e.swizzle(texel, SPLAT_W);
        let mask = e.swizzle(uvm, SPLAT_W);
        let mut a = e.bin(Op::Mul, alpha, mask);
        if l.opacity < 1.0 {
            a = e.bin(Op::Mul, a, Val::K(splat(l.opacity)));
        }
        let mut over = |input: MaterialInput, value: Val| {
            let i = results.iter().position(|r| r.0 == input).unwrap_or_else(|| {
                results.push((input, Val::K(input.constant(&m.params))));
                results.len() - 1
            });
            results[i].1 = e.tri(Op::Lerp, results[i].1, value, a);
        };
        over(MaterialInput::BaseColor, texel);
        if let Some(r) = l.roughness {
            over(MaterialInput::SpecularRoughness, Val::K(splat(r)));
        }
        if let Some(v) = l.metalness {
            over(MaterialInput::BaseMetalness, Val::K(splat(v)));
        }
    }
}

/// Compiles a material (constants, slots, graph, then labels in order) to a program; textures are added to `table`.
pub fn compile_material(m: &Material, table: &mut TextureTable) -> Result<Program> {
    let mut base = base_inputs(&m.params);
    if m.slots.is_empty() && m.graph.is_none() && !m.labels.iter().any(Label::active) {
        return Ok(Program::constant(base));
    }
    let mut e = Emitter { code: Vec::new(), consts: Vec::new(), next: 0, kregs: BTreeMap::new(), needs: 0, table, memo: BTreeMap::new() };
    let g = m.graph.as_deref();
    let mut results: Vec<(MaterialInput, Val)> = Vec::new();
    for input in MaterialInput::ALL {
        if matches!(input, MaterialInput::Normal | MaterialInput::Bump) {
            continue;
        }
        let constant = input.constant(&m.params);
        let from_graph = g.and_then(|g| g.outputs.get(&input).map(|r| (g, r)));
        let v = if let Some((g, r)) = from_graph {
            let (v, ty) = e.node_out(g, r.0, &r.1, 0, 0)?;
            let want = if input.is_colour() { SocketType::Colour } else { SocketType::Float };
            e.convert(v, ty, want)
        } else if let Some(slot) = m.slots.get(&input) {
            if input == MaterialInput::Displacement {
                let h = e.slot_height(slot, input, 0);
                e.bin(Op::Mul, h, Val::K(splat(slot.strength)))
            } else {
                e.slot_value(input, slot, constant)
            }
        } else {
            continue;
        };
        results.push((input, v));
    }
    label_layers(&mut e, m, &mut results);
    let normal =match g.and_then(|g| g.outputs.get(&MaterialInput::Normal).map(|r| (g, r))) {
        Some((g, r)) => Some(e.node_out(g, r.0, &r.1, 0, 0)?.0),
        None => {
            let mapped = m.slots.get(&MaterialInput::Normal).map(|slot| {
                let t = e.slot_texel(MaterialInput::Normal, slot, [0.5, 0.5, 1.0, 1.0], 0);
                e.normal_map(t, Val::K(splat(slot.strength)), slot.flip_y)
            });
            match m.slots.get(&MaterialInput::Bump) {
                Some(slot) => {
                    let n = mapped.unwrap_or_else(|| e.input(input::NORMAL, 0, 0));
                    let h = [0u8, 1, 2].map(|o| e.slot_height(slot, MaterialInput::Bump, o));
                    Some(e.bump(n, h, Val::K(splat(slot.strength))))
                }
                None => mapped,
            }
        }
    };
    let mut outputs: Vec<(Field, u32)> = Vec::new();
    for (input, v) in results {
        let v = if input == MaterialInput::EmissionColor {
            e.bin(Op::Mul, v, Val::K(splat(m.params.emission_luminance * SCENE_UNITS_PER_NIT)))
        } else {
            v
        };
        match v {
            Val::K(k) => set_base(&mut base, input.field(), k),
            Val::R(r) => outputs.push((input.field(), r)),
        }
    }
    if let Some(Val::R(r)) = normal {
        e.needs |= NEED_NORMAL;
        outputs.push((Field::Normal, r));
    }
    let base = base.sanitized();
    let needs = e.needs;
    let mut consts = std::mem::take(&mut e.consts);
    let code = std::mem::take(&mut e.code);
    if outputs.is_empty() {
        return Ok(Program::constant(base));
    }
    let (code, outs, registers) = allocate(code, &outputs, &mut consts)?;
    let mut textures: Vec<u32> = code.iter().filter(|i| matches!(i.op, Op::Tex | Op::TexBox)).map(|i| i.b).collect();
    textures.sort_unstable();
    textures.dedup();
    let p = Program { base, code, consts, outputs: outs, registers, needs, textures };
    p.check().map_err(|err| SceneError::value("material", err.to_string()))?;
    Ok(p)
}
