/// A one-dimensional LUT: `size` entries per channel over an input domain, three channels stored interleaved.
#[derive(Clone, Debug, PartialEq)]
pub struct Lut1d {
    pub size: usize,
    pub data: Vec<[f32; 3]>,
    pub min: [f32; 3],
    pub max: [f32; 3],
}

/// A three-dimensional LUT of `size`^3 entries, red changing fastest, over an input domain.
#[derive(Clone, Debug, PartialEq)]
pub struct Lut3d {
    pub size: usize,
    pub data: Vec<[f32; 3]>,
    pub min: [f32; 3],
    pub max: [f32; 3],
}

/// One colour correction read from a .cc, .ccc or .cdl file.
#[derive(Clone, Debug, PartialEq)]
pub struct CdlEntry {
    pub id: String,
    pub slope: [f64; 3],
    pub offset: [f64; 3],
    pub power: [f64; 3],
    pub sat: f64,
}

/// The contents of a file a FileTransform names.
#[derive(Clone, Debug, PartialEq)]
pub enum LutFile {
    Lut1d(Lut1d),
    Lut3d { shaper: Option<Lut1d>, lut: Lut3d },
    Matrix([[f64; 4]; 3]),
    Cdl(Vec<CdlEntry>),
}

type R<T> = core::result::Result<T, String>;

impl LutFile {
    /// Parses a LUT file by its extension: .cube (Resolve and IRIDAS), .spi1d, .spi3d, .spimtx, .cc, .ccc, .cdl.
    pub fn parse(path: &str, bytes: &[u8]) -> R<LutFile> {
        let ext = path.rsplit('.').next().unwrap_or("").to_ascii_lowercase();
        let text = String::from_utf8_lossy(bytes);
        match ext.as_str() {
            "cube" => parse_cube(&text),
            "spi1d" => parse_spi1d(&text),
            "spi3d" => parse_spi3d(&text),
            "spimtx" => parse_spimtx(&text),
            "3dl" => parse_3dl(&text),
            "cc" | "ccc" | "cdl" => parse_cdl(&text),
            other => Err(format!("LUT format .{other} is not supported (supported: .cube, .spi1d, .spi3d, .spimtx, .cc, .ccc, .cdl)")),
        }
    }
}

fn floats(line: &str, n: usize, no: usize) -> R<Vec<f32>> {
    let v: Vec<f32> = line
        .split_whitespace()
        .map(|t| t.parse::<f32>().map_err(|_| format!("line {no}: {t:?} is not a number")))
        .collect::<R<_>>()?;
    if v.len() != n {
        return Err(format!("line {no}: expected {n} numbers, found {}", v.len()));
    }
    Ok(v)
}

fn rgb3<'a>(mut it: impl Iterator<Item = &'a str>, no: usize) -> R<[f32; 3]> {
    let mut out = [0.0f32; 3];
    for v in &mut out {
        let t = it.next().ok_or_else(|| format!("line {no}: expected 3 numbers"))?;
        *v = t.parse::<f32>().map_err(|_| format!("line {no}: {t:?} is not a number"))?;
    }
    if it.next().is_some() {
        return Err(format!("line {no}: expected 3 numbers, found more"));
    }
    Ok(out)
}

