pub(super) mod ty {
    pub const BOOL: u8 = 1;
    pub const INT: u8 = 3;
    pub const UINT: u8 = 4;
    pub const INT64: u8 = 5;
    pub const HALF: u8 = 7;
    pub const FLOAT: u8 = 8;
    pub const DOUBLE: u8 = 9;
    pub const STRING: u8 = 10;
    pub const TOKEN: u8 = 11;
    pub const ASSET: u8 = 12;
    pub const MATRIX4D: u8 = 15;
    pub const VEC2F: u8 = 20;
    pub const VEC3D: u8 = 23;
    pub const VEC3F: u8 = 24;
    pub const VEC4F: u8 = 28;
    pub const DICTIONARY: u8 = 31;
    pub const TOKEN_LIST_OP: u8 = 32;
    pub const STRING_LIST_OP: u8 = 33;
    pub const PATH_LIST_OP: u8 = 34;
    pub const REFERENCE_LIST_OP: u8 = 35;
    pub const INT_LIST_OP: u8 = 36;
    pub const INT64_LIST_OP: u8 = 37;
    pub const UINT_LIST_OP: u8 = 38;
    pub const UINT64_LIST_OP: u8 = 39;
    pub const PATH_VECTOR: u8 = 40;
    pub const TOKEN_VECTOR: u8 = 41;
    pub const SPECIFIER: u8 = 42;
    pub const PERMISSION: u8 = 43;
    pub const VARIABILITY: u8 = 44;
    pub const VARIANT_SELECTION_MAP: u8 = 45;
    pub const TIME_SAMPLES: u8 = 46;
    pub const PAYLOAD: u8 = 47;
    pub const DOUBLE_VECTOR: u8 = 48;
    pub const LAYER_OFFSET_VECTOR: u8 = 49;
    pub const STRING_VECTOR: u8 = 50;
    pub const VALUE_BLOCK: u8 = 51;
    pub const VALUE: u8 = 52;
    pub const UNREGISTERED_VALUE: u8 = 53;
    pub const PAYLOAD_LIST_OP: u8 = 55;
    pub const PATH_EXPRESSION: u8 = 57;
}

pub(super) mod spec {
    pub const ATTRIBUTE: u32 = 1;
    pub const PRIM: u32 = 6;
    pub const PSEUDO_ROOT: u32 = 7;
    pub const RELATIONSHIP: u32 = 8;
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Num {
    Bool,
    U8,
    I32,
    U32,
    I64,
    U64,
    F16,
    F32,
    F64,
}

impl Num {
    pub(super) fn size(self) -> usize {
        match self {
            Num::Bool | Num::U8 => 1,
            Num::F16 => 2,
            Num::I32 | Num::U32 | Num::F32 => 4,
            Num::I64 | Num::U64 | Num::F64 => 8,
        }
    }

