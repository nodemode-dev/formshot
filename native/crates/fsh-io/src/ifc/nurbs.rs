use super::math::P3;

const MAX_CONTROL: usize = 4096;

/// Full knot vector from distinct knots and their multiplicities, checked against the control point count.
pub(crate) fn knots(values: &[f64], mults: &[i64], degree: usize, count: usize) -> Option<Vec<f64>> {
    if values.len() != mults.len() || degree == 0 || degree > 12 || count <= degree || count > MAX_CONTROL {
        return None;
    }
    let mut out = Vec::new();
    for (v, &m) in values.iter().zip(mults) {
        if !(1..=16).contains(&m) || !v.is_finite() {
            return None;
        }
        out.extend(std::iter::repeat_n(*v, m as usize));
    }
    if out.len() != count + degree + 1 || out.windows(2).any(|w| w[1] < w[0]) {
        return None;
    }
    Some(out)
}

fn span(k: &[f64], p: usize, n: usize, u: f64) -> usize {
    if u >= k[n + 1] {
        return n;
    }
    let mut s = p;
    while s < n && u >= k[s + 1] {
        s += 1;
    }
    s
}

fn basis(k: &[f64], p: usize, s: usize, u: f64) -> Vec<f64> {
    let mut n = vec![0.0; p + 1];
    let mut left = vec![0.0; p + 1];
    let mut right = vec![0.0; p + 1];
    n[0] = 1.0;
    for j in 1..=p {
        left[j] = u - k[s + 1 - j];
        right[j] = k[s + j] - u;
        let mut saved = 0.0;
        for r in 0..j {
            let d = right[r + 1] + left[j - r];
            let t = if d.abs() > 1e-300 { n[r] / d } else { 0.0 };
            n[r] = saved + right[r + 1] * t;
            saved = left[j - r] * t;
        }
        n[j] = saved;
    }
    n
}

/// Point on a (rational) B-spline curve; `w` empty for a polynomial curve.
pub(crate) fn curve_at(ctrl: &[P3], w: &[f64], p: usize, k: &[f64], u: f64) -> P3 {
    let n = ctrl.len() - 1;
    let s = span(k, p, n, u);
    let b = basis(k, p, s, u);
    let mut acc = [0.0; 4];
    for (j, bj) in b.iter().enumerate() {
        let i = s - p + j;
        let wi = w.get(i).copied().unwrap_or(1.0);
        let c = ctrl[i];
        acc[0] += bj * wi * c[0];
        acc[1] += bj * wi * c[1];
        acc[2] += bj * wi * c[2];
        acc[3] += bj * wi;
    }
    if acc[3].abs() < 1e-300 {
        return ctrl[s];
    }
    [acc[0] / acc[3], acc[1] / acc[3], acc[2] / acc[3]]
}

/// Samples a curve over its whole knot range.
pub(crate) fn sample_curve(ctrl: &[P3], w: &[f64], p: usize, k: &[f64], steps: usize) -> Vec<P3> {
    let (a, b) = (k[p], k[ctrl.len()]);
    (0..=steps).map(|i| curve_at(ctrl, w, p, k, a + (b - a) * i as f64 / steps as f64)).collect()
}

/// A grid of points over a (rational) B-spline surface: `nu + 1` by `nv + 1`, rows along u.
#[allow(clippy::too_many_arguments)]
pub(crate) fn sample_surface(
    ctrl: &[Vec<P3>],
    w: &[Vec<f64>],
    pu: usize,
    pv: usize,
    ku: &[f64],
    kv: &[f64],
    nu: usize,
    nv: usize,
) -> Vec<P3> {
    let (cu, cv) = (ctrl.len(), ctrl[0].len());
    let (u0, u1) = (ku[pu], ku[cu]);
    let (v0, v1) = (kv[pv], kv[cv]);
    let mut out = Vec::with_capacity((nu + 1) * (nv + 1));
    for i in 0..=nu {
        let u = u0 + (u1 - u0) * i as f64 / nu as f64;
        let su = span(ku, pu, cu - 1, u);
        let bu = basis(ku, pu, su, u);
        for j in 0..=nv {
            let v = v0 + (v1 - v0) * j as f64 / nv as f64;
            let sv = span(kv, pv, cv - 1, v);
            let bv = basis(kv, pv, sv, v);
            let mut acc = [0.0; 4];
            for (a, ba) in bu.iter().enumerate() {
                let ii = su - pu + a;
                for (b, bb) in bv.iter().enumerate() {
                    let jj = sv - pv + b;
                    let wt = w.get(ii).and_then(|r| r.get(jj)).copied().unwrap_or(1.0);
                    let c = ctrl[ii][jj];
                    let f = ba * bb * wt;
                    acc[0] += f * c[0];
                    acc[1] += f * c[1];
                    acc[2] += f * c[2];
                    acc[3] += f;
                }
            }
            out.push(if acc[3].abs() > 1e-300 { [acc[0] / acc[3], acc[1] / acc[3], acc[2] / acc[3]] } else { ctrl[0][0] });
        }
    }
    out
}
