//! JSON Schemas of the lighting fields and commands, for the catalogue.

use serde_json::{json, Map, Value};

fn obj(props: Vec<(&str, Value)>, required: &[&str]) -> Value {
    let mut p = Map::new();
    for (k, v) in props {
        p.insert(k.to_string(), v);
    }
    json!({"type": "object", "properties": p, "required": required, "additionalProperties": false})
}

fn open(props: Vec<(&str, Value)>, desc: &str) -> Value {
    let mut p = Map::new();
    for (k, v) in props {
        p.insert(k.to_string(), v);
    }
    json!({"type": "object", "properties": p, "description": desc})
}

fn key(desc: &str) -> Value {
    json!({"type": ["integer", "string"], "description": desc})
}

fn keys(desc: &str) -> Value {
    json!({"type": "array", "items": {"type": ["integer", "string"]}, "description": desc})
}

fn num(desc: &str, min: Option<f64>, max: Option<f64>, default: Option<f64>) -> Value {
    let mut v = json!({"type": "number", "description": desc});
    if let Some(m) = min {
        v["minimum"] = json!(m);
    }
    if let Some(m) = max {
        v["maximum"] = json!(m);
    }
    if let Some(d) = default {
        v["default"] = json!(d);
    }
    v
}

fn boolean(desc: &str, default: bool) -> Value {
    json!({"type": "boolean", "default": default, "description": desc})
}

fn str_enum(values: &[&str], desc: &str) -> Value {
    json!({"type": "string", "enum": values, "description": desc})
}

fn nullable(mut s: Value) -> Value {
    let desc = s.as_object_mut().and_then(|o| o.remove("description"));
    let mut out = json!({"anyOf": [s, {"type": "null"}]});
    if let Some(d) = desc {
        out["description"] = d;
    }
    out
}

fn colour() -> Value {
    json!({"oneOf": [
        {"type": "object", "properties": {"mode": {"const": "rgb"}, "rgb": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}}, "required": ["mode", "rgb"]},
        {"type": "object", "properties": {"mode": {"const": "kelvin"}, "kelvin": {"type": "number", "minimum": 1000, "maximum": 40000}}, "required": ["mode", "kelvin"]}
    ], "description": "Colour as ACEScg rgb or a black-body temperature"})
}

/// Light fields added by the lighting work, keyed by field name.
pub(crate) fn light_props() -> Vec<(&'static str, Value)> {
    vec![
        ("spread", num("Rect and disc lights: spread of the emission in degrees; 180 is Lambertian, smaller focuses it", Some(0.0), Some(180.0), Some(180.0))),
        ("edge_softness", num("Rect and disc lights: share of the half size over which the radiance fades to zero at the rim", Some(0.0), Some(1.0), Some(0.0))),
        ("ies", nullable(ies())),
        ("links", links()),
    ]
}

fn ies() -> Value {
    open(
        vec![
            ("texture", key("Document texture holding the .ies file")),
            ("multiplier", num("Intensity multiplier", Some(0.0), Some(1.0e6), Some(1.0))),
            ("rotation", num("Turn about the light's axis in radians", None, None, Some(0.0))),
            ("intensity", str_enum(&["power", "file"], "power: the light's power sets the strength; file: the file's candela do")),
        ],
        "Point and spot lights: an IES profile",
    )
}

fn links() -> Value {
    open(
        vec![
            ("include", keys("Only these nodes' parts are lit (empty: every part)")),
            ("exclude", keys("These nodes' parts are not lit")),
            ("shadow_include", keys("Only these nodes' parts cast this light's shadows (empty: every part)")),
            ("shadow_exclude", keys("These nodes' parts cast none of its shadows")),
        ],
        "Light and shadow linking; a node stands for itself and its descendants",
    )
}

fn pin() -> Value {
    open(
        vec![
            ("id", json!({"type": "integer", "minimum": 1, "description": "Unique pin id; chosen when absent"})),
            ("name", json!({"type": "string"})),
            ("enabled", boolean("Shown at all", true)),
            (
                "direction",
                json!({"oneOf": [
                    {"type": "object", "properties": {"mode": {"const": "lat_long"}, "latitude": {"type": "number", "description": "Radians above the horizon"}, "longitude": {"type": "number", "description": "Radians about +Y from -Z toward +X, in environment space"}}, "required": ["mode", "latitude", "longitude"]},
                    {"type": "object", "properties": {"mode": {"const": "world"}, "vector": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}}, "required": ["mode", "vector"]}
                ], "description": "Where the pin sits"}),
            ),
            (
                "shape",
                json!({"oneOf": [
                    {"type": "object", "properties": {"kind": {"const": "disc"}, "diameter": {"type": "number", "description": "Radians"}}, "required": ["kind", "diameter"]},
                    {"type": "object", "properties": {"kind": {"const": "rect"}, "width": {"type": "number", "description": "Radians"}, "height": {"type": "number", "description": "Radians"}}, "required": ["kind", "width", "height"]}
                ], "description": "Outline in angles"}),
            ),
            ("roll", num("Turn about the pin's direction, radians", None, None, Some(0.0))),
            ("softness", num("Share of each half size over which the pin fades at its rim", Some(0.0), Some(1.0), Some(0.2))),
            ("intensity", num("Radiance in nits", Some(0.0), None, Some(1000.0))),
            ("colour", colour()),
            ("camera", boolean("Seen by camera rays (it lights the scene either way)", true)),
        ],
        "A studio light painted into the environment",
    )
}

