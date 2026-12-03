use super::{par_map, Effort};

const WINDOW: usize = 32768;
const HASH_BITS: u32 = 16;
const BLOCK_TOKENS: usize = 1 << 15;
const SEGMENT: usize = 1 << 20;
const MATCH: u32 = 1 << 31;
const LEN_BASE: [u16; 29] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
const LEN_EXTRA: [u8; 29] = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
const DIST_BASE: [u16; 30] =
    [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577];
const DIST_EXTRA: [u8; 30] = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];
const CL_ORDER: [usize; 19] = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];

struct Tables {
    len_sym: [u8; 256],
    dist_lo: [u8; 512],
    dist_hi: [u8; 256],
}

fn tables() -> &'static Tables {
    static T: std::sync::OnceLock<Tables> = std::sync::OnceLock::new();
    T.get_or_init(|| {
        let mut t = Tables { len_sym: [0; 256], dist_lo: [0; 512], dist_hi: [0; 256] };
        for (lm3, s) in t.len_sym.iter_mut().enumerate() {
            let len = lm3 + 3;
            *s = (0..29).rev().find(|&i| LEN_BASE[i] as usize <= len).unwrap_or(0) as u8;
        }
        let code = |d: usize| (0..30).rev().find(|&i| DIST_BASE[i] as usize <= d).unwrap_or(0) as u8;
        for (dm1, s) in t.dist_lo.iter_mut().enumerate() {
            *s = code(dm1 + 1);
        }
        for (k, s) in t.dist_hi.iter_mut().enumerate() {
            *s = code((k << 7) + 1);
        }
        t
    })
}

fn dist_sym(t: &Tables, dm1: usize) -> usize {
    if dm1 < 512 {
        t.dist_lo[dm1] as usize
    } else {
        t.dist_hi[dm1 >> 7] as usize
    }
}

struct Bits {
    out: Vec<u8>,
    buf: u64,
    cnt: u32,
}

impl Bits {
    #[inline]
    fn put(&mut self, v: u32, n: u32) {
        self.buf |= (v as u64) << self.cnt;
        self.cnt += n;
        if self.cnt >= 32 {
            self.out.extend_from_slice(&(self.buf as u32).to_le_bytes());
            self.buf >>= 32;
            self.cnt -= 32;
        }
    }

    fn align(&mut self) {
        while self.cnt > 0 {
            self.out.push(self.buf as u8);
            self.buf >>= 8;
            self.cnt = self.cnt.saturating_sub(8);
        }
        self.buf = 0;
    }
}

fn code_lengths(freq: &[u32], limit: u32) -> Vec<u8> {
    let mut scale = 0u32;
    loop {
        let lens = huffman(freq, scale);
        if lens.iter().all(|&l| l as u32 <= limit) {
            return lens;
        }
        scale += 1;
    }
}

pub(super) fn huffman(freq: &[u32], shift: u32) -> Vec<u8> {
    let n = freq.len();
    let mut lens = vec![0u8; n];
    let mut leaves: Vec<(u64, usize)> =
        (0..n).filter(|&i| freq[i] > 0).map(|i| (((freq[i] as u64) >> shift).max(1), i)).collect();
    match leaves.len() {
        0 => return lens,
        1 => {
            lens[leaves[0].1] = 1;
            return lens;
        }
        _ => {}
    }
    leaves.sort_unstable();
    let m = leaves.len();
    let mut weight: Vec<u64> = leaves.iter().map(|l| l.0).collect();
    let mut parent = vec![0usize; 2 * m - 1];
    let (mut li, mut ni) = (0usize, m);
    weight.reserve(m - 1);
    for k in m..2 * m - 1 {
        let mut pick = || {
            if li < m && (ni >= k || weight[li] <= weight[ni]) {
                li += 1;
                li - 1
            } else {
                ni += 1;
                ni - 1
            }
        };
        let a = pick();
        let b = pick();
        weight.push(weight[a] + weight[b]);
        parent[a] = k;
        parent[b] = k;
    }
    let mut depth = vec![0u32; 2 * m - 1];
    for k in (0..2 * m - 2).rev() {
        depth[k] = depth[parent[k]] + 1;
    }
    for (k, l) in leaves.iter().enumerate() {
        lens[l.1] = depth[k].min(255) as u8;
    }
    lens
}

