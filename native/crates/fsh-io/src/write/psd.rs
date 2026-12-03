use super::{par_map, to_u16, to_u8, to_u8_dithered, with_alpha, zlib, Alpha, ChannelMap, Depth, Effort, Layer, LayeredImage, PsdCompression, PsdOptions};
use crate::error::{IoError, Result};

fn packbits(row: &[u8], out: &mut Vec<u8>) {
    let n = row.len();
    let mut i = 0;
    while i < n {
        let mut run = 1;
        while i + run < n && run < 128 && row[i + run] == row[i] {
            run += 1;
        }
        if run >= 2 {
            out.push((1 - run as i32) as u8);
            out.push(row[i]);
            i += run;
            continue;
        }
        let start = i;
        let mut j = i;
        while j < n && j - start < 128 {
            if j + 2 < n && row[j] == row[j + 1] && row[j + 1] == row[j + 2] {
                break;
            }
            j += 1;
        }
        out.push((j - start - 1) as u8);
        out.extend_from_slice(&row[start..j]);
        i = j;
    }
}

struct Plane {
    counts: Vec<u16>,
    data: Vec<u8>,
}

fn plane(
    src: &[f32],
    stride: usize,
    pick: Option<usize>,
    matte: Option<(usize, f32)>,
    dither: Option<usize>,
    shape: (usize, usize, Depth, PsdCompression),
) -> Plane {
    let (w, h, depth, comp) = shape;
    let rle = comp == PsdCompression::Rle;
    let bps = if depth == Depth::Sixteen { 2 } else { 1 };
    let mut row = vec![0u8; w * bps];
    let mut p = Plane { counts: Vec::with_capacity(if rle { h } else { 0 }), data: Vec::with_capacity(w * h * bps / if rle { 2 } else { 1 }) };
    for y in 0..h {
        for x in 0..w {
            let px = &src[(y * w + x) * stride..(y * w + x + 1) * stride];
            let mut v = pick.map_or(0.0, |i| px[i]);
            if let Some((a, m)) = matte {
                let alpha = px[a].clamp(0.0, 1.0);
                v = v.clamp(0.0, 1.0) * alpha + m * (1.0 - alpha);
            }
            if bps == 1 {
                row[x] = match dither {
                    Some(c) => to_u8_dithered(v, x, y, c),
                    None => to_u8(v),
                };
            } else {
                row[2 * x..2 * x + 2].copy_from_slice(&to_u16(v).to_be_bytes());
            }
        }
        if rle {
            let before = p.data.len();
            packbits(&row, &mut p.data);
            p.counts.push((p.data.len() - before) as u16);
        } else {
            if comp == PsdCompression::Zip {
                if bps == 1 {
                    for i in (1..w).rev() {
                        row[i] = row[i].wrapping_sub(row[i - 1]);
                    }
                } else {
                    for i in (1..w).rev() {
                        let d = u16::from_be_bytes([row[2 * i], row[2 * i + 1]]).wrapping_sub(u16::from_be_bytes([row[2 * i - 2], row[2 * i - 1]]));
                        row[2 * i..2 * i + 2].copy_from_slice(&d.to_be_bytes());
                    }
                }
            }
            p.data.extend_from_slice(&row);
        }
    }
    if comp == PsdCompression::Zip {
        p.data = zlib::zlib_one(&p.data, Effort::Fast);
    }
    p
}

fn pascal(name: &str, pad: usize) -> Vec<u8> {
    let mut b: Vec<u8> = name.chars().map(|c| if c.is_ascii() && !c.is_ascii_control() { c as u8 } else { b'?' }).take(255).collect();
    b.insert(0, (b.len()) as u8);
    while !b.len().is_multiple_of(pad) {
        b.push(0);
    }
    b
}

fn xml_escape(s: &str) -> String {
    s.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;").replace('"', "&quot;")
}

