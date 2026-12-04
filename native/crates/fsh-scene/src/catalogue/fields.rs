//! Argument schemas of serde types with every field listed, also the fields a document leaves out at their
//! defaults. The field names and their kinds are read from the type's own `Deserialize` implementation (a probe
//! deserializer records what each field asks for), so a new field shows up in the catalogue without a schema edit.
//! Defaults come from the default value's JSON; for a field left out of it, a few candidate values (false, true,
//! zero, null and every enum variant) are tried, and the one that is left out again is the default.

use serde::de::value::Error;
use serde::de::{self, DeserializeOwned, DeserializeSeed, IntoDeserializer, MapAccess, SeqAccess, Visitor};
use serde::Serialize;
use serde_json::{json, Map, Value};
use std::cell::RefCell;

#[derive(Clone, Debug)]
enum Shape {
    Bool,
    Integer,
    Number,
    Text,
    Enum(&'static [&'static str]),
    Array(Option<usize>, Box<Shape>),
    Struct(&'static [&'static str]),
    Nullable(Box<Shape>),
    Unknown,
}

#[derive(Clone, Copy)]
struct Probe<'a> {
    path: &'a [&'static str],
    out: &'a RefCell<Option<Shape>>,
}

fn stop() -> Error {
    de::Error::custom("probe")
}

impl<'a> Probe<'a> {
    fn leaf<T>(self, shape: Shape) -> Result<T, Error> {
        if self.path.is_empty() {
            *self.out.borrow_mut() = Some(shape);
        }
        Err(stop())
    }

    fn inner(f: impl FnOnce(Probe<'_>) -> Result<(), Error>) -> Shape {
        let cell = RefCell::new(None);
        let _ = f(Probe { path: &[], out: &cell });
        cell.into_inner().unwrap_or(Shape::Unknown)
    }

    fn enter<'de, V: Visitor<'de>>(self, v: V) -> Result<V::Value, Error> {
        match self.path.split_first() {
            Some((key, rest)) => v.visit_map(Entry { key: Some(key), value: Probe { path: rest, out: self.out } }),
            None => self.leaf(Shape::Unknown),
        }
    }
}

struct Entry<'a> {
    key: Option<&'static str>,
    value: Probe<'a>,
}

impl<'de> MapAccess<'de> for Entry<'_> {
    type Error = Error;

    fn next_key_seed<K: DeserializeSeed<'de>>(&mut self, seed: K) -> Result<Option<K::Value>, Error> {
        match self.key.take() {
            Some(k) => seed.deserialize(IntoDeserializer::<Error>::into_deserializer(k)).map(Some),
            None => Ok(None),
        }
    }

    fn next_value_seed<V: DeserializeSeed<'de>>(&mut self, seed: V) -> Result<V::Value, Error> {
        seed.deserialize(self.value)
    }
}

struct Element<'a>(Option<Probe<'a>>);

impl<'de> SeqAccess<'de> for Element<'_> {
    type Error = Error;

    fn next_element_seed<T: DeserializeSeed<'de>>(&mut self, seed: T) -> Result<Option<T::Value>, Error> {
        match self.0.take() {
            Some(p) => seed.deserialize(p).map(Some),
            None => Ok(None),
        }
    }
}

macro_rules! leaves {
    ($($method:ident => $shape:expr),* $(,)?) => {
        $(fn $method<V: Visitor<'de>>(self, _v: V) -> Result<V::Value, Error> {
            self.leaf($shape)
        })*
    };
}

