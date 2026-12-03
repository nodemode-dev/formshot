use super::{par_map, with_alpha, Alpha, ChannelMap, JpegOptions, LayeredImage, Subsampling};
use crate::error::{IoError, Result};

const ZIGZAG: [usize; 64] = [
    0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42,
    49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
];
const LUMA_Q: [u16; 64] = [
    16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, 14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80,
    62, 18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92, 49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98,
    112, 100, 103, 99,
];
const CHROMA_Q: [u16; 64] = [
    17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99, 24, 26, 56, 99, 99, 99, 99, 99, 47, 66, 99, 99, 99, 99, 99,
    99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99,
    99, 99,
];
const DC_LUMA_BITS: [u8; 16] = [0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0];
const DC_CHROMA_BITS: [u8; 16] = [0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0];
const AC_LUMA_BITS: [u8; 16] = [0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 0x7d];
const AC_CHROMA_BITS: [u8; 16] = [0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 0x77];
const AC_LUMA_FIRST: [u8; 37] = [
    0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12, 0x21, 0x31, 0x41, 0x06, 0x13, 0x51, 0x61, 0x07, 0x22, 0x71, 0x14, 0x32, 0x81,
    0x91, 0xa1, 0x08, 0x23, 0x42, 0xb1, 0xc1, 0x15, 0x52, 0xd1, 0xf0, 0x24, 0x33, 0x62, 0x72, 0x82,
];
const AC_CHROMA_FIRST: [u8; 43] = [
    0x00, 0x01, 0x02, 0x03, 0x11, 0x04, 0x05, 0x21, 0x31, 0x06, 0x12, 0x41, 0x51, 0x07, 0x61, 0x71, 0x13, 0x22, 0x32, 0x81, 0x08,
    0x14, 0x42, 0x91, 0xa1, 0xb1, 0xc1, 0x09, 0x23, 0x33, 0x52, 0xf0, 0x15, 0x62, 0x72, 0xd1, 0x0a, 0x16, 0x24, 0x34, 0xe1, 0x25,
    0xf1,
];

fn ac_values(first: &[u8]) -> Vec<u8> {
    let mut v = first.to_vec();
    for r in 0..16u8 {
        for s in 1..=10u8 {
            let sym = (r << 4) | s;
            if !v.contains(&sym) {
                v.push(sym);
            }
        }
    }
    v
}

struct Huff {
    bits: [u8; 16],
    vals: Vec<u8>,
    code: [u16; 256],
    size: [u8; 256],
}

impl Huff {
    fn new(bits: [u8; 16], vals: Vec<u8>) -> Huff {
        let mut h = Huff { bits, vals, code: [0; 256], size: [0; 256] };
        let mut code = 0u16;
        let mut k = 0;
        for len in 1..=16u8 {
            for _ in 0..bits[len as usize - 1] {
                let sym = h.vals[k] as usize;
                h.code[sym] = code;
                h.size[sym] = len;
                code += 1;
                k += 1;
            }
            code <<= 1;
        }
        h
    }
}

struct Tables {
    dc: [Huff; 2],
    ac: [Huff; 2],
    cos: [[f32; 8]; 8],
}

fn tables() -> &'static Tables {
    static T: std::sync::OnceLock<Tables> = std::sync::OnceLock::new();
    T.get_or_init(|| {
        let dcv: Vec<u8> = (0..12).collect();
        let mut cos = [[0f32; 8]; 8];
        for (u, row) in cos.iter_mut().enumerate() {
            let c = if u == 0 { std::f64::consts::FRAC_1_SQRT_2 } else { 1.0 };
            for (x, v) in row.iter_mut().enumerate() {
                *v = (0.5 * c * ((2 * x + 1) as f64 * u as f64 * std::f64::consts::PI / 16.0).cos()) as f32;
            }
        }
        Tables {
            dc: [Huff::new(DC_LUMA_BITS, dcv.clone()), Huff::new(DC_CHROMA_BITS, dcv)],
            ac: [Huff::new(AC_LUMA_BITS, ac_values(&AC_LUMA_FIRST)), Huff::new(AC_CHROMA_BITS, ac_values(&AC_CHROMA_FIRST))],
            cos,
        }
    })
}

fn scaled(base: &[u16; 64], quality: u8) -> [u16; 64] {
    let q = quality.clamp(1, 100) as u32;
    let scale = if q < 50 { 5000 / q } else { 200 - 2 * q };
    let mut out = [0u16; 64];
    for (o, &b) in out.iter_mut().zip(base.iter()) {
        *o = ((b as u32 * scale + 50) / 100).clamp(1, 255) as u16;
    }
    out
}