fn parse_cube(text: &str) -> R<LutFile> {
    let mut size1 = 0usize;
    let mut size3 = 0usize;
    let mut domain = ([0.0f32; 3], [1.0f32; 3]);
    let mut range1: Option<(f32, f32)> = None;
    let mut range3: Option<(f32, f32)> = None;
    let mut rows: Vec<[f32; 3]> = Vec::new();
    for (i, raw) in text.lines().enumerate() {
        let no = i + 1;
        let line = raw.split('#').next().unwrap_or("").trim();
        if line.is_empty() {
            continue;
        }
        let first = line.split_whitespace().next().unwrap_or("");
        if first.starts_with(|c: char| c.is_ascii_alphabetic()) {
            let rest = line[first.len()..].trim();
            let int = |s: &str| s.parse::<usize>().map_err(|_| format!("line {no}: bad size {s:?}"));
            match first {
                "TITLE" => {}
                "LUT_1D_SIZE" => size1 = int(rest)?,
                "LUT_3D_SIZE" => size3 = int(rest)?,
                "DOMAIN_MIN" => {
                    let v = floats(rest, 3, no)?;
                    domain.0 = [v[0], v[1], v[2]];
                }
                "DOMAIN_MAX" => {
                    let v = floats(rest, 3, no)?;
                    domain.1 = [v[0], v[1], v[2]];
                }
                "LUT_1D_INPUT_RANGE" => {
                    let v = floats(rest, 2, no)?;
                    range1 = Some((v[0], v[1]));
                }
                "LUT_3D_INPUT_RANGE" => {
                    let v = floats(rest, 2, no)?;
                    range3 = Some((v[0], v[1]));
                }
                _ => {}
            }
            continue;
        }
        rows.push(rgb3(line.split_ascii_whitespace(), no)?);
    }
    if size1 == 0 && size3 == 0 {
        return Err("no LUT_1D_SIZE or LUT_3D_SIZE".into());
    }
    if size1 == 1 || size3 == 1 {
        return Err("a LUT needs at least two entries per axis".into());
    }
    let want = size1 + size3 * size3 * size3;
    if rows.len() != want {
        return Err(format!("expected {want} rows of data, found {}", rows.len()));
    }
    let span = |r: Option<(f32, f32)>| match r {
        Some((a, b)) => ([a; 3], [b; 3]),
        None => domain,
    };
    let shaper = (size1 > 0).then(|| {
        let (min, max) = span(range1);
        Lut1d { size: size1, data: rows[..size1].to_vec(), min, max }
    });
    if size3 == 0 {
        return Ok(LutFile::Lut1d(shaper.expect("size1 > 0")));
    }
    let (min, max) = span(range3);
    let lut = Lut3d { size: size3, data: rows[size1..].to_vec(), min, max };
    Ok(LutFile::Lut3d { shaper, lut })
}

fn parse_spi1d(text: &str) -> R<LutFile> {
    let mut from = (0.0f32, 1.0f32);
    let mut length = 0usize;
    let mut components = 1usize;
    let mut values: Vec<f32> = Vec::new();
    let mut in_data = false;
    for (i, raw) in text.lines().enumerate() {
        let no = i + 1;
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        if in_data {
            if line.starts_with('}') {
                in_data = false;
                continue;
            }
            for t in line.split_whitespace() {
                values.push(t.parse::<f32>().map_err(|_| format!("line {no}: {t:?} is not a number"))?);
            }
            continue;
        }
        let mut it = line.split_whitespace();
        match it.next() {
            Some("Version") => {}
            Some("From") => {
                let v = floats(&line[4..], 2, no)?;
                from = (v[0], v[1]);
            }
            Some("Length") => length = it.next().and_then(|s| s.parse().ok()).ok_or(format!("line {no}: bad Length"))?,
            Some("Components") => {
                components = it.next().and_then(|s| s.parse().ok()).ok_or(format!("line {no}: bad Components"))?
            }
            Some("{") => in_data = true,
            Some(other) => return Err(format!("line {no}: unexpected {other:?}")),
            None => {}
        }
    }
    if !(1..=3).contains(&components) {
        return Err(format!("{components} components are not supported"));
    }
    if length < 2 || values.len() != length * components {
        return Err(format!("expected {} values, found {}", length * components, values.len()));
    }
    let data = (0..length)
        .map(|i| {
            let v = &values[i * components..(i + 1) * components];
            match components {
                1 => [v[0]; 3],
                2 => [v[0], v[1], v[1]],
                _ => [v[0], v[1], v[2]],
            }
        })
        .collect();
    Ok(LutFile::Lut1d(Lut1d { size: length, data, min: [from.0; 3], max: [from.1; 3] }))
}

fn parse_spi3d(text: &str) -> R<LutFile> {
    let mut lines = text.lines().enumerate().filter(|(_, l)| !l.trim().is_empty() && !l.trim().starts_with('#'));
    let (_, head) = lines.next().ok_or("empty file")?;
    if !head.trim().starts_with("SPILUT") {
        return Err("missing SPILUT header".into());
    }
    lines.next().ok_or("missing channel line")?;
    let (no, sizes) = lines.next().ok_or("missing size line")?;
    let s: Vec<usize> = sizes.split_whitespace().filter_map(|t| t.parse().ok()).collect();
    if s.len() != 3 || s[0] != s[1] || s[1] != s[2] || s[0] < 2 {
        return Err(format!("line {}: the LUT must be a cube of at least 2 per axis", no + 1));
    }
    let n = s[0];
    let mut data = vec![[0.0f32; 3]; n * n * n];
    let mut seen = 0usize;
    for (i, l) in lines {
        let mut it = l.split_ascii_whitespace();
        let mut idx = [0usize; 3];
        for x in &mut idx {
            *x = it.next().and_then(|t| t.parse().ok()).filter(|&v| v < n).ok_or_else(|| format!("line {}: bad index", i + 1))?;
        }
        data[idx[0] + n * (idx[1] + n * idx[2])] = rgb3(it, i + 1)?;
        seen += 1;
    }
    if seen != n * n * n {
        return Err(format!("expected {} entries, found {seen}", n * n * n));
    }
    Ok(LutFile::Lut3d { shaper: None, lut: Lut3d { size: n, data, min: [0.0; 3], max: [1.0; 3] } })
}

