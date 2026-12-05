use super::ints;
use super::lz4;
use super::types::{elem, spec, stage_name, ty, Elem, Num, Shape};
use super::write::{ARRAY, COMPRESSED, INLINED, PAYLOAD};
use crate::error::{malformed, IoError, Result};
use crate::half_to_f32;
use crate::usd::{Prim, Property, PropertyKind, Reference, Specifier, Stage, Value};
use std::collections::HashMap;

const MIN_COMPRESSED: usize = 16;
const MAX_DEPTH: usize = 64;
const MAX_PRIM_DEPTH: usize = 1000;

enum Got {
    V(Value),
    Block,
    Samples(Vec<(f64, Value)>),
}

fn cut<T>(what: &str) -> Result<T> {
    malformed(format!("usdc: {what} runs past the end of the file"))
}

struct Crate<'a> {
    b: &'a [u8],
    ver: (u8, u8, u8),
    tokens: Vec<String>,
    strings: Vec<u32>,
    fields: Vec<(u32, u64)>,
    sets: Vec<u32>,
    paths: Vec<Option<String>>,
    specs: Vec<(u32, u32, u32)>,
}

fn ver_at_least(v: (u8, u8, u8), minor: u8) -> bool {
    v.0 > 0 || v.1 >= minor
}

impl<'a> Crate<'a> {
    fn bytes(&self, at: usize, n: usize, what: &str) -> Result<&'a [u8]> {
        match at.checked_add(n).and_then(|e| self.b.get(at..e)) {
            Some(s) => Ok(s),
            None => cut(what),
        }
    }

    fn u8(&self, at: usize) -> Result<u8> {
        Ok(self.bytes(at, 1, "a value")?[0])
    }

    fn u32(&self, at: usize) -> Result<u32> {
        let s = self.bytes(at, 4, "a value")?;
        Ok(u32::from_le_bytes([s[0], s[1], s[2], s[3]]))
    }

    fn u64(&self, at: usize) -> Result<u64> {
        let s = self.bytes(at, 8, "a value")?;
        let mut a = [0u8; 8];
        a.copy_from_slice(s);
        Ok(u64::from_le_bytes(a))
    }

    fn i64(&self, at: usize) -> Result<i64> {
        Ok(self.u64(at)? as i64)
    }

    fn count(&self, at: usize, each: usize, what: &str) -> Result<usize> {
        let n = self.u64(at)?;
        let room = self.b.len().saturating_sub(at + 8);
        let fits = |n: usize| if each == 0 { n / 1024 <= room } else { n.saturating_mul(each) <= room };
        match usize::try_from(n) {
            Ok(n) if fits(n) => Ok(n),
            _ => malformed(format!("usdc: {what} claims {n} entries, more than the file holds")),
        }
    }

    fn token(&self, i: u32) -> Result<String> {
        match self.tokens.get(i as usize) {
            Some(t) => Ok(t.clone()),
            None => malformed(format!("usdc: token index {i} is out of range")),
        }
    }

    fn string(&self, i: u32) -> Result<String> {
        match self.strings.get(i as usize) {
            Some(&t) => self.token(t),
            None => malformed(format!("usdc: string index {i} is out of range")),
        }
    }

    fn path(&self, i: u32) -> Result<String> {
        match self.paths.get(i as usize) {
            Some(p) => Ok(p.clone().unwrap_or_default()),
            None => malformed(format!("usdc: path index {i} is out of range")),
        }
    }

    fn offset(&self, r: u64) -> Result<usize> {
        let p = (r & PAYLOAD) as usize;
        if p >= self.b.len() {
            return cut("a value offset");
        }
        Ok(p)
    }

    fn u32_list(&self, at: usize, what: &str) -> Result<(Vec<u32>, usize)> {
        let n = self.count(at, 4, what)?;
        let s = self.bytes(at + 8, n * 4, what)?;
        Ok((s.chunks_exact(4).map(|c| u32::from_le_bytes([c[0], c[1], c[2], c[3]])).collect(), at + 8 + n * 4))
    }

    fn text_list(&self, at: usize, strings: bool, what: &str) -> Result<(Vec<String>, usize)> {
        let (ix, end) = self.u32_list(at, what)?;
        let v = ix.into_iter().map(|i| if strings { self.string(i) } else { self.token(i) }).collect::<Result<_>>()?;
        Ok((v, end))
    }

    fn path_list(&self, at: usize) -> Result<(Vec<String>, usize)> {
        let (ix, end) = self.u32_list(at, "a path list")?;
        Ok((ix.into_iter().map(|i| self.path(i)).collect::<Result<_>>()?, end))
    }

    fn read_numbers(&self, e: Elem, at: usize, n: usize) -> Result<Vec<f64>> {
        let size = e.num.size();
        let s = self.bytes(at, n.checked_mul(size).unwrap_or(usize::MAX), "an array")?;
        Ok(s.chunks_exact(size).map(|c| num_at(e.num, c)).collect())
    }

    fn scalar(&self, e: Elem, r: u64) -> Result<Value> {
        let comps: Vec<f64> = if r & INLINED != 0 {
            let p = (r & 0xFFFF_FFFF) as u32;
            let b = p.to_le_bytes();
            if e.num.size() * e.dim <= 4 {
                b.chunks_exact(e.num.size()).take(e.dim).map(|c| num_at(e.num, c)).collect()
            } else if e.shape == Shape::Scalar {
                match e.num {
                    Num::F64 => vec![f32::from_bits(p) as f64],
                    Num::I64 => vec![p as i32 as f64],
                    _ => vec![p as f64],
                }
            } else if let Shape::Matrix(n) = e.shape {
                let mut m = vec![0.0; n * n];
                for i in 0..n {
                    m[i * n + i] = b[i] as i8 as f64;
                }
                m
            } else {
                b.iter().take(e.dim).map(|&x| x as i8 as f64).collect()
            }
        } else {
            if matches!(e.num, Num::I64 | Num::U64) && e.shape == Shape::Scalar {
                let v = self.u64(self.offset(r)?)?;
                return Ok(Value::Int64(v as i64));
            }
            self.read_numbers(e, self.offset(r)?, e.dim)?
        };
        Ok(scalar_value(e, &comps))
    }

    fn array(&self, e: Elem, r: u64) -> Result<Value> {
        if r & INLINED != 0 || r & PAYLOAD == 0 {
            return Ok(array_value(e, Vec::new()));
        }
        let mut at = self.offset(r)?;
        if !ver_at_least(self.ver, 5) {
            at += 4;
        }
        let n = if ver_at_least(self.ver, 7) {
            let n = self.u64(at)?;
            at += 8;
            n
        } else {
            let n = self.u32(at)? as u64;
            at += 4;
            n
        };
        let Some(n) = usize::try_from(n).ok().and_then(|n| n.checked_mul(e.dim)) else {
            return malformed("usdc: an array size is out of range");
        };
        let compressed = r & COMPRESSED != 0 && n >= MIN_COMPRESSED && e.shape == Shape::Scalar;
        if compressed && e.num.is_int() && ver_at_least(self.ver, 5) {
            let v: Vec<f64> = if e.num.size() == 8 {
                ints::read::<i64>(self.b, at, n)?.0.into_iter().map(|x| if e.num == Num::U64 { x as u64 as f64 } else { x as f64 }).collect()
            } else {
                let v = ints::read::<i32>(self.b, at, n)?.0;
                if e.num == Num::I32 {
                    return Ok(Value::IntArray(v));
                }
                v.into_iter().map(|x| if e.num == Num::U32 { x as u32 as f64 } else { x as f64 }).collect()
            };
            return Ok(array_value(e, v));
        }
        if compressed && !e.num.is_int() && ver_at_least(self.ver, 6) {
            let code = self.u8(at)?;
            let v: Vec<f64> = match code {
                b'i' => ints::read::<i32>(self.b, at + 1, n)?.0.into_iter().map(|x| x as f64).collect(),
                b't' => {
                    let lut_n = self.u32(at + 1)? as usize;
                    let lut = self.read_numbers(e, at + 5, lut_n)?;
                    let ix = ints::read::<i32>(self.b, at + 5 + lut_n * e.num.size(), n)?.0;
                    let mut v = Vec::with_capacity(n);
                    for i in ix {
                        match lut.get(i as u32 as usize) {
                            Some(&x) => v.push(x),
                            None => return malformed("usdc: a compressed float array indexes past its table"),
                        }
                    }
                    v
                }
                c => return malformed(format!("usdc: unknown float array coding {c}")),
            };
            return Ok(array_value(e, v));
        }
        if e.num == Num::F32 {
            let s = self.bytes(at, n.checked_mul(4).unwrap_or(usize::MAX), "an array")?;
            let f: Vec<f32> = s.chunks_exact(4).map(|c| f32::from_le_bytes([c[0], c[1], c[2], c[3]])).collect();
            return Ok(f32_array(e.dim, f));
        }
        if e.num == Num::I32 {
            let s = self.bytes(at, n.checked_mul(4).unwrap_or(usize::MAX), "an array")?;
            return Ok(Value::IntArray(s.chunks_exact(4).map(|c| i32::from_le_bytes([c[0], c[1], c[2], c[3]])).collect()));
        }
        Ok(array_value(e, self.read_numbers(e, at, n)?))
    }

    fn text_array(&self, t: u8, r: u64) -> Result<Vec<String>> {
        if r & INLINED != 0 || r & PAYLOAD == 0 {
            return Ok(Vec::new());
        }
        let mut at = self.offset(r)?;
        if !ver_at_least(self.ver, 5) {
            at += 4;
        }
        let n = if ver_at_least(self.ver, 7) {
            let n = self.count(at, 4, "a text array")?;
            at += 8;
            n
        } else {
            let n = self.u32(at)? as usize;
            at += 4;
            n
        };
        let s = self.bytes(at, n.checked_mul(4).unwrap_or(usize::MAX), "a text array")?;
        s.chunks_exact(4)
            .map(|c| {
                let i = u32::from_le_bytes([c[0], c[1], c[2], c[3]]);
                if t == ty::STRING {
                    self.string(i)
                } else {
                    self.token(i)
                }
            })
            .collect()
    }

    fn inline_or_u32(&self, r: u64) -> Result<u32> {
        if r & INLINED != 0 {
            Ok((r & 0xFFFF_FFFF) as u32)
        } else {
            self.u32(self.offset(r)?)
        }
    }

    fn dict_at(&self, at: usize, depth: usize) -> Result<(Vec<(String, Value)>, usize)> {
        let n = self.count(at, 12, "a dictionary")?;
        let mut at = at + 8;
        let mut out = Vec::with_capacity(n);
        for _ in 0..n {
            let key = self.string(self.u32(at)?)?;
            let off = self.i64(at + 4)?;
            let Some(r_at) = (at as i64 + 4).checked_add(off).and_then(|x| usize::try_from(x).ok()) else {
                return malformed("usdc: a dictionary entry points outside the file");
            };
            let r = self.u64(r_at)?;
            if let Got::V(v) = self.got(r, depth + 1, &key)? {
                out.push((key, v));
            }
            at = r_at + 8;
        }
        Ok((out, at))
    }

    fn list_op(&self, at: usize, mut item: impl FnMut(usize) -> Result<usize>) -> Result<()> {
        let head = self.u8(at)?;
        let mut at = at + 1;
        for bit in [1u8 << 1, 1 << 2, 1 << 5, 1 << 6] {
            if head & bit == 0 {
                continue;
            }
            let n = self.count(at, 1, "a list edit")?;
            at += 8;
            for _ in 0..n {
                at = item(at)?;
            }
        }
        Ok(())
    }

    fn references(&self, r: u64, payload: bool) -> Result<Vec<Reference>> {
        let mut out = Vec::new();
        let offset_pair = !payload || ver_at_least(self.ver, 8);
        self.list_op(self.offset(r)?, |at| {
            let asset = self.string(self.u32(at)?)?;
            let prim = self.path(self.u32(at + 4)?)?;
            out.push(Reference { asset, prim });
            let mut next = at + 8;
            if offset_pair {
                next += 16;
            }
            if !payload {
                next = self.dict_at(next, MAX_DEPTH - 1)?.1;
            }
            Ok(next)
        })?;
        Ok(out)
    }

    fn got(&self, r: u64, depth: usize, what: &str) -> Result<Got> {
        if depth > MAX_DEPTH {
            return malformed("usdc: values nest too deeply");
        }
        let t = ((r >> 48) & 0xFF) as u8;
        let array = r & ARRAY != 0;
        if let Some(e) = elem(t) {
            return Ok(Got::V(if array { self.array(e, r)? } else { self.scalar(e, r)? }));
        }
        let v = match t {
            ty::STRING | ty::TOKEN | ty::ASSET | ty::PATH_EXPRESSION if array => {
                let a = self.text_array(if t == ty::TOKEN { ty::TOKEN } else { ty::STRING }, r)?;
                match t {
                    ty::TOKEN => Value::TokenArray(a),
                    ty::ASSET => Value::AssetArray(a),
                    _ => Value::StringArray(a),
                }
            }
            ty::STRING | ty::PATH_EXPRESSION => Value::String(self.string(self.inline_or_u32(r)?)?),
            ty::TOKEN => Value::Token(self.token(self.inline_or_u32(r)?)?),
            ty::ASSET => Value::Asset(self.token(self.inline_or_u32(r)?)?),
            ty::SPECIFIER => Value::Token(
                match self.inline_or_u32(r)? {
                    0 => "def",
                    1 => "over",
                    _ => "class",
                }
                .into(),
            ),
            ty::VARIABILITY => Value::Token(if self.inline_or_u32(r)? == 1 { "uniform" } else { "varying" }.into()),
            ty::PERMISSION => Value::Token(if self.inline_or_u32(r)? == 1 { "private" } else { "public" }.into()),
            ty::DICTIONARY => {
                if r & INLINED != 0 {
                    Value::Dictionary(Vec::new())
                } else {
                    Value::Dictionary(self.dict_at(self.offset(r)?, depth)?.0)
                }
            }
            ty::VARIANT_SELECTION_MAP => {
                let at = self.offset(r)?;
                let n = self.count(at, 8, "a variant selection")?;
                let mut d = Vec::with_capacity(n);
                for i in 0..n {
                    let k = self.string(self.u32(at + 8 + i * 8)?)?;
                    let v = self.string(self.u32(at + 12 + i * 8)?)?;
                    d.push((k, Value::String(v)));
                }
                Value::Dictionary(d)
            }
            ty::TOKEN_LIST_OP | ty::STRING_LIST_OP => {
                let mut items = Vec::new();
                self.list_op(self.offset(r)?, |at| {
                    let i = self.u32(at)?;
                    items.push(if t == ty::STRING_LIST_OP { self.string(i)? } else { self.token(i)? });
                    Ok(at + 4)
                })?;
                if t == ty::STRING_LIST_OP {
                    Value::StringArray(items)
                } else {
                    Value::TokenArray(items)
                }
            }
            ty::PATH_LIST_OP => {
                let mut items = Vec::new();
                self.list_op(self.offset(r)?, |at| {
                    items.push(Reference { asset: String::new(), prim: self.path(self.u32(at)?)? });
                    Ok(at + 4)
                })?;
                Value::References(items)
            }
            ty::INT_LIST_OP | ty::UINT_LIST_OP | ty::INT64_LIST_OP | ty::UINT64_LIST_OP => {
                let wide = t == ty::INT64_LIST_OP || t == ty::UINT64_LIST_OP;
                let mut items = Vec::new();
                self.list_op(self.offset(r)?, |at| {
                    items.push(if wide { self.u64(at)? as i32 } else { self.u32(at)? as i32 });
                    Ok(at + if wide { 8 } else { 4 })
                })?;
                Value::IntArray(items)
            }
            ty::REFERENCE_LIST_OP => Value::References(self.references(r, false)?),
            ty::PAYLOAD_LIST_OP => Value::References(self.references(r, true)?),
            ty::PAYLOAD => {
                let at = self.offset(r)?;
                Value::References(vec![Reference { asset: self.string(self.u32(at)?)?, prim: self.path(self.u32(at + 4)?)? }])
            }
            ty::PATH_VECTOR => {
                let mut p = self.path_list(self.offset(r)?)?.0;
                if p.len() == 1 {
                    Value::Path(p.remove(0))
                } else {
                    Value::References(p.into_iter().map(|prim| Reference { asset: String::new(), prim }).collect())
                }
            }
            ty::TOKEN_VECTOR => Value::TokenArray(self.text_list(self.offset(r)?, false, "a token list")?.0),
            ty::STRING_VECTOR => Value::StringArray(self.text_list(self.offset(r)?, true, "a string list")?.0),
            ty::DOUBLE_VECTOR | ty::LAYER_OFFSET_VECTOR => {
                let at = self.offset(r)?;
                let k = if t == ty::DOUBLE_VECTOR { 1 } else { 2 };
                let n = self.count(at, 8 * k, "a double list")?;
                let s = self.bytes(at + 8, n * 8 * k, "a double list")?;
                Value::DoubleArray(s.chunks_exact(8).map(|c| f64::from_le_bytes(c.try_into().unwrap_or_default())).collect())
            }
            ty::VALUE_BLOCK => return Ok(Got::Block),
            ty::VALUE | ty::UNREGISTERED_VALUE => {
                let at = self.offset(r)?;
                let off = self.i64(at)?;
                let Some(r_at) = (at as i64).checked_add(off).and_then(|x| usize::try_from(x).ok()) else {
                    return malformed("usdc: a value points outside the file");
                };
                return self.got(self.u64(r_at)?, depth + 1, what);
            }
            ty::TIME_SAMPLES => return Ok(Got::Samples(self.samples(r, depth)?)),
            _ => {
                return Err(IoError::Unsupported(format!(
                    "usdc: {what} holds a value of crate type {t}{}, which this reader does not know",
                    if array { "[]" } else { "" }
                )))
            }
        };
        Ok(Got::V(v))
    }

    fn samples(&self, r: u64, depth: usize) -> Result<Vec<(f64, Value)>> {
        let at = self.offset(r)?;
        let jump = |at: usize| -> Result<usize> {
            let off = self.i64(at)?;
            match (at as i64).checked_add(off).and_then(|x| usize::try_from(x).ok()) {
                Some(x) if x < self.b.len() => Ok(x),
                _ => malformed("usdc: time samples point outside the file"),
            }
        };
        let times_at = jump(at)?;
        let times = match self.got(self.u64(times_at)?, depth + 1, "time sample times")? {
            Got::V(Value::DoubleArray(t)) => t,
            Got::V(Value::Double(t)) => vec![t],
            _ => return malformed("usdc: time sample times are not doubles"),
        };
        let values_at = jump(times_at + 8)?;
        let n = self.count(values_at, 8, "time samples")?;
        if n != times.len() {
            return malformed("usdc: time samples have different numbers of times and values");
        }
        let mut out = Vec::with_capacity(n);
        for (i, t) in times.into_iter().enumerate() {
            if let Got::V(v) = self.got(self.u64(values_at + 8 + i * 8)?, depth + 1, "a time sample")? {
                out.push((t, v));
            }
        }
        Ok(out)
    }
}

