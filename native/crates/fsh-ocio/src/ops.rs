use std::fmt;
use std::sync::Arc;

use crate::lut::{Lut1d, Lut3d};
use crate::transform::NegativeStyle;

/// A per-pixel function for the operations that are not matrices, curves or LUTs.
pub type PixelFn = Arc<dyn Fn([f32; 3]) -> [f32; 3] + Send + Sync>;

/// How a 3D LUT is sampled.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Sample3d {
    Nearest,
    Trilinear,
    Tetrahedral,
}

/// One compiled operation of a processor.
#[derive(Clone)]
pub enum Op {
    Matrix { m: [[f32; 3]; 3], offset: [f32; 3] },
    Power { exp: [f32; 3], style: NegativeStyle },
    MonCurve { decode: bool, p: [MonCurve; 3], mirror: bool },
    LogAffine { encode: bool, p: [LogCurve; 3] },
    Cdl { slope: [f32; 3], offset: [f32; 3], power: [f32; 3], sat: f32, luma: [f32; 3], clamp: bool, inverse: bool },
    Range { scale: f32, offset: f32, lo: f32, hi: f32 },
    Lut1d { lut: Arc<Lut1d>, inverse: bool, nearest: bool },
    Lut3d { lut: Arc<Lut3d>, sample: Sample3d },
    Func(&'static str, PixelFn),
}

impl fmt::Debug for Op {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Op::Matrix { m, offset } => write!(f, "Matrix({m:?}, {offset:?})"),
            Op::Power { exp, style } => write!(f, "Power({exp:?}, {style:?})"),
            Op::MonCurve { decode, .. } => write!(f, "MonCurve(decode: {decode})"),
            Op::LogAffine { encode, .. } => write!(f, "LogAffine(encode: {encode})"),
            Op::Cdl { inverse, .. } => write!(f, "Cdl(inverse: {inverse})"),
            Op::Range { scale, offset, lo, hi } => write!(f, "Range({scale}, {offset}, {lo}..{hi})"),
            Op::Lut1d { lut, inverse, .. } => write!(f, "Lut1d({}, inverse: {inverse})", lut.size),
            Op::Lut3d { lut, sample } => write!(f, "Lut3d({}, {sample:?})", lut.size),
            Op::Func(name, _) => write!(f, "{name}"),
        }
    }
}

/// The monitor curve `((x + o) / (1 + o))^g` with a linear toe joined in value and slope.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct MonCurve {
    pub gamma: f32,
    pub offset: f32,
    pub break_enc: f32,
    pub break_lin: f32,
    pub slope: f32,
}

impl MonCurve {
    pub fn new(gamma: f64, offset: f64) -> Self {
        let g = gamma.max(1.000_001);
        let o = offset.max(1e-12);
        let break_enc = o / (g - 1.0);
        let break_lin = (o * g / ((g - 1.0) * (1.0 + o))).powf(g);
        let slope = break_lin / break_enc;
        Self { gamma: g as f32, offset: o as f32, break_enc: break_enc as f32, break_lin: break_lin as f32, slope: slope as f32 }
    }

    #[inline]
    fn decode(&self, x: f32) -> f32 {
        if x >= self.break_enc {
            ((x + self.offset) / (1.0 + self.offset)).powf(self.gamma)
        } else {
            x * self.slope
        }
    }

    #[inline]
    fn encode(&self, y: f32) -> f32 {
        if y >= self.break_lin {
            (1.0 + self.offset) * y.powf(1.0 / self.gamma) - self.offset
        } else {
            y / self.slope
        }
    }
}

/// `log_slope * log_base(lin_slope * x + lin_offset) + log_offset`, with an optional linear segment below a break.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LogCurve {
    pub inv_ln_base: f32,
    pub ln_base: f32,
    pub log_slope: f32,
    pub log_offset: f32,
    pub lin_slope: f32,
    pub lin_offset: f32,
    pub camera: Option<(f32, f32, f32, f32)>,
}

impl LogCurve {
    #[inline]
    fn encode(&self, x: f32) -> f32 {
        if let Some((lin_break, slope, offset, _)) = self.camera {
            if x <= lin_break {
                return slope * x + offset;
            }
        }
        let v = (self.lin_slope * x + self.lin_offset).max(f32::MIN_POSITIVE);
        self.log_slope * v.ln() * self.inv_ln_base + self.log_offset
    }

    #[inline]
    fn decode(&self, y: f32) -> f32 {
        if let Some((_, slope, offset, log_break)) = self.camera {
            if y <= log_break {
                return (y - offset) / slope;
            }
        }
        (((y - self.log_offset) / self.log_slope * self.ln_base).exp() - self.lin_offset) / self.lin_slope
    }
}

