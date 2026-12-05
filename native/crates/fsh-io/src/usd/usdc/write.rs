use super::ints;
use super::lz4;
use super::types::{elem, f32_to_half, field_name, spec, ty, type_of_name, Elem, Num, Shape};
use crate::error::{IoError, Result};
use crate::usd::{Prim, Property, PropertyKind, Reference, Specifier, Stage, Value};
use std::borrow::Cow;
use std::collections::HashMap;

pub(super) const VERSION: [u8; 3] = [0, 8, 0];
pub(super) const ARRAY: u64 = 1 << 63;
pub(super) const INLINED: u64 = 1 << 62;
pub(super) const COMPRESSED: u64 = 1 << 61;
pub(super) const PAYLOAD: u64 = (1 << 48) - 1;
const MIN_COMPRESSED: usize = 16;
const PREPEND: u8 = 1 << 5;
const EXPLICIT: u8 = 1 | (1 << 1);

fn rep(t: u8, payload: u64) -> u64 {
    ((t as u64) << 48) | (payload & PAYLOAD)
}

fn unsupported<T>(msg: impl Into<String>) -> Result<T> {
    Err(IoError::Unsupported(msg.into()))
}

struct Node {
    token: u32,
    prop: bool,
    children: Vec<u32>,
}

#[derive(Default)]
struct Paths {
    nodes: Vec<Option<Node>>,
    index: HashMap<(u32, u32, bool), u32>,
    empty: Option<u32>,
}

