//! The usda parser: layer metadata, prims (def, over, class), prim and property metadata, typed attributes with
//! defaults, time samples and connections, relationships, dictionaries and list operations. Variant set bodies,
//! splines, reorder statements and value types FormShot never reads are parsed and dropped with one note each.

use super::super::{Prim, Property, PropertyKind, Reference, Specifier, Stage, Value};
use super::READ_NOTES;
use crate::error::{IoError, Result};

const MAX_DEPTH: usize = 160;

struct P<'a> {
    s: &'a [u8],
    i: usize,
    depth: usize,
    notes: Vec<String>,
}

enum U {
    Str(String),
    Asset(String),
    Path(String),
    Ref(Reference),
    Num(f64, bool),
    Word(String),
    Tuple(Vec<U>),
    List(Vec<U>),
    Dict(Vec<(String, Value)>),
    None,
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Elem {
    Bool,
    Int,
    Int64,
    UInt,
    Half,
    Float,
    Double,
    Str,
    Tok,
    Asset,
    F2,
    F3,
    D3,
    F4,
    Q4,
    M4,
    Unknown,
}

fn elem_of(base: &str) -> Elem {
    match base {
        "bool" => Elem::Bool,
        "int" | "uchar" => Elem::Int,
        "int64" | "uint64" => Elem::Int64,
        "uint" => Elem::UInt,
        "half" => Elem::Half,
        "float" => Elem::Float,
        "double" | "timecode" => Elem::Double,
        "string" => Elem::Str,
        "token" => Elem::Tok,
        "asset" => Elem::Asset,
        "float2" | "half2" | "double2" | "texCoord2f" | "texCoord2h" | "texCoord2d" => Elem::F2,
        "float3" | "half3" | "point3f" | "point3h" | "normal3f" | "normal3h" | "vector3f" | "vector3h" | "color3f"
        | "color3h" | "texCoord3f" | "texCoord3h" => Elem::F3,
        "double3" | "point3d" | "normal3d" | "vector3d" | "color3d" | "texCoord3d" => Elem::D3,
        "float4" | "half4" | "double4" | "color4f" | "color4h" | "color4d" => Elem::F4,
        "quatf" | "quath" | "quatd" => Elem::Q4,
        "matrix4d" | "frame4d" => Elem::M4,
        _ => Elem::Unknown,
    }
}

fn is_ident_start(c: u8) -> bool {
    c.is_ascii_alphabetic() || c == b'_'
}

fn is_ident(c: u8) -> bool {
    c.is_ascii_alphanumeric() || c == b'_'
}

pub(super) fn read(text: &str) -> Result<Stage> {
    let s = text.as_bytes();
    let s = s.strip_prefix(b"\xEF\xBB\xBF".as_slice()).unwrap_or(s);
    if !s.starts_with(b"#usda") {
        return Err(IoError::Malformed("a usda layer starts with #usda".into()));
    }
    let mut p = P { s, i: 0, depth: 0, notes: Vec::new() };
    while p.i < s.len() && s[p.i] != b'\n' {
        p.i += 1;
    }
    let mut stage = Stage::default();
    p.ws();
    if p.peek() == Some(b'(') {
        stage.metadata = p.meta_block()?;
    }
    loop {
        p.ws();
        if p.i >= p.s.len() {
            break;
        }
        let word = p.word()?;
        match word.as_str() {
            "def" => stage.roots.push(p.prim(Specifier::Def)?),
            "over" => stage.roots.push(p.prim(Specifier::Over)?),
            "class" => stage.roots.push(p.prim(Specifier::Class)?),
            "reorder" => p.reorder()?,
            w => return p.err(format!("expected def, over or class, found {w:?}")),
        }
    }
    if !p.notes.is_empty() {
        stage.metadata.push((READ_NOTES.to_string(), Value::StringArray(p.notes)));
    }
    Ok(stage)
}

impl P<'_> {
    fn err<T>(&self, msg: impl Into<String>) -> Result<T> {
        let line = 1 + self.s[..self.i.min(self.s.len())].iter().filter(|&&c| c == b'\n').count();
        Err(IoError::Malformed(format!("usda line {line}: {}", msg.into())))
    }