    pub(super) fn is_int(self) -> bool {
        !matches!(self, Num::F16 | Num::F32 | Num::F64)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Shape {
    Scalar,
    Vector,
    Matrix(usize),
    Quat,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct Elem {
    pub id: u8,
    pub num: Num,
    pub dim: usize,
    pub shape: Shape,
}

pub(super) fn elem(id: u8) -> Option<Elem> {
    use Num::*;
    use Shape::*;
    let (num, dim, shape) = match id {
        1 => (Bool, 1, Scalar),
        2 => (U8, 1, Scalar),
        3 => (I32, 1, Scalar),
        4 => (U32, 1, Scalar),
        5 => (I64, 1, Scalar),
        6 => (U64, 1, Scalar),
        7 => (F16, 1, Scalar),
        8 => (F32, 1, Scalar),
        9 | 56 => (F64, 1, Scalar),
        13 => (F64, 4, Matrix(2)),
        14 => (F64, 9, Matrix(3)),
        15 => (F64, 16, Matrix(4)),
        16 => (F64, 4, Quat),
        17 => (F32, 4, Quat),
        18 => (F16, 4, Quat),
        19 => (F64, 2, Vector),
        20 => (F32, 2, Vector),
        21 => (F16, 2, Vector),
        22 => (I32, 2, Vector),
        23 => (F64, 3, Vector),
        24 => (F32, 3, Vector),
        25 => (F16, 3, Vector),
        26 => (I32, 3, Vector),
        27 => (F64, 4, Vector),
        28 => (F32, 4, Vector),
        29 => (F16, 4, Vector),
        30 => (I32, 4, Vector),
        _ => return None,
    };
    Some(Elem { id, num, dim, shape })
}

pub(super) fn type_of_name(name: &str) -> Option<(u8, bool)> {
    let (base, array) = match name.strip_suffix("[]") {
        Some(b) => (b, true),
        None => (name, false),
    };
    let id = match base {
        "bool" => 1,
        "uchar" => 2,
        "int" => 3,
        "uint" => 4,
        "int64" => 5,
        "uint64" => 6,
        "half" => 7,
        "float" => 8,
        "double" => 9,
        "timecode" => 56,
        "string" => 10,
        "token" => 11,
        "asset" => 12,
        "matrix2d" => 13,
        "matrix3d" => 14,
        "matrix4d" | "frame4d" => 15,
        "quatd" => 16,
        "quatf" => 17,
        "quath" => 18,
        "double2" | "texCoord2d" => 19,
        "float2" | "texCoord2f" => 20,
        "half2" | "texCoord2h" => 21,
        "int2" => 22,
        "double3" | "point3d" | "normal3d" | "vector3d" | "color3d" | "texCoord3d" => 23,
        "float3" | "point3f" | "normal3f" | "vector3f" | "color3f" | "texCoord3f" => 24,
        "half3" | "point3h" | "normal3h" | "vector3h" | "color3h" | "texCoord3h" => 25,
        "int3" => 26,
        "double4" | "color4d" => 27,
        "float4" | "color4f" => 28,
        "half4" | "color4h" => 29,
        "int4" => 30,
        "dictionary" if !array => 31,
        _ => return None,
    };
    Some((id, array))
}

pub(super) fn f32_to_half(v: f32) -> u16 {
    let x = v.to_bits();
    let sign = ((x >> 16) & 0x8000) as u16;
    let exp = ((x >> 23) & 0xff) as i32;
    let man = x & 0x7f_ffff;
    if exp == 255 {
        return sign | 0x7c00 | if man != 0 { 0x200 | (man >> 13) as u16 } else { 0 };
    }
    let e = exp - 112;
    if e >= 31 {
        return sign | 0x7c00;
    }
    if e <= 0 {
        if e < -10 {
            return sign;
        }
        let m = man | 0x80_0000;
        let shift = (14 - e) as u32;
        let half = m >> shift;
        let rem = m & ((1 << shift) - 1);
        let mid = 1 << (shift - 1);
        let r = if rem > mid || (rem == mid && half & 1 == 1) { half + 1 } else { half };
        return sign | r as u16;
    }
    let half = ((e as u32) << 10) | (man >> 13);
    let rem = man & 0x1fff;
    let r = if rem > 0x1000 || (rem == 0x1000 && half & 1 == 1) { half + 1 } else { half };
    sign | r.min(0x7c00) as u16
}

const RENAMED: [(&str, &str); 4] = [
    ("doc", "documentation"),
    ("inherits", "inheritPaths"),
    ("variantSets", "variantSetNames"),
    ("variants", "variantSelection"),
];

pub(super) fn field_name(stage_name: &str) -> &str {
    RENAMED.iter().find(|r| r.0 == stage_name).map_or(stage_name, |r| r.1)
}

pub(super) fn stage_name(field: &str) -> &str {
    RENAMED.iter().find(|r| r.1 == field).map_or(field, |r| r.0)
}
