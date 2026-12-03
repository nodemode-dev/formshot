//! What a STEP or IGES file says about itself without the worker: header, length unit, entity counts, and for IGES
//! the colour and label of each solid (the worker's XDE read drops IGES colours).

use std::collections::BTreeMap;

/// Length unit a file declares, as FormShot names units (mm, cm, m, in, ft), or the file's own name for others.
pub type Unit = String;

/// One IGES manifold solid (entity 186) in directory order.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct IgesSolid {
    /// Colour in linear RGB 0..1, when the solid has one.
    pub rgb: Option<[f32; 3]>,
    /// Name from the solid's name property (406 form 15), else its directory label.
    pub name: String,
}

/// Header facts of a CAD file.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Header {
    /// Schema (STEP) or empty.
    pub schema: String,
    /// File name written in the header.
    pub name: String,
    /// The system that wrote the file.
    pub system: String,
    /// Declared length unit.
    pub unit: Option<Unit>,
    /// Counts of the entities that tell what the file holds.
    pub entities: BTreeMap<String, usize>,
    /// IGES solids with their colours and names, in directory order.
    pub solids: Vec<IgesSolid>,
}

const STEP_COUNTED: &[&str] = &[
    "PRODUCT",
    "NEXT_ASSEMBLY_USAGE_OCCURRENCE",
    "MANIFOLD_SOLID_BREP",
    "BREP_WITH_VOIDS",
    "SHELL_BASED_SURFACE_MODEL",
    "ADVANCED_FACE",
    "COLOUR_RGB",
    "STYLED_ITEM",
    "MAPPED_ITEM",
];

fn srgb_to_linear(v: f32) -> f32 {
    let v = v.clamp(0.0, 1.0);
    if v <= 0.040_45 {
        v / 12.92
    } else {
        ((v + 0.055) / 1.055).powf(2.4)
    }
}

fn quoted(s: &str) -> Vec<String> {
    let mut out = Vec::new();
    let mut cur: Option<String> = None;
    let mut chars = s.chars().peekable();
    while let Some(c) = chars.next() {
        match (&mut cur, c) {
            (None, '\'') => cur = Some(String::new()),
            (Some(t), '\'') if chars.peek() == Some(&'\'') => {
                t.push('\'');
                chars.next();
            }
            (Some(_), '\'') => out.extend(cur.take()),
            (Some(t), c) => t.push(c),
            _ => {}
        }
    }
    out
}

fn entity_text<'a>(text: &'a str, keyword: &str) -> Option<&'a str> {
    let at = text.find(keyword)?;
    let end = text[at..].find(';').map(|e| at + e).unwrap_or(text.len());
    Some(&text[at..end])
}

fn count_keyword(text: &str, keyword: &str) -> usize {
    let bytes = text.as_bytes();
    let mut n = 0;
    let mut from = 0;
    while let Some(i) = text[from..].find(keyword) {
        let at = from + i;
        let before = at.checked_sub(1).map(|b| bytes[b]);
        let after = bytes.get(at + keyword.len()).copied();
        let starts = before.is_none_or(|b| !(b.is_ascii_alphanumeric() || b == b'_'));
        if starts && matches!(after, Some(b'(') | Some(b' ')) {
            n += 1;
        }
        from = at + keyword.len();
    }
    n
}

fn step_unit(text: &str) -> Option<Unit> {
    let mut from = 0;
    while let Some(i) = text[from..].find("LENGTH_UNIT") {
        let at = from + i;
        from = at + 11;
        let start = text[..at].rfind('=').unwrap_or(0);
        let end = text[at..].find(';').map(|e| at + e).unwrap_or(text.len());
        let entity = &text[start..end];
        if entity.contains("CONVERSION_BASED_UNIT") {
            let name = quoted(entity).into_iter().next().unwrap_or_default().to_ascii_uppercase();
            return Some(
                match name.as_str() {
                    "INCH" | "IN" => "in",
                    "FOOT" | "FT" => "ft",
                    "MILLIMETRE" | "MILLIMETER" | "MM" => "mm",
                    "CENTIMETRE" | "CENTIMETER" | "CM" => "cm",
                    "METRE" | "METER" | "M" => "m",
                    other => return Some(other.to_ascii_lowercase()),
                }
                .to_string(),
            );
        }
        if let Some(si) = entity.find("SI_UNIT(") {
            let args = &entity[si + 8..];
            let prefix = args.split(',').next().unwrap_or("").trim();
            return Some(
                match prefix {
                    ".MILLI." => "mm",
                    ".CENTI." => "cm",
                    ".MICRO." => "micron",
                    ".KILO." => "km",
                    _ => "m",
                }
                .to_string(),
            );
        }
    }
    None
}