    fn note(&mut self, msg: String) {
        if !self.notes.contains(&msg) {
            self.notes.push(msg);
        }
    }

    fn enter(&mut self) -> Result<()> {
        self.depth += 1;
        if self.depth > MAX_DEPTH {
            return self.err("nesting is too deep");
        }
        Ok(())
    }

    fn leave(&mut self) {
        self.depth = self.depth.saturating_sub(1);
    }

    fn peek(&self) -> Option<u8> {
        self.s.get(self.i).copied()
    }

    fn peek_at(&self, k: usize) -> Option<u8> {
        self.s.get(self.i + k).copied()
    }

    fn ws(&mut self) {
        while let Some(c) = self.peek() {
            match c {
                b' ' | b'\t' | b'\r' | b'\n' => self.i += 1,
                b'#' => self.skip_line(),
                b'/' if self.peek_at(1) == Some(b'/') => self.skip_line(),
                b'/' if self.peek_at(1) == Some(b'*') => {
                    self.i += 2;
                    while self.i < self.s.len() && !(self.s[self.i] == b'*' && self.peek_at(1) == Some(b'/')) {
                        self.i += 1;
                    }
                    self.i = (self.i + 2).min(self.s.len());
                }
                _ => break,
            }
        }
    }

    fn skip_line(&mut self) {
        while let Some(c) = self.peek() {
            self.i += 1;
            if c == b'\n' {
                break;
            }
        }
    }

    fn eat(&mut self, c: u8) -> bool {
        self.ws();
        if self.peek() == Some(c) {
            self.i += 1;
            true
        } else {
            false
        }
    }

    fn expect(&mut self, c: u8) -> Result<()> {
        if self.eat(c) {
            Ok(())
        } else {
            let found = self.peek().map(|b| (b as char).to_string()).unwrap_or_else(|| "the end".into());
            self.err(format!("expected '{}', found {found:?}", c as char))
        }
    }

    fn word(&mut self) -> Result<String> {
        self.ws();
        let start = self.i;
        if !self.peek().is_some_and(is_ident_start) {
            return self.err("expected a name");
        }
        while self.peek().is_some_and(|c| is_ident(c) || c == b':') {
            self.i += 1;
        }
        Ok(String::from_utf8_lossy(&self.s[start..self.i]).into_owned())
    }

    fn at_word(&self, w: &str) -> bool {
        let b = w.as_bytes();
        self.s.get(self.i..self.i + b.len()) == Some(b) && !self.s.get(self.i + b.len()).is_some_and(|&c| is_ident(c))
    }

    fn string(&mut self) -> Result<String> {
        self.ws();
        let Some(q) = self.peek().filter(|&c| c == b'"' || c == b'\'') else {
            return self.err("expected a string");
        };
        let triple = self.peek_at(1) == Some(q) && self.peek_at(2) == Some(q);
        self.i += if triple { 3 } else { 1 };
        let mut out = Vec::new();
        loop {
            let Some(c) = self.peek() else { return self.err("a string is not closed") };
            if c == q && (!triple || (self.peek_at(1) == Some(q) && self.peek_at(2) == Some(q))) {
                self.i += if triple { 3 } else { 1 };
                break;
            }
            if c == b'\n' && !triple {
                return self.err("a string runs past the end of its line");
            }
            self.i += 1;
            if c != b'\\' {
                out.push(c);
                continue;
            }
            let Some(e) = self.peek() else { return self.err("a string is not closed") };
            self.i += 1;
            match e {
                b'n' => out.push(b'\n'),
                b't' => out.push(b'\t'),
                b'r' => out.push(b'\r'),
                b'a' => out.push(7),
                b'b' => out.push(8),
                b'f' => out.push(12),
                b'v' => out.push(11),
                b'x' => {
                    let mut v = 0u32;
                    let mut n = 0;
                    while n < 2 && self.peek().is_some_and(|c| c.is_ascii_hexdigit()) {
                        v = v * 16 + (self.s[self.i] as char).to_digit(16).unwrap_or(0);
                        self.i += 1;
                        n += 1;
                    }
                    out.push(v as u8);
                }
                b'0'..=b'7' => {
                    let mut v = (e - b'0') as u32;
                    let mut n = 1;
                    while n < 3 && self.peek().is_some_and(|c| (b'0'..=b'7').contains(&c)) {
                        v = v * 8 + (self.s[self.i] - b'0') as u32;
                        self.i += 1;
                        n += 1;
                    }
                    out.push((v & 0xff) as u8);
                }
                other => out.push(other),
            }
        }
        Ok(String::from_utf8_lossy(&out).into_owned())
    }