fn dome() -> Value {
    open(
        vec![
            ("radius", num("Dome radius in metres, centred on the ground under the origin", Some(0.001), None, Some(20.0))),
            ("height", num("Projection centre above the ground in metres, less than the radius", Some(0.0), None, Some(1.7))),
            ("ground", boolean("The dome's lower half is a flat floor", true)),
        ],
        "Projects the environment onto a finite dome",
    )
}

fn backplate_props() -> Vec<(&'static str, Value)> {
    vec![
        ("texture", key("Document texture holding the picture")),
        ("fit", str_enum(&["fill", "fit", "stretch"], "fill covers the frame keeping the aspect, fit shows the whole picture, stretch ignores the aspect")),
        ("intensity", num("Multiplier on the picture", Some(0.0), Some(100.0), Some(1.0))),
        ("enabled", boolean("Shown at all", true)),
    ]
}

fn background_props() -> Vec<(&'static str, Value)> {
    vec![
        ("texture", key("Document texture holding the equirectangular image")),
        ("rotation", num("Turn about +Y in radians, added to the environment's rotation", None, None, Some(0.0))),
        ("intensity", num("Multiplier on the image", Some(0.0), Some(100.0), Some(1.0))),
        ("reflections", boolean("Also seen in pure-specular reflections and refractions from the camera", false)),
        ("enabled", boolean("Shown at all", true)),
    ]
}

/// Environment fields added by the lighting work.
pub(crate) fn environment_props() -> Vec<(&'static str, Value)> {
    vec![
        ("pins", json!({"type": "array", "items": pin(), "maxItems": super::MAX_PINS, "description": "Studio lights painted into the environment"})),
        ("dome", nullable(dome())),
        ("backplate", nullable(open(backplate_props(), "A picture behind the product, seen only by camera rays; never lights"))),
        ("background_image", nullable(open(background_props(), "An equirectangular image the camera sees instead of the environment; never lights"))),
    ]
}

fn studio(light: Value, environment: Value, ground: Value, camera: Value, image: Value, render: Value, trs: Value) -> Value {
    open(
        vec![
            ("format", json!({"const": super::studio::STUDIO_FORMAT})),
            ("version", json!({"const": super::studio::STUDIO_VERSION})),
            ("id", json!({"type": "string"})),
            ("name", json!({"type": "string"})),
            ("description", json!({"type": "string"})),
            (
                "framing",
                open(
                    vec![
                        ("reference_radius", num("Radius of the product the studio was made for, metres", Some(0.0001), None, Some(0.5))),
                        ("scale_mode", str_enum(&["fixed", "cameras", "everything"], "What scales with product radius / reference radius")),
                        ("fill", nullable(num("Fraction of the frame's smaller side the product fills", Some(0.001), Some(1.0), None))),
                    ],
                    "Fitting to the product",
                ),
            ),
            (
                "product",
                open(
                    vec![
                        ("centre", boolean("Centre the product over the origin", false)),
                        ("stand", boolean("Stand the product on the ground", false)),
                        ("front", str_enum(&["+z", "-z", "+x", "-x"], "Product axis facing the studio's front")),
                    ],
                    "What applying does to the product",
                ),
            ),
            (
                "lights",
                json!({"type": "array", "items": open(vec![("name", json!({"type": "string"})), ("transform", trs), ("light", light)], "A light in studio space"), "description": "Lights in studio space (product centred at the origin, front toward +Z)"}),
            ),
            ("environment", environment),
            ("ground", ground),
            ("cameras", json!({"type": "array", "items": camera, "description": "Cameras in studio space"})),
            (
                "views",
                json!({"type": "array", "items": open(vec![
                    ("name", json!({"type": "string"})),
                    ("camera", json!({"type": "integer", "minimum": 0, "description": "Index into cameras"})),
                    ("width", json!({"type": "integer", "minimum": 1, "maximum": 16384})),
                    ("height", json!({"type": "integer", "minimum": 1, "maximum": 16384})),
                ], "A shot"), "description": "Shots; the first is applied"}),
            ),
            ("image_style", image),
            ("render", render),
        ],
        "A studio preset (format formshot.studio, version 1)",
    )
}

