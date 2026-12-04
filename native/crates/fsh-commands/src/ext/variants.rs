//! Material variants and model sets: listing them and what each would change (0.9.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use fsh_core::{MaterialKey, NodeId};
use fsh_scene::variants::{
    covered_parts, model_set_matches, part_skip, variant_diff, variant_matches, Variant, VariantSet,
};
use fsh_scene::{ChangeLevel, Document, Material};
use serde_json::{json, Value};

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "variant.list",
    description: "Material variant sets: each set's covered parts with names, its variants (id, name, active, whether the parts wear it now, a swatch colour from the material most of its parts wear, and every part and material with any that would be skipped) and the active variant; the active model set; materials only variants use are listed in variant_materials.",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: no_args,
}, ExtCommand {
    name: "model_set.list",
    description: "Model sets in order: id, name, active, whether the scene shows exactly its nodes now, and its nodes with name, kind, visibility and any that no longer exist.",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: no_args,
}, ExtCommand {
    name: "variant.diff",
    description: "What choosing a variant would change, without changing anything: the parts whose material would change (from and to), the parts already wearing theirs, and the entries variant.select would skip with the reason (missing_part, not_a_part, locked, missing_material).",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: diff_args,
}];

fn diff_args() -> Value {
    json!({"type": "object", "properties": {
        "set": {"type": ["string", "integer"], "description": "Variant set id"},
        "variant": {"type": ["string", "integer"], "description": "Variant id"}
    }, "required": ["set", "variant"], "additionalProperties": false})
}

fn text_arg(args: &Value, k: &str) -> Result<String> {
    match args.get(k) {
        Some(Value::String(s)) => Ok(s.clone()),
        Some(Value::Number(n)) => Ok(n.to_string()),
        _ => Err(EngineError::args(format!("variant.diff needs {k}"))),
    }
}

fn variant_diff_json(doc: &Document, args: &Value) -> Result<Value> {
    let set = text_arg(args, "set")?;
    let variant = text_arg(args, "variant")?;
    let d = variant_diff(doc, &set, &variant)?;
    let side = |k: Option<MaterialKey>| material_json(doc, k);
    let changes: Vec<Value> = d
        .changes
        .iter()
        .map(|c| json!({"part": id_str(c.part.raw()), "name": node_name(doc, c.part), "from": side(c.from), "to": side(c.to)}))
        .collect();
    let skipped: Vec<Value> = d
        .skipped
        .iter()
        .map(|(pm, why)| {
            let mut e = material_json(doc, pm.material);
            e["part"] = id_str(pm.part.raw());
            e["name"] = node_name(doc, pm.part);
            e["reason"] = Value::from(*why);
            e
        })
        .collect();
    Ok(json!({
        "set": set,
        "variant": variant,
        "change": if changes.is_empty() { "none" } else { "region" },
        "changes": changes,
        "unchanged": d.unchanged.iter().map(|p| id_str(p.raw())).collect::<Vec<_>>(),
        "skipped": skipped,
    }))
}

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "variant.list" => Ok(variant_list(st.editor.document())),
        "model_set.list" => Ok(model_set_list(st.editor.document())),
        "variant.diff" => variant_diff_json(st.editor.document(), args),
        _ => return None,
    })
}

fn model_set_list(doc: &Document) -> Value {
    let vs = &doc.data().variants;
    let sets: Vec<Value> = vs
        .model_sets
        .iter()
        .map(|m| {
            let nodes: Vec<Value> = m
                .nodes
                .iter()
                .map(|id| {
                    let n = doc.node(*id);
                    json!({
                        "id": id_str(id.raw()),
                        "name": n.map(|n| n.name.clone()),
                        "kind": n.map(|n| n.kind.name()),
                        "visible": n.map(|n| n.visible),
                        "missing": n.is_none(),
                    })
                })
                .collect();
            json!({
                "id": m.id,
                "name": m.name,
                "active": vs.active_model_set.as_deref() == Some(m.id.as_str()),
                "applied": model_set_matches(doc, &m.id),
                "nodes": nodes,
            })
        })
        .collect();
    json!({"model_sets": sets, "active": vs.active_model_set})
}

fn id_str(raw: u64) -> Value {
    Value::String(raw.to_string())
}

