use crate::inputs::SurfaceInputs;
use core::fmt::Write as _;

/// Number of vec4 registers a program may use.
pub const REGISTERS: usize = 32;
/// First word of an encoded program ("PM").
pub const PROGRAM_MAGIC: u32 = 0x4d50;
/// Encoding version.
pub const PROGRAM_VERSION: u32 = 1;
/// Words before the first instruction in an encoded program.
pub const PROGRAM_HEADER_WORDS: usize = 8;
/// Uv sets a hit can carry.
pub const MAX_UV_SETS: usize = 4;

/// The program reads uv set 0 (set n is `NEED_UV0 << n`).
pub const NEED_UV0: u32 = 1 << 0;
/// The program reads a tangent frame.
pub const NEED_TANGENT: u32 = 1 << 4;
/// The program samples textures.
pub const NEED_TEXTURES: u32 = 1 << 5;
/// The program evaluates procedurals.
pub const NEED_PROCEDURAL: u32 = 1 << 6;
/// The program writes the shading normal.
pub const NEED_NORMAL: u32 = 1 << 7;
/// The program bumps (evaluates offset points).
pub const NEED_BUMP: u32 = 1 << 8;

/// One instruction kind; the numbers are the binary encoding.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
#[repr(u8)]
pub enum Op {
    /// Nothing.
    Nop = 0,
    /// `dst = consts[a..a+4]`.
    Const = 1,
    /// `dst` = shading-point input `flags & 15` at bump offset `flags >> 4`; `a` is the uv set.
    Input = 2,
    /// `dst.i = a[(flags >> 2i) & 3]`.
    Swizzle = 3,
    /// `dst = (a.x, b.x, c.x, 0)`.
    Combine = 4,
    /// `a + b`.
    Add = 5,
    /// `a - b`.
    Sub = 6,
    /// `a * b`.
    Mul = 7,
    /// `a / b`, 0 where b is 0.
    Div = 8,
    /// `min(a, b)`.
    Min = 9,
    /// `max(a, b)`.
    Max = 10,
    /// `max(a, 0)^b`, 0 when not finite.
    Pow = 11,
    /// `a + (b - a) * c.x`.
    Lerp = 12,
    /// `min(max(a, b), c)`.
    Clamp = 13,
    /// `1 - a`.
    Invert = 14,
    /// ACEScg luminance of `a.xyz`, splatted.
    Luminance = 15,
    /// Colour ramp at `a.x`, stops at `consts[b]`, interpolation `flags`.
    Ramp = 16,
    /// Uv transform of `a` by `consts[b..b+6]`.
    Xform2 = 17,
    /// Projection of position `a` (flags 0 planar, 1 cylindrical, 2 spherical).
    Project = 18,
    /// Texture `b` at uv `a`, fallback `consts[c..c+4]`, wrap and filter in `flags`.
    Tex = 19,
    /// Box-projected texture `b` at position `a`, fallback and transform at `consts[c..c+11]`.
    TexBox = 20,
    /// Tangent-space normal map: colour `a`, strength `b.x`, flags bit 0 flips y.
    NormalMap = 21,
    /// Normal `a` bent by heights `b = (h, h_u, h_v)`.
    Bump = 22,
    /// Procedural `flags`, output `b`, argument registers listed at `consts[a]`.
    Proc = 23,
    /// Label projection of position `a` with object normal `c`, frame at `consts[b..b+12]`; `(u, v, footprint, mask)`;
    /// flags bit 0: one-sided.
    Label = 24,
}

/// `Label` flag: print only where the object normal faces the label's normal.
pub const LABEL_ONE_SIDED: u8 = 1;

impl Op {
    /// Every opcode in encoding order.
    pub const ALL: [Op; 25] = [
        Op::Nop,
        Op::Const,
        Op::Input,
        Op::Swizzle,
        Op::Combine,
        Op::Add,
        Op::Sub,
        Op::Mul,
        Op::Div,
        Op::Min,
        Op::Max,
        Op::Pow,
        Op::Lerp,
        Op::Clamp,
        Op::Invert,
        Op::Luminance,
        Op::Ramp,
        Op::Xform2,
        Op::Project,
        Op::Tex,
        Op::TexBox,
        Op::NormalMap,
        Op::Bump,
        Op::Proc,
        Op::Label,
    ];