enum Src<'a> {
    F32(Cow<'a, [f32]>),
    F64(Cow<'a, [f64]>),
    I32(&'a [i32]),
    I64(Vec<i64>),
    Bool(bool),
}

impl Src<'_> {
    fn len(&self) -> usize {
        match self {
            Src::F32(v) => v.len(),
            Src::F64(v) => v.len(),
            Src::I32(v) => v.len(),
            Src::I64(v) => v.len(),
            Src::Bool(_) => 1,
        }
    }

    fn is_int(&self) -> bool {
        matches!(self, Src::I32(_) | Src::I64(_) | Src::Bool(_))
    }

    fn f64_at(&self, i: usize) -> f64 {
        match self {
            Src::F32(v) => v[i] as f64,
            Src::F64(v) => v[i],
            Src::I32(v) => v[i] as f64,
            Src::I64(v) => v[i] as f64,
            Src::Bool(b) => *b as u8 as f64,
        }
    }

    fn i64_at(&self, i: usize) -> i64 {
        match self {
            Src::I32(v) => v[i] as i64,
            Src::I64(v) => v[i],
            Src::Bool(b) => *b as i64,
            Src::F32(v) => v[i] as i64,
            Src::F64(v) => v[i] as i64,
        }
    }
}

fn source(v: &Value) -> Option<(Src<'_>, bool)> {
    Some(match v {
        Value::Bool(b) => (Src::Bool(*b), false),
        Value::Int(i) => (Src::I64(vec![*i as i64]), false),
        Value::UInt(u) => (Src::I64(vec![*u as i64]), false),
        Value::Int64(i) => (Src::I64(vec![*i]), false),
        Value::Half(f) | Value::Float(f) => (Src::F32(Cow::Owned(vec![*f])), false),
        Value::Double(d) => (Src::F64(Cow::Owned(vec![*d])), false),
        Value::Float2(a) => (Src::F32(Cow::Borrowed(a)), false),
        Value::Float3(a) => (Src::F32(Cow::Borrowed(a)), false),
        Value::Float4(a) => (Src::F32(Cow::Borrowed(a)), false),
        Value::Double3(a) => (Src::F64(Cow::Borrowed(a)), false),
        Value::Matrix4d(a) => (Src::F64(Cow::Borrowed(a)), false),
        Value::IntArray(a) => (Src::I32(a), true),
        Value::FloatArray(a) => (Src::F32(Cow::Borrowed(a)), true),
        Value::DoubleArray(a) => (Src::F64(Cow::Borrowed(a)), true),
        Value::Float2Array(a) => (Src::F32(Cow::Borrowed(a.as_flattened())), true),
        Value::Float3Array(a) => (Src::F32(Cow::Borrowed(a.as_flattened())), true),
        Value::Float4Array(a) => (Src::F32(Cow::Borrowed(a.as_flattened())), true),
        Value::Matrix4dArray(a) => (Src::F64(Cow::Borrowed(a.as_flattened())), true),
        _ => return None,
    })
}

fn natural(v: &Value) -> Option<(u8, bool)> {
    Some(match v {
        Value::Bool(_) => (ty::BOOL, false),
        Value::Int(_) => (ty::INT, false),
        Value::Int64(_) => (ty::INT64, false),
        Value::UInt(_) => (ty::UINT, false),
        Value::Half(_) => (ty::HALF, false),
        Value::Float(_) => (ty::FLOAT, false),
        Value::Double(_) => (ty::DOUBLE, false),
        Value::String(_) => (ty::STRING, false),
        Value::Token(_) => (ty::TOKEN, false),
        Value::Asset(_) => (ty::ASSET, false),
        Value::Float2(_) => (ty::VEC2F, false),
        Value::Float3(_) => (ty::VEC3F, false),
        Value::Float4(_) => (ty::VEC4F, false),
        Value::Double3(_) => (ty::VEC3D, false),
        Value::Matrix4d(_) => (ty::MATRIX4D, false),
        Value::IntArray(_) => (ty::INT, true),
        Value::FloatArray(_) => (ty::FLOAT, true),
        Value::DoubleArray(_) => (ty::DOUBLE, true),
        Value::Float2Array(_) => (ty::VEC2F, true),
        Value::Float3Array(_) => (ty::VEC3F, true),
        Value::Float4Array(_) => (ty::VEC4F, true),
        Value::Matrix4dArray(_) => (ty::MATRIX4D, true),
        Value::TokenArray(_) => (ty::TOKEN, true),
        Value::StringArray(_) => (ty::STRING, true),
        Value::AssetArray(_) => (ty::ASSET, true),
        Value::Dictionary(_) => (ty::DICTIONARY, false),
        Value::Path(_) | Value::References(_) => return None,
    })
}

fn kind(v: &Value) -> &'static str {
    match v {
        Value::Bool(_) => "bool",
        Value::Int(_) => "int",
        Value::Int64(_) => "int64",
        Value::UInt(_) => "uint",
        Value::Half(_) => "half",
        Value::Float(_) => "float",
        Value::Double(_) => "double",
        Value::String(_) => "string",
        Value::Token(_) => "token",
        Value::Asset(_) => "asset",
        Value::Float2(_) => "float2",
        Value::Float3(_) => "float3",
        Value::Float4(_) => "float4",
        Value::Double3(_) => "double3",
        Value::Matrix4d(_) => "matrix4d",
        Value::IntArray(_) => "int[]",
        Value::FloatArray(_) => "float[]",
        Value::DoubleArray(_) => "double[]",
        Value::Float2Array(_) => "float2[]",
        Value::Float3Array(_) => "float3[]",
        Value::Float4Array(_) => "float4[]",
        Value::Matrix4dArray(_) => "matrix4d[]",
        Value::TokenArray(_) => "token[]",
        Value::StringArray(_) => "string[]",
        Value::AssetArray(_) => "asset[]",
        Value::Dictionary(_) => "dictionary",
        Value::Path(_) => "path",
        Value::References(_) => "references",
    }
}

fn int8(x: f64) -> Option<i8> {
    let i = x as i8;
    (i as f64 == x).then_some(i)
}

fn inline_numeric(e: Elem, src: &Src) -> Option<u64> {
    match e.shape {
        _ if e.num.size() * e.dim <= 4 => {
            let mut b = Vec::with_capacity(4);
            emit(src, e.num, &mut b);
            b.resize(4, 0);
            Some(u32::from_le_bytes([b[0], b[1], b[2], b[3]]) as u64)
        }
        Shape::Scalar if e.num == Num::F64 && e.id == ty::DOUBLE => {
            let d = src.f64_at(0);
            let f = d as f32;
            (f as f64 == d).then(|| f.to_bits() as u64)
        }
        Shape::Vector if e.num.size() * e.dim > 4 => {
            let mut b = [0u8; 4];
            for (i, slot) in b.iter_mut().enumerate().take(e.dim) {
                *slot = int8(src.f64_at(i))? as u8;
            }
            Some(u32::from_le_bytes(b) as u64)
        }
        Shape::Matrix(n) => {
            let mut b = [0u8; 4];
            for (r, slot) in b.iter_mut().enumerate().take(n) {
                for c in 0..n {
                    let x = src.f64_at(r * n + c);
                    if r == c {
                        *slot = int8(x)? as u8;
                    } else if x != 0.0 {
                        return None;
                    }
                }
            }
            Some(u32::from_le_bytes(b) as u64)
        }
        _ => None,
    }
}