fn parse_3dl(text: &str) -> R<LutFile> {
    let mut shaper: Option<usize> = None;
    let mut rows: Vec<[f32; 3]> = Vec::new();
    for (i, raw) in text.lines().enumerate() {
        let line = raw.split('#').next().unwrap_or("").trim();
        if line.is_empty() || line.starts_with("3DMESH") || line.starts_with("Mesh") || line.starts_with("LUT8") || line.starts_with("gamma") {
            continue;
        }
        let v: Vec<f32> = line
            .split_whitespace()
            .map(|t| t.parse::<f32>().map_err(|_| format!("line {}: {t:?} is not a number", i + 1)))
            .collect::<R<_>>()?;
        if shaper.is_none() {
            if v.len() < 2 {
                return Err(format!("line {}: expected the input grid values", i + 1));
            }
            shaper = Some(v.len());
            continue;
        }
        if v.len() != 3 {
            return Err(format!("line {}: expected 3 numbers, found {}", i + 1, v.len()));
        }
        rows.push([v[0], v[1], v[2]]);
    }
    let n = shaper.ok_or("no input grid line")?;
    if rows.len() != n * n * n {
        return Err(format!("expected {} rows for a {n}-point cube, found {}", n * n * n, rows.len()));
    }
    let max = rows.iter().flat_map(|r| r.iter()).fold(0.0f32, |a, &b| a.max(b));
    let scale = [255.0f32, 1023.0, 4095.0, 16383.0, 65535.0].into_iter().find(|&s| max <= s).unwrap_or(max.max(1.0));
    let mut data = vec![[0.0f32; 3]; n * n * n];
    for (k, row) in rows.iter().enumerate() {
        let (r, g, b) = (k / (n * n), (k / n) % n, k % n);
        data[r + n * (g + n * b)] = row.map(|v| v / scale);
    }
    Ok(LutFile::Lut3d { shaper: None, lut: Lut3d { size: n, data, min: [0.0; 3], max: [1.0; 3] } })
}

fn parse_spimtx(text: &str) -> R<LutFile> {
    let v: Vec<f64> = text
        .split_whitespace()
        .map(|t| t.parse::<f64>().map_err(|_| format!("{t:?} is not a number")))
        .collect::<R<_>>()?;
    if v.len() != 12 {
        return Err(format!("expected 12 numbers, found {}", v.len()));
    }
    let mut m = [[0.0; 4]; 3];
    for r in 0..3 {
        for c in 0..4 {
            m[r][c] = v[r * 4 + c];
        }
        m[r][3] /= 65535.0;
    }
    Ok(LutFile::Matrix(m))
}

fn element<'a>(s: &'a str, tag: &str) -> Option<&'a str> {
    let open = format!("<{tag}");
    let start = s.find(&open)?;
    let after = &s[start + open.len()..];
    let gt = after.find('>')?;
    if after[..gt].ends_with('/') {
        return Some("");
    }
    let body = &after[gt + 1..];
    let end = body.find(&format!("</{tag}>"))?;
    Some(&body[..end])
}

fn triple(s: &str, tag: &str, default: f64) -> R<[f64; 3]> {
    match element(s, tag) {
        None => Ok([default; 3]),
        Some(body) => {
            let v: Vec<f64> = body.split_whitespace().filter_map(|t| t.parse().ok()).collect();
            if v.len() != 3 {
                return Err(format!("<{tag}> needs three numbers"));
            }
            Ok([v[0], v[1], v[2]])
        }
    }
}