fn num_at(n: Num, c: &[u8]) -> f64 {
    match n {
        Num::Bool | Num::U8 => c[0] as f64,
        Num::I32 => i32::from_le_bytes([c[0], c[1], c[2], c[3]]) as f64,
        Num::U32 => u32::from_le_bytes([c[0], c[1], c[2], c[3]]) as f64,
        Num::I64 => i64::from_le_bytes(c[..8].try_into().unwrap_or_default()) as f64,
        Num::U64 => u64::from_le_bytes(c[..8].try_into().unwrap_or_default()) as f64,
        Num::F16 => half_to_f32(u16::from_le_bytes([c[0], c[1]])) as f64,
        Num::F32 => f32::from_le_bytes([c[0], c[1], c[2], c[3]]) as f64,
        Num::F64 => f64::from_le_bytes(c[..8].try_into().unwrap_or_default()),
    }
}

fn f3(c: &[f64]) -> [f32; 3] {
    [c[0] as f32, c[1] as f32, c[2] as f32]
}

fn scalar_value(e: Elem, c: &[f64]) -> Value {
    match (e.num, e.dim, e.shape) {
        (Num::Bool, 1, _) => Value::Bool(c[0] != 0.0),
        (Num::U8 | Num::U32, 1, _) => Value::UInt(c[0] as u32),
        (Num::I32, 1, _) => Value::Int(c[0] as i32),
        (Num::I64 | Num::U64, 1, _) => Value::Int64(c[0] as i64),
        (Num::F16, 1, _) => Value::Half(c[0] as f32),
        (Num::F32, 1, _) => Value::Float(c[0] as f32),
        (Num::F64, 1, _) => Value::Double(c[0]),
        (Num::F64, 16, _) => {
            let mut m = [0.0; 16];
            m.copy_from_slice(c);
            Value::Matrix4d(m)
        }
        (Num::F64, 3, Shape::Vector) => Value::Double3([c[0], c[1], c[2]]),
        (Num::F64, _, _) => Value::DoubleArray(c.to_vec()),
        (Num::I32, _, _) => Value::IntArray(c.iter().map(|&x| x as i32).collect()),
        (_, 2, _) => Value::Float2([c[0] as f32, c[1] as f32]),
        (_, 3, _) => Value::Float3(f3(c)),
        _ => Value::Float4([c[0] as f32, c[1] as f32, c[2] as f32, c[3] as f32]),
    }
}