    fn asset(&mut self) -> Result<String> {
        self.ws();
        if self.s[self.i..].starts_with(b"@@@") {
            self.i += 3;
            let start = self.i;
            loop {
                if self.i + 3 > self.s.len() {
                    return self.err("an asset path is not closed");
                }
                if self.s[self.i..].starts_with(b"@@@") && self.s[self.i - 1] != b'\\' {
                    let v = String::from_utf8_lossy(&self.s[start..self.i]).replace("\\@@@", "@@@");
                    self.i += 3;
                    return Ok(v);
                }
                self.i += 1;
            }
        }
        self.expect(b'@')?;
        let start = self.i;
        while let Some(c) = self.peek() {
            if c == b'@' {
                let v = String::from_utf8_lossy(&self.s[start..self.i]).into_owned();
                self.i += 1;
                return Ok(v);
            }
            if c == b'\n' {
                break;
            }
            self.i += 1;
        }
        self.err("an asset path is not closed")
    }

    fn path(&mut self) -> Result<String> {
        self.expect(b'<')?;
        let start = self.i;
        while let Some(c) = self.peek() {
            if c == b'>' {
                let v = String::from_utf8_lossy(&self.s[start..self.i]).trim().to_string();
                self.i += 1;
                return Ok(v);
            }
            if c == b'\n' {
                break;
            }
            self.i += 1;
        }
        self.err("a path is not closed")
    }

    fn number(&mut self) -> Result<(f64, bool)> {
        self.ws();
        let start = self.i;
        if matches!(self.peek(), Some(b'-' | b'+')) {
            self.i += 1;
        }
        if self.at_word("inf") || self.at_word("nan") {
            let neg = self.s[start] == b'-';
            let v = if self.s[self.i] == b'n' { f64::NAN } else if neg { f64::NEG_INFINITY } else { f64::INFINITY };
            self.i += 3;
            return Ok((v, false));
        }
        let mut int = true;
        while let Some(c) = self.peek() {
            match c {
                b'0'..=b'9' => {}
                b'.' | b'e' | b'E' => int = false,
                b'-' | b'+' if matches!(self.s[self.i - 1], b'e' | b'E') => {}
                _ => break,
            }
            self.i += 1;
        }
        let t = std::str::from_utf8(&self.s[start..self.i]).unwrap_or("");
        match t.parse::<f64>() {
            Ok(v) => Ok((v, int)),
            Err(_) => {
                self.i = start;
                self.err("expected a number")
            }
        }
    }

    fn meta_block(&mut self) -> Result<Vec<(String, Value)>> {
        self.expect(b'(')?;
        self.enter()?;
        let mut out: Vec<(String, Value)> = Vec::new();
        loop {
            self.ws();
            match self.peek() {
                None => return self.err("metadata is not closed"),
                Some(b')') => {
                    self.i += 1;
                    break;
                }
                Some(b';') | Some(b',') => {
                    self.i += 1;
                    continue;
                }
                Some(b'"') | Some(b'\'') => {
                    let doc = self.string()?;
                    out.push(("doc".into(), Value::String(doc)));
                    continue;
                }
                _ => {}
            }
            let mut name = self.word()?;
            let mut op = "";
            if matches!(name.as_str(), "prepend" | "append" | "add" | "delete" | "reorder") {
                op = match name.as_str() {
                    "prepend" => "prepend",
                    "append" => "append",
                    "add" => "add",
                    "delete" => "delete",
                    _ => "reorder",
                };
                name = self.word()?;
            }
            self.expect(b'=')?;
            let u = self.untyped()?;
            if op == "delete" || op == "reorder" {
                continue;
            }
            let Some(v) = normalize(&name, to_value(u)) else { continue };
            match out.iter_mut().find(|(n, _)| *n == name) {
                Some((_, old)) => merge(old, v),
                None => out.push((name, v)),
            }
        }
        self.leave();
        Ok(out)
    }

