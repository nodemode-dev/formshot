use crate::error::{malformed, IoError, Result};
use crate::picture::FloatPicture;

/// True when the bytes start like a Radiance picture.
pub fn is_hdr(bytes: &[u8]) -> bool {
    bytes.starts_with(b"#?RADIANCE") || bytes.starts_with(b"#?RGBE")
}

fn rgbe_to_float(p: [u8; 4]) -> [f32; 3] {
    if p[3] == 0 {
        return [0.0; 3];
    }
    let f = (2.0f64).powi(p[3] as i32 - 136) as f32;
    [(p[0] as f32 + 0.5) * f, (p[1] as f32 + 0.5) * f, (p[2] as f32 + 0.5) * f]
}

fn float_to_rgbe(c: [f32; 3]) -> [u8; 4] {
    let c = c.map(|v| if v.is_finite() { v.max(0.0) } else { 0.0 });
    let m = c[0].max(c[1]).max(c[2]) as f64;
    if m < 1.0e-32 {
        return [0; 4];
    }
    let mut e = m.log2().floor() as i32 + 1;
    let mut mant = m / 2f64.powi(e);
    if mant >= 1.0 {
        mant /= 2.0;
        e += 1;
    } else if mant < 0.5 {
        mant *= 2.0;
        e -= 1;
    }
    if e + 128 > 255 {
        return [255, 255, 255, 255];
    }
    if e + 128 < 1 {
        return [0; 4];
    }
    let scale = mant * 256.0 / m;
    let q = |v: f32| ((v as f64 * scale).floor() as i64).clamp(0, 255) as u8;
    [q(c[0]), q(c[1]), q(c[2]), (e + 128) as u8]
}

/// Reads a Radiance RGBE (.hdr) picture into linear RGB floats.
pub fn read_hdr(bytes: &[u8]) -> Result<FloatPicture> {
    if !is_hdr(bytes) {
        return malformed("not a Radiance HDR file");
    }
    let mut at = 0;
    let line = |at: &mut usize| -> Option<String> {
        if *at >= bytes.len() {
            return None;
        }
        let end = bytes[*at..].iter().position(|&b| b == b'\n').map(|p| *at + p).unwrap_or(bytes.len());
        let s = String::from_utf8_lossy(&bytes[*at..end]).trim_end_matches('\r').to_string();
        *at = (end + 1).min(bytes.len() + 1);
        Some(s)
    };
    let mut lines = 0;
    loop {
        let l = line(&mut at).ok_or_else(|| IoError::Malformed("HDR header never ends".into()))?;
        lines += 1;
        if lines > 4096 {
            return malformed("HDR header is too long");
        }
        if l.is_empty() {
            break;
        }
        if let Some(f) = l.strip_prefix("FORMAT=") {
            if f.trim() != "32-bit_rle_rgbe" {
                return Err(IoError::Unsupported(format!("HDR pixel format {f}")));
            }
        }
    }
    let res = line(&mut at).ok_or_else(|| IoError::Malformed("HDR has no resolution line".into()))?;
    let t: Vec<&str> = res.split_whitespace().collect();
    let (flip, h, w) = match t.as_slice() {
        ["-Y", h, "+X", w] => (false, *h, *w),
        ["+Y", h, "+X", w] => (true, *h, *w),
        _ => return Err(IoError::Unsupported(format!("HDR orientation {res:?}"))),
    };
    let w: usize = w.parse().map_err(|_| IoError::Malformed("bad HDR width".into()))?;
    let h: usize = h.parse().map_err(|_| IoError::Malformed("bad HDR height".into()))?;
    let at = at.min(bytes.len());
    let body = &bytes[at..];
    if w == 0 || h == 0 || w > 1 << 20 || h > 1 << 20 {
        return malformed(format!("HDR size {w}x{h} is not allowed"));
    }
    if (w as u64 * h as u64) > body.len() as u64 * 64 + 1024 {
        return malformed("HDR declares more pixels than the file can hold");
    }
    let mut data = vec![0.0f32; w * h * 3];
    let mut pos = 0usize;
    let mut scan = vec![[0u8; 4]; w];
    for y in 0..h {
        read_scanline(body, &mut pos, &mut scan)?;
        let row = if flip { h - 1 - y } else { y };
        for (x, p) in scan.iter().enumerate() {
            let c = rgbe_to_float(*p);
            data[(row * w + x) * 3..(row * w + x) * 3 + 3].copy_from_slice(&c);
        }
    }
    FloatPicture::new(w as u32, h as u32, 3, data)
}