fn f32_array(dim: usize, f: Vec<f32>) -> Value {
    match dim {
        1 => Value::FloatArray(f),
        2 => Value::Float2Array(f.chunks_exact(2).map(|c| [c[0], c[1]]).collect()),
        3 => Value::Float3Array(f.chunks_exact(3).map(|c| [c[0], c[1], c[2]]).collect()),
        _ => Value::Float4Array(f.chunks_exact(4).map(|c| [c[0], c[1], c[2], c[3]]).collect()),
    }
}

fn array_value(e: Elem, c: Vec<f64>) -> Value {
    match e.num {
        Num::Bool | Num::U8 | Num::I32 | Num::U32 => Value::IntArray(c.into_iter().map(|x| x as i64 as i32).collect()),
        Num::I64 | Num::U64 => Value::DoubleArray(c),
        Num::F64 if e.dim == 16 => {
            Value::Matrix4dArray(c.chunks_exact(16).map(|m| std::array::from_fn(|i| m[i])).collect())
        }
        Num::F64 => Value::DoubleArray(c),
        Num::F16 | Num::F32 => f32_array(e.dim, c.into_iter().map(|x| x as f32).collect()),
    }
}

fn section(c: &Crate, toc: &[(String, usize, usize)], name: &str) -> Result<usize> {
    match toc.iter().find(|s| s.0 == name) {
        Some(&(_, start, size)) if start.checked_add(size).is_some_and(|e| e <= c.b.len()) => Ok(start),
        Some(_) => malformed(format!("usdc: the {name} section runs past the end of the file")),
        None => malformed(format!("usdc: the file has no {name} section")),
    }
}