fn xmp(image: &LayeredImage) -> Vec<u8> {
    let m = &image.metadata;
    let mut x = String::from("<?xpacket begin=\"\u{feff}\" id=\"W5M0MpCehiHzreSzNTczkc9d\"?>\n<x:xmpmeta xmlns:x=\"adobe:ns:meta/\"><rdf:RDF xmlns:rdf=\"http://www.w3.org/1999/02/22-rdf-syntax-ns#\"><rdf:Description rdf:about=\"\" xmlns:xmp=\"http://ns.adobe.com/xap/1.0/\" xmlns:dc=\"http://purl.org/dc/elements/1.1/\">");
    if let Some(s) = &m.software {
        x.push_str(&format!("<xmp:CreatorTool>{}</xmp:CreatorTool>", xml_escape(s)));
    }
    let text = m.text();
    if !text.is_empty() {
        x.push_str(&format!("<dc:description><rdf:Alt><rdf:li xml:lang=\"x-default\">{}</rdf:li></rdf:Alt></dc:description>", xml_escape(&text)));
    }
    x.push_str("</rdf:Description></rdf:RDF></x:xmpmeta>\n<?xpacket end=\"w\"?>");
    x.into_bytes()
}

fn resource(out: &mut Vec<u8>, id: u16, data: &[u8]) {
    out.extend_from_slice(b"8BIM");
    out.extend_from_slice(&id.to_be_bytes());
    out.extend_from_slice(&[0, 0]);
    out.extend_from_slice(&(data.len() as u32).to_be_bytes());
    out.extend_from_slice(data);
    if data.len() % 2 == 1 {
        out.push(0);
    }
}

fn layer_channels(l: &Layer) -> Vec<(i16, Option<usize>)> {
    let map = ChannelMap::of(l, true);
    let mut v: Vec<(i16, Option<usize>)> = Vec::new();
    if let Some(a) = map.alpha {
        v.push((-1, Some(a)));
    }
    for c in 0..3 {
        let k = if map.grey() { map.colour[0] } else { map.colour[c] };
        v.push((c as i16, k));
    }
    v
}