/// Reads a STEP file's header, unit and entity counts.
pub fn step(bytes: &[u8]) -> Header {
    let text = String::from_utf8_lossy(bytes);
    let mut h = Header::default();
    if let Some(e) = entity_text(&text, "FILE_SCHEMA") {
        h.schema = quoted(e).join(", ");
    }
    if let Some(e) = entity_text(&text, "FILE_NAME") {
        let q = quoted(e);
        h.name = q.first().cloned().unwrap_or_default();
        h.system = q.iter().rev().skip(1).take(2).find(|s| !s.trim().is_empty()).cloned().unwrap_or_default();
    }
    h.unit = step_unit(&text);
    for k in STEP_COUNTED {
        h.entities.insert(k.to_ascii_lowercase(), count_keyword(&text, k));
    }
    h
}

/// One STEP manifold solid in file order: its face colours in shell order (the order the worker numbers faces).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct StepSolid {
    /// Colour of each face of the outer shell, in linear RGB, when the file styles it.
    pub faces: Vec<Option<[f32; 3]>>,
}

fn refs(args: &str) -> Vec<u64> {
    let mut out = Vec::new();
    let b = args.as_bytes();
    let mut i = 0;
    let mut quoted = false;
    while i < b.len() {
        match b[i] {
            b'\'' => quoted = !quoted,
            b'#' if !quoted => {
                let s = i + 1;
                let mut e = s;
                while e < b.len() && b[e].is_ascii_digit() {
                    e += 1;
                }
                if let Ok(n) = args[s..e].parse() {
                    out.push(n);
                }
                i = e;
                continue;
            }
            _ => {}
        }
        i += 1;
    }
    out
}

fn records(text: &str) -> BTreeMap<u64, (&str, &str)> {
    let mut out = BTreeMap::new();
    let data = text.find("DATA;").map(|i| &text[i + 5..]).unwrap_or(text);
    let mut start = 0;
    let mut quoted = false;
    for (i, c) in data.char_indices() {
        match c {
            '\'' => quoted = !quoted,
            ';' if !quoted => {
                let rec = data[start..i].trim();
                start = i + 1;
                let Some(rest) = rec.strip_prefix('#') else { continue };
                let Some((id, body)) = rest.split_once('=') else { continue };
                let Ok(id) = id.trim().parse::<u64>() else { continue };
                let body = body.trim();
                let name_end = body.find('(').unwrap_or(body.len());
                out.insert(id, (body[..name_end].trim(), &body[name_end..]));
            }
            _ => {}
        }
    }
    out
}

const NAMED_COLOURS: &[(&str, [f32; 3])] = &[
    ("red", [1.0, 0.0, 0.0]),
    ("green", [0.0, 1.0, 0.0]),
    ("blue", [0.0, 0.0, 1.0]),
    ("yellow", [1.0, 1.0, 0.0]),
    ("magenta", [1.0, 0.0, 1.0]),
    ("cyan", [0.0, 1.0, 1.0]),
    ("black", [0.0, 0.0, 0.0]),
    ("white", [1.0, 1.0, 1.0]),
];