fn parse_cdl(text: &str) -> R<LutFile> {
    let mut out = Vec::new();
    let mut rest = text;
    let is_open = |s: &str, i: usize| s[i + 16..].starts_with(|c: char| c.is_whitespace() || c == '>');
    while let Some(start) = rest.match_indices("<ColorCorrection").map(|(i, _)| i).find(|&i| is_open(rest, i)) {
        let block = &rest[start..];
        let end = block.find("</ColorCorrection>").ok_or("unterminated <ColorCorrection>")?;
        let body = &block[..end];
        let head_end = body.find('>').unwrap_or(0);
        let head = &body[..head_end];
        let id = head
            .find("id=")
            .and_then(|i| {
                let q = head[i + 3..].chars().next()?;
                let v = &head[i + 4..];
                v.find(q).map(|e| v[..e].to_string())
            })
            .unwrap_or_default();
        let sop = element(body, "SOPNode").unwrap_or(body);
        let sat = element(body, "SatNode")
            .and_then(|s| element(s, "Saturation"))
            .or_else(|| element(body, "Saturation"))
            .map(|s| s.trim().parse::<f64>().map_err(|_| "bad <Saturation>".to_string()))
            .transpose()?
            .unwrap_or(1.0);
        out.push(CdlEntry {
            id,
            slope: triple(sop, "Slope", 1.0)?,
            offset: triple(sop, "Offset", 0.0)?,
            power: triple(sop, "Power", 1.0)?,
            sat,
        });
        rest = &block[end + 18..];
    }
    if out.is_empty() {
        return Err("no <ColorCorrection> found".into());
    }
    Ok(LutFile::Cdl(out))
}

impl Lut1d {
    #[inline]
    fn pos(&self, c: usize, x: f32) -> f32 {
        let span = self.max[c] - self.min[c];
        let t = if span != 0.0 { (x - self.min[c]) / span } else { 0.0 };
        (t * (self.size - 1) as f32).clamp(0.0, (self.size - 1) as f32)
    }

    /// Looks a value up in channel `c` with linear interpolation (or nearest).
    #[inline]
    pub fn eval(&self, c: usize, x: f32, nearest: bool) -> f32 {
        let p = if x.is_nan() { 0.0 } else { self.pos(c, x) };
        if nearest {
            return self.data[p.round() as usize][c];
        }
        let i = (p as usize).min(self.size - 2);
        let f = p - i as f32;
        let a = self.data[i][c];
        let b = self.data[i + 1][c];
        a + (b - a) * f
    }

    /// The inverse of `eval` for a monotonic channel, found by search; flat runs map to their start.
    pub fn eval_inverse(&self, c: usize, y: f32) -> f32 {
        let n = self.size;
        let first = self.data[0][c];
        let last = self.data[n - 1][c];
        let rising = last >= first;
        let key = |i: usize| if rising { self.data[i][c] } else { -self.data[i][c] };
        let yy = if rising { y } else { -y };
        let to_x = |p: f32| self.min[c] + p / (n - 1) as f32 * (self.max[c] - self.min[c]);
        if yy <= key(0) {
            return to_x(0.0);
        }
        if yy >= key(n - 1) {
            return to_x((n - 1) as f32);
        }
        let (mut lo, mut hi) = (0usize, n - 1);
        while hi - lo > 1 {
            let mid = (lo + hi) / 2;
            if key(mid) <= yy {
                lo = mid;
            } else {
                hi = mid;
            }
        }
        let (a, b) = (key(lo), key(hi));
        let f = if b > a { (yy - a) / (b - a) } else { 0.0 };
        to_x(lo as f32 + f)
    }
}

impl Lut3d {
    #[inline]
    fn coord(&self, c: usize, x: f32) -> f32 {
        let span = self.max[c] - self.min[c];
        let t = if span != 0.0 { (x - self.min[c]) / span } else { 0.0 };
        let p = t * (self.size - 1) as f32;
        if p.is_nan() {
            0.0
        } else {
            p.clamp(0.0, (self.size - 1) as f32)
        }
    }

    #[inline]
    fn at(&self, r: usize, g: usize, b: usize) -> [f32; 3] {
        self.data[r + self.size * (g + self.size * b)]
    }

    /// Samples the cube at the entry nearest to `rgb`.
    pub fn nearest(&self, rgb: [f32; 3]) -> [f32; 3] {
        let r = self.coord(0, rgb[0]).round() as usize;
        let g = self.coord(1, rgb[1]).round() as usize;
        let b = self.coord(2, rgb[2]).round() as usize;
        self.at(r, g, b)
    }