struct Bits {
    out: Vec<u8>,
    buf: u32,
    cnt: u32,
}

impl Bits {
    #[inline]
    fn put(&mut self, v: u32, n: u32) {
        if n == 0 {
            return;
        }
        self.buf = (self.buf << n) | (v & ((1 << n) - 1));
        self.cnt += n;
        while self.cnt >= 8 {
            let b = (self.buf >> (self.cnt - 8)) as u8;
            self.out.push(b);
            if b == 0xFF {
                self.out.push(0);
            }
            self.cnt -= 8;
        }
        self.buf &= (1u32 << self.cnt).wrapping_sub(1);
    }

    fn finish(&mut self) {
        if self.cnt > 0 {
            let pad = 8 - self.cnt;
            self.put((1 << pad) - 1, pad);
        }
    }
}

fn fdct_quant(block: &[f32; 64], q: &[u16; 64], cos: &[[f32; 8]; 8], out: &mut [i32; 64]) {
    let mut tmp = [0f32; 64];
    for y in 0..8 {
        for u in 0..8 {
            let mut s = 0.0;
            for x in 0..8 {
                s += block[y * 8 + x] * cos[u][x];
            }
            tmp[y * 8 + u] = s;
        }
    }
    for u in 0..8 {
        for v in 0..8 {
            let mut s = 0.0;
            for y in 0..8 {
                s += tmp[y * 8 + u] * cos[v][y];
            }
            let lim = if u + v == 0 { 2047 } else { 1023 };
            out[v * 8 + u] = ((s / q[v * 8 + u] as f32).round() as i32).clamp(-lim, lim);
        }
    }
}

fn magnitude(v: i32) -> (u32, u32) {
    let a = v.unsigned_abs();
    let n = 32 - a.leading_zeros();
    let bits = if v < 0 { (v - 1) as u32 & ((1u32 << n) - 1) } else { v as u32 };
    (n, bits)
}

fn encode_block(w: &mut Bits, coef: &[i32; 64], pred: &mut i32, dc: &Huff, ac: &Huff) {
    let diff = coef[0] - *pred;
    *pred = coef[0];
    let (n, bits) = magnitude(diff);
    w.put(dc.code[n as usize] as u32, dc.size[n as usize] as u32);
    w.put(bits, n);
    let mut run = 0;
    for &z in &ZIGZAG[1..] {
        let v = coef[z];
        if v == 0 {
            run += 1;
            continue;
        }
        while run >= 16 {
            w.put(ac.code[0xF0] as u32, ac.size[0xF0] as u32);
            run -= 16;
        }
        let (n, bits) = magnitude(v);
        let sym = (run << 4) | n as usize;
        w.put(ac.code[sym] as u32, ac.size[sym] as u32);
        w.put(bits, n);
        run = 0;
    }
    if run > 0 {
        w.put(ac.code[0] as u32, ac.size[0] as u32);
    }
}

fn marker(out: &mut Vec<u8>, m: u8, data: &[u8]) {
    out.extend_from_slice(&[0xFF, m]);
    out.extend_from_slice(&((data.len() + 2) as u16).to_be_bytes());
    out.extend_from_slice(data);
}