    /// Opcode from its number.
    pub fn from_u8(v: u8) -> Option<Op> {
        Self::ALL.get(v as usize).copied()
    }

    /// Lower-case mnemonic.
    pub fn name(self) -> &'static str {
        match self {
            Op::Nop => "nop",
            Op::Const => "const",
            Op::Input => "input",
            Op::Swizzle => "swizzle",
            Op::Combine => "combine",
            Op::Add => "add",
            Op::Sub => "sub",
            Op::Mul => "mul",
            Op::Div => "div",
            Op::Min => "min",
            Op::Max => "max",
            Op::Pow => "pow",
            Op::Lerp => "lerp",
            Op::Clamp => "clamp",
            Op::Invert => "invert",
            Op::Luminance => "luminance",
            Op::Ramp => "ramp",
            Op::Xform2 => "xform2",
            Op::Project => "project",
            Op::Tex => "tex",
            Op::TexBox => "texbox",
            Op::NormalMap => "normalmap",
            Op::Bump => "bump",
            Op::Proc => "proc",
            Op::Label => "label",
        }
    }
}

/// Shading-point inputs read by `Op::Input` (`flags & 15`).
pub mod input {
    /// World position, footprint in w.
    pub const POSITION: u8 = 0;
    /// Object position, footprint in w.
    pub const POSITION_OBJECT: u8 = 1;
    /// World shading normal.
    pub const NORMAL: u8 = 2;
    /// World geometric normal.
    pub const GEOMETRIC_NORMAL: u8 = 3;
    /// Object shading normal.
    pub const NORMAL_OBJECT: u8 = 4;
    /// Uv set `a` as (u, v, uv footprint, 0).
    pub const UV: u8 = 5;
    /// World tangent, sign in w.
    pub const TANGENT: u8 = 6;
    /// Footprint in x.
    pub const FOOTPRINT: u8 = 7;
    /// Bump offset along u (`flags` high nibble).
    pub const OFFSET_U: u8 = 1;
    /// Bump offset along v (`flags` high nibble).
    pub const OFFSET_V: u8 = 2;
}

/// Texture coordinate wrapping.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, serde::Serialize, serde::Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Wrap {
    /// Tile.
    #[default]
    Repeat,
    /// Clamp to the edge texel.
    Clamp,
    /// Tile, mirrored every other tile.
    Mirror,
}

/// Texture filtering.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, serde::Serialize, serde::Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Filter {
    /// Nearest texel of level 0.
    Nearest,
    /// Bilinear on level 0.
    Bilinear,
    /// Bilinear on the two mip levels the footprint selects, blended.
    #[default]
    Trilinear,
}

impl Wrap {
    /// Two-bit code.
    pub fn code(self) -> u8 {
        self as u8
    }

    /// From the two-bit code.
    pub fn from_code(v: u8) -> Wrap {
        match v & 3 {
            1 => Wrap::Clamp,
            2 => Wrap::Mirror,
            _ => Wrap::Repeat,
        }
    }
}

impl Filter {
    /// Two-bit code.
    pub fn code(self) -> u8 {
        self as u8
    }

    /// From the two-bit code.
    pub fn from_code(v: u8) -> Filter {
        match v & 3 {
            0 => Filter::Nearest,
            1 => Filter::Bilinear,
            _ => Filter::Trilinear,
        }
    }
}