    fn untyped(&mut self) -> Result<U> {
        self.ws();
        self.enter()?;
        let u = match self.peek() {
            None => return self.err("expected a value"),
            Some(b'"') | Some(b'\'') => U::Str(self.string()?),
            Some(b'@') => {
                let a = self.asset()?;
                self.ws();
                if self.peek() == Some(b'<') {
                    U::Ref(Reference { asset: a, prim: self.path()? })
                } else {
                    U::Asset(a)
                }
            }
            Some(b'<') => U::Path(self.path()?),
            Some(b'(') => {
                self.i += 1;
                let mut items = Vec::new();
                loop {
                    if self.eat(b')') {
                        break;
                    }
                    items.push(self.untyped()?);
                    if !self.eat(b',') {
                        self.expect(b')')?;
                        break;
                    }
                }
                U::Tuple(items)
            }
            Some(b'[') => {
                self.i += 1;
                let mut items = Vec::new();
                loop {
                    if self.eat(b']') {
                        break;
                    }
                    let item = self.untyped()?;
                    let is_ref = matches!(item, U::Ref(_) | U::Asset(_) | U::Path(_));
                    items.push(item);
                    self.ws();
                    if is_ref && self.peek() == Some(b'(') {
                        self.meta_block()?;
                    }
                    if !self.eat(b',') {
                        self.expect(b']')?;
                        break;
                    }
                }
                U::List(items)
            }
            Some(b'{') => U::Dict(self.dictionary()?),
            Some(c) if c.is_ascii_digit() || c == b'-' || c == b'+' || c == b'.' => {
                let (v, int) = self.number()?;
                U::Num(v, int)
            }
            Some(c) if is_ident_start(c) => {
                if self.at_word("inf") || self.at_word("nan") {
                    let (v, _) = self.number()?;
                    U::Num(v, false)
                } else {
                    let w = self.word()?;
                    if w == "None" {
                        U::None
                    } else {
                        U::Word(w)
                    }
                }
            }
            Some(c) => return self.err(format!("unexpected {:?}", c as char)),
        };
        self.leave();
        Ok(u)
    }

    fn dictionary(&mut self) -> Result<Vec<(String, Value)>> {
        self.expect(b'{')?;
        self.enter()?;
        let mut out = Vec::new();
        loop {
            self.ws();
            match self.peek() {
                None => return self.err("a dictionary is not closed"),
                Some(b'}') => {
                    self.i += 1;
                    break;
                }
                Some(b';') | Some(b',') => {
                    self.i += 1;
                    continue;
                }
                Some(b'<') => {
                    self.path()?;
                    self.expect(b':')?;
                    self.untyped()?;
                    continue;
                }
                _ => {}
            }
            let mut ty = self.word()?;
            if self.s[self.i..].starts_with(b"[]") {
                self.i += 2;
                ty.push_str("[]");
            }
            self.ws();
            let key = if matches!(self.peek(), Some(b'"') | Some(b'\'')) { self.string()? } else { self.word()? };
            self.expect(b'=')?;
            if ty == "dictionary" {
                let d = self.dictionary()?;
                out.push((key, Value::Dictionary(d)));
            } else if let Some(v) = self.typed(&ty)? {
                out.push((key, v));
            }
        }
        self.leave();
        Ok(out)
    }