#[inline]
fn power(x: f32, e: f32, style: NegativeStyle) -> f32 {
    match style {
        NegativeStyle::Clamp | NegativeStyle::Linear => x.max(0.0).powf(e),
        NegativeStyle::Mirror => {
            if x < 0.0 {
                -(-x).powf(e)
            } else {
                x.powf(e)
            }
        }
        NegativeStyle::PassThru => {
            if x < 0.0 {
                x
            } else {
                x.powf(e)
            }
        }
    }
}

impl Op {
    /// Applies the operation to every pixel of `px`.
    pub fn apply(&self, px: &mut [[f32; 3]]) {
        match self {
            Op::Matrix { m, offset } => {
                for p in px {
                    let [r, g, b] = *p;
                    *p = [
                        m[0][0] * r + m[0][1] * g + m[0][2] * b + offset[0],
                        m[1][0] * r + m[1][1] * g + m[1][2] * b + offset[1],
                        m[2][0] * r + m[2][1] * g + m[2][2] * b + offset[2],
                    ];
                }
            }
            Op::Power { exp, style } => {
                for p in px {
                    for c in 0..3 {
                        p[c] = power(p[c], exp[c], *style);
                    }
                }
            }
            Op::MonCurve { decode, p: curves, mirror } => {
                for p in px {
                    for c in 0..3 {
                        let x = p[c];
                        let (sign, a) = if *mirror && x < 0.0 { (-1.0, -x) } else { (1.0, x) };
                        let y = if *decode { curves[c].decode(a) } else { curves[c].encode(a) };
                        p[c] = sign * y;
                    }
                }
            }
            Op::LogAffine { encode, p: curves } => {
                for p in px {
                    for c in 0..3 {
                        p[c] = if *encode { curves[c].encode(p[c]) } else { curves[c].decode(p[c]) };
                    }
                }
            }
            Op::Cdl { slope, offset, power: pw, sat, luma, clamp, inverse } => {
                for p in px {
                    *p = cdl(*p, slope, offset, pw, *sat, luma, *clamp, *inverse);
                }
            }
            Op::Range { scale, offset, lo, hi } => {
                for p in px {
                    for v in p.iter_mut() {
                        *v = (*v * scale + offset).max(*lo).min(*hi);
                    }
                }
            }
            Op::Lut1d { lut, inverse, nearest } => {
                for p in px {
                    for (c, v) in p.iter_mut().enumerate() {
                        *v = if *inverse { lut.eval_inverse(c, *v) } else { lut.eval(c, *v, *nearest) };
                    }
                }
            }
            Op::Lut3d { lut, sample } => {
                for p in px {
                    *p = match sample {
                        Sample3d::Nearest => lut.nearest(*p),
                        Sample3d::Trilinear => lut.trilinear(*p),
                        Sample3d::Tetrahedral => lut.tetrahedral(*p),
                    };
                }
            }
            Op::Func(_, f) => {
                for p in px {
                    *p = f(*p);
                }
            }
        }
    }
}

#[allow(clippy::too_many_arguments)]
#[inline]
fn cdl(
    p: [f32; 3],
    slope: &[f32; 3],
    offset: &[f32; 3],
    pw: &[f32; 3],
    sat: f32,
    luma: &[f32; 3],
    clamp: bool,
    inverse: bool,
) -> [f32; 3] {
    let cl = |v: f32| if clamp { v.clamp(0.0, 1.0) } else { v };
    let pow = |v: f32, e: f32| if v < 0.0 { if clamp { 0.0 } else { v } } else { v.powf(e) };
    let mut o = p;
    if !inverse {
        for c in 0..3 {
            o[c] = pow(cl(o[c] * slope[c] + offset[c]), pw[c]);
        }
        let y = luma[0] * o[0] + luma[1] * o[1] + luma[2] * o[2];
        for v in &mut o {
            *v = cl(y + sat * (*v - y));
        }
    } else {
        for v in &mut o {
            *v = cl(*v);
        }
        let y = luma[0] * o[0] + luma[1] * o[1] + luma[2] * o[2];
        let inv_sat = if sat != 0.0 { 1.0 / sat } else { 0.0 };
        for c in 0..3 {
            let s = cl(y + inv_sat * (o[c] - y));
            let d = pow(s, 1.0 / pw[c]);
            o[c] = (d - offset[c]) / slope[c];
        }
    }
    o
}