/// A surface input a program writes; the numbers are the binary encoding.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
#[repr(u8)]
pub enum Field {
    /// `base_weight`.
    BaseWeight = 0,
    /// `base_color`.
    BaseColor = 1,
    /// `base_metalness`.
    BaseMetalness = 2,
    /// `base_diffuse_roughness`.
    BaseDiffuseRoughness = 3,
    /// `specular_weight`.
    SpecularWeight = 4,
    /// `specular_color`.
    SpecularColor = 5,
    /// `specular_roughness`.
    SpecularRoughness = 6,
    /// `specular_ior`.
    SpecularIor = 7,
    /// `specular_anisotropy`.
    SpecularAnisotropy = 8,
    /// `transmission_weight`.
    TransmissionWeight = 9,
    /// `transmission_color`.
    TransmissionColor = 10,
    /// `coat_weight`.
    CoatWeight = 11,
    /// `coat_color`.
    CoatColor = 12,
    /// `coat_roughness`.
    CoatRoughness = 13,
    /// `coat_ior`.
    CoatIor = 14,
    /// `fuzz_weight`.
    FuzzWeight = 15,
    /// `fuzz_color`.
    FuzzColor = 16,
    /// `fuzz_roughness`.
    FuzzRoughness = 17,
    /// `emission`, scene units.
    Emission = 18,
    /// `opacity`.
    Opacity = 19,
    /// Shading normal, world space.
    Normal = 20,
    /// Displacement in metres along the normal (not applied per hit).
    Displacement = 21,
    /// `subsurface_weight`.
    SubsurfaceWeight = 22,
    /// `subsurface_color`.
    SubsurfaceColor = 23,
    /// `subsurface_radius_scale`.
    SubsurfaceRadiusScale = 24,
}

impl Field {
    /// Every field in encoding order.
    pub const ALL: [Field; 25] = [
        Field::BaseWeight,
        Field::BaseColor,
        Field::BaseMetalness,
        Field::BaseDiffuseRoughness,
        Field::SpecularWeight,
        Field::SpecularColor,
        Field::SpecularRoughness,
        Field::SpecularIor,
        Field::SpecularAnisotropy,
        Field::TransmissionWeight,
        Field::TransmissionColor,
        Field::CoatWeight,
        Field::CoatColor,
        Field::CoatRoughness,
        Field::CoatIor,
        Field::FuzzWeight,
        Field::FuzzColor,
        Field::FuzzRoughness,
        Field::Emission,
        Field::Opacity,
        Field::Normal,
        Field::Displacement,
        Field::SubsurfaceWeight,
        Field::SubsurfaceColor,
        Field::SubsurfaceRadiusScale,
    ];

    /// Fields that change the subsurface walk; the GPU interpreter writes none of them yet.
    pub const SUBSURFACE: [Field; 3] = [Field::SubsurfaceWeight, Field::SubsurfaceColor, Field::SubsurfaceRadiusScale];

    /// Field from its number.
    pub fn from_u8(v: u8) -> Option<Field> {
        Self::ALL.get(v as usize).copied()
    }

    /// True for colour fields (three components).
    pub fn is_colour(self) -> bool {
        matches!(
            self,
            Field::BaseColor
                | Field::SpecularColor
                | Field::TransmissionColor
                | Field::CoatColor
                | Field::FuzzColor
                | Field::Emission
                | Field::SubsurfaceColor
                | Field::SubsurfaceRadiusScale
        )
    }

    /// Name as in `SurfaceInputs`.
    pub fn name(self) -> &'static str {
        match self {
            Field::BaseWeight => "base_weight",
            Field::BaseColor => "base_color",
            Field::BaseMetalness => "base_metalness",
            Field::BaseDiffuseRoughness => "base_diffuse_roughness",
            Field::SpecularWeight => "specular_weight",
            Field::SpecularColor => "specular_color",
            Field::SpecularRoughness => "specular_roughness",
            Field::SpecularIor => "specular_ior",
            Field::SpecularAnisotropy => "specular_anisotropy",
            Field::TransmissionWeight => "transmission_weight",
            Field::TransmissionColor => "transmission_color",
            Field::CoatWeight => "coat_weight",
            Field::CoatColor => "coat_color",
            Field::CoatRoughness => "coat_roughness",
            Field::CoatIor => "coat_ior",
            Field::FuzzWeight => "fuzz_weight",
            Field::FuzzColor => "fuzz_color",
            Field::FuzzRoughness => "fuzz_roughness",
            Field::Emission => "emission",
            Field::Opacity => "opacity",
            Field::Normal => "normal",
            Field::Displacement => "displacement",
            Field::SubsurfaceWeight => "subsurface_weight",
            Field::SubsurfaceColor => "subsurface_color",
            Field::SubsurfaceRadiusScale => "subsurface_radius_scale",
        }
    }
}

/// One instruction: opcode, destination register, small flags and three operands.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Instr {
    /// Opcode.
    pub op: Op,
    /// Destination register.
    pub dst: u8,
    /// Opcode-specific small operand.
    pub flags: u8,
    /// First operand.
    pub a: u32,
    /// Second operand.
    pub b: u32,
    /// Third operand.
    pub c: u32,
}