fn emit(src: &Src, num: Num, out: &mut Vec<u8>) {
    let n = src.len();
    out.reserve(n * num.size());
    match (src, num) {
        (Src::F32(v), Num::F32) => {
            for x in v.iter() {
                out.extend_from_slice(&x.to_le_bytes());
            }
        }
        (Src::F64(v), Num::F64) => {
            for x in v.iter() {
                out.extend_from_slice(&x.to_le_bytes());
            }
        }
        (Src::I32(v), Num::I32) => {
            for x in v.iter() {
                out.extend_from_slice(&x.to_le_bytes());
            }
        }
        _ => {
            for i in 0..n {
                match num {
                    Num::Bool => out.push((src.i64_at(i) != 0) as u8),
                    Num::U8 => out.push(src.i64_at(i) as u8),
                    Num::I32 => out.extend_from_slice(&(src.i64_at(i) as i32).to_le_bytes()),
                    Num::U32 => out.extend_from_slice(&(src.i64_at(i) as u32).to_le_bytes()),
                    Num::I64 | Num::U64 => out.extend_from_slice(&src.i64_at(i).to_le_bytes()),
                    Num::F16 => out.extend_from_slice(&f32_to_half(src.f64_at(i) as f32).to_le_bytes()),
                    Num::F32 => out.extend_from_slice(&(src.f64_at(i) as f32).to_le_bytes()),
                    Num::F64 => out.extend_from_slice(&src.f64_at(i).to_le_bytes()),
                }
            }
        }
    }
}

struct Writer {
    out: Vec<u8>,
    tokens: Vec<String>,
    token_ix: HashMap<String, u32>,
    strings: Vec<u32>,
    string_ix: HashMap<String, u32>,
    paths: Paths,
    fields: Vec<(u32, u64)>,
    field_ix: HashMap<(u32, u64), u32>,
    sets: Vec<u32>,
    set_ix: HashMap<Vec<u32>, u32>,
    specs: Vec<(u32, u32, u32)>,
}

impl Writer {
    fn new() -> Self {
        let mut w = Writer {
            out: Vec::new(),
            tokens: Vec::new(),
            token_ix: HashMap::new(),
            strings: Vec::new(),
            string_ix: HashMap::new(),
            paths: Paths::default(),
            fields: Vec::new(),
            field_ix: HashMap::new(),
            sets: Vec::new(),
            set_ix: HashMap::new(),
            specs: Vec::new(),
        };
        w.out.extend_from_slice(b"PXR-USDC");
        w.out.extend_from_slice(&[VERSION[0], VERSION[1], VERSION[2], 0, 0, 0, 0, 0]);
        w.out.resize(88, 0);
        w.token("");
        w.paths.nodes.push(Some(Node { token: 0, prop: false, children: Vec::new() }));
        w
    }

    fn token(&mut self, s: &str) -> u32 {
        if let Some(&i) = self.token_ix.get(s) {
            return i;
        }
        let i = self.tokens.len() as u32;
        self.tokens.push(s.to_string());
        self.token_ix.insert(s.to_string(), i);
        i
    }

    fn string(&mut self, s: &str) -> u32 {
        if let Some(&i) = self.string_ix.get(s) {
            return i;
        }
        let t = self.token(s);
        let i = self.strings.len() as u32;
        self.strings.push(t);
        self.string_ix.insert(s.to_string(), i);
        i
    }

    fn child_path(&mut self, parent: u32, name: &str, prop: bool) -> Result<u32> {
        if name.is_empty() || name.contains(['/', '[', ']', '{', '}', '<', '>']) || (!prop && name.contains('.')) {
            return unsupported(format!("the USD path element \"{name}\" is not a plain prim or property name"));
        }
        let token = self.token(name);
        if let Some(&i) = self.paths.index.get(&(parent, token, prop)) {
            return Ok(i);
        }
        let i = self.paths.nodes.len() as u32;
        self.paths.nodes.push(Some(Node { token, prop, children: Vec::new() }));
        self.paths.index.insert((parent, token, prop), i);
        if let Some(Some(p)) = self.paths.nodes.get_mut(parent as usize) {
            p.children.push(i);
        }
        Ok(i)
    }

