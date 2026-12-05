//! The usda writer.

use super::super::{Prim, Property, PropertyKind, Reference, Specifier, Stage, Value};
use super::{is_identifier, READ_NOTES};
use std::fmt::Write as _;

const LIST_OPS: [&str; 6] = ["apiSchemas", "references", "inherits", "specializes", "payload", "variantSets"];

pub(super) fn write(stage: &Stage) -> String {
    let mut out = String::with_capacity(4096);
    out.push_str("#usda 1.0\n");
    let meta: Vec<&(String, Value)> = stage.metadata.iter().filter(|(n, _)| n != READ_NOTES).collect();
    if !meta.is_empty() {
        out.push_str("(\n");
        for (name, value) in meta {
            meta_entry(&mut out, name, value, 1);
        }
        out.push_str(")\n");
    }
    for prim in &stage.roots {
        out.push('\n');
        write_prim(&mut out, prim, 0);
    }
    out
}

fn indent(out: &mut String, depth: usize) {
    for _ in 0..depth {
        out.push_str("    ");
    }
}

fn write_prim(out: &mut String, prim: &Prim, depth: usize) {
    indent(out, depth);
    out.push_str(match prim.specifier {
        Specifier::Def => "def ",
        Specifier::Over => "over ",
        Specifier::Class => "class ",
    });
    if !prim.type_name.is_empty() {
        out.push_str(&prim.type_name);
        out.push(' ');
    }
    quote(out, &prim.name);
    if !prim.metadata.is_empty() {
        out.push_str(" (\n");
        for (name, value) in &prim.metadata {
            meta_entry(out, name, value, depth + 1);
        }
        indent(out, depth);
        out.push(')');
    }
    out.push('\n');
    indent(out, depth);
    out.push_str("{\n");
    for p in &prim.properties {
        write_property(out, p, depth + 1);
    }
    for (i, c) in prim.children.iter().enumerate() {
        if i > 0 || !prim.properties.is_empty() {
            out.push('\n');
        }
        write_prim(out, c, depth + 1);
    }
    indent(out, depth);
    out.push_str("}\n");
}

fn property_meta(out: &mut String, meta: &[(String, Value)], depth: usize) {
    if meta.is_empty() {
        return;
    }
    out.push_str(" (\n");
    for (name, value) in meta {
        meta_entry(out, name, value, depth + 1);
    }
    indent(out, depth);
    out.push(')');
}

fn path_list(out: &mut String, paths: &[String]) {
    if paths.len() == 1 {
        path(out, &paths[0]);
        return;
    }
    out.push('[');
    for (i, t) in paths.iter().enumerate() {
        if i > 0 {
            out.push_str(", ");
        }
        path(out, t);
    }
    out.push(']');
}

fn write_property(out: &mut String, p: &Property, depth: usize) {
    match &p.kind {
        PropertyKind::Relationship { targets } => {
            indent(out, depth);
            out.push_str("rel ");
            out.push_str(&p.name);
            if !targets.is_empty() {
                out.push_str(" = ");
                path_list(out, targets);
            }
            property_meta(out, &p.metadata, depth);
            out.push('\n');
        }
        PropertyKind::Attribute { type_name, value, samples, connections, uniform, custom } => {
            let head = |out: &mut String| {
                indent(out, depth);
                if *custom {
                    out.push_str("custom ");
                }
                if *uniform {
                    out.push_str("uniform ");
                }
                out.push_str(type_name);
                out.push(' ');
                out.push_str(&p.name);
            };
            let as_quat = type_name.starts_with("quat");
            let mut meta_written = false;
            if value.is_some() || (samples.is_empty() && connections.is_empty()) {
                head(out);
                if let Some(v) = value {
                    out.push_str(" = ");
                    attr_value(out, v, as_quat, depth);
                }
                property_meta(out, &p.metadata, depth);
                meta_written = true;
                out.push('\n');
            }
            if !samples.is_empty() {
                head(out);
                out.push_str(".timeSamples = {\n");
                for (t, v) in samples {
                    indent(out, depth + 1);
                    number(out, *t);
                    out.push_str(": ");
                    attr_value(out, v, as_quat, depth + 1);
                    out.push_str(",\n");
                }
                indent(out, depth);
                out.push('}');
                if !meta_written {
                    property_meta(out, &p.metadata, depth);
                    meta_written = true;
                }
                out.push('\n');
            }
            if !connections.is_empty() {
                head(out);
                out.push_str(".connect = ");
                path_list(out, connections);
                if !meta_written {
                    property_meta(out, &p.metadata, depth);
                }
                out.push('\n');
            }
        }
    }
}

fn meta_entry(out: &mut String, name: &str, value: &Value, depth: usize) {
    if matches!(value, Value::References(r) if r.is_empty()) {
        return;
    }
    indent(out, depth);
    if LIST_OPS.contains(&name) {
        out.push_str("prepend ");
    }
    if is_identifier(name) || name.contains(':') {
        out.push_str(name);
    } else {
        quote(out, name);
    }
    out.push_str(" = ");
    match value {
        Value::References(refs) => {
            if refs.len() == 1 {
                reference(out, &refs[0]);
            } else {
                out.push('[');
                for (i, r) in refs.iter().enumerate() {
                    if i > 0 {
                        out.push_str(", ");
                    }
                    reference(out, r);
                }
                out.push(']');
            }
        }
        v => attr_value(out, v, false, depth),
    }
    out.push('\n');
}

fn reference(out: &mut String, r: &Reference) {
    if !r.asset.is_empty() {
        asset(out, &r.asset);
    }
    if !r.prim.is_empty() || r.asset.is_empty() {
        path(out, &r.prim);
    }
}

