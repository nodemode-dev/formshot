//! IES LM-63 photometric files (1986 without a header, 1991, 1995, 2002 and 2019): the reader, and the resampling of
//! the photometric web onto the fixed grid the tracers sample (`fsh_scene::lighting::IesTable`).

use std::fmt;

/// Most vertical or horizontal angles a file may list.
pub const MAX_ANGLES: usize = 10_000;
/// Most candela values a file may hold.
pub const MAX_VALUES: usize = 4_000_000;
/// Largest file the reader takes.
pub const MAX_IES_BYTES: usize = 64 << 20;

/// Why a file could not be read.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct IesError(pub String);

impl fmt::Display for IesError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "IES file: {}", self.0)
    }
}

impl std::error::Error for IesError {}

fn err<T>(m: impl Into<String>) -> Result<T, IesError> {
    Err(IesError(m.into()))
}

/// The standard edition a file declares.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum IesVersion {
    /// No header line (LM-63-1986).
    Lm63_1986,
    /// `IESNA91`.
    Lm63_1991,
    /// `IESNA:LM-63-1995`.
    Lm63_1995,
    /// `IESNA:LM-63-2002`.
    Lm63_2002,
    /// `IES:LM-63-2019`.
    Lm63_2019,
    /// A header line this reader does not know; read as 2002.
    Other,
}

impl IesVersion {
    /// Short name.
    pub fn name(self) -> &'static str {
        match self {
            IesVersion::Lm63_1986 => "LM-63-1986",
            IesVersion::Lm63_1991 => "LM-63-1991",
            IesVersion::Lm63_1995 => "LM-63-1995",
            IesVersion::Lm63_2002 => "LM-63-2002",
            IesVersion::Lm63_2019 => "LM-63-2019",
            IesVersion::Other => "unknown",
        }
    }

    /// Editions whose third number on the ballast line is the ballast-lamp photometric factor.
    fn has_lamp_factor(self) -> bool {
        matches!(self, IesVersion::Lm63_1986 | IesVersion::Lm63_1991 | IesVersion::Lm63_1995)
    }
}

/// The photometric coordinate system.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PhotometricType {
    /// Type C: polar axis through the luminaire's vertical (most architectural luminaires).
    C,
    /// Type B: polar axis through the luminaire's lateral axis (floodlights).
    B,
    /// Type A: polar axis through the luminaire's vertical, planes through it (automotive).
    A,
}

/// The `TILT` line.
#[derive(Clone, Debug, PartialEq)]
pub enum Tilt {
    /// `TILT=NONE`, or no tilt line at all.
    None,
    /// `TILT=INCLUDE` with its geometry code, angles and multipliers (read and reported, not applied).
    Include { geometry: i32, angles: Vec<f32>, factors: Vec<f32> },
    /// `TILT=<file>`: a separate tilt file (named, not read).
    File(String),
}

/// A parsed LM-63 file.
#[derive(Clone, Debug, PartialEq)]
pub struct IesFile {
    /// Declared edition.
    pub version: IesVersion,
    /// The header line as written (empty for 1986 files).
    pub header: String,
    /// Keyword lines (`[TEST] ...`) in file order, `[MORE]` lines joined to the one before; free text lines of a 1986
    /// file under `TEXT`.
    pub keywords: Vec<(String, String)>,
    /// The tilt block.
    pub tilt: Tilt,
    /// Number of lamps.
    pub lamps: f32,
    /// Rated lumens per lamp; -1 for absolute photometry.
    pub lumens_per_lamp: f32,
    /// Multiplier applied to every candela value.
    pub multiplier: f32,
    /// Coordinate system.
    pub photometric_type: PhotometricType,
    /// 1 feet, 2 metres.
    pub units: u32,
    /// Luminous opening width, length and height in `units`.
    pub size: [f32; 3],
    /// Ballast factor.
    pub ballast_factor: f32,
    /// Third number of the ballast line: the ballast-lamp photometric factor up to 1995, a reserved value in 2002 and
    /// the file generation type in 2019.
    pub ballast_third: f32,
    /// Input watts.
    pub input_watts: f32,
    /// Vertical angles in degrees, ascending.
    pub vertical: Vec<f32>,
    /// Horizontal angles in degrees, ascending.
    pub horizontal: Vec<f32>,
    /// Candela values as stored: one row of `vertical.len()` values per horizontal angle.
    pub candela: Vec<Vec<f32>>,
    /// What the reader tolerated.
    pub warnings: Vec<String>,
}