    fn typed(&mut self, ty: &str) -> Result<Option<Value>> {
        self.ws();
        if self.at_word("None") {
            self.i += 4;
            return Ok(None);
        }
        let (base, array) = match ty.strip_suffix("[]") {
            Some(b) => (b, true),
            None => (ty, false),
        };
        let elem = elem_of(base);
        if elem == Elem::Unknown {
            self.note(format!("values of type {ty} were skipped"));
            self.untyped()?;
            return Ok(None);
        }
        if !array {
            return self.scalar(elem).map(Some);
        }
        self.expect(b'[')?;
        macro_rules! items {
            ($read:expr) => {{
                let mut v = Vec::new();
                loop {
                    if self.eat(b']') {
                        break;
                    }
                    v.push($read);
                    if !self.eat(b',') {
                        self.expect(b']')?;
                        break;
                    }
                }
                v
            }};
        }
        Ok(Some(match elem {
            Elem::Bool => Value::IntArray(items!(self.boolean()? as i32)),
            Elem::Int | Elem::Int64 | Elem::UInt => Value::IntArray(items!(self.int()?)),
            Elem::Half | Elem::Float => Value::FloatArray(items!(self.number()?.0 as f32)),
            Elem::Double => Value::DoubleArray(items!(self.number()?.0)),
            Elem::Str => Value::StringArray(items!(self.string()?)),
            Elem::Tok => Value::TokenArray(items!(self.string()?)),
            Elem::Asset => Value::AssetArray(items!(self.asset()?)),
            Elem::F2 => Value::Float2Array(items!(self.tuple::<2>()?.map(|x| x as f32))),
            Elem::F3 | Elem::D3 => Value::Float3Array(items!(self.tuple::<3>()?.map(|x| x as f32))),
            Elem::F4 => Value::Float4Array(items!(self.tuple::<4>()?.map(|x| x as f32))),
            Elem::Q4 => Value::Float4Array(items!({
                let q = self.tuple::<4>()?;
                [q[1] as f32, q[2] as f32, q[3] as f32, q[0] as f32]
            })),
            Elem::M4 => Value::Matrix4dArray(items!(self.matrix()?)),
            Elem::Unknown => return Ok(None),
        }))
    }

    fn boolean(&mut self) -> Result<bool> {
        self.ws();
        for (w, v) in [("true", true), ("false", false)] {
            if self.at_word(w) {
                self.i += w.len();
                return Ok(v);
            }
        }
        Ok(self.number()?.0 != 0.0)
    }

    fn int(&mut self) -> Result<i32> {
        let (v, _) = self.number()?;
        if v.is_finite() {
            Ok(v.clamp(i32::MIN as f64, i32::MAX as f64) as i32)
        } else {
            self.err("expected an integer")
        }
    }

    fn tuple<const N: usize>(&mut self) -> Result<[f64; N]> {
        self.expect(b'(')?;
        let mut out = [0.0; N];
        for (k, o) in out.iter_mut().enumerate() {
            if k > 0 {
                self.expect(b',')?;
            }
            *o = self.number()?.0;
        }
        self.eat(b',');
        self.expect(b')')?;
        Ok(out)
    }

    fn matrix(&mut self) -> Result<[f64; 16]> {
        self.expect(b'(')?;
        let mut out = [0.0; 16];
        for r in 0..4 {
            if r > 0 {
                self.expect(b',')?;
            }
            let row = self.tuple::<4>()?;
            out[r * 4..r * 4 + 4].copy_from_slice(&row);
        }
        self.eat(b',');
        self.expect(b')')?;
        Ok(out)
    }

    fn scalar(&mut self, elem: Elem) -> Result<Value> {
        Ok(match elem {
            Elem::Bool => Value::Bool(self.boolean()?),
            Elem::Int => Value::Int(self.int()?),
            Elem::Int64 => {
                let (v, _) = self.number()?;
                Value::Int64(if v.is_finite() { v as i64 } else { 0 })
            }
            Elem::UInt => {
                let (v, _) = self.number()?;
                Value::UInt(if v.is_finite() { v.clamp(0.0, u32::MAX as f64) as u32 } else { 0 })
            }
            Elem::Half => Value::Half(self.number()?.0 as f32),
            Elem::Float => Value::Float(self.number()?.0 as f32),
            Elem::Double => Value::Double(self.number()?.0),
            Elem::Str => Value::String(self.string()?),
            Elem::Tok => Value::Token(self.string()?),
            Elem::Asset => Value::Asset(self.asset()?),
            Elem::F2 => Value::Float2(self.tuple::<2>()?.map(|x| x as f32)),
            Elem::F3 => Value::Float3(self.tuple::<3>()?.map(|x| x as f32)),
            Elem::D3 => Value::Double3(self.tuple::<3>()?),
            Elem::F4 => Value::Float4(self.tuple::<4>()?.map(|x| x as f32)),
            Elem::Q4 => {
                let q = self.tuple::<4>()?;
                Value::Float4([q[1] as f32, q[2] as f32, q[3] as f32, q[0] as f32])
            }
            Elem::M4 => Value::Matrix4d(self.matrix()?),
            Elem::Unknown => return self.err("unknown value type"),
        })
    }

