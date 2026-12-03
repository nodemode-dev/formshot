use super::{par_map, to_u16, to_u8, to_u8_dithered, with_alpha, zlib, Alpha, ChannelMap, Layer, LayeredImage, TiffCompression, TiffOptions, TiffSample};
use crate::error::{IoError, Result};

const STRIP_BYTES: usize = 256 * 1024;

enum Value {
    Short(Vec<u16>),
    Long(Vec<u32>),
    Rational(Vec<(u32, u32)>),
    Ascii(Vec<u8>),
}

impl Value {
    fn kind(&self) -> (u16, u32) {
        match self {
            Value::Short(v) => (3, v.len() as u32),
            Value::Long(v) => (4, v.len() as u32),
            Value::Rational(v) => (5, v.len() as u32),
            Value::Ascii(v) => (2, v.len() as u32),
        }
    }

    fn bytes(&self) -> Vec<u8> {
        match self {
            Value::Short(v) => v.iter().flat_map(|x| x.to_le_bytes()).collect(),
            Value::Long(v) => v.iter().flat_map(|x| x.to_le_bytes()).collect(),
            Value::Rational(v) => v.iter().flat_map(|(a, b)| a.to_le_bytes().into_iter().chain(b.to_le_bytes())).collect(),
            Value::Ascii(v) => v.clone(),
        }
    }
}

fn ascii(s: &str) -> Value {
    let mut v: Vec<u8> = s.bytes().filter(|&b| b != 0).collect();
    v.push(0);
    Value::Ascii(v)
}

fn rational(v: f32) -> (u32, u32) {
    ((v.max(0.0) * 1_000_000.0).round() as u32, 1_000_000)
}

struct Page<'a> {
    layer: &'a Layer,
    data: std::borrow::Cow<'a, [f32]>,
    map: ChannelMap,
}

fn strip(page: &Page, w: usize, y0: usize, y1: usize, o: &TiffOptions) -> Vec<u8> {
    let pick = page.map.all();
    let spp = pick.len();
    let n = page.layer.channels.len();
    let bps = match o.sample {
        TiffSample::U8 => 1,
        TiffSample::U16 => 2,
        TiffSample::F32 => 4,
    };
    let row_bytes = w * spp * bps;
    let mut out = Vec::with_capacity(row_bytes * (y1 - y0));
    let predict = o.compression == TiffCompression::Deflate;
    let mut row = vec![0u8; row_bytes];
    for y in y0..y1 {
        let src = &page.data[y * w * n..(y + 1) * w * n];
        let mut k = 0;
        for (x, px) in src.chunks_exact(n).enumerate() {
            for (c, p) in pick.iter().enumerate() {
                let v = p.map_or(0.0, |i| px[i]);
                match o.sample {
                    TiffSample::U8 if o.dither && *p != page.map.alpha => row[k] = to_u8_dithered(v, x, y, c),
                    TiffSample::U8 => row[k] = to_u8(v),
                    TiffSample::U16 => row[k..k + 2].copy_from_slice(&to_u16(v).to_le_bytes()),
                    TiffSample::F32 => row[k..k + 4].copy_from_slice(&v.to_le_bytes()),
                }
                k += bps;
            }
        }
        if predict {
            match o.sample {
                TiffSample::U8 => {
                    for i in (spp..row_bytes).rev() {
                        row[i] = row[i].wrapping_sub(row[i - spp]);
                    }
                }
                TiffSample::U16 => {
                    let wc = w * spp;
                    for i in (spp..wc).rev() {
                        let a = u16::from_le_bytes([row[2 * i], row[2 * i + 1]]);
                        let b = u16::from_le_bytes([row[2 * (i - spp)], row[2 * (i - spp) + 1]]);
                        row[2 * i..2 * i + 2].copy_from_slice(&a.wrapping_sub(b).to_le_bytes());
                    }
                }
                TiffSample::F32 => {
                    let wc = w * spp;
                    let tmp = row.clone();
                    for c in 0..wc {
                        for b in 0..4 {
                            row[(3 - b) * wc + c] = tmp[4 * c + b];
                        }
                    }
                    for i in (spp..row_bytes).rev() {
                        row[i] = row[i].wrapping_sub(row[i - spp]);
                    }
                }
            }
        }
        out.extend_from_slice(&row);
    }
    match o.compression {
        TiffCompression::None => out,
        TiffCompression::Deflate => zlib::zlib_one(&out, o.effort),
    }
}

