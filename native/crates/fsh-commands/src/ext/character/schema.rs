use fsh_character::BASES;
use serde_json::{json, Map, Value};

fn ids() -> Vec<&'static str> {
    BASES.iter().map(|b| b.id).collect()
}

fn place(p: &mut Map<String, Value>) {
    p.insert("name".into(), json!({"type": "string"}));
    p.insert("position".into(), json!({"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "Where the feet (or the model's origin) go, metres"}));
    p.insert("parent".into(), json!({"type": "integer", "minimum": 1}));
}

fn recipe() -> Map<String, Value> {
    let number = |d: &str| json!({"type": "object", "additionalProperties": {"type": "number"}, "description": d});
    let text = |d: &str| json!({"type": "string", "description": d});
    let v = json!({
        "base": {"type": "string", "enum": ids(), "default": BASES[0].id},
        "level": {"type": "integer", "minimum": 0, "maximum": 3, "default": 1, "description": "Subdivision of a base mesh body; 2 for close-ups of the skin"},
        "sliders": number("Body sliders in their shown units (mhr and mpfb2 only; character.list describes them)"),
        "pose": text("A full pose of the pose library (character.list with base names them); empty stands at rest"),
        "hand": text("A hand pose over it"),
        "hands": {"type": "string", "enum": ["both", "left", "right"], "default": "both"},
        "face": text("A face, eye or mouth pose; only for a base with expressions (mhr)"),
        "amount": {"type": "number", "minimum": 0, "maximum": 1, "default": 1, "description": "How far the poses are applied"},
        "mirrored": {"type": "boolean", "default": false},
        "clip": text("A clip instead of a pose: idle:relaxed or idle:lively, or for Ellie one of her own clips"),
        "time": {"type": "number", "default": 0, "description": "Seconds into the clip shown when it does not play"},
        "play": {"type": "boolean", "default": false, "description": "Play the clip along the timeline, in the viewport, frames and movies"},
        "skin": text("Skin preset"),
        "skin_values": number("Skin sliders over the preset, 0 to 100"),
        "detail": text("Pores and fine lines from the looks pack: face-fine, face-coarse, nose-oily, body, aged or dry; empty for none"),
        "eyes": text("Eye colour"),
        "hair": text("Hairstyle; empty for none"),
        "hair_colour": text("Hair colour preset"),
        "hair_values": number("Hair colour sliders over the preset (depth, red, grey), 0 to 100"),
        "hair_density": {"type": "number", "minimum": 0.01, "maximum": 1, "default": 0.35, "description": "Share of the full strand count; fewer strands are drawn wider, so the hair covers the same"},
        "brows": text("Brow style; empty for none"),
        "lashes": text("Lash style; empty for none"),
        "wear": {"type": "array", "items": {"type": "string"}, "description": "Garments worn (character.list with base names those that fit, the garment_pairs that go together and the outfit put on when this is absent); [] for none. Only garments that keep clear of the body in every pose are offered; they are moved out of the skin after each pose"}
    });
    match v {
        Value::Object(o) => o,
        _ => Map::new(),
    }
}

pub(super) fn list() -> Value {
    json!({"type": "object", "properties": {"base": {"type": "string", "enum": ids(), "description": "Also list this character's poses and clips"}}, "additionalProperties": false})
}

pub(super) fn add() -> Value {
    let mut p = recipe();
    place(&mut p);
    json!({"type": "object", "properties": p, "additionalProperties": false})
}

pub(super) fn update() -> Value {
    let mut p: Map<String, Value> = recipe().into_iter().map(|(k, v)| (k, json!({"anyOf": [v, {"type": "null"}]}))).collect();
    p.insert("id".into(), json!({"type": "integer", "minimum": 1, "description": "The character's group"}));
    json!({"type": "object", "properties": p, "required": ["id"], "additionalProperties": false})
}

pub(super) fn model() -> Value {
    let mut p = Map::new();
    p.insert("model".into(), json!({"type": "string", "description": "Entry id of the base mesh library"}));
    p.insert("level".into(), json!({"type": "integer", "minimum": 0, "maximum": 5, "default": 1}));
    p.insert("shapes".into(), json!({"type": "object", "additionalProperties": {"type": "number"}, "description": "Shape keys by name, 0 to 1"}));
    place(&mut p);
    json!({"type": "object", "properties": p, "required": ["model"], "additionalProperties": false})
}