    fn path(&mut self, path: &str) -> Result<u32> {
        if path.is_empty() {
            if let Some(i) = self.paths.empty {
                return Ok(i);
            }
            let i = self.paths.nodes.len() as u32;
            self.paths.nodes.push(None);
            self.paths.empty = Some(i);
            return Ok(i);
        }
        let Some(rest) = path.strip_prefix('/') else {
            return unsupported(format!("the USD path \"{path}\" is not absolute"));
        };
        let (prims, prop) = match rest.rfind('/') {
            Some(slash) => match rest[slash..].find('.') {
                Some(dot) => (&rest[..slash + dot], Some(&rest[slash + dot + 1..])),
                None => (rest, None),
            },
            None => match rest.find('.') {
                Some(dot) => (&rest[..dot], Some(&rest[dot + 1..])),
                None => (rest, None),
            },
        };
        let mut at = 0u32;
        if !prims.is_empty() {
            for name in prims.split('/') {
                at = self.child_path(at, name, false)?;
            }
        }
        if let Some(prop) = prop {
            at = self.child_path(at, prop, true)?;
        }
        Ok(at)
    }

    fn here(&self) -> u64 {
        self.out.len() as u64
    }

    fn u64(&mut self, v: u64) {
        self.out.extend_from_slice(&v.to_le_bytes());
    }

    fn u32(&mut self, v: u32) {
        self.out.extend_from_slice(&v.to_le_bytes());
    }

    fn numeric(&mut self, e: Elem, array: bool, v: &Value, what: &str) -> Result<u64> {
        let Some((src, src_array)) = source(v) else {
            return unsupported(format!("{what}: a {} value cannot be written as a number", kind(v)));
        };
        let carrier = matches!(v, Value::IntArray(_) | Value::FloatArray(_) | Value::DoubleArray(_));
        let fits = if array { src_array && src.len() % e.dim == 0 } else { (!src_array || carrier) && src.len() == e.dim };
        let wide_carrier = array && matches!(e.num, Num::I64 | Num::U64) && matches!(v, Value::DoubleArray(_));
        if !fits || (e.num.is_int() && !src.is_int() && !wide_carrier) {
            return unsupported(format!("{what}: a {} value does not fit the crate type {}{}", kind(v), e.id, if array { "[]" } else { "" }));
        }
        if !array {
            if let Some(p) = inline_numeric(e, &src) {
                return Ok(rep(e.id, p) | INLINED);
            }
            let at = self.here();
            emit(&src, e.num, &mut self.out);
            return Ok(rep(e.id, at));
        }
        let count = src.len() / e.dim;
        if count == 0 {
            return Ok(rep(e.id, 0) | ARRAY | INLINED);
        }
        let at = self.here();
        self.u64(count as u64);
        if e.shape == Shape::Scalar && e.num.is_int() && e.num != Num::Bool && e.num != Num::U8 && count >= MIN_COMPRESSED {
            if e.num.size() == 4 {
                let v: Vec<i32> = (0..count).map(|i| src.i64_at(i) as i32).collect();
                ints::write(&v, &mut self.out);
            } else {
                let v: Vec<i64> = (0..count).map(|i| src.i64_at(i)).collect();
                ints::write(&v, &mut self.out);
            }
            return Ok(rep(e.id, at) | ARRAY | COMPRESSED);
        }
        emit(&src, e.num, &mut self.out);
        Ok(rep(e.id, at) | ARRAY)
    }

    fn text(&mut self, t: u8, s: &str) -> u32 {
        if t == ty::STRING {
            self.string(s)
        } else {
            self.token(s)
        }
    }

    fn textual(&mut self, t: u8, array: bool, v: &Value, what: &str) -> Result<u64> {
        match (array, v) {
            (false, Value::String(s) | Value::Token(s) | Value::Asset(s)) => Ok(rep(t, self.text(t, s) as u64) | INLINED),
            (true, Value::StringArray(a) | Value::TokenArray(a) | Value::AssetArray(a)) => {
                if a.is_empty() {
                    return Ok(rep(t, 0) | ARRAY | INLINED);
                }
                let element = if t == ty::ASSET { ty::STRING } else { t };
                let ix: Vec<u32> = a.iter().map(|s| self.text(element, s)).collect();
                let at = self.here();
                self.u64(ix.len() as u64);
                for i in ix {
                    self.u32(i);
                }
                Ok(rep(t, at) | ARRAY)
            }
            _ => unsupported(format!("{what}: a {} value does not fit a text type", kind(v))),
        }
    }

