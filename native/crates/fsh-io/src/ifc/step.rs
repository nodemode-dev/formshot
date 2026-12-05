use crate::error::{IoError, Result};
use crate::watch::{Stage, Watch};
use std::collections::HashMap;

const MAX_DEPTH: usize = 48;
const MAX_FILE: usize = u32::MAX as usize - 1;

#[derive(Clone, Copy)]
struct Rec {
    ty: u16,
    start: u32,
    end: u32,
}

/// One parameter of an entity instance; strings, enumerations and binaries borrow the file bytes undecoded.
#[derive(Clone, Debug, PartialEq)]
pub(crate) enum V<'a> {
    Null,
    Star,
    Int(i64),
    Real(f64),
    Str(&'a [u8]),
    Enum(&'a [u8]),
    Bin(&'a [u8]),
    Ref(u64),
    List(Vec<V<'a>>),
    Typed(&'a [u8], Box<V<'a>>),
}

pub(crate) static NULL: V<'static> = V::Null;

impl<'a> V<'a> {
    pub fn num(&self) -> Option<f64> {
        match self {
            V::Real(r) if r.is_finite() => Some(*r),
            V::Int(i) => Some(*i as f64),
            V::Typed(_, v) => v.num(),
            _ => None,
        }
    }

    pub fn int(&self) -> Option<i64> {
        match self {
            V::Int(i) => Some(*i),
            V::Real(r) if r.is_finite() && r.fract() == 0.0 && r.abs() < 9.0e15 => Some(*r as i64),
            V::Typed(_, v) => v.int(),
            _ => None,
        }
    }

    pub fn id(&self) -> Option<u64> {
        match self {
            V::Ref(r) => Some(*r),
            _ => None,
        }
    }

    pub fn list(&self) -> &[V<'a>] {
        match self {
            V::List(l) => l,
            _ => &[],
        }
    }

    pub fn text(&self) -> Option<String> {
        match self {
            V::Str(s) => Some(decode(s)),
            V::Typed(_, v) => v.text(),
            _ => None,
        }
    }

    pub fn enumeration(&self) -> Option<&'a [u8]> {
        match self {
            V::Enum(e) => Some(e),
            V::Typed(_, v) => v.enumeration(),
            _ => None,
        }
    }

    pub fn is_true(&self) -> Option<bool> {
        match self.enumeration()? {
            b"T" => Some(true),
            b"F" => Some(false),
            _ => None,
        }
    }
}

/// Parameter `i` of a parsed instance, `$` when missing.
pub(crate) fn at<'b, 'a>(args: &'b [V<'a>], i: usize) -> &'b V<'a> {
    args.get(i).unwrap_or(&NULL)
}

/// The DATA section of an ISO 10303-21 file, indexed: instance names to byte ranges and interned entity types.
/// Parameters are parsed on demand, so the index costs about 12 bytes per instance beside the file bytes.
pub(crate) struct Model<'a> {
    bytes: &'a [u8],
    pub schema: String,
    recs: Vec<Rec>,
    dense: Vec<u32>,
    sparse: HashMap<u64, u32>,
    types: Vec<Box<[u8]>>,
    type_of: HashMap<Box<[u8]>, u16>,
    by_type: Vec<Vec<u32>>,
    pub skipped: usize,
    pub truncated: bool,
}

fn is_ws(b: u8) -> bool {
    matches!(b, b' ' | b'\t' | b'\r' | b'\n' | 0x0c | 0x0b)
}

fn skip_ws(b: &[u8], mut i: usize) -> usize {
    loop {
        while i < b.len() && is_ws(b[i]) {
            i += 1;
        }
        if i + 1 < b.len() && b[i] == b'/' && b[i + 1] == b'*' {
            i = match find(b, i + 2, b"*/") {
                Some(e) => e + 2,
                None => b.len(),
            };
            continue;
        }
        return i;
    }
}

fn find(b: &[u8], from: usize, pat: &[u8]) -> Option<usize> {
    if from >= b.len() {
        return None;
    }
    b[from..].windows(pat.len()).position(|w| w == pat).map(|p| p + from)
}

fn skip_string(b: &[u8], mut i: usize) -> Option<usize> {
    i += 1;
    loop {
        let q = i + b.get(i..)?.iter().position(|&c| c == b'\'')?;
        if b.get(q + 1) == Some(&b'\'') {
            i = q + 2;
        } else {
            return Some(q + 1);
        }
    }
}