fn read_tables(c: &mut Crate) -> Result<()> {
    let toc_at = usize::try_from(c.u64(16)?).map_err(|_| IoError::Malformed("usdc: bad table of contents offset".into()))?;
    let n = c.count(toc_at, 32, "the table of contents")?;
    let mut toc = Vec::with_capacity(n);
    for i in 0..n {
        let at = toc_at + 8 + i * 32;
        let name = c.bytes(at, 16, "the table of contents")?;
        let name = String::from_utf8_lossy(&name[..name.iter().position(|&x| x == 0).unwrap_or(16)]).into_owned();
        let start = usize::try_from(c.u64(at + 16)?).unwrap_or(usize::MAX);
        let size = usize::try_from(c.u64(at + 24)?).unwrap_or(usize::MAX);
        toc.push((name, start, size));
    }

    let at = section(c, &toc, "TOKENS")?;
    let n = c.count(at, 0, "the token table")?;
    let raw = usize::try_from(c.u64(at + 8)?).unwrap_or(usize::MAX);
    let packed = usize::try_from(c.u64(at + 16)?).unwrap_or(usize::MAX);
    let body = c.bytes(at + 24, packed, "the token table")?;
    if raw / 256 > packed || n > raw {
        return malformed("usdc: the token table sizes do not agree");
    }
    let blob = lz4::decompress(body, raw)?;
    let mut tokens: Vec<String> = blob.split(|&x| x == 0).take(n).map(|s| String::from_utf8_lossy(s).into_owned()).collect();
    if tokens.len() < n {
        return malformed("usdc: the token table holds fewer tokens than it claims");
    }
    tokens.truncate(n);
    c.tokens = tokens;

    let at = section(c, &toc, "STRINGS")?;
    c.strings = c.u32_list(at, "the string table")?.0;

    let at = section(c, &toc, "FIELDS")?;
    let n = c.count(at, 0, "the field table")?;
    let (names, end) = ints::read::<i32>(c.b, at + 8, n)?;
    let size = usize::try_from(c.u64(end)?).unwrap_or(usize::MAX);
    let reps = lz4::decompress(c.bytes(end + 8, size, "the field table")?, n.saturating_mul(8))?;
    if reps.len() != n * 8 {
        return malformed("usdc: the field table holds fewer values than fields");
    }
    c.fields = names
        .into_iter()
        .zip(reps.chunks_exact(8))
        .map(|(t, r)| (t as u32, u64::from_le_bytes(r.try_into().unwrap_or_default())))
        .collect();

    let at = section(c, &toc, "FIELDSETS")?;
    let n = c.count(at, 0, "the field set table")?;
    c.sets = ints::read::<i32>(c.b, at + 8, n)?.0.into_iter().map(|x| x as u32).collect();

    let at = section(c, &toc, "PATHS")?;
    let total = c.u64(at)?;
    let n = c.count(at + 8, 0, "the path table")?;
    let total = match usize::try_from(total) {
        Ok(t) if t <= n.saturating_add(1024) => t,
        _ => return malformed("usdc: the path table sizes do not agree"),
    };
    let (indexes, end) = ints::read::<i32>(c.b, at + 16, n)?;
    let (elements, end) = ints::read::<i32>(c.b, end, n)?;
    let (jumps, _) = ints::read::<i32>(c.b, end, n)?;
    c.paths = build_paths(&c.tokens, total, &indexes, &elements, &jumps)?;

    let at = section(c, &toc, "SPECS")?;
    let n = c.count(at, 0, "the spec table")?;
    let (p, end) = ints::read::<i32>(c.b, at + 8, n)?;
    let (f, end) = ints::read::<i32>(c.b, end, n)?;
    let (k, _) = ints::read::<i32>(c.b, end, n)?;
    c.specs = p.into_iter().zip(f).zip(k).map(|((p, f), k)| (p as u32, f as u32, k as u32)).collect();
    Ok(())
}