    /// Samples the cube with trilinear interpolation.
    pub fn trilinear(&self, rgb: [f32; 3]) -> [f32; 3] {
        let n1 = self.size - 2;
        let (pr, pg, pb) = (self.coord(0, rgb[0]), self.coord(1, rgb[1]), self.coord(2, rgb[2]));
        let (r0, g0, b0) = ((pr as usize).min(n1), (pg as usize).min(n1), (pb as usize).min(n1));
        let (fr, fg, fb) = (pr - r0 as f32, pg - g0 as f32, pb - b0 as f32);
        let mut out = [0.0; 3];
        let c000 = self.at(r0, g0, b0);
        let c100 = self.at(r0 + 1, g0, b0);
        let c010 = self.at(r0, g0 + 1, b0);
        let c110 = self.at(r0 + 1, g0 + 1, b0);
        let c001 = self.at(r0, g0, b0 + 1);
        let c101 = self.at(r0 + 1, g0, b0 + 1);
        let c011 = self.at(r0, g0 + 1, b0 + 1);
        let c111 = self.at(r0 + 1, g0 + 1, b0 + 1);
        for k in 0..3 {
            let x00 = c000[k] + (c100[k] - c000[k]) * fr;
            let x10 = c010[k] + (c110[k] - c010[k]) * fr;
            let x01 = c001[k] + (c101[k] - c001[k]) * fr;
            let x11 = c011[k] + (c111[k] - c011[k]) * fr;
            let y0 = x00 + (x10 - x00) * fg;
            let y1 = x01 + (x11 - x01) * fg;
            out[k] = y0 + (y1 - y0) * fb;
        }
        out
    }

    /// A cube that undoes this one: over the range of its outputs, each entry starts at the grid node whose
    /// output is nearest and is refined by damped Gauss-Newton steps on the trilinear interpolant.
    pub fn inverted(&self) -> Lut3d {
        let n = self.size.clamp(33, 64);
        let mut lo = [f32::INFINITY; 3];
        let mut hi = [f32::NEG_INFINITY; 3];
        for v in &self.data {
            for c in 0..3 {
                lo[c] = lo[c].min(v[c]);
                hi[c] = hi[c].max(v[c]);
            }
        }
        for c in 0..3 {
            if hi[c] <= lo[c] {
                hi[c] = lo[c] + 1e-6;
            }
        }
        let s = self.size;
        let node_x = |i: usize| {
            let (r, g, b) = (i % s, (i / s) % s, i / (s * s));
            [r, g, b].map(|k| k as f32 / (s - 1) as f32).iter().enumerate().fold([0.0f32; 3], |mut acc, (c, t)| {
                acc[c] = self.min[c] + t * (self.max[c] - self.min[c]);
                acc
            })
        };
        const B: usize = 16;
        let cell = |v: [f32; 3]| [0, 1, 2].map(|c| (((v[c] - lo[c]) / (hi[c] - lo[c]) * B as f32) as usize).min(B - 1));
        let mut buckets: Vec<Vec<u32>> = vec![Vec::new(); B * B * B];
        for (i, v) in self.data.iter().enumerate() {
            let k = cell(*v);
            buckets[k[0] + B * (k[1] + B * k[2])].push(i as u32);
        }
        let nearest_node = |t: [f32; 3]| {
            let k = cell(t);
            let mut best = (f32::INFINITY, 0usize);
            for ring in 0..B {
                let lo_k = k.map(|v| v.saturating_sub(ring));
                let hi_k = k.map(|v| (v + ring).min(B - 1));
                for bz in lo_k[2]..=hi_k[2] {
                    for by in lo_k[1]..=hi_k[1] {
                        for bx in lo_k[0]..=hi_k[0] {
                            for &i in &buckets[bx + B * (by + B * bz)] {
                                let v = self.data[i as usize];
                                let d = (v[0] - t[0]).powi(2) + (v[1] - t[1]).powi(2) + (v[2] - t[2]).powi(2);
                                if d < best.0 {
                                    best = (d, i as usize);
                                }
                            }
                        }
                    }
                }
                if best.0.is_finite() {
                    break;
                }
            }
            node_x(best.1)
        };
        let err = |x: [f32; 3], t: [f32; 3]| {
            let f = self.trilinear(x);
            ([0, 1, 2].map(|c| (f[c] - t[c]) as f64), f)
        };
        let norm = |e: &[f64; 3]| e[0] * e[0] + e[1] * e[1] + e[2] * e[2];
        let eps = [0, 1, 2].map(|c| ((self.max[c] - self.min[c]) * 1e-4).max(1e-7));
        let mut data = vec![[0.0f32; 3]; n * n * n];
        for (idx, out) in data.iter_mut().enumerate() {
            let (r, g, b) = (idx % n, (idx / n) % n, idx / (n * n));
            let target = [r, g, b].iter().enumerate().fold([0.0f32; 3], |mut acc, (c, &k)| {
                acc[c] = lo[c] + k as f32 / (n - 1) as f32 * (hi[c] - lo[c]);
                acc
            });
            let mut x = nearest_node(target);
            let (mut e, mut f) = err(x, target);
            let mut lambda = 1e-3f64;
            for _ in 0..30 {
                if norm(&e) < 1e-14 {
                    break;
                }
                let mut jac = [[0.0f64; 3]; 3];
                for c in 0..3 {
                    let mut xp = x;
                    let step = if x[c] + eps[c] <= self.max[c] { eps[c] } else { -eps[c] };
                    xp[c] += step;
                    let fp = self.trilinear(xp);
                    for (row, jr) in jac.iter_mut().enumerate() {
                        jr[c] = ((fp[row] - f[row]) / step) as f64;
                    }
                }
                let mut jtj = [[0.0f64; 3]; 3];
                let mut jte = [0.0f64; 3];
                for i in 0..3 {
                    for j in 0..3 {
                        jtj[i][j] = (0..3).map(|k| jac[k][i] * jac[k][j]).sum();
                    }
                    jte[i] = (0..3).map(|k| jac[k][i] * e[k]).sum();
                }
                let mut improved = false;
                for _ in 0..8 {
                    let mut a = jtj;
                    for (i, row) in a.iter_mut().enumerate() {
                        row[i] += lambda * (jtj[i][i] + 1e-12);
                    }
                    let Some(ai) = crate::colorimetry::invert(&a) else { break };
                    let d = crate::colorimetry::apply(&ai, jte);
                    let xn = [0, 1, 2].map(|c| (x[c] - d[c] as f32).clamp(self.min[c], self.max[c]));
                    let (en, fne) = err(xn, target);
                    if norm(&en) < norm(&e) {
                        (x, e, f) = (xn, en, fne);
                        lambda = (lambda * 0.3).max(1e-9);
                        improved = true;
                        break;
                    }
                    lambda *= 8.0;
                }
                if !improved {
                    break;
                }
            }
            *out = x;
        }
        Lut3d { size: n, data, min: lo, max: hi }
    }

