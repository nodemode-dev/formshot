use crate::error::{EngineError, Result};
use serde_json::{Map, Value};

const B64: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

/// Standard base64 with padding.
pub fn base64(bytes: &[u8]) -> String {
    let mut out = String::with_capacity(bytes.len().div_ceil(3) * 4);
    for chunk in bytes.chunks(3) {
        let b = [chunk[0], *chunk.get(1).unwrap_or(&0), *chunk.get(2).unwrap_or(&0)];
        let n = (b[0] as u32) << 16 | (b[1] as u32) << 8 | b[2] as u32;
        out.push(B64[(n >> 18) as usize & 63] as char);
        out.push(B64[(n >> 12) as usize & 63] as char);
        out.push(if chunk.len() > 1 { B64[(n >> 6) as usize & 63] as char } else { '=' });
        out.push(if chunk.len() > 2 { B64[n as usize & 63] as char } else { '=' });
    }
    out
}

pub(crate) fn parse_args(args_json: &str) -> Result<Value> {
    let t = args_json.trim();
    if t.is_empty() {
        return Ok(Value::Object(Map::new()));
    }
    let v: Value = serde_json::from_str(t).map_err(|e| EngineError::args(format!("arguments are not JSON: {e}")))?;
    match v {
        Value::Null => Ok(Value::Object(Map::new())),
        Value::Object(_) => Ok(v),
        _ => Err(EngineError::args("arguments must be a JSON object")),
    }
}

pub(crate) fn key_of(v: &Value) -> Option<u64> {
    match v {
        Value::Number(n) => n.as_u64(),
        Value::String(s) => s.trim().parse::<u64>().ok(),
        _ => None,
    }
}

fn numeric_key(v: &mut Value) {
    if let Value::String(s) = v {
        if let Ok(k) = s.trim().parse::<u64>() {
            *v = Value::from(k);
        }
    }
}

const KEY_FIELDS: &[&str] = &["id", "parent", "key", "mesh", "material", "mesh_key"];
const KEY_LIST_FIELDS: &[&str] = &["ids", "new_ids", "targets"];

/// Turns decimal-string ids (as the summary sends them) into numbers in the fields documents use for keys.
pub(crate) fn numeric_keys(args: &mut Value) {
    let Some(o) = args.as_object_mut() else { return };
    for (k, v) in o.iter_mut() {
        if KEY_FIELDS.contains(&k.as_str()) {
            numeric_key(v);
        } else if KEY_LIST_FIELDS.contains(&k.as_str()) {
            if let Value::Array(a) = v {
                a.iter_mut().for_each(numeric_key);
            }
        } else if k == "values" {
            if let Some(Value::Array(a)) = v.get_mut("targets") {
                a.iter_mut().for_each(numeric_key);
            }
        }
    }
}

pub(crate) fn get_str<'a>(args: &'a Value, k: &str) -> Option<&'a str> {
    args.get(k).and_then(Value::as_str)
}

pub(crate) fn get_f32(args: &Value, k: &str) -> Result<Option<f32>> {
    match args.get(k) {
        None | Some(Value::Null) => Ok(None),
        Some(Value::Number(n)) => Ok(n.as_f64().map(|x| x as f32)),
        Some(Value::String(s)) => s.trim().parse::<f32>().map(Some).map_err(|_| EngineError::args(format!("{k} must be a number"))),
        Some(_) => Err(EngineError::args(format!("{k} must be a number"))),
    }
}

pub(crate) fn get_u32(args: &Value, k: &str) -> Result<Option<u32>> {
    match args.get(k) {
        None | Some(Value::Null) => Ok(None),
        Some(Value::Number(n)) => n
            .as_u64()
            .or_else(|| n.as_f64().filter(|x| *x >= 0.0 && x.fract() == 0.0).map(|x| x as u64))
            .and_then(|x| u32::try_from(x).ok())
            .map(Some)
            .ok_or_else(|| EngineError::args(format!("{k} must be a whole number"))),
        Some(Value::String(s)) => s.trim().parse::<u32>().map(Some).map_err(|_| EngineError::args(format!("{k} must be a whole number"))),
        Some(_) => Err(EngineError::args(format!("{k} must be a whole number"))),
    }
}

pub(crate) fn get_bool(args: &Value, k: &str) -> Option<bool> {
    match args.get(k) {
        Some(Value::Bool(b)) => Some(*b),
        Some(Value::String(s)) => match s.as_str() {
            "true" | "1" | "yes" => Some(true),
            "false" | "0" | "no" => Some(false),
            _ => None,
        },
        Some(Value::Number(n)) => n.as_f64().map(|x| x != 0.0),
        _ => None,
    }
}

/// An f32 as the JSON number with its shortest decimal form (0.8, not 0.800000011920929).
pub(crate) fn num(x: f32) -> Value {
    if !x.is_finite() {
        return Value::Null;
    }
    format!("{x}").parse::<f64>().ok().and_then(serde_json::Number::from_f64).map(Value::Number).unwrap_or(Value::Null)
}

pub(crate) fn rgb_json(c: fsh_core::Rgb) -> Value {
    Value::Array(vec![num(c.r), num(c.g), num(c.b)])
}

pub(crate) fn vec3_json(v: fsh_core::Vec3) -> Value {
    Value::Array(vec![num(v.x), num(v.y), num(v.z)])
}