fn build_paths(tokens: &[String], total: usize, indexes: &[i32], elements: &[i32], jumps: &[i32]) -> Result<Vec<Option<String>>> {
    let mut paths: Vec<Option<String>> = vec![None; total];
    if indexes.is_empty() {
        return Ok(paths);
    }
    let n = indexes.len();
    let mut stack: Vec<(usize, Option<String>)> = vec![(0, None)];
    let mut steps = 0usize;
    while let Some((mut cur, mut parent)) = stack.pop() {
        loop {
            steps += 1;
            if cur >= n || steps > n {
                return malformed("usdc: the path tree is damaged");
            }
            let this = cur;
            cur += 1;
            let path = match &parent {
                None => "/".to_string(),
                Some(p) => {
                    let e = elements[this];
                    let Some(name) = tokens.get(e.unsigned_abs() as usize) else {
                        return malformed("usdc: a path names a token out of range");
                    };
                    if e < 0 {
                        format!("{p}.{name}")
                    } else if p == "/" {
                        format!("/{name}")
                    } else {
                        format!("{p}/{name}")
                    }
                }
            };
            let Some(slot) = usize::try_from(indexes[this]).ok().and_then(|i| paths.get_mut(i)) else {
                return malformed("usdc: a path index is out of range");
            };
            *slot = Some(path.clone());
            let j = jumps[this];
            let child = j > 0 || j == -1;
            let sibling = j >= 0;
            if child {
                if sibling {
                    stack.push((this + j as usize, parent.clone()));
                }
                parent = Some(path);
            }
            if !child && !sibling {
                break;
            }
        }
    }
    Ok(paths)
}