fn node_name(doc: &Document, id: NodeId) -> Value {
    doc.node(id).map(|n| Value::String(n.name.clone())).unwrap_or(Value::Null)
}

fn material_json(doc: &Document, key: Option<MaterialKey>) -> Value {
    match key {
        None => json!({"material": null, "material_name": "Default", "missing": false}),
        Some(k) => match doc.material(k) {
            Some(m) => json!({"material": id_str(k.raw()), "material_name": m.name, "missing": false}),
            None => json!({"material": id_str(k.raw()), "material_name": null, "missing": true}),
        },
    }
}

fn swatch_of(doc: &Document, key: Option<MaterialKey>) -> Option<String> {
    match key {
        None => Some(Material::default().params.base_color.to_srgb_hex()),
        Some(k) => doc.material(k).map(|m| m.params.base_color.to_srgb_hex()),
    }
}

/// The material most of the variant's parts wear (the first such on a tie), as a display sRGB colour.
fn swatch(doc: &Document, v: &Variant) -> Value {
    let mut counts: Vec<(Option<MaterialKey>, usize)> = Vec::new();
    for pm in v.materials.iter().filter(|pm| pm.material.is_none_or(|k| doc.material(k).is_some())) {
        match counts.iter_mut().find(|c| c.0 == pm.material) {
            Some(c) => c.1 += 1,
            None => counts.push((pm.material, 1)),
        }
    }
    let best = counts.iter().fold(None::<(Option<MaterialKey>, usize)>, |b, c| match b {
        Some(b) if b.1 >= c.1 => Some(b),
        _ => Some(*c),
    });
    best.and_then(|b| swatch_of(doc, b.0)).map(Value::String).unwrap_or(Value::Null)
}

fn variant_json(doc: &Document, set: &VariantSet, v: &Variant) -> Value {
    let materials: Vec<Value> = v
        .materials
        .iter()
        .map(|pm| {
            let mut e = material_json(doc, pm.material);
            e["part"] = id_str(pm.part.raw());
            e["part_name"] = node_name(doc, pm.part);
            e["skip"] = part_skip(doc, pm).map(Value::from).unwrap_or(Value::Null);
            e
        })
        .collect();
    let skipped = v.materials.iter().filter(|pm| part_skip(doc, pm).is_some()).count();
    let mut swatches: Vec<String> = Vec::new();
    for pm in &v.materials {
        if let Some(c) = swatch_of(doc, pm.material).filter(|c| !swatches.contains(c)) {
            swatches.push(c);
        }
    }
    json!({
        "id": v.id,
        "name": v.name,
        "active": set.active.as_deref() == Some(v.id.as_str()),
        "applied": !v.materials.is_empty() && variant_matches(doc, v),
        "swatch": swatch(doc, v),
        "swatches": swatches,
        "materials": materials,
        "skipped": skipped,
    })
}

fn set_json(doc: &Document, s: &VariantSet) -> Value {
    let parts: Vec<Value> = s
        .parts
        .iter()
        .map(|id| {
            let n = doc.node(*id);
            json!({"id": id_str(id.raw()), "name": n.map(|n| n.name.clone()), "kind": n.map(|n| n.kind.name()), "missing": n.is_none()})
        })
        .collect();
    let covered: Vec<Value> = covered_parts(doc, s)
        .into_iter()
        .map(|p| {
            let mut e = material_json(doc, doc.node(p).and_then(|n| n.material()));
            e["id"] = id_str(p.raw());
            e["name"] = node_name(doc, p);
            e
        })
        .collect();
    json!({
        "id": s.id,
        "name": s.name,
        "parts": parts,
        "covered": covered,
        "active": s.active,
        "variants": s.variants.iter().map(|v| variant_json(doc, s, v)).collect::<Vec<_>>(),
    })
}

fn variant_list(doc: &Document) -> Value {
    let vs = &doc.data().variants;
    let only_variants: Vec<Value> = vs
        .materials()
        .into_iter()
        .filter(|k| doc.parts_using_material(*k).is_empty())
        .map(|k| {
            let mut e = material_json(doc, Some(k));
            e["key"] = id_str(k.raw());
            e
        })
        .collect();
    json!({
        "sets": vs.sets.iter().map(|s| set_json(doc, s)).collect::<Vec<_>>(),
        "active_model_set": vs.active_model_set,
        "variant_materials": only_variants,
    })
}