fn colour_from(recs: &BTreeMap<u64, (&str, &str)>, start: &[u64]) -> Option<[f32; 3]> {
    let mut frontier: Vec<u64> = start.to_vec();
    for _ in 0..10 {
        let mut next = Vec::new();
        for id in frontier {
            let Some((name, args)) = recs.get(&id) else { continue };
            match *name {
                "COLOUR_RGB" => {
                    let nums: Vec<f32> = args
                        .trim_matches(|c| c == '(' || c == ')')
                        .split(',')
                        .skip(1)
                        .filter_map(|s| s.trim().trim_end_matches('.').parse::<f32>().ok().or_else(|| s.trim().parse().ok()))
                        .collect();
                    if nums.len() >= 3 {
                        return Some([srgb_to_linear(nums[0]), srgb_to_linear(nums[1]), srgb_to_linear(nums[2])]);
                    }
                }
                "DRAUGHTING_PRE_DEFINED_COLOUR" => {
                    let q = quoted(args).into_iter().next().unwrap_or_default().to_ascii_lowercase();
                    if let Some((_, c)) = NAMED_COLOURS.iter().find(|(n, _)| *n == q) {
                        return Some(*c);
                    }
                }
                _ => next.extend(refs(args)),
            }
        }
        if next.is_empty() {
            return None;
        }
        frontier = next;
    }
    None
}

/// The face colours of every manifold solid in a STEP file, in file order; empty when the file styles no faces.
pub fn step_face_colours(bytes: &[u8]) -> Vec<StepSolid> {
    let text = String::from_utf8_lossy(bytes);
    if !text.contains("STYLED_ITEM") {
        return Vec::new();
    }
    let recs = records(&text);
    let mut face_colour: BTreeMap<u64, [f32; 3]> = BTreeMap::new();
    for (name, args) in recs.values() {
        if *name != "STYLED_ITEM" && *name != "OVER_RIDING_STYLED_ITEM" {
            continue;
        }
        let r = refs(args);
        let Some(&item) = (if *name == "STYLED_ITEM" { r.last() } else { r.get(r.len().saturating_sub(2)) }) else { continue };
        if recs.get(&item).is_some_and(|(n, _)| *n == "ADVANCED_FACE" || *n == "FACE_SURFACE") {
            let styles: Vec<u64> = r.iter().copied().filter(|x| *x != item).collect();
            if let Some(c) = colour_from(&recs, &styles) {
                face_colour.insert(item, c);
            }
        }
    }
    if face_colour.is_empty() {
        return Vec::new();
    }
    let mut out = Vec::new();
    for (name, args) in recs.values() {
        if *name != "MANIFOLD_SOLID_BREP" {
            continue;
        }
        let Some(shell) = refs(args).first().and_then(|s| recs.get(s)) else { continue };
        let faces = refs(shell.1).into_iter().map(|f| face_colour.get(&f).copied()).collect();
        out.push(StepSolid { faces });
    }
    out
}

fn columns(line: &[u8], from: usize, to: usize) -> &str {
    let end = to.min(line.len());
    let start = from.min(end);
    std::str::from_utf8(&line[start..end]).unwrap_or("").trim()
}

fn field(line: &[u8], index: usize) -> i64 {
    columns(line, index * 8, index * 8 + 8).parse().unwrap_or(0)
}

/// Splits IGES parameter data into fields, honouring Hollerith strings (`5Hhello`).
fn params(data: &str, delim: char, end: char) -> Vec<String> {
    let mut out = Vec::new();
    let mut cur = String::new();
    let chars: Vec<char> = data.chars().collect();
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        if c.is_ascii_digit() && cur.trim().chars().all(|d| d.is_ascii_digit()) {
            let mut j = i;
            while j < chars.len() && chars[j].is_ascii_digit() {
                j += 1;
            }
            if j < chars.len() && chars[j] == 'H' {
                let n: usize = (cur.trim().to_string() + &chars[i..j].iter().collect::<String>()).parse().unwrap_or(0);
                let text: String = chars.iter().skip(j + 1).take(n).collect();
                cur = text;
                i = j + 1 + n;
                continue;
            }
        }
        if c == delim || c == end {
            out.push(std::mem::take(&mut cur));
            if c == end {
                break;
            }
        } else {
            cur.push(c);
        }
        i += 1;
    }
    out
}