fn text_of(bytes: &[u8]) -> String {
    let b = bytes.strip_prefix(&[0xEF, 0xBB, 0xBF]).unwrap_or(bytes);
    match std::str::from_utf8(b) {
        Ok(s) => s.to_string(),
        Err(_) => b.iter().map(|&c| c as char).collect(),
    }
}

fn version_of(line: &str) -> Option<IesVersion> {
    let u = line.trim().to_ascii_uppercase();
    if u.starts_with("IESNA:LM-63-1995") {
        Some(IesVersion::Lm63_1995)
    } else if u.starts_with("IESNA:LM-63-2002") {
        Some(IesVersion::Lm63_2002)
    } else if u.starts_with("IES:LM-63-2019") || u.starts_with("IESNA:LM-63-2019") {
        Some(IesVersion::Lm63_2019)
    } else if u.starts_with("IESNA91") || u.starts_with("IESNA:LM-63-1991") {
        Some(IesVersion::Lm63_1991)
    } else if u.starts_with("IESNA") || u.starts_with("IES:") {
        Some(IesVersion::Other)
    } else {
        None
    }
}

fn tilt_value(line: &str) -> Option<String> {
    let t = line.trim_start();
    if t.len() < 4 || !t[..4].eq_ignore_ascii_case("TILT") {
        return None;
    }
    let rest = t[4..].trim_start();
    let rest = rest.strip_prefix('=').unwrap_or(rest);
    Some(rest.trim().to_string())
}

fn tokens(text: &str) -> impl Iterator<Item = &str> {
    text.split(|c: char| c.is_whitespace() || c == ',' || c == ';').filter(|t| !t.is_empty())
}

fn number(t: &str) -> Option<f64> {
    let v: f64 = t.trim().parse().ok()?;
    v.is_finite().then_some(v)
}

fn starts_numeric(line: &str) -> bool {
    tokens(line).next().is_some_and(|t| number(t).is_some())
}

struct Numbers<'a> {
    items: Vec<&'a str>,
    at: usize,
}

impl<'a> Numbers<'a> {
    fn left(&self) -> usize {
        self.items.len() - self.at
    }

    fn next(&mut self, what: &str) -> Result<f64, IesError> {
        let Some(t) = self.items.get(self.at) else {
            return err(format!("the file ends before {what}"));
        };
        self.at += 1;
        number(t).ok_or_else(|| IesError(format!("{what} is not a number: {t:?}")))
    }

    fn take(&mut self, n: usize, what: &str) -> Result<Vec<f32>, IesError> {
        (0..n).map(|_| self.next(what).map(|v| v as f32)).collect()
    }
}

fn count(v: f64, what: &str, max: usize) -> Result<usize, IesError> {
    if v.fract() != 0.0 || v < 1.0 || v > max as f64 {
        return err(format!("{what} must be a whole number from 1 to {max}, not {v}"));
    }
    Ok(v as usize)
}