    /// Samples the cube with tetrahedral interpolation.
    pub fn tetrahedral(&self, rgb: [f32; 3]) -> [f32; 3] {
        let n1 = self.size - 2;
        let (pr, pg, pb) = (self.coord(0, rgb[0]), self.coord(1, rgb[1]), self.coord(2, rgb[2]));
        let (r0, g0, b0) = ((pr as usize).min(n1), (pg as usize).min(n1), (pb as usize).min(n1));
        let (fr, fg, fb) = (pr - r0 as f32, pg - g0 as f32, pb - b0 as f32);
        let c000 = self.at(r0, g0, b0);
        let c111 = self.at(r0 + 1, g0 + 1, b0 + 1);
        let mut out = [0.0; 3];
        let (a, b, (t0, t1, t2)) = if fr > fg {
            if fg > fb {
                (self.at(r0 + 1, g0, b0), self.at(r0 + 1, g0 + 1, b0), (fr, fg, fb))
            } else if fr > fb {
                (self.at(r0 + 1, g0, b0), self.at(r0 + 1, g0, b0 + 1), (fr, fb, fg))
            } else {
                (self.at(r0, g0, b0 + 1), self.at(r0 + 1, g0, b0 + 1), (fb, fr, fg))
            }
        } else if fb > fg {
            (self.at(r0, g0, b0 + 1), self.at(r0, g0 + 1, b0 + 1), (fb, fg, fr))
        } else if fb > fr {
            (self.at(r0, g0 + 1, b0), self.at(r0, g0 + 1, b0 + 1), (fg, fb, fr))
        } else {
            (self.at(r0, g0 + 1, b0), self.at(r0 + 1, g0 + 1, b0), (fg, fr, fb))
        };
        for k in 0..3 {
            out[k] = c000[k] + (a[k] - c000[k]) * t0 + (b[k] - a[k]) * t1 + (c111[k] - b[k]) * t2;
        }
        out
    }
}