    fn typed(&mut self, t: u8, array: bool, v: &Value, what: &str) -> Result<u64> {
        if let Some(e) = elem(t) {
            return self.numeric(e, array, v, what);
        }
        match t {
            ty::STRING | ty::TOKEN | ty::ASSET => self.textual(t, array, v, what),
            ty::DICTIONARY => match v {
                Value::Dictionary(d) => self.dictionary(d, ty::DICTIONARY),
                _ => unsupported(format!("{what}: a {} value is not a dictionary", kind(v))),
            },
            _ => unsupported(format!("{what}: crate type {t} is not written")),
        }
    }

    fn value(&mut self, v: &Value, what: &str) -> Result<u64> {
        match v {
            Value::Path(p) => self.path_vector(std::slice::from_ref(p)),
            Value::References(r) => self.references(ty::REFERENCE_LIST_OP, r),
            _ => match natural(v) {
                Some((t, array)) => self.typed(t, array, v, what),
                None => unsupported(format!("{what}: a {} value has no crate type", kind(v))),
            },
        }
    }

    fn attribute_value(&mut self, type_name: &str, v: &Value, what: &str) -> Result<u64> {
        match type_of_name(type_name) {
            Some((t, array)) => self.typed(t, array, v, what),
            None => self.value(v, what),
        }
    }

    fn dictionary(&mut self, d: &[(String, Value)], t: u8) -> Result<u64> {
        let mut entries = Vec::with_capacity(d.len());
        for (k, v) in d {
            let r = if t == ty::VARIANT_SELECTION_MAP {
                0
            } else {
                self.value(v, &format!("dictionary entry \"{k}\""))?
            };
            entries.push((self.string(k), r));
        }
        let at = self.here();
        self.u64(d.len() as u64);
        for (i, ((key, r), (_, v))) in entries.into_iter().zip(d).enumerate() {
            self.u32(key);
            if t == ty::VARIANT_SELECTION_MAP {
                let s = match v {
                    Value::String(s) | Value::Token(s) => s,
                    _ => return unsupported(format!("variant selection {i} is not a string")),
                };
                let s = self.string(s);
                self.u32(s);
            } else {
                self.out.extend_from_slice(&8i64.to_le_bytes());
                self.u64(r);
            }
        }
        Ok(rep(t, at))
    }

    fn path_vector(&mut self, paths: &[String]) -> Result<u64> {
        let ix = paths.iter().map(|p| self.path(p)).collect::<Result<Vec<_>>>()?;
        let at = self.here();
        self.u64(ix.len() as u64);
        for i in ix {
            self.u32(i);
        }
        Ok(rep(ty::PATH_VECTOR, at))
    }

    fn list_head(&mut self, bits: u8, n: usize) {
        self.out.push(bits);
        self.u64(n as u64);
    }

    fn bits(explicit: bool) -> u8 {
        if explicit {
            EXPLICIT
        } else {
            PREPEND
        }
    }

    fn path_list(&mut self, paths: &[String], explicit: bool) -> Result<u64> {
        let ix = paths.iter().map(|p| self.path(p)).collect::<Result<Vec<_>>>()?;
        let at = self.here();
        self.list_head(Self::bits(explicit), ix.len());
        for i in ix {
            self.u32(i);
        }
        Ok(rep(ty::PATH_LIST_OP, at))
    }

    fn text_list(&mut self, t: u8, items: &[String]) -> Result<u64> {
        let tt = if t == ty::STRING_LIST_OP { ty::STRING } else { ty::TOKEN };
        let ix: Vec<u32> = items.iter().map(|s| self.text(tt, s)).collect();
        let at = self.here();
        self.list_head(PREPEND, ix.len());
        for i in ix {
            self.u32(i);
        }
        Ok(rep(t, at))
    }