pub(super) fn encode(image: &LayeredImage, o: &PsdOptions) -> Result<Vec<u8>> {
    if image.width > 30000 || image.height > 30000 {
        return Err(IoError::InvalidData(format!("PSD size {}x{} is over 30000", image.width, image.height)));
    }
    let (w, h) = (image.width as usize, image.height as usize);
    let merged_comp = if o.compression == PsdCompression::Raw { PsdCompression::Raw } else { PsdCompression::Rle };
    let layers: Vec<&Layer> = image.layers().collect();
    let data: Vec<std::borrow::Cow<[f32]>> =
        layers.iter().enumerate().map(|(k, l)| with_alpha(l, if k == 0 { image.alpha } else { Alpha::Straight }, Alpha::Straight)).collect();
    let chans: Vec<Vec<(i16, Option<usize>)>> = layers.iter().map(|l| layer_channels(l)).collect();
    let beauty_alpha = ChannelMap::of(&image.beauty, true).alpha;
    let mut jobs: Vec<(usize, usize)> = Vec::new();
    for (k, c) in chans.iter().enumerate() {
        jobs.extend((0..c.len()).map(|i| (k, i)));
    }
    let merged: Vec<(usize, usize)> = (0..3 + usize::from(beauty_alpha.is_some())).map(|i| (usize::MAX, i)).collect();
    jobs.extend(merged);
    let planes = par_map(&jobs, |&(k, i)| {
        if k == usize::MAX {
            let ch = &chans[0];
            let pick = if i < 3 { ch[i + usize::from(beauty_alpha.is_some())].1 } else { beauty_alpha };
            let matte = if i < 3 { beauty_alpha.map(|a| (a, 1.0)) } else { None };
            let dither = (o.dither && i < 3).then_some(i);
            plane(&data[0], layers[0].channels.len(), pick, matte, dither, (w, h, o.depth, merged_comp))
        } else {
            let id = chans[k][i].0;
            let dither = (o.dither && id >= 0).then_some(id as usize);
            plane(&data[k], layers[k].channels.len(), chans[k][i].1, None, dither, (w, h, o.depth, o.compression))
        }
    });
    let mut out = Vec::new();
    out.extend_from_slice(b"8BPS");
    out.extend_from_slice(&1u16.to_be_bytes());
    out.extend_from_slice(&[0; 6]);
    out.extend_from_slice(&((3 + usize::from(beauty_alpha.is_some())) as u16).to_be_bytes());
    out.extend_from_slice(&image.height.to_be_bytes());
    out.extend_from_slice(&image.width.to_be_bytes());
    out.extend_from_slice(&(if o.depth == Depth::Sixteen { 16u16 } else { 8u16 }).to_be_bytes());
    out.extend_from_slice(&3u16.to_be_bytes());
    out.extend_from_slice(&0u32.to_be_bytes());
    let mut res = Vec::new();
    resource(&mut res, 1060, &xmp(image));
    out.extend_from_slice(&(res.len() as u32).to_be_bytes());
    out.extend_from_slice(&res);
    let channel_len = |p: &Plane| 2 + p.counts.len() * 2 + p.data.len();
    let mut info = Vec::new();
    let count = layers.len() as i16;
    let deep = o.depth == Depth::Sixteen;
    info.extend_from_slice(&(if beauty_alpha.is_some() && !deep { -count } else { count }).to_be_bytes());
    let mut at = 0;
    for (k, l) in layers.iter().enumerate() {
        for v in [0i32, 0, h as i32, w as i32] {
            info.extend_from_slice(&v.to_be_bytes());
        }
        info.extend_from_slice(&(chans[k].len() as u16).to_be_bytes());
        for (i, (id, _)) in chans[k].iter().enumerate() {
            info.extend_from_slice(&id.to_be_bytes());
            info.extend_from_slice(&(channel_len(&planes[at + i]) as u32).to_be_bytes());
        }
        at += chans[k].len();
        info.extend_from_slice(b"8BIMnorm");
        info.extend_from_slice(&[255, 0, if k == 0 { 0x08 } else { 0x0A }, 0]);
        let mut extra = Vec::new();
        extra.extend_from_slice(&0u32.to_be_bytes());
        extra.extend_from_slice(&0u32.to_be_bytes());
        extra.extend_from_slice(&pascal(&l.name, 4));
        let units: Vec<u16> = l.name.encode_utf16().collect();
        let mut luni = Vec::new();
        luni.extend_from_slice(&(units.len() as u32).to_be_bytes());
        for u in units {
            luni.extend_from_slice(&u.to_be_bytes());
        }
        while luni.len() % 4 != 0 {
            luni.push(0);
        }
        extra.extend_from_slice(b"8BIMluni");
        extra.extend_from_slice(&(luni.len() as u32).to_be_bytes());
        extra.extend_from_slice(&luni);
        info.extend_from_slice(&(extra.len() as u32).to_be_bytes());
        info.extend_from_slice(&extra);
    }
    let code = |c: PsdCompression| -> u16 {
        match c {
            PsdCompression::Raw => 0,
            PsdCompression::Rle => 1,
            PsdCompression::Zip => 3,
        }
    };
    let comp = code(o.compression);
    let total: usize = planes.iter().map(&channel_len).sum();
    if total + info.len() > u32::MAX as usize - (1 << 20) {
        return Err(IoError::InvalidData("the PSD layer section would be larger than 4 GiB".into()));
    }
    out.reserve(total + info.len() + 64);
    let patch = |out: &mut Vec<u8>, at: usize| {
        let len = (out.len() - at - 4) as u32;
        out[at..at + 4].copy_from_slice(&len.to_be_bytes());
    };
    let lm_at = out.len();
    out.extend_from_slice(&[0; 4]);
    if deep {
        out.extend_from_slice(&[0; 8]);
        if beauty_alpha.is_some() {
            out.extend_from_slice(b"8BIMMt16");
            out.extend_from_slice(&[0; 4]);
        }
        out.extend_from_slice(b"8BIMLr16");
    }
    let block_at = out.len();
    out.extend_from_slice(&[0; 4]);
    out.extend_from_slice(&info);
    drop(info);
    let mut planes = planes.into_iter();
    for p in planes.by_ref().take(at) {
        out.extend_from_slice(&comp.to_be_bytes());
        for c in &p.counts {
            out.extend_from_slice(&c.to_be_bytes());
        }
        out.extend_from_slice(&p.data);
    }
    while (out.len() - block_at - 4) % if deep { 4 } else { 2 } != 0 {
        out.push(0);
    }
    patch(&mut out, block_at);
    if !deep {
        out.extend_from_slice(&[0; 4]);
    }
    patch(&mut out, lm_at);
    let merged: Vec<Plane> = planes.collect();
    out.extend_from_slice(&code(merged_comp).to_be_bytes());
    for p in &merged {
        for c in &p.counts {
            out.extend_from_slice(&c.to_be_bytes());
        }
    }
    for p in &merged {
        out.extend_from_slice(&p.data);
    }
    Ok(out)
}