    fn paths(&mut self) -> Result<Vec<String>> {
        self.ws();
        if self.at_word("None") {
            self.i += 4;
            return Ok(Vec::new());
        }
        if self.peek() == Some(b'<') {
            return Ok(vec![self.path()?]);
        }
        self.expect(b'[')?;
        let mut out = Vec::new();
        loop {
            if self.eat(b']') {
                break;
            }
            out.push(self.path()?);
            if !self.eat(b',') {
                self.expect(b']')?;
                break;
            }
        }
        Ok(out)
    }

    fn reorder(&mut self) -> Result<()> {
        self.word()?;
        self.expect(b'=')?;
        self.untyped()?;
        Ok(())
    }

    fn prim(&mut self, specifier: Specifier) -> Result<Prim> {
        self.enter()?;
        self.ws();
        let type_name = if matches!(self.peek(), Some(b'"') | Some(b'\'')) { String::new() } else { self.word()? };
        let name = self.string()?;
        let mut prim = Prim { specifier, type_name, name, ..Prim::default() };
        self.ws();
        if self.peek() == Some(b'(') {
            prim.metadata = self.meta_block()?;
        }
        self.expect(b'{')?;
        self.body(&mut prim)?;
        self.leave();
        Ok(prim)
    }

    fn body(&mut self, prim: &mut Prim) -> Result<()> {
        loop {
            self.ws();
            match self.peek() {
                None => return self.err(format!("prim {:?} is not closed", prim.name)),
                Some(b'}') => {
                    self.i += 1;
                    return Ok(());
                }
                Some(b';') => {
                    self.i += 1;
                    continue;
                }
                _ => {}
            }
            let w = self.word()?;
            match w.as_str() {
                "def" => prim.children.push(self.prim(Specifier::Def)?),
                "over" => prim.children.push(self.prim(Specifier::Over)?),
                "class" => prim.children.push(self.prim(Specifier::Class)?),
                "variantSet" => self.variant_set()?,
                "reorder" if self.next_is_reorder_list() => self.reorder()?,
                _ => self.property(w, prim)?,
            }
        }
    }

    fn next_is_reorder_list(&mut self) -> bool {
        self.ws();
        self.at_word("nameChildren") || self.at_word("properties")
    }

    fn variant_set(&mut self) -> Result<()> {
        self.string()?;
        self.expect(b'=')?;
        self.expect(b'{')?;
        self.enter()?;
        loop {
            if self.eat(b'}') {
                break;
            }
            self.string()?;
            self.ws();
            if self.peek() == Some(b'(') {
                self.meta_block()?;
            }
            self.expect(b'{')?;
            let mut scratch = Prim::default();
            self.body(&mut scratch)?;
        }
        self.leave();
        self.note("variant sets were not followed; only the prims' own opinions were read".into());
        Ok(())
    }