    fn references(&mut self, t: u8, refs: &[Reference]) -> Result<u64> {
        let mut ix = Vec::with_capacity(refs.len());
        for r in refs {
            ix.push((self.string(&r.asset), self.path(&r.prim)?));
        }
        let at = self.here();
        self.list_head(PREPEND, ix.len());
        for (a, p) in ix {
            self.u32(a);
            self.u32(p);
            self.out.extend_from_slice(&0f64.to_le_bytes());
            self.out.extend_from_slice(&1f64.to_le_bytes());
            if t == ty::REFERENCE_LIST_OP {
                self.u64(0);
            }
        }
        Ok(rep(t, at))
    }

    fn metadata(&mut self, name: &str, v: &Value) -> Result<u64> {
        let what = format!("metadata \"{name}\"");
        let prims = |v: &Value| -> Option<Vec<String>> {
            match v {
                Value::Path(p) => Some(vec![p.clone()]),
                Value::References(r) => Some(r.iter().map(|r| r.prim.clone()).collect()),
                _ => None,
            }
        };
        match (name, v) {
            ("apiSchemas", Value::TokenArray(t)) => self.text_list(ty::TOKEN_LIST_OP, t),
            ("variantSets", Value::StringArray(t) | Value::TokenArray(t)) => self.text_list(ty::STRING_LIST_OP, t),
            ("references", Value::References(r)) => self.references(ty::REFERENCE_LIST_OP, r),
            ("payload", Value::References(r)) => self.references(ty::PAYLOAD_LIST_OP, r),
            ("references" | "payload", Value::Path(p)) => {
                let r = [Reference { asset: String::new(), prim: p.clone() }];
                self.references(if name == "payload" { ty::PAYLOAD_LIST_OP } else { ty::REFERENCE_LIST_OP }, &r)
            }
            ("inherits" | "specializes", v) if prims(v).is_some() => self.path_list(&prims(v).unwrap_or_default(), false),
            ("variants", Value::Dictionary(d)) => self.dictionary(d, ty::VARIANT_SELECTION_MAP),
            ("subLayers", Value::StringArray(s)) => {
                let ix: Vec<u32> = s.iter().map(|x| self.string(x)).collect();
                let at = self.here();
                self.u64(ix.len() as u64);
                for i in ix {
                    self.u32(i);
                }
                Ok(rep(ty::STRING_VECTOR, at))
            }
            ("subLayerOffsets", Value::DoubleArray(d)) if d.len() % 2 == 0 => {
                let at = self.here();
                self.u64(d.len() as u64 / 2);
                for x in d {
                    self.out.extend_from_slice(&x.to_le_bytes());
                }
                Ok(rep(ty::LAYER_OFFSET_VECTOR, at))
            }
            _ => self.value(v, &what),
        }
    }

    fn tokens_field(&mut self, names: &[&str]) -> u64 {
        let ix: Vec<u32> = names.iter().map(|s| self.token(s)).collect();
        let at = self.here();
        self.u64(ix.len() as u64);
        for i in ix {
            self.u32(i);
        }
        rep(ty::TOKEN_VECTOR, at)
    }

    fn spec(&mut self, path: u32, kind: u32, fields: Vec<(&str, u64)>) {
        let mut set = Vec::with_capacity(fields.len() + 1);
        for (name, r) in fields {
            let t = self.token(name);
            let i = match self.field_ix.get(&(t, r)) {
                Some(&i) => i,
                None => {
                    let i = self.fields.len() as u32;
                    self.fields.push((t, r));
                    self.field_ix.insert((t, r), i);
                    i
                }
            };
            set.push(i);
        }
        let start = match self.set_ix.get(&set) {
            Some(&s) => s,
            None => {
                let s = self.sets.len() as u32;
                self.sets.extend_from_slice(&set);
                self.sets.push(u32::MAX);
                self.set_ix.insert(set, s);
                s
            }
        };
        self.specs.push((path, start, kind));
    }