fn skip_to_semicolon(b: &[u8], mut i: usize) -> usize {
    while i < b.len() {
        match b[i] {
            b'\'' => i = skip_string(b, i).unwrap_or(b.len()),
            b';' => return i + 1,
            _ => i += 1,
        }
    }
    b.len()
}

fn matching_paren(b: &[u8], mut i: usize) -> Option<usize> {
    let mut depth = 0usize;
    while i < b.len() {
        match b[i] {
            b'(' => depth += 1,
            b')' => {
                depth = depth.checked_sub(1)?;
                if depth == 0 {
                    return Some(i + 1);
                }
            }
            b'\'' => {
                i = skip_string(b, i)?;
                continue;
            }
            b'"' => {
                i += 1 + b.get(i + 1..)?.iter().position(|&c| c == b'"')?;
            }
            b';' => return None,
            b'/' if b.get(i + 1) == Some(&b'*') => {
                i = find(b, i + 2, b"*/")? + 2;
                continue;
            }
            _ => {}
        }
        i += 1;
    }
    None
}

fn keyword_at(b: &[u8], i: usize, kw: &[u8]) -> bool {
    b.len() >= i + kw.len()
        && b[i..i + kw.len()].eq_ignore_ascii_case(kw)
        && b.get(i + kw.len()).is_none_or(|c| !c.is_ascii_alphanumeric() && *c != b'_')
}

fn ident_end(b: &[u8], mut i: usize) -> usize {
    while i < b.len() && (b[i].is_ascii_alphanumeric() || b[i] == b'_' || b[i] == b'-') {
        i += 1;
    }
    i
}