impl Instr {
    /// Instruction with all fields.
    pub fn new(op: Op, dst: u8, flags: u8, a: u32, b: u32, c: u32) -> Self {
        Self { op, dst, flags, a, b, c }
    }
}

/// Write-back of one register into one field after the code ran.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Output {
    /// Field written.
    pub field: Field,
    /// Source register.
    pub reg: u8,
}

/// A compiled material: a constant block plus a register program that overrides fields per hit.
#[derive(Clone, Debug, PartialEq)]
pub struct Program {
    /// Constant inputs (sanitised); what a constant program evaluates to.
    pub base: SurfaceInputs,
    /// Instructions; empty for a constant program.
    pub code: Vec<Instr>,
    /// Constant pool.
    pub consts: Vec<f32>,
    /// Write-back table applied in order after the code.
    pub outputs: Vec<Output>,
    /// Registers used.
    pub registers: u32,
    /// `NEED_*` bits.
    pub needs: u32,
    /// Snapshot texture indices sampled, sorted and unique.
    pub textures: Vec<u32>,
}

impl Default for Program {
    fn default() -> Self {
        Self::constant(SurfaceInputs::default().sanitized())
    }
}

/// Why an encoded program could not be read.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct DecodeError(pub String);

impl core::fmt::Display for DecodeError {
    fn fmt(&self, f: &mut core::fmt::Formatter<'_>) -> core::fmt::Result {
        write!(f, "bad program: {}", self.0)
    }
}

impl std::error::Error for DecodeError {}

impl Program {
    /// A program that evaluates to `base` and runs nothing.
    pub fn constant(base: SurfaceInputs) -> Self {
        Self { base, code: Vec::new(), consts: Vec::new(), outputs: Vec::new(), registers: 0, needs: 0, textures: Vec::new() }
    }

    /// True when nothing varies: use `base` and skip the interpreter.
    pub fn is_constant(&self) -> bool {
        self.code.is_empty() && self.outputs.is_empty()
    }

    /// True when the program writes a field of the subsurface walk.
    pub fn drives_subsurface(&self) -> bool {
        self.outputs.iter().any(|o| Field::SUBSURFACE.contains(&o.field))
    }

    /// The binary form (without `base`), every word below 2^24 except constants.
    pub fn encode(&self) -> Vec<u32> {
        let mut w = Vec::with_capacity(PROGRAM_HEADER_WORDS + self.code.len() * 4 + self.consts.len() + self.outputs.len());
        w.extend_from_slice(&[
            PROGRAM_MAGIC,
            PROGRAM_VERSION,
            self.code.len() as u32,
            self.consts.len() as u32,
            self.outputs.len() as u32,
            self.registers,
            self.needs,
            0,
        ]);
        for i in &self.code {
            w.extend_from_slice(&[i.op as u32 | (i.dst as u32) << 8 | (i.flags as u32) << 16, i.a, i.b, i.c]);
        }
        w.extend(self.consts.iter().map(|c| c.to_bits()));
        w.extend(self.outputs.iter().map(|o| o.field as u32 | (o.reg as u32) << 8));
        w
    }

    /// The binary form for the GPU `tables` buffer: integer words as exact floats, constants as themselves.
    pub fn encode_f32(&self) -> Vec<f32> {
        let words = self.encode();
        let first_const = PROGRAM_HEADER_WORDS + self.code.len() * 4;
        let last_const = first_const + self.consts.len();
        words
            .iter()
            .enumerate()
            .map(|(i, w)| if (first_const..last_const).contains(&i) { f32::from_bits(*w) } else { *w as f32 })
            .collect()
    }