    fn property(&mut self, prim: u32, prim_path: &str, p: &Property) -> Result<()> {
        let path = self.child_path(prim, &p.name, true)?;
        let what = format!("{prim_path}.{}", p.name);
        let mut fields = Vec::new();
        let kind = match &p.kind {
            PropertyKind::Attribute { type_name, value, samples, connections, uniform, custom } => {
                fields.push(("typeName", rep(ty::TOKEN, self.token(type_name) as u64) | INLINED));
                if *custom {
                    fields.push(("custom", rep(ty::BOOL, 1) | INLINED));
                }
                if *uniform {
                    fields.push(("variability", rep(ty::VARIABILITY, 1) | INLINED));
                }
                if let Some(v) = value {
                    fields.push(("default", self.attribute_value(type_name, v, &what)?));
                }
                if !samples.is_empty() {
                    fields.push(("timeSamples", self.samples(type_name, samples, &what)?));
                }
                if !connections.is_empty() {
                    fields.push(("connectionPaths", self.path_list(connections, true)?));
                }
                spec::ATTRIBUTE
            }
            PropertyKind::Relationship { targets } => {
                fields.push(("variability", rep(ty::VARIABILITY, 1) | INLINED));
                if !targets.is_empty() {
                    fields.push(("targetPaths", self.path_list(targets, true)?));
                }
                spec::RELATIONSHIP
            }
        };
        for (name, v) in &p.metadata {
            fields.push((field_name(name), self.metadata(name, v)?));
        }
        self.spec(path, kind, fields);
        Ok(())
    }

    fn samples(&mut self, type_name: &str, samples: &[(f64, Value)], what: &str) -> Result<u64> {
        let reps = samples.iter().map(|(_, v)| self.attribute_value(type_name, v, what)).collect::<Result<Vec<_>>>()?;
        let times = self.here();
        self.u64(samples.len() as u64);
        for (t, _) in samples {
            self.out.extend_from_slice(&t.to_le_bytes());
        }
        let at = self.here();
        self.out.extend_from_slice(&8i64.to_le_bytes());
        self.u64(rep(ty::DOUBLE_VECTOR, times));
        self.out.extend_from_slice(&8i64.to_le_bytes());
        self.u64(reps.len() as u64);
        for r in reps {
            self.u64(r);
        }
        Ok(rep(ty::TIME_SAMPLES, at))
    }

    fn prim(&mut self, parent: u32, parent_path: &str, p: &Prim, depth: usize) -> Result<()> {
        if depth > 1000 {
            return unsupported("the prim hierarchy is deeper than 1000 levels");
        }
        let path = self.child_path(parent, &p.name, false)?;
        let path_text = if parent_path == "/" { format!("/{}", p.name) } else { format!("{parent_path}/{}", p.name) };
        let specifier = match p.specifier {
            Specifier::Def => 0,
            Specifier::Over => 1,
            Specifier::Class => 2,
        };
        let mut fields = vec![("specifier", rep(ty::SPECIFIER, specifier) | INLINED)];
        if !p.type_name.is_empty() {
            fields.push(("typeName", rep(ty::TOKEN, self.token(&p.type_name) as u64) | INLINED));
        }
        for (name, v) in &p.metadata {
            if name == "specifier" || name == "typeName" {
                continue;
            }
            fields.push((field_name(name), self.metadata(name, v)?));
        }
        if !p.properties.is_empty() {
            let names: Vec<&str> = p.properties.iter().map(|q| q.name.as_str()).collect();
            fields.push(("properties", self.tokens_field(&names)));
        }
        if !p.children.is_empty() {
            let names: Vec<&str> = p.children.iter().map(|c| c.name.as_str()).collect();
            fields.push(("primChildren", self.tokens_field(&names)));
        }
        self.spec(path, spec::PRIM, fields);
        for q in &p.properties {
            self.property(path, &path_text, q)?;
        }
        for c in &p.children {
            self.prim(path, &path_text, c, depth + 1)?;
        }
        Ok(())
    }

    fn section(&self, name: &str, start: usize, toc: &mut Vec<(String, u64, u64)>) {
        toc.push((name.to_string(), start as u64, (self.out.len() - start) as u64));
    }

