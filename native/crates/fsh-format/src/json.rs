//! Canonical JSON: sorted keys, two-space indentation, shortest round-trip numbers, trailing newline.

use crate::error::{FormatError, Result};
use serde::Serialize;
use serde_json::Value;

/// Serialises a value to a JSON tree whose floats carry their shortest f32 or f64 text form.
pub fn to_value<T: Serialize>(v: &T) -> Result<Value> {
    let text = serde_json::to_string(v).map_err(|e| FormatError::Document(e.to_string()))?;
    serde_json::from_str(&text).map_err(|e| FormatError::Document(e.to_string()))
}

/// Canonical text of a JSON tree: object keys sorted bytewise, pretty or compact.
pub fn to_canonical(v: &Value, pretty: bool) -> String {
    let mut out = String::new();
    write(&mut out, v, pretty, 0);
    if pretty {
        out.push('\n');
    }
    out
}

fn indent(out: &mut String, pretty: bool, level: usize) {
    if pretty {
        out.push('\n');
        for _ in 0..level {
            out.push_str("  ");
        }
    }
}

fn write_str(out: &mut String, s: &str) {
    out.push_str(&serde_json::to_string(s).unwrap_or_else(|_| "\"\"".into()));
}

fn write(out: &mut String, v: &Value, pretty: bool, level: usize) {
    match v {
        Value::Null => out.push_str("null"),
        Value::Bool(b) => out.push_str(if *b { "true" } else { "false" }),
        Value::Number(n) => out.push_str(&n.to_string()),
        Value::String(s) => write_str(out, s),
        Value::Array(a) => {
            if a.is_empty() {
                out.push_str("[]");
                return;
            }
            let flat = a.iter().all(|x| !x.is_array() && !x.is_object());
            out.push('[');
            for (i, x) in a.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                    if flat && pretty {
                        out.push(' ');
                    }
                }
                if !flat {
                    indent(out, pretty, level + 1);
                }
                write(out, x, pretty, level + 1);
            }
            if !flat {
                indent(out, pretty, level);
            }
            out.push(']');
        }
        Value::Object(m) => {
            if m.is_empty() {
                out.push_str("{}");
                return;
            }
            let mut keys: Vec<&String> = m.keys().collect();
            keys.sort();
            out.push('{');
            for (i, k) in keys.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                indent(out, pretty, level + 1);
                write_str(out, k);
                out.push(':');
                if pretty {
                    out.push(' ');
                }
                write(out, &m[k.as_str()], pretty, level + 1);
            }
            indent(out, pretty, level);
            out.push('}');
        }
    }
}

/// Parses JSON text with a size limit, naming the member on failure.
pub(crate) fn parse_member(member: &str, bytes: &[u8], limit: usize) -> Result<Value> {
    if bytes.len() > limit {
        return Err(FormatError::member(member, format!("is {} bytes, above the {limit}-byte limit", bytes.len())));
    }
    let text = std::str::from_utf8(bytes).map_err(|_| FormatError::member(member, "is not UTF-8 text"))?;
    serde_json::from_str(text).map_err(|e| FormatError::member(member, format!("is not valid JSON ({e})")))
}