struct Build<'c, 'a> {
    c: &'c Crate<'a>,
    by_path: HashMap<&'c str, usize>,
}

impl<'c, 'a> Build<'c, 'a> {
    fn fields(&self, spec: usize) -> Result<Vec<(String, u64)>> {
        let mut at = self.c.specs[spec].1 as usize;
        let mut out = Vec::new();
        loop {
            let Some(&f) = self.c.sets.get(at) else { return malformed("usdc: a field set is not terminated") };
            if f == u32::MAX {
                return Ok(out);
            }
            let Some(&(name, r)) = self.c.fields.get(f as usize) else {
                return malformed("usdc: a field set names a field out of range");
            };
            out.push((self.c.token(name)?, r));
            at += 1;
        }
    }

    fn value(&self, r: u64, what: &str) -> Result<Got> {
        self.c.got(r, 0, what)
    }

    fn names(&self, r: u64, what: &str) -> Result<Vec<String>> {
        match self.value(r, what)? {
            Got::V(Value::TokenArray(t)) => Ok(t),
            _ => malformed(format!("usdc: {what} is not a token list")),
        }
    }

    fn children_of(&self, path: &str, kinds: &[u32], prop: bool) -> Vec<String> {
        let mut out = Vec::new();
        for (i, s) in self.c.specs.iter().enumerate() {
            if !kinds.contains(&s.2) {
                continue;
            }
            let Some(Some(p)) = self.c.paths.get(s.0 as usize) else { continue };
            let (head, tail) = if prop {
                match p.rfind('.') {
                    Some(d) => (&p[..d], &p[d + 1..]),
                    None => continue,
                }
            } else {
                match p.rfind('/') {
                    Some(0) if path == "/" => ("/", &p[1..]),
                    Some(d) => (&p[..d], &p[d + 1..]),
                    None => continue,
                }
            };
            if head == path && !tail.is_empty() && !tail.contains('.') && self.by_path.get(p.as_str()) == Some(&i) {
                out.push(tail.to_string());
            }
        }
        out
    }