pub(super) fn encode(image: &LayeredImage, o: &JpegOptions) -> Result<Vec<u8>> {
    if image.width > 65535 || image.height > 65535 {
        return Err(IoError::InvalidData(format!("JPEG size {}x{} is over 65535", image.width, image.height)));
    }
    let layer = &image.beauty;
    let map = ChannelMap::of(layer, true);
    let data = with_alpha(layer, image.alpha, Alpha::Premultiplied);
    let n = layer.channels.len();
    let (w, h) = (image.width as usize, image.height as usize);
    let grey = map.grey();
    let comps = if grey { 1 } else { 3 };
    let convert = |y: usize, planes: &mut [Vec<f32>], at: usize| {
        for x in 0..w {
            let i = y * w + x;
            let px = &data[i * n..(i + 1) * n];
            let a = map.alpha.map_or(1.0, |k| px[k].clamp(0.0, 1.0));
            let mut rgb = [0f32; 3];
            for (c, v) in rgb.iter_mut().enumerate() {
                let k = if grey { map.colour[0] } else { map.colour[c] };
                *v = super::to_u8(k.map_or(0.0, |k| px[k]) + o.matte[c] * (1.0 - a)) as f32;
            }
            if grey {
                planes[0][at + x] = rgb[0] - 128.0;
            } else {
                planes[0][at + x] = 0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2] - 128.0;
                planes[1][at + x] = -0.168_736 * rgb[0] - 0.331_264 * rgb[1] + 0.5 * rgb[2];
                planes[2][at + x] = 0.5 * rgb[0] - 0.418_688 * rgb[1] - 0.081_312 * rgb[2];
            }
        }
    };
    let sub = !grey && o.subsampling == Subsampling::S420;
    let mcu = if sub { 16 } else { 8 };
    let (mx, my) = (w.div_ceil(mcu), h.div_ceil(mcu));
    let lq = scaled(&LUMA_Q, o.quality);
    let cq = scaled(&CHROMA_Q, o.quality);
    let t = tables();
    let rows: Vec<usize> = (0..my).collect();
    let coded = par_map(&rows, |&row| {
        let mut bw = Bits { out: Vec::new(), buf: 0, cnt: 0 };
        let mut pred = [0i32; 3];
        let mut blk = [0f32; 64];
        let mut coef = [0i32; 64];
        let mut planes = vec![vec![0f32; w * mcu]; comps];
        for k in 0..mcu {
            convert((row * mcu + k).min(h - 1), &mut planes, k * w);
        }
        for col in 0..mx {
            let x0 = col * mcu;
            let luma_blocks: &[(usize, usize)] = if sub { &[(0, 0), (8, 0), (0, 8), (8, 8)] } else { &[(0, 0)] };
            for &(bx, by) in luma_blocks {
                for y in 0..8 {
                    let sy = by + y;
                    for x in 0..8 {
                        blk[y * 8 + x] = planes[0][sy * w + (x0 + bx + x).min(w - 1)];
                    }
                }
                fdct_quant(&blk, &lq, &t.cos, &mut coef);
                encode_block(&mut bw, &coef, &mut pred[0], &t.dc[0], &t.ac[0]);
            }
            for c in 1..comps {
                for y in 0..8 {
                    for x in 0..8 {
                        blk[y * 8 + x] = if sub {
                            let mut s = 0.0;
                            for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
                                s += planes[c][(2 * y + dy) * w + (x0 + 2 * x + dx).min(w - 1)];
                            }
                            s * 0.25
                        } else {
                            planes[c][y * w + (x0 + x).min(w - 1)]
                        };
                    }
                }
                fdct_quant(&blk, &cq, &t.cos, &mut coef);
                encode_block(&mut bw, &coef, &mut pred[c], &t.dc[1], &t.ac[1]);
            }
        }
        bw.finish();
        bw.out
    });
    let mut out = vec![0xFF, 0xD8];
    marker(&mut out, 0xE0, &[b'J', b'F', b'I', b'F', 0, 1, 1, 0, 0, 1, 0, 1, 0, 0]);
    let text = image.metadata.text();
    for piece in text.as_bytes().chunks(65533) {
        marker(&mut out, 0xFE, piece);
    }
    let mut dqt = vec![0u8];
    dqt.extend(ZIGZAG.iter().map(|&z| lq[z] as u8));
    if !grey {
        dqt.push(1);
        dqt.extend(ZIGZAG.iter().map(|&z| cq[z] as u8));
    }
    marker(&mut out, 0xDB, &dqt);
    let mut sof = vec![8];
    sof.extend_from_slice(&(h as u16).to_be_bytes());
    sof.extend_from_slice(&(w as u16).to_be_bytes());
    sof.push(comps as u8);
    sof.extend_from_slice(&[1, if sub { 0x22 } else { 0x11 }, 0]);
    if !grey {
        sof.extend_from_slice(&[2, 0x11, 1, 3, 0x11, 1]);
    }
    marker(&mut out, 0xC0, &sof);
    let mut dht = Vec::new();
    for (class, k, hf) in [(0u8, 0u8, &t.dc[0]), (1, 0, &t.ac[0]), (0, 1, &t.dc[1]), (1, 1, &t.ac[1])] {
        if grey && k == 1 {
            continue;
        }
        dht.push((class << 4) | k);
        dht.extend_from_slice(&hf.bits);
        dht.extend_from_slice(&hf.vals);
    }
    marker(&mut out, 0xC4, &dht);
    marker(&mut out, 0xDD, &(mx.min(65535) as u16).to_be_bytes());
    let mut sos = vec![comps as u8, 1, 0x00];
    if !grey {
        sos.extend_from_slice(&[2, 0x11, 3, 0x11]);
    }
    sos.extend_from_slice(&[0, 63, 0]);
    marker(&mut out, 0xDA, &sos);
    for (k, c) in coded.iter().enumerate() {
        if k > 0 {
            out.extend_from_slice(&[0xFF, 0xD0 + ((k - 1) % 8) as u8]);
        }
        out.extend_from_slice(c);
    }
    out.extend_from_slice(&[0xFF, 0xD9]);
    Ok(out)
}