impl<'de> de::Deserializer<'de> for Probe<'_> {
    type Error = Error;

    leaves! {
        deserialize_bool => Shape::Bool,
        deserialize_i8 => Shape::Integer,
        deserialize_i16 => Shape::Integer,
        deserialize_i32 => Shape::Integer,
        deserialize_i64 => Shape::Integer,
        deserialize_u8 => Shape::Integer,
        deserialize_u16 => Shape::Integer,
        deserialize_u32 => Shape::Integer,
        deserialize_u64 => Shape::Integer,
        deserialize_f32 => Shape::Number,
        deserialize_f64 => Shape::Number,
        deserialize_char => Shape::Text,
        deserialize_str => Shape::Text,
        deserialize_string => Shape::Text,
        deserialize_identifier => Shape::Text,
        deserialize_bytes => Shape::Unknown,
        deserialize_byte_buf => Shape::Unknown,
        deserialize_unit => Shape::Unknown,
        deserialize_ignored_any => Shape::Unknown,
    }

    fn deserialize_any<V: Visitor<'de>>(self, v: V) -> Result<V::Value, Error> {
        self.enter(v)
    }

    fn deserialize_map<V: Visitor<'de>>(self, v: V) -> Result<V::Value, Error> {
        self.enter(v)
    }

    fn deserialize_struct<V: Visitor<'de>>(self, _: &'static str, fields: &'static [&'static str], v: V) -> Result<V::Value, Error> {
        if self.path.is_empty() {
            return self.leaf(Shape::Struct(fields));
        }
        self.enter(v)
    }

    fn deserialize_option<V: Visitor<'de>>(self, v: V) -> Result<V::Value, Error> {
        if !self.path.is_empty() {
            return v.visit_some(self);
        }
        let inner = Probe::inner(|p| v.visit_some(p).map(drop));
        self.leaf(Shape::Nullable(Box::new(inner)))
    }

    fn deserialize_newtype_struct<V: Visitor<'de>>(self, _: &'static str, v: V) -> Result<V::Value, Error> {
        v.visit_newtype_struct(self)
    }

    fn deserialize_unit_struct<V: Visitor<'de>>(self, _: &'static str, _v: V) -> Result<V::Value, Error> {
        self.leaf(Shape::Unknown)
    }

    fn deserialize_seq<V: Visitor<'de>>(self, v: V) -> Result<V::Value, Error> {
        let item = Probe::inner(|p| v.visit_seq(Element(Some(p))).map(drop));
        self.leaf(Shape::Array(None, Box::new(item)))
    }

    fn deserialize_tuple<V: Visitor<'de>>(self, len: usize, v: V) -> Result<V::Value, Error> {
        let item = Probe::inner(|p| v.visit_seq(Element(Some(p))).map(drop));
        self.leaf(Shape::Array(Some(len), Box::new(item)))
    }

    fn deserialize_tuple_struct<V: Visitor<'de>>(self, _: &'static str, len: usize, v: V) -> Result<V::Value, Error> {
        self.deserialize_tuple(len, v)
    }

    fn deserialize_enum<V: Visitor<'de>>(self, _: &'static str, variants: &'static [&'static str], _v: V) -> Result<V::Value, Error> {
        self.leaf(Shape::Enum(variants))
    }
}

fn shape<T: DeserializeOwned>(path: &[&'static str]) -> Shape {
    let cell = RefCell::new(None);
    let _ = T::deserialize(Probe { path, out: &cell });
    cell.into_inner().unwrap_or(Shape::Unknown)
}

fn left_out<T: Serialize + DeserializeOwned>(path: &[&'static str], candidate: &Value) -> bool {
    let mut doc = candidate.clone();
    for key in path.iter().rev() {
        doc = json!({ *key: doc });
    }
    let Ok(t) = serde_json::from_value::<T>(doc) else { return false };
    let Ok(mut v) = serde_json::to_value(&t) else { return false };
    for key in path {
        match v.get(*key) {
            Some(next) => v = next.clone(),
            None => return true,
        }
    }
    false
}

fn leaf_schema(shape: &Shape) -> (Value, Vec<Value>) {
    match shape {
        Shape::Bool => (json!({"type": "boolean"}), vec![json!(false), json!(true)]),
        Shape::Integer => (json!({"type": "integer"}), vec![json!(0)]),
        Shape::Number => (json!({"type": "number"}), vec![json!(0.0)]),
        Shape::Text => (json!({"type": "string"}), vec![]),
        Shape::Enum(vs) => (json!({"type": "string", "enum": vs}), vs.iter().map(|v| json!(v)).collect()),
        Shape::Array(len, item) => {
            let (items, _) = leaf_schema(item);
            let mut s = json!({"type": "array", "items": items});
            let mut tries = vec![];
            if let Some(n) = len {
                s["minItems"] = json!(n);
                s["maxItems"] = json!(n);
                if matches!(**item, Shape::Number | Shape::Integer) {
                    tries.push(Value::Array(vec![json!(0); *n]));
                }
            }
            (s, tries)
        }
        Shape::Nullable(inner) => {
            let (s, _) = leaf_schema(inner);
            (json!({"anyOf": [s, {"type": "null"}]}), vec![Value::Null])
        }
        Shape::Struct(_) | Shape::Unknown => (json!({}), vec![]),
    }
}

fn field<T: Serialize + DeserializeOwned>(path: &[&'static str], default: Option<&Value>) -> Value {
    let found = shape::<T>(path);
    if let Shape::Struct(fields) = found {
        return object::<T>(path, fields, default);
    }
    if let Some(d) = default {
        return super::infer(d);
    }
    let (mut s, tries) = leaf_schema(&found);
    if let Some(d) = tries.into_iter().find(|c| left_out::<T>(path, c)) {
        s["default"] = d;
    }
    s
}

fn object<T: Serialize + DeserializeOwned>(path: &[&'static str], fields: &'static [&'static str], default: Option<&Value>) -> Value {
    let mut props = Map::new();
    for name in fields {
        let mut sub = path.to_vec();
        sub.push(name);
        props.insert(name.to_string(), field::<T>(&sub, default.and_then(|d| d.get(*name))));
    }
    json!({"type": "object", "properties": props})
}

/// The schema of `T` with every field it reads, nested structs included.
pub(super) fn full<T: Serialize + DeserializeOwned + Default>() -> Value {
    let default = serde_json::to_value(T::default()).unwrap_or(Value::Null);
    match shape::<T>(&[]) {
        Shape::Struct(fields) => object::<T>(&[], fields, Some(&default)),
        _ => super::infer(&default),
    }
}