pub(super) fn encode(image: &LayeredImage, o: &TiffOptions) -> Result<Vec<u8>> {
    let layers: Vec<&Layer> = if o.pages { image.layers().collect() } else { vec![&image.beauty] };
    let pages: Vec<Page> = layers
        .iter()
        .enumerate()
        .map(|(k, l)| Page { layer: l, data: with_alpha(l, if k == 0 { image.alpha } else { o.alpha }, o.alpha), map: ChannelMap::of(l, true) })
        .collect();
    let (w, h) = (image.width as usize, image.height as usize);
    let bps = match o.sample {
        TiffSample::U8 => 1,
        TiffSample::U16 => 2,
        TiffSample::F32 => 4,
    };
    let rows: Vec<usize> = pages.iter().map(|p| (STRIP_BYTES / (w * p.map.all().len() * bps).max(1)).clamp(1, h)).collect();
    let jobs: Vec<(usize, usize)> = (0..pages.len()).flat_map(|p| (0..h.div_ceil(rows[p])).map(move |s| (p, s))).collect();
    let strips = par_map(&jobs, |&(p, s)| strip(&pages[p], w, s * rows[p], ((s + 1) * rows[p]).min(h), o));
    let mut out: Vec<u8> = vec![b'I', b'I', 42, 0, 0, 0, 0, 0];
    let mut offsets: Vec<Vec<u32>> = vec![Vec::new(); pages.len()];
    let mut counts: Vec<Vec<u32>> = vec![Vec::new(); pages.len()];
    for (&(p, _), s) in jobs.iter().zip(strips) {
        offsets[p].push(out.len() as u32);
        counts[p].push(s.len() as u32);
        out.extend_from_slice(&s);
        if out.len() % 2 == 1 {
            out.push(0);
        }
        if out.len() > u32::MAX as usize - (1 << 20) {
            return Err(IoError::InvalidData("the TIFF would be larger than 4 GiB".into()));
        }
    }
    let text = image.metadata.text();
    let mut prev_link = 4usize;
    for (k, page) in pages.iter().enumerate() {
        let spp = page.map.all().len();
        let mut tags: Vec<(u16, Value)> = vec![
            (256, Value::Long(vec![image.width])),
            (257, Value::Long(vec![image.height])),
            (258, Value::Short(vec![(bps * 8) as u16; spp])),
            (259, Value::Short(vec![if o.compression == TiffCompression::Deflate { 8 } else { 1 }])),
            (262, Value::Short(vec![if page.map.grey() { 1 } else { 2 }])),
            (273, Value::Long(offsets[k].clone())),
            (277, Value::Short(vec![spp as u16])),
            (278, Value::Long(vec![rows[k] as u32])),
            (279, Value::Long(counts[k].clone())),
            (282, Value::Rational(vec![(72, 1)])),
            (283, Value::Rational(vec![(72, 1)])),
            (284, Value::Short(vec![1])),
            (285, ascii(&page.layer.name)),
            (296, Value::Short(vec![2])),
            (339, Value::Short(vec![if o.sample == TiffSample::F32 { 3 } else { 1 }; spp])),
        ];
        if !text.is_empty() {
            tags.push((270, ascii(&text)));
        }
        if pages.len() > 1 {
            tags.push((297, Value::Short(vec![k as u16, pages.len() as u16])));
        }
        if let Some(s) = &image.metadata.software {
            tags.push((305, ascii(s)));
        }
        if o.compression == TiffCompression::Deflate {
            tags.push((317, Value::Short(vec![if o.sample == TiffSample::F32 { 3 } else { 2 }])));
        }
        if let (TiffSample::F32, Some(p)) = (o.sample, image.metadata.scene_primaries) {
            tags.push((318, Value::Rational(vec![rational(p.xy[3][0]), rational(p.xy[3][1])])));
            tags.push((319, Value::Rational(p.xy[..3].iter().flat_map(|c| [rational(c[0]), rational(c[1])]).collect())));
        }
        if page.map.alpha.is_some() {
            tags.push((338, Value::Short(vec![if o.alpha == Alpha::Premultiplied { 1 } else { 2 }])));
        }
        tags.sort_by_key(|t| t.0);
        let ifd = out.len();
        out[prev_link..prev_link + 4].copy_from_slice(&(ifd as u32).to_le_bytes());
        let mut extra_at = ifd + 2 + tags.len() * 12 + 4;
        let mut ifd_bytes = Vec::with_capacity(tags.len() * 12 + 6);
        let mut extra = Vec::new();
        ifd_bytes.extend_from_slice(&(tags.len() as u16).to_le_bytes());
        for (tag, v) in &tags {
            let (kind, count) = v.kind();
            let mut b = v.bytes();
            ifd_bytes.extend_from_slice(&tag.to_le_bytes());
            ifd_bytes.extend_from_slice(&kind.to_le_bytes());
            ifd_bytes.extend_from_slice(&count.to_le_bytes());
            if b.len() <= 4 {
                b.resize(4, 0);
                ifd_bytes.extend_from_slice(&b);
            } else {
                ifd_bytes.extend_from_slice(&(extra_at as u32).to_le_bytes());
                if b.len() % 2 == 1 {
                    b.push(0);
                }
                extra_at += b.len();
                extra.extend_from_slice(&b);
            }
        }
        prev_link = ifd + ifd_bytes.len();
        ifd_bytes.extend_from_slice(&[0, 0, 0, 0]);
        out.extend_from_slice(&ifd_bytes);
        out.extend_from_slice(&extra);
    }
    if out.len() > u32::MAX as usize {
        return Err(IoError::InvalidData("the TIFF would be larger than 4 GiB".into()));
    }
    Ok(out)
}
