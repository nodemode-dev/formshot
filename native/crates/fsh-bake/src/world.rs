use fsh_materials::program::input;
use fsh_materials::{Field, Op, Program, REGISTERS};

fn operands(p: &Program, i: &fsh_materials::Instr) -> Vec<(u32, bool)> {
    match i.op {
        Op::Nop | Op::Const | Op::Input => Vec::new(),
        Op::Swizzle | Op::Invert | Op::Luminance | Op::Project | Op::Ramp | Op::Xform2 | Op::Tex | Op::TexBox => vec![(i.a, false)],
        Op::Combine | Op::Lerp | Op::Clamp => vec![(i.a, false), (i.b, false), (i.c, false)],
        Op::Label => vec![(i.a, false), (i.c, false)],
        Op::Bump => vec![(i.a, true), (i.b, false)],
        Op::Add | Op::Sub | Op::Mul | Op::Div | Op::Min | Op::Max | Op::Pow | Op::NormalMap => vec![(i.a, false), (i.b, false)],
        Op::Proc => {
            let n = p.consts.get(i.a as usize).copied().unwrap_or(0.0).max(0.0) as usize;
            (0..n.min(16)).filter_map(|k| p.consts.get(i.a as usize + 1 + k).map(|r| (*r as u32, false))).collect()
        }
    }
}

/// True when the program's values depend on where the part is placed (world position, world normals or tangents used
/// as data, triplanar maps in world space), so parts sharing a mesh but placed differently need bakes of their own. A
/// world normal only bent by a bump or written as the shading normal does not count: the baked tangent-space normal
/// does not change with a rigid placement.
pub fn reads_world(p: &Program) -> bool {
    let mut normal_reg = [false; REGISTERS];
    for i in &p.code {
        for (r, bump_base) in operands(p, i) {
            if normal_reg.get(r as usize).copied().unwrap_or(false) && !bump_base {
                return true;
            }
        }
        match i.op {
            Op::Input => match i.flags & 15 {
                input::POSITION | input::GEOMETRIC_NORMAL | input::TANGENT => return true,
                _ => {}
            },
            Op::TexBox if i.flags & 16 != 0 => return true,
            _ => {}
        }
        if let Some(f) = normal_reg.get_mut(i.dst as usize) {
            *f = i.op == Op::Input && i.flags & 15 == input::NORMAL;
        }
    }
    p.outputs.iter().any(|o| o.field != Field::Normal && normal_reg.get(o.reg as usize).copied().unwrap_or(false))
}