    fn property(&mut self, first: String, prim: &mut Prim) -> Result<()> {
        let mut w = first;
        let mut op = "";
        if matches!(w.as_str(), "prepend" | "append" | "add" | "delete" | "reorder") {
            op = if w == "delete" || w == "reorder" { "drop" } else { "keep" };
            w = self.word()?;
        }
        let mut custom = false;
        let mut uniform = false;
        loop {
            match w.as_str() {
                "custom" => custom = true,
                "uniform" => uniform = true,
                "varying" | "config" => {}
                _ => break,
            }
            w = self.word()?;
        }
        if w == "rel" {
            let name = self.word()?;
            let mut targets = Vec::new();
            if self.s.get(self.i) == Some(&b'.') {
                self.i += 1;
                self.word()?;
            }
            if self.eat(b'=') {
                targets = self.paths()?;
            }
            self.ws();
            let metadata = if self.peek() == Some(b'(') { self.meta_block()? } else { Vec::new() };
            if op == "drop" {
                return Ok(());
            }
            match prim.properties.iter_mut().find(|p| p.name == name) {
                Some(Property { kind: PropertyKind::Relationship { targets: t }, .. }) => t.extend(targets),
                Some(_) => {}
                None => prim.properties.push(Property { name, kind: PropertyKind::Relationship { targets }, metadata }),
            }
            return Ok(());
        }
        let mut type_name = w;
        if self.s[self.i..].starts_with(b"[]") {
            self.i += 2;
            type_name.push_str("[]");
        }
        let name = self.word()?;
        let mut suffix = String::new();
        if self.s.get(self.i) == Some(&b'.') {
            self.i += 1;
            suffix = self.word()?;
        }
        let mut value = None;
        let mut samples = Vec::new();
        let mut connections = Vec::new();
        if self.eat(b'=') {
            match suffix.as_str() {
                "connect" => connections = self.paths()?,
                "timeSamples" => samples = self.samples(&type_name)?,
                "" | "default" => value = self.typed(&type_name)?,
                other => {
                    self.note(format!("attribute .{other} values were skipped"));
                    self.ws();
                    if self.peek() == Some(b'{') {
                        self.skip_braced()?;
                    } else {
                        self.untyped()?;
                    }
                }
            }
        }
        self.ws();
        let metadata = if self.peek() == Some(b'(') { self.meta_block()? } else { Vec::new() };
        if op == "drop" {
            return Ok(());
        }
        let existing = prim.properties.iter_mut().find(|p| p.name == name);
        match existing {
            Some(p) => {
                if let PropertyKind::Attribute { value: v, samples: s, connections: c, .. } = &mut p.kind {
                    if value.is_some() {
                        *v = value;
                    }
                    if !samples.is_empty() {
                        *s = samples;
                    }
                    c.extend(connections);
                }
                for (k, m) in metadata {
                    if !p.metadata.iter().any(|(n, _)| *n == k) {
                        p.metadata.push((k, m));
                    }
                }
            }
            None => prim.properties.push(Property {
                name,
                kind: PropertyKind::Attribute { type_name, value, samples, connections, uniform, custom },
                metadata,
            }),
        }
        Ok(())
    }

    fn samples(&mut self, ty: &str) -> Result<Vec<(f64, Value)>> {
        self.expect(b'{')?;
        self.enter()?;
        let mut out = Vec::new();
        loop {
            if self.eat(b'}') {
                break;
            }
            let (t, _) = self.number()?;
            self.expect(b':')?;
            if let Some(v) = self.typed(ty)? {
                out.push((t, v));
            }
            if !self.eat(b',') {
                self.expect(b'}')?;
                break;
            }
        }
        self.leave();
        out.sort_by(|a, b| a.0.total_cmp(&b.0));
        Ok(out)
    }

    fn skip_braced(&mut self) -> Result<()> {
        self.expect(b'{')?;
        let mut level = 1usize;
        while level > 0 {
            self.ws();
            match self.peek() {
                None => return self.err("a block is not closed"),
                Some(b'{') => {
                    level += 1;
                    self.i += 1;
                }
                Some(b'}') => {
                    level -= 1;
                    self.i += 1;
                }
                Some(b'"') | Some(b'\'') => {
                    self.string()?;
                }
                Some(b'@') => {
                    self.asset()?;
                }
                Some(_) => self.i += 1,
            }
        }
        Ok(())
    }
}