fn canonical(lens: &[u8]) -> Vec<u32> {
    let mut count = [0u32; 16];
    for &l in lens {
        count[l as usize] += 1;
    }
    count[0] = 0;
    let mut next = [0u32; 16];
    let mut code = 0;
    for l in 1..16 {
        code = (code + count[l - 1]) << 1;
        next[l] = code;
    }
    lens.iter()
        .map(|&l| {
            if l == 0 {
                0
            } else {
                let c = next[l as usize];
                next[l as usize] += 1;
                c.reverse_bits() >> (32 - l as u32)
            }
        })
        .collect()
}

fn rle(lens: &[u8]) -> Vec<(u8, u8)> {
    let mut out = Vec::new();
    let mut i = 0;
    while i < lens.len() {
        let v = lens[i];
        let mut run = 1;
        while i + run < lens.len() && lens[i + run] == v {
            run += 1;
        }
        let mut left = run;
        if v == 0 {
            while left >= 11 {
                let n = left.min(138);
                out.push((18, (n - 11) as u8));
                left -= n;
            }
            if left >= 3 {
                out.push((17, (left - 3) as u8));
                left = 0;
            }
        } else {
            out.push((v, 0));
            left -= 1;
            while left >= 3 {
                let n = left.min(6);
                out.push((16, (n - 3) as u8));
                left -= n;
            }
        }
        for _ in 0..left {
            out.push((v, 0));
        }
        i += run;
    }
    out
}

fn stored(w: &mut Bits, raw: &[u8], last: bool) {
    let chunks: Vec<&[u8]> = if raw.is_empty() { vec![&[][..]] } else { raw.chunks(65535).collect() };
    let n = chunks.len();
    for (k, c) in chunks.into_iter().enumerate() {
        w.put((last && k + 1 == n) as u32, 1);
        w.put(0, 2);
        w.align();
        let len = c.len() as u16;
        w.out.extend_from_slice(&len.to_le_bytes());
        w.out.extend_from_slice(&(!len).to_le_bytes());
        w.out.extend_from_slice(c);
    }
}

fn block(w: &mut Bits, toks: &[u32], lf: &mut [u32; 286], df: &mut [u32; 30], raw: &[u8], last: bool) {
    let t = tables();
    lf[256] += 1;
    if df.iter().filter(|&&f| f > 0).count() < 2 {
        df[0] = df[0].max(1);
        df[1] = df[1].max(1);
    }
    let ll = code_lengths(lf, 15);
    let dl = code_lengths(df, 15);
    let hlit = (257..=286).rev().find(|&n| ll[n - 1] != 0).unwrap_or(257);
    let hdist = (1..=30).rev().find(|&n| dl[n - 1] != 0).unwrap_or(1);
    let mut all = ll[..hlit].to_vec();
    all.extend_from_slice(&dl[..hdist]);
    let runs = rle(&all);
    let mut cf = [0u32; 19];
    for &(s, _) in &runs {
        cf[s as usize] += 1;
    }
    if cf.iter().filter(|&&f| f > 0).count() < 2 {
        let spare = if cf[0] == 0 { 0 } else { 1 };
        cf[spare] = 1;
    }
    let cl = code_lengths(&cf, 7);
    let hclen = (4..=19).rev().find(|&n| cl[CL_ORDER[n - 1]] != 0).unwrap_or(4);
    let mut cost: u64 = 17 + 3 * hclen as u64;
    for &(s, _) in &runs {
        cost += cl[s as usize] as u64 + [2u64, 3, 7].get((s as usize).wrapping_sub(16)).copied().unwrap_or(0);
    }
    for (s, &f) in lf.iter().enumerate() {
        if f > 0 {
            let extra = if s > 256 { LEN_EXTRA[s - 257] as u64 } else { 0 };
            cost += f as u64 * (ll[s] as u64 + extra);
        }
    }
    for (s, &f) in df.iter().enumerate() {
        cost += f as u64 * (dl[s] as u64 + DIST_EXTRA[s] as u64);
    }
    if cost > (raw.len() as u64 + 5 * (raw.len() as u64 / 65535 + 1)) * 8 + 8 {
        stored(w, raw, last);
        return;
    }
    let (lc, dc, cc) = (canonical(&ll), canonical(&dl), canonical(&cl));
    w.put(last as u32, 1);
    w.put(2, 2);
    w.put((hlit - 257) as u32, 5);
    w.put((hdist - 1) as u32, 5);
    w.put((hclen - 4) as u32, 4);
    for &o in CL_ORDER.iter().take(hclen) {
        w.put(cl[o] as u32, 3);
    }
    for &(s, extra) in &runs {
        w.put(cc[s as usize], cl[s as usize] as u32);
        match s {
            16 => w.put(extra as u32, 2),
            17 => w.put(extra as u32, 3),
            18 => w.put(extra as u32, 7),
            _ => {}
        }
    }
    for &tok in toks {
        if tok & MATCH == 0 {
            w.put(lc[tok as usize], ll[tok as usize] as u32);
        } else {
            let lm3 = ((tok >> 16) & 0xff) as usize;
            let dm1 = (tok & 0xffff) as usize;
            let ls = t.len_sym[lm3] as usize;
            w.put(lc[257 + ls], ll[257 + ls] as u32);
            if LEN_EXTRA[ls] > 0 {
                w.put((lm3 + 3 - LEN_BASE[ls] as usize) as u32, LEN_EXTRA[ls] as u32);
            }
            let ds = dist_sym(t, dm1);
            w.put(dc[ds], dl[ds] as u32);
            if DIST_EXTRA[ds] > 0 {
                w.put((dm1 + 1 - DIST_BASE[ds] as usize) as u32, DIST_EXTRA[ds] as u32);
            }
        }
    }
    w.put(lc[256], ll[256] as u32);
}