/// Argument schemas of the lighting commands; `blocks` hands in the catalogue's light, environment, ground, camera,
/// image style, render settings and transform schemas.
pub(crate) fn command_schema(name: &str, blocks: impl Fn(&str) -> Value) -> Option<Value> {
    Some(match name {
        "light.set_ies" => obj(
            vec![
                ("id", key("Light node")),
                ("texture", key("Existing document texture holding the .ies file")),
                ("path", json!({"type": "string", "description": "A file to add as a texture in the same step (light.load_ies also embeds it)"})),
                ("multiplier", num("Intensity multiplier", Some(0.0), Some(1.0e6), None)),
                ("rotation", num("Turn about the light's axis, radians", None, None, None)),
                ("intensity", str_enum(&["power", "file"], "Strength from the light's power or from the file")),
                ("clear", boolean("Remove the profile", false)),
            ],
            &["id"],
        ),
        "light.set_links" => obj(
            vec![
                ("ids", keys("Light nodes")),
                ("list", str_enum(&["include", "exclude", "shadow_include", "shadow_exclude"], "The list to change")),
                ("op", str_enum(&["set", "add", "remove", "clear"], "set replaces the list (default)")),
                ("nodes", keys("Nodes; a group stands for its descendants")),
            ],
            &["ids", "list"],
        ),
        "environment.add_pin" => obj(vec![("pin", pin()), ("index", json!({"type": "integer", "minimum": 0, "description": "Position in the list"}))], &[]),
        "environment.set_pin" => obj(vec![("id", json!({"type": "integer", "minimum": 1, "description": "Pin id"})), ("values", pin())], &["id", "values"]),
        "environment.remove_pin" => obj(vec![("id", json!({"type": "integer", "minimum": 1, "description": "Pin id"}))], &["id"]),
        "environment.set_image" => {
            let mut values: Vec<(&str, Value)> = backplate_props().into_iter().filter(|(k, _)| *k != "texture").collect();
            values.extend(background_props().into_iter().filter(|(k, _)| matches!(*k, "rotation" | "reflections")));
            obj(
                vec![
                    ("role", str_enum(&["backplate", "background"], "The backplate or the background image")),
                    ("texture", key("Existing document texture")),
                    ("path", json!({"type": "string", "description": "A picture file to add as a texture in the same step (environment.load_image also embeds it)"})),
                    ("colour_space", str_enum(&["srgb", "linear", "acescg", "data"], "Colour space of a new texture; by default linear for .hdr and .exr, else sRGB")),
                    ("values", open(values, "Only the fields to change")),
                    ("clear", boolean("Remove the picture", false)),
                ],
                &["role"],
            )
        }
        "studio.apply_preset" => obj(
            vec![
                (
                    "preset",
                    studio(blocks("light"), blocks("environment"), blocks("ground"), blocks("camera"), blocks("image"), blocks("render"), blocks("transform")),
                ),
                ("nodes", keys("The product: these nodes' parts (default every visible part)")),
                ("centre", boolean("Override the preset: centre the product", false)),
                ("stand", boolean("Override the preset: stand the product on the ground", false)),
                ("front", str_enum(&["+z", "-z", "+x", "-x"], "Override the preset's front axis")),
                ("keep_cameras", boolean("Add the preset's cameras after the document's", false)),
                ("keep_lights", boolean("Keep earlier studios' light groups", false)),
            ],
            &["preset"],
        ),
        "studio.add_light" => obj(
            vec![
                ("kind", str_enum(&["softbox", "key_disk", "close_light", "flag"], "What to add")),
                ("nodes", keys("The subject: these nodes' parts (default every visible part)")),
                ("azimuth", json!({"type": "number", "description": "Degrees about +Y from the subject's front (+Z), positive toward +X; by kind when absent"})),
                ("elevation", json!({"type": "number", "minimum": -89, "maximum": 89, "description": "Degrees above the subject's centre; by kind when absent"})),
                ("distance", json!({"type": "number", "exclusiveMinimum": 0, "description": "Metres from the subject's centre; sized to the subject when absent"})),
                ("width", json!({"type": "number", "exclusiveMinimum": 0, "description": "Metres (a disc's diameter); sized to the subject when absent"})),
                ("height", json!({"type": "number", "exclusiveMinimum": 0, "description": "Metres; sized to the subject when absent"})),
                ("power", json!({"type": "number", "minimum": 0, "description": "Lumens; sized to the subject when absent"})),
                ("colour", blocks("light").pointer("/properties/colour").cloned().unwrap_or_else(|| json!({"type": "object"}))),
                ("grid", boolean("Softbox: a grid narrows the beam", false)),
                ("name", json!({"type": "string", "description": "Node name; the kind's name when empty"})),
                ("block", key("Flag: the light it cuts; it stands between that light and the subject")),
                ("at", json!({"type": "number", "minimum": 0.05, "maximum": 0.95, "description": "Flag with block: share of the way from the light to the subject (0.5)"})),
            ],
            &["kind"],
        ),
        _ => return None,
    })
}