    fn finish(mut self) -> Vec<u8> {
        let mut toc = Vec::new();

        let start = self.out.len();
        let mut blob = Vec::new();
        for t in &self.tokens {
            blob.extend_from_slice(t.as_bytes());
            blob.push(0);
        }
        let packed = lz4::compress(&blob);
        self.u64(self.tokens.len() as u64);
        self.u64(blob.len() as u64);
        self.u64(packed.len() as u64);
        self.out.extend_from_slice(&packed);
        self.section("TOKENS", start, &mut toc);

        let start = self.out.len();
        self.u64(self.strings.len() as u64);
        for i in 0..self.strings.len() {
            self.u32(self.strings[i]);
        }
        self.section("STRINGS", start, &mut toc);

        let start = self.out.len();
        self.u64(self.fields.len() as u64);
        let names: Vec<i32> = self.fields.iter().map(|f| f.0 as i32).collect();
        ints::write(&names, &mut self.out);
        let mut reps = Vec::with_capacity(self.fields.len() * 8);
        for f in &self.fields {
            reps.extend_from_slice(&f.1.to_le_bytes());
        }
        let packed = lz4::compress(&reps);
        self.u64(packed.len() as u64);
        self.out.extend_from_slice(&packed);
        self.section("FIELDS", start, &mut toc);

        let start = self.out.len();
        self.u64(self.sets.len() as u64);
        let sets: Vec<i32> = self.sets.iter().map(|&s| s as i32).collect();
        ints::write(&sets, &mut self.out);
        self.section("FIELDSETS", start, &mut toc);

        let start = self.out.len();
        let (indexes, elements, jumps) = self.encode_paths();
        self.u64(self.paths.nodes.len() as u64);
        self.u64(indexes.len() as u64);
        ints::write(&indexes, &mut self.out);
        ints::write(&elements, &mut self.out);
        ints::write(&jumps, &mut self.out);
        self.section("PATHS", start, &mut toc);

        let start = self.out.len();
        self.u64(self.specs.len() as u64);
        let a: Vec<i32> = self.specs.iter().map(|s| s.0 as i32).collect();
        let b: Vec<i32> = self.specs.iter().map(|s| s.1 as i32).collect();
        let c: Vec<i32> = self.specs.iter().map(|s| s.2 as i32).collect();
        ints::write(&a, &mut self.out);
        ints::write(&b, &mut self.out);
        ints::write(&c, &mut self.out);
        self.section("SPECS", start, &mut toc);

        let toc_at = self.out.len() as u64;
        self.u64(toc.len() as u64);
        for (name, start, size) in toc {
            let mut n = [0u8; 16];
            n[..name.len()].copy_from_slice(name.as_bytes());
            self.out.extend_from_slice(&n);
            self.u64(start);
            self.u64(size);
        }
        self.out[16..24].copy_from_slice(&toc_at.to_le_bytes());
        self.out
    }

    fn encode_paths(&self) -> (Vec<i32>, Vec<i32>, Vec<i32>) {
        let nodes = &self.paths.nodes;
        let mut order = Vec::new();
        let mut last_child = vec![true; nodes.len()];
        let mut stack = vec![0u32];
        while let Some(n) = stack.pop() {
            order.push(n);
            if let Some(Some(node)) = nodes.get(n as usize) {
                for (k, &c) in node.children.iter().enumerate().rev() {
                    last_child[c as usize] = k + 1 == node.children.len();
                    stack.push(c);
                }
            }
        }
        let mut size = vec![1i32; nodes.len()];
        for &n in order.iter().rev() {
            if let Some(Some(node)) = nodes.get(n as usize) {
                size[n as usize] += node.children.iter().map(|&c| size[c as usize]).sum::<i32>();
            }
        }
        let mut indexes = Vec::with_capacity(order.len());
        let mut elements = Vec::with_capacity(order.len());
        let mut jumps = Vec::with_capacity(order.len());
        for &n in &order {
            let Some(node) = nodes[n as usize].as_ref() else { continue };
            indexes.push(n as i32);
            elements.push(if node.prop { -(node.token as i32) } else { node.token as i32 });
            let child = !node.children.is_empty();
            let sibling = n != 0 && !last_child[n as usize];
            jumps.push(match (child, sibling) {
                (true, true) => size[n as usize],
                (false, true) => 0,
                (true, false) => -1,
                (false, false) => -2,
            });
        }
        (indexes, elements, jumps)
    }
}

pub(super) fn write(stage: &Stage) -> Result<Vec<u8>> {
    let mut w = Writer::new();
    let mut fields = Vec::new();
    for (name, v) in &stage.metadata {
        fields.push((field_name(name), w.metadata(name, v)?));
    }
    if !stage.roots.is_empty() {
        let names: Vec<&str> = stage.roots.iter().map(|c| c.name.as_str()).collect();
        fields.push(("primChildren", w.tokens_field(&names)));
    }
    w.spec(0, spec::PSEUDO_ROOT, fields);
    for p in &stage.roots {
        w.prim(0, "/", p, 0)?;
    }
    Ok(w.finish())
}