#[inline]
fn read4(d: &[u8], i: usize) -> u32 {
    u32::from_le_bytes([d[i], d[i + 1], d[i + 2], d[i + 3]])
}

#[inline]
fn hash(v: u32) -> usize {
    (v.wrapping_mul(0x9E37_79B1) >> (32 - HASH_BITS)) as usize
}

#[inline]
fn extend(d: &[u8], a: usize, b: usize, max: usize) -> usize {
    let mut l = 0;
    while l + 8 <= max {
        let x = u64::from_le_bytes(d[a + l..a + l + 8].try_into().unwrap_or([0; 8]));
        let y = u64::from_le_bytes(d[b + l..b + l + 8].try_into().unwrap_or([0; 8]));
        let diff = x ^ y;
        if diff != 0 {
            return l + (diff.trailing_zeros() / 8) as usize;
        }
        l += 8;
    }
    while l < max && d[a + l] == d[b + l] {
        l += 1;
    }
    l
}

/// Raw deflate of `data[start..end]`, which may refer back into the 32 KiB before `start`. A segment that is not
/// `last` ends with an empty stored block, so segments concatenate into one stream.
pub(crate) fn deflate_segment(data: &[u8], start: usize, end: usize, last: bool, effort: Effort) -> Vec<u8> {
    let probes = match effort {
        Effort::Fast => 1usize,
        Effort::Small => 12,
    };
    let mut w = Bits { out: Vec::with_capacity((end - start) / 2 + 64), buf: 0, cnt: 0 };
    let mut head = vec![u32::MAX; 1 << HASH_BITS];
    let mut prev = if probes > 1 { vec![u32::MAX; WINDOW] } else { Vec::new() };
    let insert = |i: usize, head: &mut [u32], prev: &mut [u32]| {
        let h = hash(read4(data, i));
        if !prev.is_empty() {
            prev[i % WINDOW] = head[h];
        }
        head[h] = i as u32;
    };
    let base = start.saturating_sub(WINDOW);
    for i in base..start.min(data.len().saturating_sub(3)) {
        insert(i, &mut head, &mut prev);
    }
    let mut toks: Vec<u32> = Vec::with_capacity(BLOCK_TOKENS + 1);
    let mut lf = [0u32; 286];
    let mut df = [0u32; 30];
    let t = tables();
    let mut block_start = start;
    let mut i = start;
    let mut misses = 0usize;
    let limit = end.saturating_sub(3);
    while i < end {
        let mut best = 0usize;
        let mut best_d = 0usize;
        if i < limit {
            let v = read4(data, i);
            let h = hash(v);
            let mut cand = head[h];
            let max = (end - i).min(258);
            let mut n = 0;
            while cand != u32::MAX && n < probes {
                let c = cand as usize;
                if c >= i || i - c > WINDOW {
                    break;
                }
                if read4(data, c) == v {
                    let l = 4 + extend(data, c + 4, i + 4, max - 4);
                    if l > best {
                        best = l;
                        best_d = i - c;
                        if l == max {
                            break;
                        }
                    }
                }
                n += 1;
                if prev.is_empty() {
                    break;
                }
                let p = prev[c % WINDOW];
                if p == u32::MAX || p as usize >= c {
                    break;
                }
                cand = p;
            }
            if !prev.is_empty() {
                prev[i % WINDOW] = head[h];
            }
            head[h] = i as u32;
        }
        if best >= 4 {
            let tok = MATCH | (((best - 3) as u32) << 16) | (best_d - 1) as u32;
            toks.push(tok);
            lf[257 + t.len_sym[best - 3] as usize] += 1;
            df[dist_sym(t, best_d - 1)] += 1;
            let stop = (i + best).min(limit);
            if best <= 32 || probes > 1 {
                for k in i + 1..stop {
                    insert(k, &mut head, &mut prev);
                }
            } else {
                for k in stop.saturating_sub(3).max(i + 1)..stop {
                    insert(k, &mut head, &mut prev);
                }
            }
            i += best;
            misses = 0;
        } else {
            let step = if probes > 1 { 1 } else { 1 + (misses >> 6).min(7) };
            for k in i..(i + step).min(end) {
                toks.push(data[k] as u32);
                lf[data[k] as usize] += 1;
            }
            i += step.min(end - i);
            misses += 1;
        }
        if toks.len() >= BLOCK_TOKENS && i < end {
            block(&mut w, &toks, &mut lf, &mut df, &data[block_start..i], false);
            toks.clear();
            lf = [0; 286];
            df = [0; 30];
            block_start = i;
        }
    }
    block(&mut w, &toks, &mut lf, &mut df, &data[block_start..end], last);
    if !last {
        stored(&mut w, &[], false);
    }
    w.align();
    w.out
}