    fn metadata(&self, name: &str, r: u64, what: &str) -> Result<Option<(String, Value)>> {
        Ok(match self.value(r, what)? {
            Got::V(v) => Some((stage_name(name).to_string(), v)),
            _ => None,
        })
    }

    fn property(&self, path: &str, name: &str) -> Result<Option<Property>> {
        let full = format!("{path}.{name}");
        let Some(&spec) = self.by_path.get(full.as_str()) else { return Ok(None) };
        let kind = self.c.specs[spec].2;
        let mut metadata = Vec::new();
        let mut type_name = String::new();
        let mut value = None;
        let mut samples = Vec::new();
        let mut connections = Vec::new();
        let mut targets = Vec::new();
        let mut uniform = false;
        let mut custom = false;
        for (f, r) in self.fields(spec)? {
            let what = format!("{full} field {f}");
            match f.as_str() {
                "typeName" if kind == spec::ATTRIBUTE => {
                    if let Got::V(Value::Token(t)) = self.value(r, &what)? {
                        type_name = t;
                    }
                }
                "default" if kind == spec::ATTRIBUTE => {
                    if let Got::V(v) = self.value(r, &what)? {
                        value = Some(v);
                    }
                }
                "timeSamples" if kind == spec::ATTRIBUTE => {
                    if let Got::Samples(s) = self.value(r, &what)? {
                        samples = s;
                    }
                }
                "connectionPaths" | "targetPaths" => {
                    let list = match self.value(r, &what)? {
                        Got::V(Value::References(r)) => r.into_iter().map(|r| r.prim).collect(),
                        Got::V(Value::Path(p)) => vec![p],
                        _ => Vec::new(),
                    };
                    if f == "targetPaths" {
                        targets = list;
                    } else {
                        connections = list;
                    }
                }
                "variability" => {
                    uniform = matches!(self.value(r, &what)?, Got::V(Value::Token(t)) if t == "uniform");
                }
                "custom" if kind == spec::ATTRIBUTE => {
                    custom = matches!(self.value(r, &what)?, Got::V(Value::Bool(true)));
                }
                "targetChildren" | "connectionChildren" => {}
                _ => metadata.extend(self.metadata(&f, r, &what)?),
            }
        }
        let kind = if kind == spec::ATTRIBUTE {
            PropertyKind::Attribute { type_name, value, samples, connections, uniform, custom }
        } else {
            PropertyKind::Relationship { targets }
        };
        Ok(Some(Property { name: name.to_string(), kind, metadata }))
    }

