//! Interpolation between keys: step, linear, smooth (monotone cubic Hermite with Fritsch-Butland tangents, flat at
//! the first and last key) and ease (a cubic stopping at both keys); rotations slerp, with smooth motion spread over
//! the turned angle.

use super::{Interpolation, Key, KeyValue, ValueKind};
use fsh_core::Quat;

fn hermite(y0: f32, y1: f32, m0: f32, m1: f32, h: f32, u: f32) -> f32 {
    let u2 = u * u;
    let u3 = u2 * u;
    (2.0 * u3 - 3.0 * u2 + 1.0) * y0 + (u3 - 2.0 * u2 + u) * h * m0 + (-2.0 * u3 + 3.0 * u2) * y1 + (u3 - u2) * h * m1
}

fn ease(u: f32) -> f32 {
    u * u * (3.0 - 2.0 * u)
}

/// Fritsch-Butland tangent at point `k` of the series `(t, y)`: zero at the ends and at local extremes, else the
/// weighted harmonic mean of the neighbouring slopes, which keeps each piece monotone.
fn tangent(t: &[f32], y: &[f32], k: usize) -> f32 {
    let n = t.len();
    if k == 0 || k + 1 >= n {
        return 0.0;
    }
    let h0 = t[k] - t[k - 1];
    let h1 = t[k + 1] - t[k];
    if h0 <= 0.0 || h1 <= 0.0 {
        return 0.0;
    }
    let d0 = (y[k] - y[k - 1]) / h0;
    let d1 = (y[k + 1] - y[k]) / h1;
    if d0 * d1 <= 0.0 {
        return 0.0;
    }
    let w0 = 2.0 * h1 + h0;
    let w1 = h1 + 2.0 * h0;
    (w0 + w1) / (w0 / d0 + w1 / d1)
}

fn smooth_series(t: &[f32], y: &[f32], i: usize, u: f32) -> f32 {
    let h = t[i + 1] - t[i];
    hermite(y[i], y[i + 1], tangent(t, y, i), tangent(t, y, i + 1), h, u)
}

fn as_quat(v: &KeyValue) -> Quat {
    match v.0.as_slice() {
        [x, y, z, w] => Quat::new(*x, *y, *z, *w).normalize(),
        _ => Quat::IDENTITY,
    }
}

fn angle(a: Quat, b: Quat) -> f32 {
    2.0 * fsh_core::math::safe_acos(a.dot(b).abs().min(1.0))
}

/// Where `time` falls: before the first key, after the last, or in the piece starting at key `i` at fraction `u`.
enum Place {
    Hold(usize),
    Piece(usize, f32),
}

fn place(keys: &[Key], time: f32) -> Place {
    let last = keys.len() - 1;
    if time.is_nan() || time <= keys[0].time {
        return Place::Hold(0);
    }
    if time >= keys[last].time {
        return Place::Hold(last);
    }
    let i = keys.partition_point(|k| k.time <= time).saturating_sub(1).min(last - 1);
    let h = keys[i + 1].time - keys[i].time;
    let u = if h > 0.0 { ((time - keys[i].time) / h).clamp(0.0, 1.0) } else { 0.0 };
    Place::Piece(i, u)
}

/// The value of a sorted key list at `time`; values outside the keyed range hold the first or last key. `None` when
/// there are no keys.
pub(crate) fn sample(keys: &[Key], kind: ValueKind, time: f32) -> Option<KeyValue> {
    if keys.is_empty() {
        return None;
    }
    let (i, u) = match place(keys, time) {
        Place::Hold(k) => return Some(keys[k].value.clone()),
        Place::Piece(i, u) => (i, u),
    };
    let how = keys[i].interpolation;
    if how == Interpolation::Step || kind == ValueKind::Switch {
        return Some(keys[i].value.clone());
    }
    if kind == ValueKind::Rotation {
        return Some(sample_rotation(keys, i, u, how));
    }
    let a = &keys[i].value.0;
    let b = &keys[i + 1].value.0;
    let n = a.len().min(b.len());
    let out = match how {
        Interpolation::Linear => (0..n).map(|c| a[c] + (b[c] - a[c]) * u).collect(),
        Interpolation::Ease => {
            let e = ease(u);
            (0..n).map(|c| a[c] + (b[c] - a[c]) * e).collect()
        }
        _ => {
            let t: Vec<f32> = keys.iter().map(|k| k.time).collect();
            (0..n)
                .map(|c| {
                    let y: Vec<f32> = keys.iter().map(|k| k.value.0.get(c).copied().unwrap_or(0.0)).collect();
                    smooth_series(&t, &y, i, u)
                })
                .collect()
        }
    };
    Some(KeyValue(out))
}

fn sample_rotation(keys: &[Key], i: usize, u: f32, how: Interpolation) -> KeyValue {
    let a = as_quat(&keys[i].value);
    let b = as_quat(&keys[i + 1].value);
    let f = match how {
        Interpolation::Linear => u,
        Interpolation::Ease => ease(u),
        _ => {
            let t: Vec<f32> = keys.iter().map(|k| k.time).collect();
            let mut s = Vec::with_capacity(keys.len());
            let mut acc = 0.0;
            for (k, key) in keys.iter().enumerate() {
                if k > 0 {
                    acc += angle(as_quat(&keys[k - 1].value), as_quat(&key.value));
                }
                s.push(acc);
            }
            let span = s[i + 1] - s[i];
            if span > 1.0e-7 { ((smooth_series(&t, &s, i, u) - s[i]) / span).clamp(0.0, 1.0) } else { u }
        }
    };
    let q = a.slerp(b, f);
    KeyValue(vec![q.x, q.y, q.z, q.w])
}
