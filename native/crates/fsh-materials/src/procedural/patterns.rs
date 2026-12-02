use super::common::{aa, footprint, lerp, mix3, mode, num, position, splat, V4};
use std::f32::consts::TAU;

const CHECKER_OFFSET: f32 = 1.0e-4;

pub(super) fn checker(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let p = position(v, scale);
    let i = p.map(|x| (x + CHECKER_OFFSET).floor() as i32);
    let parity = i[0].wrapping_add(i[1]).wrapping_add(i[2]) & 1;
    let pick = if parity == 0 { 1.0 } else { 0.0 };
    let fac = lerp(0.5, pick, aa(footprint(v) * scale.abs()));
    if output == 1 {
        splat(fac)
    } else {
        mix3(at(3), at(2), fac)
    }
}

pub(super) fn gradient(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let p = position(v, 1.0);
    let w = footprint(v);
    let value = match mode(at(1)[1], 3) {
        1 => {
            let x = p[0].clamp(0.0, 1.0);
            x * x
        }
        2 => {
            let r = (p[0] * p[0] + p[1] * p[1]).sqrt();
            if r > 0.0 {
                let angle = p[1].atan2(p[0]) / TAU + 0.5;
                lerp(0.5, angle, aa(w / (TAU * r)))
            } else {
                0.5
            }
        }
        3 => (1.0 - (p[0] * p[0] + p[1] * p[1] + p[2] * p[2]).sqrt()).max(0.0),
        _ => p[0].clamp(0.0, 1.0),
    };
    if output == 1 {
        [value, value, value, 1.0]
    } else {
        splat(value)
    }
}