fn to_value(u: U) -> Option<Value> {
    Some(match u {
        U::Str(s) => Value::String(s),
        U::Asset(a) => Value::Asset(a),
        U::Path(p) => Value::Path(p),
        U::Ref(r) => Value::References(vec![r]),
        U::Num(v, true) if v.abs() <= i32::MAX as f64 => Value::Int(v as i32),
        U::Num(v, _) => Value::Double(v),
        U::Word(w) => match w.as_str() {
            "true" => Value::Bool(true),
            "false" => Value::Bool(false),
            _ => Value::Token(w),
        },
        U::None => return None,
        U::Dict(d) => Value::Dictionary(d),
        U::Tuple(items) => {
            let nums: Vec<f64> = items.iter().filter_map(|i| if let U::Num(v, _) = i { Some(*v) } else { None }).collect();
            if nums.len() == items.len() {
                match nums.len() {
                    2 => Value::Float2([nums[0] as f32, nums[1] as f32]),
                    3 => Value::Double3([nums[0], nums[1], nums[2]]),
                    4 => Value::Float4([nums[0] as f32, nums[1] as f32, nums[2] as f32, nums[3] as f32]),
                    _ => Value::DoubleArray(nums),
                }
            } else {
                return None;
            }
        }
        U::List(items) => {
            if items.iter().all(|i| matches!(i, U::Ref(_) | U::Asset(_) | U::Path(_))) && !items.is_empty() {
                Value::References(
                    items
                        .into_iter()
                        .map(|i| match i {
                            U::Ref(r) => r,
                            U::Asset(a) => Reference { asset: a, prim: String::new() },
                            U::Path(p) => Reference { asset: String::new(), prim: p },
                            _ => Reference::default(),
                        })
                        .collect(),
                )
            } else if items.iter().all(|i| matches!(i, U::Num(_, true))) && !items.is_empty() {
                Value::IntArray(items.iter().map(|i| if let U::Num(v, _) = i { *v as i32 } else { 0 }).collect())
            } else if items.iter().all(|i| matches!(i, U::Num(..))) && !items.is_empty() {
                Value::DoubleArray(items.iter().map(|i| if let U::Num(v, _) = i { *v } else { 0.0 }).collect())
            } else {
                Value::TokenArray(
                    items
                        .into_iter()
                        .filter_map(|i| match i {
                            U::Str(s) | U::Word(s) => Some(s),
                            _ => None,
                        })
                        .collect(),
                )
            }
        }
    })
}

fn strings(v: Value) -> Option<Vec<String>> {
    match v {
        Value::String(s) | Value::Token(s) => Some(vec![s]),
        Value::TokenArray(a) | Value::StringArray(a) => Some(a),
        _ => None,
    }
}

fn normalize(name: &str, v: Option<Value>) -> Option<Value> {
    let v = v?;
    Some(match name {
        "references" | "inherits" | "specializes" | "payload" => match v {
            Value::Path(p) => Value::References(vec![Reference { asset: String::new(), prim: p }]),
            Value::Asset(a) => Value::References(vec![Reference { asset: a, prim: String::new() }]),
            Value::References(r) => Value::References(r),
            _ => Value::References(Vec::new()),
        },
        "apiSchemas" => Value::TokenArray(strings(v)?),
        "variantSets" => Value::StringArray(strings(v)?),
        "subLayers" => match v {
            Value::Asset(a) => Value::AssetArray(vec![a]),
            Value::References(r) => Value::AssetArray(r.into_iter().map(|r| r.asset).collect()),
            _ => return None,
        },
        "kind" | "upAxis" | "defaultPrim" | "interpolation" | "colorSpace" | "connectability" | "renderType" => match v {
            Value::String(s) => Value::Token(s),
            v => v,
        },
        "metersPerUnit" | "kilogramsPerUnit" | "startTimeCode" | "endTimeCode" | "timeCodesPerSecond" | "framesPerSecond" => {
            match v {
                Value::Int(i) => Value::Double(i as f64),
                v => v,
            }
        }
        "instanceable" | "active" | "hidden" => match v {
            Value::Int(i) => Value::Bool(i != 0),
            Value::Double(d) => Value::Bool(d != 0.0),
            v => v,
        },
        _ => v,
    })
}

fn merge(old: &mut Value, new: Value) {
    match (old, new) {
        (Value::References(a), Value::References(b)) => {
            for r in b {
                if !a.contains(&r) {
                    a.push(r);
                }
            }
        }
        (Value::TokenArray(a), Value::TokenArray(b)) | (Value::StringArray(a), Value::StringArray(b)) => {
            for s in b {
                if !a.contains(&s) {
                    a.push(s);
                }
            }
        }
        (old, new) => *old = new,
    }
}