fn byte(b: &[u8], pos: &mut usize) -> Result<u8> {
    let v = *b.get(*pos).ok_or_else(|| IoError::Malformed("HDR pixel data ends early".into()))?;
    *pos += 1;
    Ok(v)
}

fn read_scanline(b: &[u8], pos: &mut usize, scan: &mut [[u8; 4]]) -> Result<()> {
    let w = scan.len();
    let head = b.get(*pos..*pos + 4);
    if let Some(&[2, 2, hi, lo]) = head {
        if (8..=0x7FFF).contains(&w) && hi & 0x80 == 0 {
            if ((hi as usize) << 8 | lo as usize) != w {
                return malformed("HDR scanline width does not match");
            }
            *pos += 4;
            for c in 0..4 {
                let mut x = 0;
                while x < w {
                    let n = byte(b, pos)? as usize;
                    if n > 128 {
                        let run = n - 128;
                        if x + run > w {
                            return malformed("HDR run overruns the scanline");
                        }
                        let v = byte(b, pos)?;
                        for p in &mut scan[x..x + run] {
                            p[c] = v;
                        }
                        x += run;
                    } else {
                        if n == 0 || x + n > w {
                            return malformed("bad HDR literal count");
                        }
                        for p in &mut scan[x..x + n] {
                            p[c] = byte(b, pos)?;
                        }
                        x += n;
                    }
                }
            }
            return Ok(());
        }
    }
    let mut x = 0;
    let mut shift = 0u32;
    while x < w {
        let p = [byte(b, pos)?, byte(b, pos)?, byte(b, pos)?, byte(b, pos)?];
        if p[0] == 1 && p[1] == 1 && p[2] == 1 {
            if x == 0 || shift > 16 {
                return malformed("bad old-style HDR run");
            }
            let n = (p[3] as usize) << shift;
            if x + n > w {
                return malformed("HDR run overruns the scanline");
            }
            let prev = scan[x - 1];
            for q in &mut scan[x..x + n] {
                *q = prev;
            }
            x += n;
            shift += 8;
        } else {
            scan[x] = p;
            x += 1;
            shift = 0;
        }
    }
    Ok(())
}

fn rle_channel(out: &mut Vec<u8>, v: &[u8]) {
    let w = v.len();
    let mut i = 0;
    while i < w {
        let mut run_start = i;
        let mut run_len = 0;
        while run_start < w {
            run_len = 1;
            while run_start + run_len < w && run_len < 127 && v[run_start + run_len] == v[run_start] {
                run_len += 1;
            }
            if run_len >= 4 {
                break;
            }
            run_start += run_len;
            run_len = 0;
        }
        while i < run_start {
            let n = (run_start - i).min(128);
            out.push(n as u8);
            out.extend_from_slice(&v[i..i + n]);
            i += n;
        }
        if run_len >= 4 {
            out.push(128 + run_len as u8);
            out.push(v[run_start]);
            i = run_start + run_len;
        }
    }
}

/// Writes a Radiance RGBE (.hdr) picture (run-length encoded scanlines); alpha is dropped.
pub fn write_hdr(p: &FloatPicture) -> Result<Vec<u8>> {
    p.check()?;
    let (w, h) = (p.width as usize, p.height as usize);
    let mut out = Vec::with_capacity(w * h * 4 / 2 + 128);
    out.extend_from_slice(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\nSOFTWARE=FormShot\n\n");
    out.extend_from_slice(format!("-Y {h} +X {w}\n").as_bytes());
    let mut chans = vec![vec![0u8; w]; 4];
    for y in 0..h {
        let px: Vec<[u8; 4]> = (0..w).map(|x| float_to_rgbe(p.rgb(x as u32, y as u32))).collect();
        if (8..=0x7FFF).contains(&w) {
            out.extend_from_slice(&[2, 2, (w >> 8) as u8, (w & 0xFF) as u8]);
            for c in 0..4 {
                for (x, q) in px.iter().enumerate() {
                    chans[c][x] = q[c];
                }
                rle_channel(&mut out, &chans[c]);
            }
        } else {
            for mut q in px {
                if q[..3] == [1, 1, 1] {
                    q[2] = 2;
                }
                out.extend_from_slice(&q);
            }
        }
    }
    Ok(out)
}