    /// Reads `encode()` output back (with the given base block).
    pub fn decode(words: &[u32], base: SurfaceInputs) -> Result<Program, DecodeError> {
        let bad = |m: &str| DecodeError(m.to_string());
        if words.len() < PROGRAM_HEADER_WORDS || words[0] != PROGRAM_MAGIC {
            return Err(bad("missing header"));
        }
        if words[1] != PROGRAM_VERSION {
            return Err(bad("unknown version"));
        }
        let (n, k, o) = (words[2] as usize, words[3] as usize, words[4] as usize);
        if words.len() != PROGRAM_HEADER_WORDS + n * 4 + k + o {
            return Err(bad("length does not match the header"));
        }
        let mut code = Vec::with_capacity(n);
        for i in 0..n {
            let at = PROGRAM_HEADER_WORDS + i * 4;
            let w0 = words[at];
            let op = Op::from_u8((w0 & 0xff) as u8).ok_or_else(|| bad("unknown opcode"))?;
            code.push(Instr::new(op, (w0 >> 8 & 0xff) as u8, (w0 >> 16 & 0xff) as u8, words[at + 1], words[at + 2], words[at + 3]));
        }
        let c0 = PROGRAM_HEADER_WORDS + n * 4;
        let consts = words[c0..c0 + k].iter().map(|w| f32::from_bits(*w)).collect();
        let mut outputs = Vec::with_capacity(o);
        for w in &words[c0 + k..] {
            let field = Field::from_u8((w & 0xff) as u8).ok_or_else(|| bad("unknown field"))?;
            outputs.push(Output { field, reg: (w >> 8 & 0xff) as u8 });
        }
        let mut textures: Vec<u32> =
            code.iter().filter(|i: &&Instr| matches!(i.op, Op::Tex | Op::TexBox)).map(|i| i.b).collect();
        textures.sort_unstable();
        textures.dedup();
        Ok(Program { base, code, consts, outputs, registers: words[5], needs: words[6], textures })
    }

    /// Checks register numbers, constant ranges and opcodes, so the interpreter never indexes out of range.
    pub fn check(&self) -> Result<(), DecodeError> {
        let bad = |m: String| Err(DecodeError(m));
        let regs = REGISTERS as u32;
        let k = self.consts.len() as u32;
        for (pc, i) in self.code.iter().enumerate() {
            if i.dst as u32 >= regs {
                return bad(format!("instruction {pc} writes register {}", i.dst));
            }
            let reg = |r: u32| r < regs;
            let ok = match i.op {
                Op::Nop => true,
                Op::Const => i.a + 4 <= k,
                Op::Input => (i.a as usize) < MAX_UV_SETS,
                Op::Swizzle | Op::Invert | Op::Luminance | Op::Project => reg(i.a),
                Op::Combine | Op::Lerp | Op::Clamp => reg(i.a) && reg(i.b) && reg(i.c),
                Op::Add | Op::Sub | Op::Mul | Op::Div | Op::Min | Op::Max | Op::Pow | Op::NormalMap | Op::Bump => {
                    reg(i.a) && reg(i.b)
                }
                Op::Ramp => reg(i.a) && i.b < k && i.b + 1 + 5 * self.consts[i.b as usize].max(0.0) as u32 <= k,
                Op::Xform2 => reg(i.a) && i.b + 6 <= k,
                Op::Tex => reg(i.a) && i.c + 4 <= k,
                Op::Label => reg(i.a) && reg(i.c) && i.b + 12 <= k,
                Op::TexBox => reg(i.a) && i.c + 11 <= k,
                Op::Proc => {
                    i.a < k && {
                        let n = self.consts[i.a as usize].max(0.0) as u32;
                        i.a + 1 + n <= k && (0..n).all(|j| reg(self.consts[(i.a + 1 + j) as usize] as u32))
                    }
                }
            };
            if !ok {
                return bad(format!("instruction {pc} ({}) has an operand out of range", i.op.name()));
            }
        }
        if let Some(o) = self.outputs.iter().find(|o| o.reg as u32 >= regs) {
            return bad(format!("output {} reads register {}", o.field.name(), o.reg));
        }
        Ok(())
    }

    /// Readable listing, one instruction per line.
    pub fn disassemble(&self) -> String {
        let mut s = String::new();
        for (pc, i) in self.code.iter().enumerate() {
            let _ = writeln!(s, "{pc:3} {:<9} r{} f{} {} {} {}", i.op.name(), i.dst, i.flags, i.a, i.b, i.c);
        }
        for o in &self.outputs {
            let _ = writeln!(s, "    out {} <- r{}", o.field.name(), o.reg);
        }
        if !self.consts.is_empty() {
            let _ = writeln!(s, "    consts {:?}", self.consts);
        }
        s
    }
}