fn dict_type(v: &Value) -> Option<&'static str> {
    Some(match v {
        Value::Bool(_) => "bool",
        Value::Int(_) => "int",
        Value::Int64(_) => "int64",
        Value::UInt(_) => "uint",
        Value::Half(_) => "half",
        Value::Float(_) => "float",
        Value::Double(_) => "double",
        Value::String(_) | Value::Path(_) => "string",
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
        Value::References(_) => return None,
    })
}

fn dictionary(out: &mut String, entries: &[(String, Value)], depth: usize) {
    out.push_str("{\n");
    for (k, v) in entries {
        let Some(ty) = dict_type(v) else { continue };
        indent(out, depth + 1);
        out.push_str(ty);
        out.push(' ');
        if is_identifier(k) {
            out.push_str(k);
        } else {
            quote(out, k);
        }
        out.push_str(" = ");
        match v {
            Value::Path(p) => quote(out, p),
            v => attr_value(out, v, false, depth + 1),
        }
        out.push('\n');
    }
    indent(out, depth);
    out.push('}');
}

fn quote(out: &mut String, s: &str) {
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 || c as u32 == 0x7f => {
                let _ = write!(out, "\\x{:02x}", c as u32);
            }
            c => out.push(c),
        }
    }
    out.push('"');
}

fn asset(out: &mut String, s: &str) {
    if s.contains('@') {
        out.push_str("@@@");
        out.push_str(&s.replace("@@@", "\\@@@"));
        out.push_str("@@@");
    } else {
        out.push('@');
        out.push_str(s);
        out.push('@');
    }
}

fn path(out: &mut String, p: &str) {
    out.push('<');
    out.push_str(&p.replace('>', ""));
    out.push('>');
}

fn trim_float(out: &mut String, s: &str) {
    match s {
        "NaN" => out.push_str("nan"),
        "inf" => out.push_str("inf"),
        "-inf" => out.push_str("-inf"),
        s => out.push_str(s.strip_suffix(".0").unwrap_or(s)),
    }
}

fn number(out: &mut String, v: f64) {
    trim_float(out, &format!("{v:?}"));
}

fn float(out: &mut String, v: f32) {
    trim_float(out, &format!("{v:?}"));
}

fn tuple_f32(out: &mut String, v: &[f32]) {
    out.push('(');
    for (i, x) in v.iter().enumerate() {
        if i > 0 {
            out.push_str(", ");
        }
        float(out, *x);
    }
    out.push(')');
}

fn tuple_f64(out: &mut String, v: &[f64]) {
    out.push('(');
    for (i, x) in v.iter().enumerate() {
        if i > 0 {
            out.push_str(", ");
        }
        number(out, *x);
    }
    out.push(')');
}

fn four(out: &mut String, q: &[f32; 4], as_quat: bool) {
    if as_quat {
        tuple_f32(out, &[q[3], q[0], q[1], q[2]]);
    } else {
        tuple_f32(out, q);
    }
}

fn matrix(out: &mut String, m: &[f64; 16]) {
    out.push_str("( ");
    for r in 0..4 {
        if r > 0 {
            out.push_str(", ");
        }
        tuple_f64(out, &m[r * 4..r * 4 + 4]);
    }
    out.push_str(" )");
}

fn list<T>(out: &mut String, items: &[T], mut each: impl FnMut(&mut String, &T)) {
    out.push('[');
    for (i, x) in items.iter().enumerate() {
        if i > 0 {
            out.push_str(", ");
        }
        each(out, x);
    }
    out.push(']');
}

fn attr_value(out: &mut String, v: &Value, as_quat: bool, depth: usize) {
    match v {
        Value::Bool(b) => out.push_str(if *b { "true" } else { "false" }),
        Value::Int(i) => {
            let _ = write!(out, "{i}");
        }
        Value::Int64(i) => {
            let _ = write!(out, "{i}");
        }
        Value::UInt(i) => {
            let _ = write!(out, "{i}");
        }
        Value::Half(f) | Value::Float(f) => float(out, *f),
        Value::Double(d) => number(out, *d),
        Value::String(s) | Value::Token(s) => quote(out, s),
        Value::Asset(s) => asset(out, s),
        Value::Float2(v) => tuple_f32(out, v),
        Value::Float3(v) => tuple_f32(out, v),
        Value::Float4(v) => four(out, v, as_quat),
        Value::Double3(v) => tuple_f64(out, v),
        Value::Matrix4d(m) => matrix(out, m),
        Value::IntArray(a) => list(out, a, |o, i| {
            let _ = write!(o, "{i}");
        }),
        Value::FloatArray(a) => list(out, a, |o, f| float(o, *f)),
        Value::DoubleArray(a) => list(out, a, |o, f| number(o, *f)),
        Value::Float2Array(a) => list(out, a, |o, v| tuple_f32(o, v)),
        Value::Float3Array(a) => list(out, a, |o, v| tuple_f32(o, v)),
        Value::Float4Array(a) => list(out, a, |o, v| four(o, v, as_quat)),
        Value::Matrix4dArray(a) => list(out, a, |o, m| matrix(o, m)),
        Value::TokenArray(a) | Value::StringArray(a) => list(out, a, |o, s| quote(o, s)),
        Value::AssetArray(a) => list(out, a, |o, s| asset(o, s)),
        Value::Dictionary(d) => dictionary(out, d, depth),
        Value::Path(p) => path(out, p),
        Value::References(r) => list(out, r, reference),
    }
}