/// Reads an LM-63 file. Tolerates a missing header (1986), unknown header editions, a missing `TILT` line, keyword
/// lines without brackets, commas or semicolons between numbers, numbers split across lines, a missing ballast line,
/// angles listed in descending order, negative candela values (set to zero) and text after the data.
pub fn parse(bytes: &[u8]) -> Result<IesFile, IesError> {
    if bytes.len() > MAX_IES_BYTES {
        return err(format!("larger than {} MiB", MAX_IES_BYTES >> 20));
    }
    let text = text_of(bytes).replace("\r\n", "\n").replace('\r', "\n");
    let lines: Vec<&str> = text.split('\n').collect();
    let mut i = 0;
    while i < lines.len() && lines[i].trim().is_empty() {
        i += 1;
    }
    if i == lines.len() {
        return err("the file is empty");
    }
    let mut warnings = Vec::new();
    let (version, header) = match version_of(lines[i]) {
        Some(v) => {
            i += 1;
            (v, lines[i - 1].trim().to_string())
        }
        None => (IesVersion::Lm63_1986, String::new()),
    };
    if version == IesVersion::Other {
        warnings.push(format!("unknown header {header:?}, read as LM-63-2002"));
    }
    let mut keywords: Vec<(String, String)> = Vec::new();
    let mut tilt_line: Option<String> = None;
    while i < lines.len() {
        let line = lines[i];
        if let Some(t) = tilt_value(line) {
            tilt_line = Some(t);
            i += 1;
            break;
        }
        let t = line.trim();
        if t.is_empty() {
            i += 1;
            continue;
        }
        if starts_numeric(t) && !t.starts_with('[') {
            warnings.push("no TILT line; read as TILT=NONE".into());
            break;
        }
        if let Some(rest) = t.strip_prefix('[') {
            let (key, value) = match rest.find(']') {
                Some(e) => (rest[..e].trim().to_ascii_uppercase(), rest[e + 1..].trim().to_string()),
                None => (rest.trim().to_ascii_uppercase(), String::new()),
            };
            if key == "MORE" {
                if let Some(last) = keywords.last_mut() {
                    if !last.1.is_empty() {
                        last.1.push(' ');
                    }
                    last.1.push_str(&value);
                    i += 1;
                    continue;
                }
            }
            keywords.push((key, value));
        } else {
            if version != IesVersion::Lm63_1986 {
                warnings.push(format!("line {} is not a keyword line; kept as text", i + 1));
            }
            keywords.push(("TEXT".into(), t.to_string()));
        }
        i += 1;
    }
    let rest = lines[i.min(lines.len())..].join("\n");
    let mut nums = Numbers { items: tokens(&rest).collect(), at: 0 };
    let tilt = match tilt_line.as_deref().map(str::trim) {
        None => Tilt::None,
        Some(t) if t.eq_ignore_ascii_case("NONE") || t.is_empty() => Tilt::None,
        Some(t) if t.eq_ignore_ascii_case("INCLUDE") => {
            let geometry = nums.next("the tilt geometry")? as i32;
            let n = nums.next("the number of tilt angles")?;
            if n.fract() != 0.0 || !(0.0..=MAX_ANGLES as f64).contains(&n) {
                return err(format!("the number of tilt angles must be a whole number from 0 to {MAX_ANGLES}"));
            }
            let angles = nums.take(n as usize, "a tilt angle")?;
            let factors = nums.take(n as usize, "a tilt multiplier")?;
            Tilt::Include { geometry, angles, factors }
        }
        Some(t) => {
            warnings.push(format!("TILT names the file {t:?}, which is not read"));
            Tilt::File(t.to_string())
        }
    };
    let lamps = nums.next("the number of lamps")? as f32;
    let lumens_per_lamp = nums.next("the lumens per lamp")? as f32;
    let multiplier = nums.next("the candela multiplier")? as f32;
    let nv = count(nums.next("the number of vertical angles")?, "the number of vertical angles", MAX_ANGLES)?;
    let nh = count(nums.next("the number of horizontal angles")?, "the number of horizontal angles", MAX_ANGLES)?;
    if nv * nh > MAX_VALUES {
        return err(format!("{nv} by {nh} candela values is more than {MAX_VALUES}"));
    }
    let photometric_type = match nums.next("the photometric type")? {
        t if t == 1.0 => PhotometricType::C,
        t if t == 2.0 => PhotometricType::B,
        t if t == 3.0 => PhotometricType::A,
        t => return err(format!("photometric type {t} is not 1 (C), 2 (B) or 3 (A)")),
    };
    let units = nums.next("the units type")?;
    let units = if units == 1.0 || units == 2.0 {
        units as u32
    } else {
        warnings.push(format!("units type {units} is not 1 or 2; read as metres"));
        2
    };
    let size = [nums.next("the width")? as f32, nums.next("the length")? as f32, nums.next("the height")? as f32];
    let data = nv + nh + nv * nh;
    let (ballast_factor, ballast_third, input_watts) = if nums.left() >= data + 3 {
        (nums.next("the ballast factor")? as f32, nums.next("the ballast line")? as f32, nums.next("the input watts")? as f32)
    } else {
        warnings.push("no ballast line; ballast factor 1".into());
        (1.0, 1.0, 0.0)
    };
    let mut vertical = nums.take(nv, "a vertical angle")?;
    let mut horizontal = nums.take(nh, "a horizontal angle")?;
    let mut candela = Vec::with_capacity(nh);
    for _ in 0..nh {
        candela.push(nums.take(nv, "a candela value")?);
    }
    if nums.left() > 0 {
        warnings.push(format!("{} values after the candela data were ignored", nums.left()));
    }
    if !multiplier.is_finite() || multiplier <= 0.0 {
        return err(format!("the candela multiplier must be greater than zero, not {multiplier}"));
    }
    let ballast_factor = if ballast_factor.is_finite() && ballast_factor > 0.0 {
        ballast_factor
    } else {
        warnings.push(format!("ballast factor {ballast_factor} read as 1"));
        1.0
    };
    order(&mut vertical, &mut candela, true, "vertical", &mut warnings)?;
    order(&mut horizontal, &mut candela, false, "horizontal", &mut warnings)?;
    let mut negative = 0usize;
    for row in candela.iter_mut() {
        for v in row.iter_mut() {
            if *v < 0.0 {
                *v = 0.0;
                negative += 1;
            }
        }
    }
    if negative > 0 {
        warnings.push(format!("{negative} negative candela values set to zero"));
    }
    Ok(IesFile {
        version,
        header,
        keywords,
        tilt,
        lamps,
        lumens_per_lamp,
        multiplier,
        photometric_type,
        units,
        size,
        ballast_factor,
        ballast_third,
        input_watts,
        vertical,
        horizontal,
        candela,
        warnings,
    })
}