const IGES_UNITS: &[(i64, &str)] = &[(1, "in"), (2, "mm"), (4, "ft"), (5, "mi"), (6, "m"), (7, "km"), (8, "mil"), (9, "micron"), (10, "cm"), (11, "microinch")];
const IGES_STANDARD: &[[f32; 3]] =
    &[[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [1.0, 1.0, 0.0], [1.0, 0.0, 1.0], [0.0, 1.0, 1.0], [1.0, 1.0, 1.0]];

struct Entry {
    kind: i64,
    colour: i64,
    form: i64,
    label: String,
}

/// Reads an IGES file's global section, unit, entity counts and its solids' colours and names.
pub fn iges(bytes: &[u8]) -> Header {
    let mut h = Header::default();
    let mut global = String::new();
    let mut dir: Vec<&[u8]> = Vec::new();
    let mut pdata: BTreeMap<i64, String> = BTreeMap::new();
    for raw in bytes.split(|&b| b == b'\n') {
        let line = raw.strip_suffix(b"\r").unwrap_or(raw);
        match line.get(72) {
            Some(b'G') => global.push_str(&String::from_utf8_lossy(&line[..72])),
            Some(b'D') => dir.push(line),
            Some(b'P') => {
                let back: i64 = columns(line, 64, 72).parse().unwrap_or(0);
                pdata.entry(back).or_default().push_str(&String::from_utf8_lossy(&line[..64.min(line.len())]));
            }
            _ => {}
        }
    }
    let g = global.trim_start();
    let (delim, end) = if g.starts_with("1H") && g.len() > 6 {
        let mut c = g.chars();
        let d = c.nth(2).unwrap_or(',');
        let e = g.get(4..).and_then(|r| r.strip_prefix("1H")).and_then(|r| r.chars().next()).unwrap_or(';');
        (d, e)
    } else {
        (',', ';')
    };
    let gp = params(&global, delim, end);
    let gv = |i: usize| gp.get(i).map(|s| s.trim().to_string()).unwrap_or_default();
    h.name = gv(3);
    h.system = gv(4);
    let flag: i64 = gv(13).parse().unwrap_or(0);
    h.unit = IGES_UNITS.iter().find(|(f, _)| *f == flag).map(|(_, u)| u.to_string()).or_else(|| Some(gv(14).to_ascii_lowercase()).filter(|s| !s.is_empty()));
    let mut entries: BTreeMap<i64, Entry> = BTreeMap::new();
    for (i, pair) in dir.chunks(2).enumerate() {
        let [l1, l2] = pair else { continue };
        let kind = field(l1, 0);
        *h.entities.entry(kind.to_string()).or_default() += 1;
        let label = columns(l2, 56, 64).to_string();
        entries.insert((i * 2 + 1) as i64, Entry { kind, colour: field(l2, 2), form: field(l2, 4), label });
    }
    let param_of = |de: i64| -> Vec<String> { pdata.get(&de).map(|d| params(d, delim, end)).unwrap_or_default() };
    let colour_of = |c: i64| -> Option<[f32; 3]> {
        if c > 0 {
            return IGES_STANDARD.get((c - 1) as usize).copied();
        }
        entries.get(&-c).filter(|e| e.kind == 314)?;
        let p = param_of(-c);
        let v = |i: usize| p.get(i).and_then(|s| s.trim().parse::<f32>().ok()).map(|x| srgb_to_linear(x / 100.0));
        Some([v(1)?, v(2)?, v(3)?])
    };
    for (de, e) in entries.iter().filter(|(_, e)| e.kind == 186) {
        let p = param_of(*de);
        let mut name = String::new();
        let voids: usize = p.get(3).and_then(|s| s.trim().parse().ok()).unwrap_or(0);
        let mut at = 4 + 2 * voids;
        let assoc: usize = p.get(at).and_then(|s| s.trim().parse().ok()).unwrap_or(0);
        at += 1 + assoc;
        let props: usize = p.get(at).and_then(|s| s.trim().parse().ok()).unwrap_or(0);
        for k in 0..props.min(64) {
            let ptr: i64 = p.get(at + 1 + k).and_then(|s| s.trim().parse().ok()).unwrap_or(0);
            if entries.get(&ptr).is_some_and(|x| x.kind == 406 && x.form == 15) {
                if let Some(n) = param_of(ptr).get(2).map(|s| s.trim().to_string()).filter(|s| !s.is_empty()) {
                    name = n;
                }
            }
        }
        if name.is_empty() {
            name = e.label.clone();
        }
        h.solids.push(IgesSolid { rgb: colour_of(e.colour), name });
    }
    h
}