    fn prim(&self, path: &str, name: &str, depth: usize) -> Result<Option<Prim>> {
        if depth > MAX_PRIM_DEPTH {
            return malformed("usdc: prims nest deeper than 1000 levels");
        }
        let Some(&spec) = self.by_path.get(path) else { return Ok(None) };
        if self.c.specs[spec].2 != spec::PRIM {
            return Ok(None);
        }
        let mut prim = Prim { name: name.to_string(), ..Prim::default() };
        let mut children = None;
        let mut properties = None;
        for (f, r) in self.fields(spec)? {
            let what = format!("{path} field {f}");
            match f.as_str() {
                "specifier" => {
                    prim.specifier = match self.value(r, &what)? {
                        Got::V(Value::Token(t)) if t == "over" => Specifier::Over,
                        Got::V(Value::Token(t)) if t == "class" => Specifier::Class,
                        _ => Specifier::Def,
                    }
                }
                "typeName" => {
                    if let Got::V(Value::Token(t)) = self.value(r, &what)? {
                        prim.type_name = t;
                    }
                }
                "primChildren" => children = Some(self.names(r, &what)?),
                "properties" => properties = Some(self.names(r, &what)?),
                "variantSetChildren" | "variantChildren" => {}
                _ => prim.metadata.extend(self.metadata(&f, r, &what)?),
            }
        }
        let properties = properties.unwrap_or_else(|| self.children_of(path, &[spec::ATTRIBUTE, spec::RELATIONSHIP], true));
        for p in properties {
            if let Some(p) = self.property(path, &p)? {
                prim.properties.push(p);
            }
        }
        let children = children.unwrap_or_else(|| self.children_of(path, &[spec::PRIM], false));
        for c in children {
            let child = if path == "/" { format!("/{c}") } else { format!("{path}/{c}") };
            if let Some(p) = self.prim(&child, &c, depth + 1)? {
                prim.children.push(p);
            }
        }
        Ok(Some(prim))
    }
}

pub(super) fn read(b: &[u8]) -> Result<Stage> {
    if b.len() < 88 || !b.starts_with(b"PXR-USDC") {
        return malformed("usdc: the file does not start with a crate header");
    }
    let ver = (b[8], b[9], b[10]);
    if ver.0 != 0 || ver.1 < 4 {
        return Err(IoError::Unsupported(format!(
            "usdc: crate version {}.{}.{} is not read (0.4.0 and later are)",
            ver.0, ver.1, ver.2
        )));
    }
    let mut c = Crate {
        b,
        ver,
        tokens: Vec::new(),
        strings: Vec::new(),
        fields: Vec::new(),
        sets: Vec::new(),
        paths: Vec::new(),
        specs: Vec::new(),
    };
    read_tables(&mut c)?;
    let mut by_path = HashMap::new();
    for (i, s) in c.specs.iter().enumerate() {
        match c.paths.get(s.0 as usize) {
            Some(Some(p)) => {
                by_path.entry(p.as_str()).or_insert(i);
            }
            _ => return malformed("usdc: a spec names a path out of range"),
        }
    }
    let build = Build { c: &c, by_path };
    let mut stage = Stage::default();
    let Some(&root) = build.by_path.get("/") else { return malformed("usdc: the file has no pseudo-root spec") };
    let mut children = None;
    for (f, r) in build.fields(root)? {
        let what = format!("layer field {f}");
        match f.as_str() {
            "primChildren" => children = Some(build.names(r, &what)?),
            _ => stage.metadata.extend(build.metadata(&f, r, &what)?),
        }
    }
    let children = children.unwrap_or_else(|| build.children_of("/", &[spec::PRIM], false));
    for name in children {
        if let Some(p) = build.prim(&format!("/{name}"), &name, 0)? {
            stage.roots.push(p);
        }
    }
    Ok(stage)
}