fn order(angles: &mut [f32], candela: &mut [Vec<f32>], vertical: bool, what: &str, warnings: &mut Vec<String>) -> Result<(), IesError> {
    if angles.windows(2).all(|w| w[0] < w[1]) {
        return Ok(());
    }
    if angles.windows(2).all(|w| w[0] > w[1]) {
        angles.reverse();
        if vertical {
            candela.iter_mut().for_each(|r| r.reverse());
        } else {
            candela.reverse();
        }
        warnings.push(format!("{what} angles were listed in descending order"));
        return Ok(());
    }
    if angles.len() == 1 {
        return Ok(());
    }
    err(format!("{what} angles must rise (or fall) strictly"))
}

/// How a type C file's horizontal angles cover the circle.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Symmetry {
    /// One horizontal angle: the same in every plane.
    Axial,
    /// 0 to 90 degrees, mirrored into the other quadrants.
    Quadrant,
    /// 0 to 180 degrees, mirrored across the 0-180 plane.
    Bilateral,
    /// 90 to 270 degrees, mirrored across the 90-270 plane.
    BilateralCross,
    /// The whole circle (wrapping from the last angle to the first plus 360).
    Full,
    /// Some other range: directions outside it read the nearest edge plane.
    Partial,
}

impl Symmetry {
    /// Short name.
    pub fn name(self) -> &'static str {
        match self {
            Symmetry::Axial => "axial",
            Symmetry::Quadrant => "quadrant",
            Symmetry::Bilateral => "bilateral_0_180",
            Symmetry::BilateralCross => "bilateral_90_270",
            Symmetry::Full => "full",
            Symmetry::Partial => "partial",
        }
    }
}

fn near(a: f32, b: f32) -> bool {
    (a - b).abs() < 1.0e-3
}

impl IesFile {
    /// Every candela value is multiplied by this: the candela multiplier times the ballast factor, times the
    /// ballast-lamp photometric factor for editions up to 1995.
    pub fn factor(&self) -> f32 {
        let blp = if self.version.has_lamp_factor() && self.ballast_third.is_finite() && self.ballast_third > 0.0 {
            self.ballast_third
        } else {
            1.0
        };
        self.multiplier * self.ballast_factor * blp
    }

    /// How the horizontal angles cover the circle (meaningful for type C; types A and B mirror a 0..90 range).
    pub fn symmetry(&self) -> Symmetry {
        let h = &self.horizontal;
        let (first, last) = (h[0], h[h.len() - 1]);
        if h.len() == 1 {
            Symmetry::Axial
        } else if near(first, 0.0) && near(last, 90.0) {
            Symmetry::Quadrant
        } else if near(first, 0.0) && near(last, 180.0) {
            Symmetry::Bilateral
        } else if near(first, 90.0) && near(last, 270.0) {
            Symmetry::BilateralCross
        } else if last - first > 180.0 {
            Symmetry::Full
        } else {
            Symmetry::Partial
        }
    }

    /// Largest candela value of the file, with its multipliers.
    pub fn max_candela(&self) -> f32 {
        self.candela.iter().flatten().fold(0.0f32, |m, v| m.max(*v)) * self.factor()
    }
}
