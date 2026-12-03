use std::sync::Arc;

use crate::colorimetry::{invert, M3};
use crate::ops::Op;

/// A step of a processor while it is being built: matrices stay in double precision so they can be fused.
#[derive(Clone, Debug)]
pub(crate) enum Step {
    Affine { m: M3, offset: [f64; 3] },
    Op(Op),
}

impl Step {
    pub fn inverse_affine(m: &M3, offset: [f64; 3]) -> Option<Step> {
        let mi = invert(m)?;
        let o = crate::colorimetry::apply(&mi, offset);
        Some(Step::Affine { m: mi, offset: [-o[0], -o[1], -o[2]] })
    }
}

fn is_identity(m: &M3, offset: &[f64; 3]) -> bool {
    let unit = m.iter().enumerate().all(|(i, row)| {
        row.iter().enumerate().all(|(j, v)| (v - if i == j { 1.0 } else { 0.0 }).abs() <= 1e-12)
    });
    unit && offset.iter().all(|o| o.abs() <= 1e-12)
}

/// A compiled colour transform: apply it to pixels from any thread. Cloning shares the operations.
#[derive(Clone, Debug)]
pub struct Processor {
    ops: Arc<[Op]>,
}

impl Processor {
    pub(crate) fn from_steps(steps: Vec<Step>) -> Processor {
        let mut ops: Vec<Op> = Vec::new();
        let mut pending: Option<(M3, [f64; 3])> = None;
        let flush = |pending: &mut Option<(M3, [f64; 3])>, ops: &mut Vec<Op>| {
            if let Some((m, o)) = pending.take() {
                if !is_identity(&m, &o) {
                    let mf = m.map(|r| r.map(|v| v as f32));
                    ops.push(Op::Matrix { m: mf, offset: o.map(|v| v as f32) });
                }
            }
        };
        for s in steps {
            match s {
                Step::Affine { m, offset } => {
                    pending = Some(match pending {
                        None => (m, offset),
                        Some((pm, po)) => {
                            let nm = crate::colorimetry::mul(&m, &pm);
                            let t = crate::colorimetry::apply(&m, po);
                            (nm, [t[0] + offset[0], t[1] + offset[1], t[2] + offset[2]])
                        }
                    });
                }
                Step::Op(op) => {
                    flush(&mut pending, &mut ops);
                    ops.push(op);
                }
            }
        }
        flush(&mut pending, &mut ops);
        Processor { ops: ops.into() }
    }

    /// Applies the transform to every pixel in place.
    pub fn apply(&self, rgb: &mut [[f32; 3]]) {
        for chunk in rgb.chunks_mut(512) {
            for op in self.ops.iter() {
                op.apply(chunk);
            }
        }
    }

    /// Applies the transform to one colour.
    pub fn apply_one(&self, rgb: [f32; 3]) -> [f32; 3] {
        let mut px = [rgb];
        self.apply(&mut px);
        px[0]
    }

    /// True when the transform does nothing.
    pub fn is_identity(&self) -> bool {
        self.ops.is_empty()
    }

    /// The compiled operations, for inspection.
    pub fn ops(&self) -> &[Op] {
        &self.ops
    }
}
