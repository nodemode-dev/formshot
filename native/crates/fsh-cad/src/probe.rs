use crate::client::Worker;
use crate::error::{CadError, Result};
use crate::locate::locate;
use crate::read::{CadFormat, ReadOptions};
use crate::scan::{self, Header};
use fsh_io::Watch;
use serde_json::{json, Value};
use std::collections::BTreeSet;
use std::path::Path;

fn metres_per(unit: &str) -> Option<f64> {
    Some(match unit {
        "mm" => 0.001,
        "cm" => 0.01,
        "m" => 1.0,
        "in" => 0.0254,
        "ft" => 0.3048,
        "micron" => 1e-6,
        "km" => 1000.0,
        _ => return None,
    })
}

fn header_json(h: &Header) -> Value {
    json!({"schema": h.schema, "name": h.name, "system": h.system, "unit": h.unit, "entities": h.entities})
}

/// Describes a STEP or IGES file for an import dialog without tessellating it: the header, declared unit and entity
/// counts from the file itself, then, when `use_worker` and the worker is installed, the worker's open (bodies,
/// assembly groups, colours, size). Without the worker the answer says why and carries only what the file says.
pub fn probe(path: &Path, opts: &ReadOptions, use_worker: bool, watch: &Watch) -> Result<Value> {
    let bytes = std::fs::read(path).map_err(|e| CadError::File(format!("{} cannot be read: {e}", path.display())))?;
    let head = &bytes[..bytes.len().min(512)];
    let format = CadFormat::detect(path, head).ok_or_else(|| CadError::File(format!("{} is not a STEP or IGES file", path.display())))?;
    let h = match format {
        CadFormat::Step => scan::step(&bytes),
        CadFormat::Iges => scan::iges(&bytes),
    };
    let declared = h.unit.clone().filter(|u| metres_per(u).is_some());
    let stem = path.file_stem().and_then(|s| s.to_str()).unwrap_or("CAD").to_string();
    let mut out = json!({
        "path": path.to_string_lossy(),
        "bytes": bytes.len(),
        "name": stem,
        "format": format.extension(),
        "units_declared": declared,
        "units_guess": declared.clone().unwrap_or_else(|| "mm".into()),
        "unit_guessed": declared.is_none(),
        "up_axis": "z",
        "up_axis_declared": false,
        "bounds": null,
        "triangles": null,
        "meshes": null,
        "nodes": null,
        "materials": null,
        "textures": 0,
        "warnings": [],
        "cad": header_json(&h),
    });
    if !use_worker {
        out["cad"]["worker"] = json!(false);
        out["cad"]["reason"] = json!("the worker was not asked (worker: false)");
        return Ok(out);
    }
    let located = match opts.worker.clone().map(Ok).unwrap_or_else(locate) {
        Ok(l) => l,
        Err(e) => {
            out["cad"]["worker"] = json!(false);
            out["cad"]["reason"] = json!(e.to_string());
            out["cad"]["code"] = json!(e.code());
            return Ok(out);
        }
    };
    let opened = (|| -> Result<(Value, String)> {
        let abs = path.canonicalize().map_err(|e| CadError::File(format!("{} cannot be opened: {e}", path.display())))?;
        let mut worker = Worker::start(&located, opts.hello_timeout, Some(watch))?;
        let occt = worker.hello().occt.clone();
        let reply = worker.call("xde_read", json!({"path": abs.to_string_lossy(), "unit": "mm", "pmi": false}), opts.timeout, Some(watch))?;
        worker.shutdown();
        Ok((reply, occt))
    })();
    let (reply, occt) = match opened {
        Ok(r) => r,
        Err(CadError::Cancelled) => return Err(CadError::Cancelled),
        Err(e) => {
            out["cad"]["worker"] = json!(false);
            out["cad"]["reason"] = json!(e.to_string());
            out["cad"]["code"] = json!(e.code());
            return Ok(out);
        }
    };
    let bodies = reply.get("bodies").and_then(Value::as_array).cloned().unwrap_or_default();
    let mut lo = [f64::INFINITY; 3];
    let mut hi = [f64::NEG_INFINITY; 3];
    let mut groups: BTreeSet<Vec<String>> = BTreeSet::new();
    let mut colours: BTreeSet<String> = BTreeSet::new();
    let mut defs: BTreeSet<String> = BTreeSet::new();
    let mut faces = 0u64;
    for b in &bodies {
        if let Some(bb) = b.pointer("/summary/bbox").and_then(Value::as_array).filter(|a| a.len() == 6) {
            let v: Vec<f64> = bb.iter().filter_map(Value::as_f64).collect();
            if v.len() == 6 {
                for k in 0..3 {
                    lo[k] = lo[k].min(v[k]);
                    hi[k] = hi[k].max(v[k + 3]);
                }
            }
        }
        faces += b.pointer("/summary/faces").and_then(Value::as_u64).unwrap_or(0);
        let path: Vec<String> = b.get("path").and_then(Value::as_array).map(|a| a.iter().filter_map(Value::as_str).map(str::to_string).collect()).unwrap_or_default();
        for d in 1..=path.len() {
            groups.insert(path[..d].to_vec());
        }
        if let Some(c) = b.get("rgb").filter(|c| c.is_array()) {
            colours.insert(c.to_string());
        }
        if let Some(d) = b.get("def").and_then(Value::as_str).filter(|_| format == CadFormat::Step) {
            defs.insert(d.to_string());
        }
    }
    if format == CadFormat::Iges && colours.is_empty() {
        colours.extend(h.solids.iter().filter_map(|s| s.rgb).map(|c| format!("{c:?}")));
    }
    let unit = declared.clone().unwrap_or_else(|| "mm".into());
    let per = metres_per(&unit).unwrap_or(0.001);
    if lo[0].is_finite() && hi[0] >= lo[0] {
        let to_file = 0.001 / per;
        let f = |a: [f64; 3]| json!([a[0] * to_file, a[1] * to_file, a[2] * to_file]);
        let size = [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]];
        out["bounds"] = json!({"min": f(lo), "max": f(hi), "size": f(size), "size_m": [size[0] * 0.001, size[1] * 0.001, size[2] * 0.001]});
    }
    out["nodes"] = json!(bodies.len() + groups.len());
    out["materials"] = json!(colours.len());
    out["cad"]["worker"] = json!(true);
    out["cad"]["bodies"] = json!(bodies.len());
    out["cad"]["groups"] = json!(groups.len());
    out["cad"]["faces"] = json!(faces);
    out["cad"]["distinct_shapes"] = json!(if format == CadFormat::Step { Some(defs.len()) } else { None });
    out["cad"]["colours_in_file"] = reply.get("colours_in_file").cloned().unwrap_or(Value::Null);
    out["cad"]["occt"] = json!(occt);
    if let Some(list) = reply.get("untranslated").and_then(Value::as_array).filter(|a| !a.is_empty()) {
        out["warnings"] = json!([format!("{} entities had no geometry the worker could translate", list.len())]);
    }
    Ok(out)
}
