use fsh_core::{Aabb, Vec3};
use rayon::prelude::*;

const BINS: usize = 16;
const SAH_DEPTH_LIMIT: u32 = 48;
const PAR_SPLIT: usize = 4096;
const PAR_PASS: usize = 1 << 16;
const PAR_CHUNK: usize = 1 << 14;
pub(crate) const STACK: usize = 96;

#[derive(Clone, Copy, Debug, PartialEq)]
#[repr(C, align(32))]
pub(crate) struct Node {
    pub min: [f32; 3],
    pub data: u32,
    pub max: [f32; 3],
    pub meta: u32,
}

impl Node {
    fn new(b: &Aabb, data: u32, meta: u32) -> Self {
        Self { min: b.min.to_array(), data, max: b.max.to_array(), meta }
    }

    pub fn set_bounds(&mut self, b: &Aabb) {
        self.min = b.min.to_array();
        self.max = b.max.to_array();
    }

    pub fn bounds(&self) -> Aabb {
        Aabb { min: Vec3::from_array(self.min), max: Vec3::from_array(self.max) }
    }
}

#[derive(Clone, Copy)]
pub(crate) struct PrimRef {
    pub b: Aabb,
    pub c: Vec3,
    pub id: u32,
}

impl PrimRef {
    pub fn new(b: Aabb, id: u32) -> Self {
        Self { b, c: b.centroid(), id }
    }
}

pub(crate) struct Built {
    pub nodes: Vec<Node>,
    pub depth: u32,
}

enum Tree {
    Leaf(Aabb, u32, u32),
    Inner(Aabb, Box<(Tree, Tree)>),
}

#[inline]
fn comp(v: Vec3, axis: usize) -> f32 {
    match axis {
        0 => v.x,
        1 => v.y,
        _ => v.z,
    }
}

fn bounds_seq(refs: &[PrimRef]) -> (Aabb, Aabb) {
    let mut b = Aabb::EMPTY;
    let mut c = Aabb::EMPTY;
    for r in refs {
        b = b.union(&r.b);
        c = c.union_point(r.c);
    }
    (b, c)
}

fn bounds_of(refs: &[PrimRef]) -> (Aabb, Aabb) {
    if refs.len() < PAR_PASS {
        return bounds_seq(refs);
    }
    refs.par_chunks(PAR_CHUNK)
        .map(bounds_seq)
        .reduce(|| (Aabb::EMPTY, Aabb::EMPTY), |a, b| (a.0.union(&b.0), a.1.union(&b.1)))
}

#[derive(Clone, Copy)]
struct Binner {
    lo: [f32; 3],
    scale: [f32; 3],
}

impl Binner {
    #[inline]
    fn bin(&self, c: Vec3, axis: usize) -> usize {
        let f = (comp(c, axis) - self.lo[axis]) * self.scale[axis];
        if f > 0.0 {
            (f as usize).min(BINS - 1)
        } else {
            0
        }
    }
}

#[derive(Clone, Copy)]
struct Bins {
    count: [[u32; BINS]; 3],
    b: [[Aabb; BINS]; 3],
}

impl Bins {
    fn empty() -> Self {
        Self { count: [[0; BINS]; 3], b: [[Aabb::EMPTY; BINS]; 3] }
    }

    fn fill(refs: &[PrimRef], bn: &Binner) -> Self {
        let mut s = Self::empty();
        for r in refs {
            for a in 0..3 {
                let i = bn.bin(r.c, a);
                s.count[a][i] += 1;
                s.b[a][i] = s.b[a][i].union(&r.b);
            }
        }
        s
    }

    fn merge(mut self, o: Self) -> Self {
        for a in 0..3 {
            for i in 0..BINS {
                self.count[a][i] += o.count[a][i];
                self.b[a][i] = self.b[a][i].union(&o.b[a][i]);
            }
        }
        self
    }
}

fn bin_all(refs: &[PrimRef], bn: &Binner) -> Bins {
    if refs.len() < PAR_PASS {
        return Bins::fill(refs, bn);
    }
    refs.par_chunks(PAR_CHUNK).map(|c| Bins::fill(c, bn)).reduce(Bins::empty, Bins::merge)
}

fn partition(refs: &mut [PrimRef], pred: impl Fn(&PrimRef) -> bool) -> usize {
    let mut i = 0;
    let mut j = refs.len();
    while i < j {
        if pred(&refs[i]) {
            i += 1;
        } else {
            j -= 1;
            refs.swap(i, j);
        }
    }
    i
}