/// Adler-32 of `data`.
pub(crate) fn adler32(data: &[u8]) -> u32 {
    let (mut a, mut b) = (1u32, 0u32);
    for chunk in data.chunks(5552) {
        for &x in chunk {
            a += x as u32;
            b += a;
        }
        a %= 65521;
        b %= 65521;
    }
    (b << 16) | a
}

fn adler_combine(a1: u32, a2: u32, len2: usize) -> u32 {
    const BASE: u64 = 65521;
    let rem = len2 as u64 % BASE;
    let s1a = (a1 & 0xffff) as u64;
    let s1 = (s1a + (a2 & 0xffff) as u64 + BASE - 1) % BASE;
    let s2 = (rem * s1a + (a1 >> 16) as u64 + (a2 >> 16) as u64 + BASE - rem) % BASE;
    (s1 | (s2 << 16)) as u32
}

/// A zlib stream of `data`, compressed in 1 MiB segments in parallel (each refers back into the one before).
pub(crate) fn zlib(data: &[u8], effort: Effort) -> Vec<u8> {
    let ranges: Vec<(usize, usize)> = if data.is_empty() {
        vec![(0, 0)]
    } else {
        (0..data.len()).step_by(SEGMENT).map(|s| (s, (s + SEGMENT).min(data.len()))).collect()
    };
    let parts = par_map(&ranges, |&(s, e)| (deflate_segment(data, s, e, e == data.len(), effort), adler32(&data[s..e]), e - s));
    let mut out = Vec::with_capacity(parts.iter().map(|p| p.0.len()).sum::<usize>() + 6);
    out.extend_from_slice(&[0x78, 0x01]);
    let mut sum = 1u32;
    for (k, (bytes, a, len)) in parts.into_iter().enumerate() {
        out.extend_from_slice(&bytes);
        sum = if k == 0 { a } else { adler_combine(sum, a, len) };
    }
    out.extend_from_slice(&sum.to_be_bytes());
    out
}

/// A zlib stream of one small buffer on the calling thread (EXR blocks, TIFF strips).
pub(crate) fn zlib_one(data: &[u8], effort: Effort) -> Vec<u8> {
    let mut out = vec![0x78, 0x01];
    out.extend_from_slice(&deflate_segment(data, 0, data.len(), true, effort));
    out.extend_from_slice(&adler32(data).to_be_bytes());
    out
}