impl<'a> Model<'a> {
    /// Indexes a whole file; damaged instances are skipped and counted, a missing end is tolerated.
    pub fn index(bytes: &'a [u8], watch: &Watch) -> Result<Model<'a>> {
        if bytes.len() > MAX_FILE {
            return Err(IoError::Unsupported("IFC files over 4 GB are not read".into()));
        }
        let mut m = Model {
            bytes,
            schema: String::new(),
            recs: Vec::new(),
            dense: Vec::new(),
            sparse: HashMap::new(),
            types: Vec::new(),
            type_of: HashMap::new(),
            by_type: Vec::new(),
            skipped: 0,
            truncated: false,
        };
        let data = m.read_header()?;
        let b = bytes;
        let mut ids: Vec<u64> = Vec::with_capacity(bytes.len() / 80);
        m.recs.reserve(bytes.len() / 80);
        let mut i = data;
        let mut ended = false;
        let mut count = 0usize;
        while i < b.len() {
            i = skip_ws(b, i);
            if i >= b.len() {
                break;
            }
            count += 1;
            if count & 0x3FFF == 0 {
                watch.step(Stage::Reading, 0.6 * i as f32 / b.len() as f32)?;
            }
            if b[i] != b'#' {
                if keyword_at(b, i, b"ENDSEC") {
                    ended = true;
                    break;
                }
                m.skipped += 1;
                i = skip_to_semicolon(b, i);
                continue;
            }
            match m.instance(i) {
                Some((id, rec, next)) => {
                    ids.push(id);
                    m.recs.push(rec);
                    i = next;
                }
                None => {
                    m.skipped += 1;
                    i = skip_to_semicolon(b, i + 1);
                }
            }
        }
        m.truncated = !ended;
        if m.recs.is_empty() {
            return Err(IoError::Malformed("the IFC file holds no entity instances".into()));
        }
        let max = ids.iter().copied().max().unwrap_or(0);
        if max <= (ids.len() as u64).saturating_mul(4) + 4096 {
            m.dense = vec![u32::MAX; max as usize + 1];
            for (k, &id) in ids.iter().enumerate() {
                m.dense[id as usize] = k as u32;
            }
        } else {
            m.sparse.reserve(ids.len());
            for (k, &id) in ids.iter().enumerate() {
                m.sparse.insert(id, k as u32);
            }
        }
        m.by_type = vec![Vec::new(); m.types.len()];
        for (k, r) in m.recs.iter().enumerate() {
            m.by_type[r.ty as usize].push(k as u32);
        }
        Ok(m)
    }

    fn read_header(&mut self) -> Result<usize> {
        let b = self.bytes;
        let mut i = skip_ws(b, 0);
        if !keyword_at(b, i, b"ISO-10303-21") {
            return Err(IoError::Malformed("not an ISO 10303-21 file".into()));
        }
        while i < b.len() {
            i = skip_ws(b, i);
            if keyword_at(b, i, b"DATA") {
                let j = skip_ws(b, i + 4);
                if b.get(j) == Some(&b';') {
                    return Ok(j + 1);
                }
                if b.get(j) == Some(&b'(') {
                    let e = matching_paren(b, j).unwrap_or(b.len());
                    return Ok(skip_ws(b, e) + 1);
                }
            }
            if keyword_at(b, i, b"FILE_SCHEMA") {
                let s = &b[i..b.len().min(i + 512)];
                if let Some(q) = s.iter().position(|&c| c == b'\'') {
                    let rest = &s[q + 1..];
                    let e = rest.iter().position(|&c| c == b'\'').unwrap_or(0);
                    self.schema = String::from_utf8_lossy(&rest[..e]).trim().to_ascii_uppercase();
                }
            }
            let j = skip_to_semicolon(b, i);
            if j <= i {
                break;
            }
            i = j;
        }
        Err(IoError::Malformed("the file has no DATA section".into()))
    }

    fn instance(&mut self, at: usize) -> Option<(u64, Rec, usize)> {
        let b = self.bytes;
        let mut i = at + 1;
        let ds = i;
        while i < b.len() && b[i].is_ascii_digit() {
            i += 1;
        }
        if i == ds || i - ds > 18 {
            return None;
        }
        let id: u64 = std::str::from_utf8(&b[ds..i]).ok()?.parse().ok()?;
        i = skip_ws(b, i);
        if b.get(i) != Some(&b'=') {
            return None;
        }
        i = skip_ws(b, i + 1);
        let ty = if b.get(i)?.is_ascii_alphabetic() {
            let e = ident_end(b, i);
            let t = self.intern(&b[i..e])?;
            i = skip_ws(b, e);
            t
        } else {
            self.intern(b"")?
        };
        if b.get(i) != Some(&b'(') {
            return None;
        }
        let end = matching_paren(b, i)?;
        let j = skip_ws(b, end);
        if b.get(j) != Some(&b';') {
            return None;
        }
        Some((id, Rec { ty, start: i as u32, end: end as u32 }, j + 1))
    }

    fn intern(&mut self, name: &[u8]) -> Option<u16> {
        if let Some(&t) = self.type_of.get(name) {
            return Some(t);
        }
        if self.types.len() >= u16::MAX as usize {
            return None;
        }
        let key: Box<[u8]> = name.to_ascii_uppercase().into();
        if let Some(&t) = self.type_of.get(&key) {
            return Some(t);
        }
        let t = self.types.len() as u16;
        self.types.push(key.clone());
        self.type_of.insert(key, t);
        if name != &*self.types[t as usize] {
            self.type_of.insert(name.into(), t);
        }
        Some(t)
    }

    pub fn len(&self) -> usize {
        self.recs.len()
    }

    /// Instance index of an instance name.
    pub fn find(&self, id: u64) -> Option<u32> {
        if self.dense.is_empty() {
            self.sparse.get(&id).copied()
        } else {
            self.dense.get(usize::try_from(id).ok()?).copied().filter(|&k| k != u32::MAX)
        }
    }

    /// Upper-case entity type of an instance.
    pub fn type_name(&self, k: u32) -> &[u8] {
        self.recs.get(k as usize).map(|r| &*self.types[r.ty as usize]).unwrap_or(b"")
    }

    pub fn is(&self, k: u32, name: &[u8]) -> bool {
        self.type_name(k) == name
    }

    /// Every instance of one entity type, in file order.
    pub fn all(&self, name: &str) -> &[u32] {
        match self.type_of.get(name.as_bytes()) {
            Some(&t) => &self.by_type[t as usize],
            None => &[],
        }
    }

    /// Raw bytes of an instance's parameter list, parentheses included.
    pub fn raw(&self, k: u32) -> &'a [u8] {
        match self.recs.get(k as usize) {
            Some(r) => &self.bytes[r.start as usize..r.end as usize],
            None => b"",
        }
    }