fn best_split(refs: &[PrimRef], cb: &Aabb, sa: f32) -> Option<(f32, usize, Binner, usize)> {
    let ext = cb.diagonal();
    let mut bn = Binner { lo: cb.min.to_array(), scale: [0.0; 3] };
    let mut any = false;
    for a in 0..3 {
        let e = comp(ext, a);
        if e > 0.0 && e.is_finite() {
            bn.scale[a] = BINS as f32 / e;
            any = true;
        }
    }
    if !any {
        return None;
    }
    let bins = bin_all(refs, &bn);
    let mut best: Option<(f32, usize, usize)> = None;
    for a in 0..3 {
        if bn.scale[a] == 0.0 {
            continue;
        }
        let mut right_cost = [0.0f32; BINS];
        let mut acc = Aabb::EMPTY;
        let mut n = 0u32;
        for i in (1..BINS).rev() {
            acc = acc.union(&bins.b[a][i]);
            n += bins.count[a][i];
            right_cost[i] = if n > 0 { acc.surface_area() * n as f32 } else { -1.0 };
        }
        let mut acc = Aabb::EMPTY;
        let mut n = 0u32;
        for (s, &rc) in right_cost.iter().enumerate().skip(1) {
            acc = acc.union(&bins.b[a][s - 1]);
            n += bins.count[a][s - 1];
            if n == 0 || rc < 0.0 {
                continue;
            }
            let cost = sa + acc.surface_area() * n as f32 + rc;
            if cost.is_finite() && best.is_none_or(|b| cost < b.0) {
                best = Some((cost, a, s));
            }
        }
    }
    best.map(|(c, a, s)| (c, a, bn, s))
}

fn median_split(refs: &mut [PrimRef], cb: &Aabb) -> usize {
    let axis = cb.max_axis();
    let mid = refs.len() / 2;
    refs.select_nth_unstable_by(mid, |x, y| {
        comp(x.c, axis).total_cmp(&comp(y.c, axis)).then(x.id.cmp(&y.id))
    });
    mid
}

fn split(refs: &mut [PrimRef], offset: u32, depth: u32, max_leaf: usize) -> Tree {
    let (b, cb) = bounds_of(refs);
    let n = refs.len();
    if n <= 1 {
        return Tree::Leaf(b, offset, n as u32);
    }
    let sa = b.surface_area();
    let best = if depth < SAH_DEPTH_LIMIT { best_split(refs, &cb, sa) } else { None };
    let leaf_cost = sa * n as f32;
    if n <= max_leaf && best.is_none_or(|s| s.0 >= leaf_cost) {
        return Tree::Leaf(b, offset, n as u32);
    }
    let mut mid = match best {
        Some((_, axis, bn, s)) => partition(refs, |r| bn.bin(r.c, axis) < s),
        None => 0,
    };
    if mid == 0 || mid == n {
        mid = median_split(refs, &cb);
    }
    let (l, r) = refs.split_at_mut(mid);
    let ro = offset + mid as u32;
    let (lt, rt) = if n >= PAR_SPLIT {
        rayon::join(|| split(l, offset, depth + 1, max_leaf), || split(r, ro, depth + 1, max_leaf))
    } else {
        (split(l, offset, depth + 1, max_leaf), split(r, ro, depth + 1, max_leaf))
    };
    Tree::Inner(b, Box::new((lt, rt)))
}

fn flatten(t: &Tree, out: &mut Vec<Node>, depth: u32) -> u32 {
    match t {
        Tree::Leaf(b, start, count) => {
            out.push(Node::new(b, *start, *count));
            depth
        }
        Tree::Inner(b, kids) => {
            let i = out.len();
            out.push(Node::new(b, 0, 0));
            let dl = flatten(&kids.0, out, depth + 1);
            out[i].data = out.len() as u32;
            let dr = flatten(&kids.1, out, depth + 1);
            dl.max(dr)
        }
    }
}

fn count(t: &Tree) -> usize {
    match t {
        Tree::Leaf(..) => 1,
        Tree::Inner(_, k) => 1 + count(&k.0) + count(&k.1),
    }
}

pub(crate) fn build(refs: &mut [PrimRef], max_leaf: usize) -> Built {
    if refs.is_empty() {
        return Built { nodes: Vec::new(), depth: 0 };
    }
    let tree = split(refs, 0, 0, max_leaf.max(1));
    let mut nodes = Vec::with_capacity(count(&tree));
    let depth = flatten(&tree, &mut nodes, 1);
    Built { nodes, depth }
}
