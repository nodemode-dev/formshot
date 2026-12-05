/// A sparse matrix stored by rows.
#[derive(Clone, Debug, Default)]
pub(crate) struct Sparse {
    pub(crate) cols: usize,
    start: Vec<u32>,
    col: Vec<u32>,
    val: Vec<f64>,
}

impl Sparse {
    pub(crate) fn new(cols: usize) -> Self {
        Sparse { cols, start: vec![0], col: Vec::new(), val: Vec::new() }
    }

    pub(crate) fn push_row(&mut self, entries: &[(usize, f64)]) {
        for &(c, v) in entries {
            if v != 0.0 {
                self.col.push(c as u32);
                self.val.push(v);
            }
        }
        self.start.push(self.col.len() as u32);
    }

    pub(crate) fn rows(&self) -> usize {
        self.start.len() - 1
    }

    fn row(&self, r: usize) -> impl Iterator<Item = (usize, f64)> + '_ {
        let (a, b) = (self.start[r] as usize, self.start[r + 1] as usize);
        self.col[a..b].iter().zip(&self.val[a..b]).map(|(&c, &v)| (c as usize, v))
    }

    fn times(&self, x: &[f64], out: &mut [f64]) {
        for (r, o) in out.iter_mut().enumerate() {
            *o = self.row(r).map(|(c, v)| v * x[c]).sum();
        }
    }

    fn times_transposed(&self, y: &[f64], free: &[bool], out: &mut [f64]) {
        out.iter_mut().for_each(|o| *o = 0.0);
        for (r, &yr) in y.iter().enumerate() {
            if yr == 0.0 {
                continue;
            }
            for (c, v) in self.row(r) {
                out[c] += v * yr;
            }
        }
        for (o, &f) in out.iter_mut().zip(free) {
            if !f {
                *o = 0.0;
            }
        }
    }
}

fn dot(a: &[f64], b: &[f64]) -> f64 {
    a.iter().zip(b).map(|(x, y)| x * y).sum()
}

/// Least squares `min |A x - rhs|` over the entries of `x` marked free (the others stay as given), by conjugate
/// gradients on the normal equations with a Jacobi preconditioner (CGLS). `x` holds the starting guess. Returns the
/// iterations run.
pub(crate) fn least_squares(a: &Sparse, rhs: &[f64], free: &[bool], x: &mut [f64], max_iter: usize, tol: f64) -> usize {
    let n = a.cols;
    let mut diag = vec![0.0; n];
    for r in 0..a.rows() {
        for (c, v) in a.row(r) {
            diag[c] += v * v;
        }
    }
    let inv: Vec<f64> = diag.iter().zip(free).map(|(&d, &f)| if f && d > 0.0 { 1.0 / d } else { 0.0 }).collect();
    let mut ax = vec![0.0; a.rows()];
    a.times(x, &mut ax);
    let mut r: Vec<f64> = rhs.iter().zip(&ax).map(|(b, y)| b - y).collect();
    let mut s = vec![0.0; n];
    a.times_transposed(&r, free, &mut s);
    let mut z: Vec<f64> = s.iter().zip(&inv).map(|(a, b)| a * b).collect();
    let mut p = z.clone();
    let mut gamma = dot(&s, &z);
    let start = gamma.sqrt();
    if !crate::above(start, 0.0) {
        return 0;
    }
    let mut q = vec![0.0; a.rows()];
    let mut it = 0;
    while it < max_iter {
        it += 1;
        a.times(&p, &mut q);
        let qq = dot(&q, &q);
        if !crate::above(qq, 0.0) {
            break;
        }
        let alpha = gamma / qq;
        for (xi, pi) in x.iter_mut().zip(&p) {
            *xi += alpha * pi;
        }
        for (ri, qi) in r.iter_mut().zip(&q) {
            *ri -= alpha * qi;
        }
        a.times_transposed(&r, free, &mut s);
        for ((zi, si), ii) in z.iter_mut().zip(&s).zip(&inv) {
            *zi = si * ii;
        }
        let next = dot(&s, &z);
        if next.sqrt() <= tol * start {
            break;
        }
        let beta = next / gamma;
        for (pi, zi) in p.iter_mut().zip(&z) {
            *pi = zi + beta * *pi;
        }
        gamma = next;
    }
    it
}

/// A symmetric matrix kept as rows of `(column, value)` for conjugate gradients.
#[derive(Clone, Debug)]
pub(crate) struct Symmetric {
    rows: Vec<Vec<(u32, f64)>>,
}

impl Symmetric {
    pub(crate) fn new(n: usize) -> Self {
        Symmetric { rows: vec![Vec::new(); n] }
    }

    pub(crate) fn add(&mut self, i: usize, j: usize, v: f64) {
        let row = &mut self.rows[i];
        match row.iter_mut().find(|(c, _)| *c as usize == j) {
            Some(e) => e.1 += v,
            None => row.push((j as u32, v)),
        }
    }

    fn times(&self, x: &[f64], free: &[bool], out: &mut [f64]) {
        for (i, o) in out.iter_mut().enumerate() {
            *o = if free[i] { self.rows[i].iter().filter(|(c, _)| free[*c as usize]).map(|&(c, v)| v * x[c as usize]).sum() } else { 0.0 };
        }
    }
}

/// Solves `M x = b` for the free entries of `x` with the fixed entries moved to the right side, by Jacobi
/// preconditioned conjugate gradients from the guess in `x`. Returns the iterations run.
pub(crate) fn solve_spd(m: &Symmetric, b: &[f64], free: &[bool], x: &mut [f64], max_iter: usize, tol: f64) -> usize {
    let n = b.len();
    let mut rhs = b.to_vec();
    for i in 0..n {
        if !free[i] {
            rhs[i] = 0.0;
            continue;
        }
        for &(c, v) in &m.rows[i] {
            if !free[c as usize] {
                rhs[i] -= v * x[c as usize];
            }
        }
    }
    let inv: Vec<f64> = (0..n)
        .map(|i| {
            let d: f64 = m.rows[i].iter().filter(|(c, _)| *c as usize == i).map(|e| e.1).sum();
            if free[i] && d > 0.0 {
                1.0 / d
            } else {
                0.0
            }
        })
        .collect();
    let mut ax = vec![0.0; n];
    m.times(x, free, &mut ax);
    let mut r: Vec<f64> = (0..n).map(|i| if free[i] { rhs[i] - ax[i] } else { 0.0 }).collect();
    let mut z: Vec<f64> = r.iter().zip(&inv).map(|(a, b)| a * b).collect();
    let mut p = z.clone();
    let mut rz = dot(&r, &z);
    let start = dot(&rhs, &rhs).sqrt().max(1e-300);
    let mut q = vec![0.0; n];
    let mut it = 0;
    while it < max_iter && dot(&r, &r).sqrt() > tol * start {
        it += 1;
        m.times(&p, free, &mut q);
        let pq = dot(&p, &q);
        if !crate::above(pq, 0.0) {
            break;
        }
        let alpha = rz / pq;
        for i in 0..n {
            x[i] += alpha * p[i];
            r[i] -= alpha * q[i];
        }
        for i in 0..n {
            z[i] = r[i] * inv[i];
        }
        let next = dot(&r, &z);
        let beta = next / rz;
        for i in 0..n {
            p[i] = z[i] + beta * p[i];
        }
        rz = next;
    }
    it
}