    /// Parsed parameters of an instance (empty when damaged).
    pub fn args(&self, k: u32) -> Vec<V<'a>> {
        let raw = self.raw(k);
        let mut p = Parser { b: raw, i: 0 };
        match p.value(0) {
            Some(V::List(l)) => l,
            _ => Vec::new(),
        }
    }

    /// Parameters of the instance a reference names.
    pub fn args_of(&self, v: &V) -> Option<(u32, Vec<V<'a>>)> {
        let k = self.find(v.id()?)?;
        Some((k, self.args(k)))
    }

    /// Byte range of the top-level parameter `n` inside `raw(k)`.
    pub fn arg_raw(&self, k: u32, n: usize) -> Option<&'a [u8]> {
        let raw = self.raw(k);
        let mut i = 1usize;
        let mut idx = 0usize;
        loop {
            let s = skip_ws(raw, i);
            let mut j = s;
            let mut depth = 0usize;
            while j < raw.len() {
                match raw[j] {
                    b'(' => depth += 1,
                    b')' if depth == 0 => break,
                    b')' => depth -= 1,
                    b',' if depth == 0 => break,
                    b'\'' => {
                        j = skip_string(raw, j)?;
                        continue;
                    }
                    _ => {}
                }
                j += 1;
            }
            if idx == n {
                return Some(&raw[s..j]);
            }
            if j >= raw.len() || raw[j] == b')' {
                return None;
            }
            idx += 1;
            i = j + 1;
        }
    }

    /// Numbers of a list of number lists (point lists, index lists), flattened, and the length of each inner list.
    pub fn tuples(&self, raw: &[u8]) -> Option<(Vec<f64>, Vec<u32>)> {
        let mut vals = Vec::new();
        let mut lens = Vec::new();
        let mut i = skip_ws(raw, 0);
        if raw.get(i) != Some(&b'(') {
            return None;
        }
        i += 1;
        loop {
            i = skip_ws(raw, i);
            match raw.get(i)? {
                b')' => return Some((vals, lens)),
                b',' => i += 1,
                b'(' => {
                    i += 1;
                    let before = vals.len();
                    loop {
                        i = skip_ws(raw, i);
                        match raw.get(i)? {
                            b')' => {
                                i += 1;
                                break;
                            }
                            b',' => i += 1,
                            _ => {
                                let (v, n) = number(&raw[i..])?;
                                vals.push(v);
                                i += n;
                            }
                        }
                    }
                    lens.push((vals.len() - before) as u32);
                }
                _ => return None,
            }
        }
    }

    /// Coordinates of an IfcCartesianPoint or ratios of an IfcDirection, without building values.
    pub fn coords(&self, k: u32) -> Option<([f64; 3], usize)> {
        let raw = self.arg_raw(k, 0)?;
        let mut i = skip_ws(raw, 0);
        if raw.get(i) != Some(&b'(') {
            return None;
        }
        i += 1;
        let mut out = [0.0; 3];
        let mut n = 0;
        loop {
            i = skip_ws(raw, i);
            match raw.get(i)? {
                b')' => break,
                b',' => i += 1,
                _ => {
                    let (v, used) = number(&raw[i..])?;
                    if n < 3 {
                        out[n] = v;
                    }
                    n += 1;
                    i += used;
                }
            }
        }
        if n == 0 {
            return None;
        }
        Some((out, n.min(3)))
    }
}

fn number(b: &[u8]) -> Option<(f64, usize)> {
    let mut e = 0;
    while e < b.len() && matches!(b[e], b'0'..=b'9' | b'+' | b'-' | b'.' | b'E' | b'e') {
        e += 1;
    }
    if e == 0 {
        return None;
    }
    let s = std::str::from_utf8(&b[..e]).ok()?;
    let v: f64 = s.parse().ok()?;
    v.is_finite().then_some((v, e))
}

struct Parser<'a> {
    b: &'a [u8],
    i: usize,
}

impl<'a> Parser<'a> {
    fn value(&mut self, depth: usize) -> Option<V<'a>> {
        if depth > MAX_DEPTH {
            return None;
        }
        self.i = skip_ws(self.b, self.i);
        let c = *self.b.get(self.i)?;
        match c {
            b'(' => {
                self.i += 1;
                let mut out = Vec::new();
                loop {
                    self.i = skip_ws(self.b, self.i);
                    match *self.b.get(self.i)? {
                        b')' => {
                            self.i += 1;
                            return Some(V::List(out));
                        }
                        b',' => self.i += 1,
                        _ => out.push(self.value(depth + 1)?),
                    }
                }
            }
            b'$' => {
                self.i += 1;
                Some(V::Null)
            }
            b'*' => {
                self.i += 1;
                Some(V::Star)
            }
            b'#' => {
                let s = self.i + 1;
                let mut e = s;
                while e < self.b.len() && self.b[e].is_ascii_digit() {
                    e += 1;
                }
                self.i = e;
                let id = std::str::from_utf8(&self.b[s..e]).ok()?.parse().ok()?;
                Some(V::Ref(id))
            }
            b'\'' => {
                let e = skip_string(self.b, self.i)?;
                let s = &self.b[self.i + 1..e - 1];
                self.i = e;
                Some(V::Str(s))
            }
            b'"' => {
                let s = self.i + 1;
                let e = s + self.b[s..].iter().position(|&c| c == b'"')?;
                self.i = e + 1;
                Some(V::Bin(&self.b[s..e]))
            }
            b'.' => {
                let s = self.i + 1;
                let e = s + self.b[s..].iter().position(|&c| c == b'.')?;
                self.i = e + 1;
                Some(V::Enum(&self.b[s..e]))
            }
            b'0'..=b'9' | b'+' | b'-' => {
                let s = self.i;
                let mut e = s;
                while e < self.b.len() && matches!(self.b[e], b'0'..=b'9' | b'+' | b'-' | b'.' | b'E' | b'e') {
                    e += 1;
                }
                self.i = e;
                let t = std::str::from_utf8(&self.b[s..e]).ok()?;
                if t.bytes().all(|c| c.is_ascii_digit() || c == b'-' || c == b'+') {
                    if let Ok(v) = t.parse::<i64>() {
                        return Some(V::Int(v));
                    }
                }
                t.parse::<f64>().ok().map(V::Real)
            }
            c if c.is_ascii_alphabetic() => {
                let s = self.i;
                let e = ident_end(self.b, s);
                self.i = skip_ws(self.b, e);
                if self.b.get(self.i) != Some(&b'(') {
                    return None;
                }
                self.i += 1;
                let inner = self.value(depth + 1)?;
                self.i = skip_ws(self.b, self.i);
                if self.b.get(self.i) != Some(&b')') {
                    return None;
                }
                self.i += 1;
                Some(V::Typed(&self.b[s..e], Box::new(inner)))
            }
            _ => None,
        }
    }
}

fn hex(b: &[u8]) -> Option<u32> {
    u32::from_str_radix(std::str::from_utf8(b).ok()?, 16).ok()
}

/// Decodes an ISO 10303-21 string body: doubled quotes, `\\`, `\S\`, `\X\`, `\X2\`, `\X4\` and code page switches;
/// other bytes are read as UTF-8.
pub(crate) fn decode(s: &[u8]) -> String {
    if !s.iter().any(|&c| c == b'\\' || c == b'\'') {
        return String::from_utf8_lossy(s).into_owned();
    }
    let mut out = String::with_capacity(s.len());
    let mut run: Vec<u8> = Vec::new();
    let flush = |run: &mut Vec<u8>, out: &mut String| {
        if !run.is_empty() {
            out.push_str(&String::from_utf8_lossy(run));
            run.clear();
        }
    };
    let mut i = 0;
    while i < s.len() {
        let c = s[i];
        if c == b'\'' && s.get(i + 1) == Some(&b'\'') {
            run.push(b'\'');
            i += 2;
            continue;
        }
        if c != b'\\' {
            run.push(c);
            i += 1;
            continue;
        }
        let rest = &s[i..];
        if rest.starts_with(b"\\\\") {
            run.push(b'\\');
            i += 2;
        } else if rest.starts_with(b"\\S\\") && rest.len() >= 4 {
            flush(&mut run, &mut out);
            out.push(char::from_u32(rest[3] as u32 + 128).unwrap_or('?'));
            i += 4;
        } else if rest.starts_with(b"\\X\\") && rest.len() >= 5 {
            flush(&mut run, &mut out);
            out.push(hex(&rest[3..5]).and_then(char::from_u32).unwrap_or('?'));
            i += 5;
        } else if rest.starts_with(b"\\X2\\") || rest.starts_with(b"\\X4\\") {
            flush(&mut run, &mut out);
            let width = if rest[2] == b'2' { 4 } else { 8 };
            let body_end = find(rest, 4, b"\\X0\\").unwrap_or(rest.len());
            let body = &rest[4..body_end];
            let units: Vec<u32> = body.chunks(width).filter(|c| c.len() == width).filter_map(hex).collect();
            if width == 4 {
                let u16s: Vec<u16> = units.iter().map(|&u| u as u16).collect();
                out.push_str(&String::from_utf16_lossy(&u16s));
            } else {
                out.extend(units.iter().map(|&u| char::from_u32(u).unwrap_or('?')));
            }
            i += (body_end + 4).min(rest.len());
        } else if rest.starts_with(b"\\P") && rest.len() >= 4 && rest[3] == b'\\' {
            i += 4;
        } else {
            run.push(c);
            i += 1;
        }
    }
    flush(&mut run, &mut out);
    out
}
