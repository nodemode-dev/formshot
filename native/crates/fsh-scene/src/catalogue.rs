use crate::command::{ChangeLevel, TABLE};
use crate::material::{SurfaceParams, TextureRef};
use crate::slots::MaterialInput;
use crate::node::{Light, RayVisibility};
use crate::settings::{Camera, DocumentInfo, Environment, Ground, ImageStyle, PassKind, Passes, RenderSettings, DEFAULT_AO_DISTANCE};
use crate::DenoiseSettings;
use serde::Serialize;
use serde_json::{json, Map, Value};

mod fields;

/// One catalogue entry: everything a UI, CLI or MCP surface needs to expose a command.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct CommandInfo {
    /// Stable dotted name.
    pub name: &'static str,
    /// One-line description.
    pub description: &'static str,
    /// JSON Schema of the arguments object.
    pub schema: Value,
    /// Highest change level the command can produce.
    pub level: ChangeLevel,
    /// True when continuous edits of one target merge into one history entry.
    pub mergeable: bool,
}

const MERGEABLE: &[&str] = &[
    "scene.set_transform",
    "scene.set_light",
    "scene.set_cutaway",
    "scene.set_pivot",
    "material.set_params",
    "material.set_slot",
    "material.set_graph",
    "material.label_set",
    "camera.set",
    "environment.set",
    "ground.set",
    "image.set_style",
    "image.set",
    "render.set_settings",
    "light.set_ies",
    "environment.set_pin",
    "environment.set_image",
    "anim.set_rig",
    "anim.set",
    "anim.key",
    "anim.set_key",
    "anim.move_key",
];

/// Every command with its name, description, argument schema and change level.
pub fn catalogue() -> Vec<CommandInfo> {
    TABLE
        .iter()
        .map(|(name, level, description)| CommandInfo {
            name,
            description,
            schema: schema(name),
            level: *level,
            mergeable: MERGEABLE.contains(name),
        })
        .collect()
}

/// The catalogue as a JSON array.
pub fn catalogue_json() -> Value {
    serde_json::to_value(catalogue()).unwrap_or(Value::Null)
}

fn obj(props: Vec<(&str, Value)>, required: &[&str]) -> Value {
    let mut p = Map::new();
    for (k, v) in props {
        p.insert(k.to_string(), v);
    }
    json!({"type": "object", "properties": p, "required": required, "additionalProperties": false})
}

fn key(desc: &str) -> Value {
    json!({"type": "integer", "minimum": 1, "description": desc})
}

fn keys(desc: &str) -> Value {
    json!({"type": "array", "items": {"type": "integer", "minimum": 1}, "description": desc})
}

fn opt(mut s: Value) -> Value {
    let desc = s.as_object_mut().and_then(|o| o.remove("description"));
    let mut out = json!({"anyOf": [s, {"type": "null"}]});
    if let Some(d) = desc {
        out["description"] = d;
    }
    out
}

fn string(desc: &str) -> Value {
    json!({"type": "string", "description": desc})
}

fn boolean(desc: &str) -> Value {
    json!({"type": "boolean", "description": desc})
}

fn index(desc: &str) -> Value {
    json!({"type": "integer", "minimum": 0, "description": desc})
}

fn triple(desc: &str) -> Value {
    json!({"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": desc})
}

fn str_enum(values: &[&str], desc: &str) -> Value {
    json!({"type": "string", "enum": values, "description": desc})
}

fn infer(v: &Value) -> Value {
    match v {
        Value::Null => json!({}),
        Value::Bool(b) => json!({"type": "boolean", "default": b}),
        Value::Number(n) if n.is_f64() => json!({"type": "number", "default": n}),
        Value::Number(n) => json!({"type": "integer", "default": n}),
        Value::String(s) => json!({"type": "string", "default": s}),
        Value::Array(a) => {
            let item = match a.first() {
                Some(Value::Number(n)) if n.is_f64() => json!({"type": "number"}),
                Some(Value::Number(_)) => json!({"type": "number"}),
                Some(first) => infer(first),
                None => json!({}),
            };
            json!({"type": "array", "items": item, "default": a})
        }
        Value::Object(o) => {
            let mut p = Map::new();
            for (k, v) in o {
                p.insert(k.clone(), infer(v));
            }
            json!({"type": "object", "properties": p})
        }
    }
}

fn block<T: Serialize + Default>() -> Value {
    infer(&serde_json::to_value(T::default()).unwrap_or(Value::Null))
}

fn set_prop(schema: &mut Value, name: &str, v: Value) {
    if let Some(p) = schema.get_mut("properties").and_then(Value::as_object_mut) {
        p.insert(name.to_string(), v);
    }
}

fn describe(mut s: Value, desc: &str) -> Value {
    s["description"] = Value::String(desc.to_string());
    s
}

fn note(schema: &mut Value, pointer: &str, desc: &str) {
    if let Some(p) = schema.pointer_mut(pointer).filter(|p| p.is_object()) {
        p["description"] = Value::String(desc.to_string());
    }
}

fn render_settings_schema() -> Value {
    let mut s = fields::full::<RenderSettings>();
    let blur = crate::MotionBlur::default();
    if let Some(p) = s.pointer_mut("/properties/motion_blur/properties/shutter") {
        *p = json!({"type": "number", "minimum": 0, "maximum": 1, "default": blur.shutter});
    }
    note(&mut s, "/properties/motion_blur", "Motion blur of animation frames: what moves while the shutter is open blurs (CPU and GPU)");
    note(&mut s, "/properties/motion_blur/properties/shutter", "How long the shutter stays open, as a fraction of a frame (0.5 is a 180 degree shutter)");
    note(&mut s, "/properties/motion_blur/properties/position", "Where the open shutter sits around the frame's time");
    note(&mut s, "/properties/transport", "Light transport options");
    note(&mut s, "/properties/transport/properties/spectral", "Spectral rendering");
    note(
        &mut s,
        "/properties/transport/properties/spectral/properties/enabled",
        "Render spectrally (three wavelengths per path) on the CPU and the GPU",
    );
    let mut names: Vec<&str> = PassKind::ALL.iter().map(|k| k.name()).collect();
    names.extend(Passes::GROUPS);
    set_prop(
        &mut s,
        "passes",
        json!({"type": "array", "items": {"type": "string", "enum": names}, "uniqueItems": true, "default": [],
            "description": "Render passes written beside the beauty: pass names, or the groups all, light, data, id and cryptomatte (render.passes lists them); empty for the beauty alone"}),
    );
    set_prop(
        &mut s,
        "ao_distance",
        json!({"type": "number", "exclusiveMinimum": 0, "maximum": 1000, "default": DEFAULT_AO_DISTANCE, "description": "Reach of the ambient_occlusion pass in metres"}),
    );
    let q = |desc: &str, def: &str| json!({"type": "string", "enum": ["fast", "balanced", "high"], "default": def, "description": desc});
    let d = DenoiseSettings::default();
    set_prop(
        &mut s,
        "denoising",
        obj(
            vec![
                ("denoiser", json!({"type": "string", "enum": ["own", "oidn"], "default": "own", "description": "own (FormShot's filter, everywhere) or oidn (Open Image Denoise, where installed; the own filter runs otherwise)"})),
                ("quality_viewport", q("Denoise quality while the viewport refines", "fast")),
                ("quality_final", q("Denoise quality of stills and queued renders", "high")),
                ("strength", json!({"type": "number", "minimum": 0, "maximum": 1, "default": d.strength, "description": "Blend with the raw picture, 0 raw to 1 fully denoised"})),
            ],
            &[],
        ),
    );
    s
}

fn rgb(desc: &str) -> Value {
    triple(&format!("{desc} (ACEScg linear [r, g, b])"))
}

fn trs() -> Value {
    obj(
        vec![
            ("translation", triple("Translation in metres [x, y, z]")),
            (
                "rotation",
                json!({"type": "array", "items": {"type": "number"}, "minItems": 4, "maxItems": 4,
                    "description": "Rotation quaternion [x, y, z, w]", "default": [0.0, 0.0, 0.0, 1.0]}),
            ),
            ("scale", triple("Scale per axis, no zero component")),
        ],
        &[],
    )
}

fn light_schema() -> Value {
    let mut s = infer(&serde_json::to_value(Light::default()).unwrap_or(Value::Null));
    set_prop(
        &mut s,
        "shape",
        json!({"oneOf": [
            {"type": "object", "properties": {"kind": {"const": "area_rect"}, "width": {"type": "number"}, "height": {"type": "number"}}, "required": ["kind", "width", "height"]},
            {"type": "object", "properties": {"kind": {"const": "area_disc"}, "radius": {"type": "number"}}, "required": ["kind", "radius"]},
            {"type": "object", "properties": {"kind": {"const": "point"}, "radius": {"type": "number"}}, "required": ["kind", "radius"]},
            {"type": "object", "properties": {"kind": {"const": "spot"}, "radius": {"type": "number"}, "cone_angle": {"type": "number", "description": "Full cone angle, radians"}, "blend": {"type": "number"}}, "required": ["kind", "radius", "cone_angle", "blend"]},
            {"type": "object", "properties": {"kind": {"const": "sun"}, "angular_diameter": {"type": "number", "description": "Radians"}}, "required": ["kind", "angular_diameter"]}
        ], "description": "Shape and size in metres; the light emits along its local -Z"}),
    );
    set_prop(&mut s, "unit", str_enum(&["lumen", "candela", "nit", "lux"], "Unit of power"));
    set_prop(
        &mut s,
        "colour",
        json!({"oneOf": [
            {"type": "object", "properties": {"mode": {"const": "rgb"}, "rgb": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}}, "required": ["mode", "rgb"]},
            {"type": "object", "properties": {"mode": {"const": "kelvin"}, "kelvin": {"type": "number", "minimum": 1000, "maximum": 40000}}, "required": ["mode", "kelvin"]}
        ], "description": "Colour as ACEScg rgb or a black-body temperature"}),
    );
    for (k, v) in crate::lighting::schema::light_props() {
        set_prop(&mut s, k, v);
    }
    s
}

fn cutaway_schema() -> Value {
    obj(
        vec![
            (
                "shape",
                json!({"oneOf": [
                    {"type": "object", "properties": {"kind": {"const": "plane"}}, "required": ["kind"]},
                    {"type": "object", "properties": {"kind": {"const": "box"}, "size": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}}, "required": ["kind", "size"]},
                    {"type": "object", "properties": {"kind": {"const": "sphere"}, "radius": {"type": "number"}}, "required": ["kind", "radius"]},
                    {"type": "object", "properties": {"kind": {"const": "cylinder"}, "radius": {"type": "number"}, "height": {"type": "number"}}, "required": ["kind", "radius", "height"]}
                ], "description": "Clipping volume in node space: a plane removes local +Z, a box of size, a sphere or a cylinder along local Y removes its inside"}),
            ),
            (
                "cap",
                json!({"oneOf": [
                    {"type": "object", "properties": {"mode": {"const": "none"}}, "required": ["mode"]},
                    {"type": "object", "properties": {"mode": {"const": "part_material"}}, "required": ["mode"]},
                    {"type": "object", "properties": {"mode": {"const": "colour"}, "colour": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}}, "required": ["mode", "colour"]}
                ], "description": "How the cut face of a closed part is drawn: none shows the inside, part_material (default) uses the part's material, colour a matte flat colour; open and thin-walled parts get no cap"}),
            ),
            ("enabled", boolean("Cut is active")),
            ("targets", keys("Nodes it cuts (with descendants); empty cuts every part")),
            ("invert", boolean("Remove the outside of the shape instead of its inside (a plane removes the side behind it); default false")),
        ],
        &[],
    )
}

fn camera_schema() -> Value {
    let mut s = block::<Camera>();
    set_prop(
        &mut s,
        "projection",
        str_enum(
            &["perspective", "orthographic", "shifted_perspective", "fisheye", "equirectangular", "cylindrical"],
            "Projection; depth of field applies to perspective and shifted_perspective only",
        ),
    );
    let n = |lo: f32, hi: f32, d: f32, desc: &str| json!({"type": "number", "minimum": lo, "maximum": hi, "default": d, "description": desc});
    set_prop(&mut s, "shift_x", n(-2.0, 2.0, 0.0, "Shifted perspective: sensor shift to the right as a fraction of its width"));
    set_prop(&mut s, "shift_y", n(-2.0, 2.0, 0.0, "Shifted perspective: sensor shift upward as a fraction of its height"));
    set_prop(&mut s, "fisheye_mapping", str_enum(&["equidistant", "equisolid"], "Fisheye mapping (default equidistant)"));
    set_prop(&mut s, "fisheye_fov_deg", n(1.0, 360.0, 180.0, "Fisheye field of view across the image circle in degrees"));
    set_prop(&mut s, "fisheye_crop", str_enum(&["circular", "full_frame"], "Circular image or the circle filling the frame (default circular)"));
    set_prop(&mut s, "aperture_shape", str_enum(&["round", "bladed"], "Aperture outline (default round)"));
    set_prop(&mut s, "aperture_blades", json!({"type": "integer", "minimum": 3, "maximum": 16, "default": 6, "description": "Blade count of a bladed aperture"}));
    set_prop(&mut s, "aperture_rotation_deg", n(-360.0, 360.0, 0.0, "Rotation of a bladed aperture in degrees"));
    set_prop(&mut s, "anamorphic_squeeze", n(0.25, 4.0, 1.0, "Lens opening height over width (oval bokeh); the framing is unchanged"));
    set_prop(&mut s, "keep_focus", json!({"type": "boolean", "default": false, "description": "Camera moves change an explicit focus distance by as much as the distance to the target"}));
    s
}

fn environment_schema() -> Value {
    let mut s = block::<Environment>();
    set_prop(
        &mut s,
        "source",
        json!({"oneOf": [
            {"type": "object", "properties": {"kind": {"const": "sky"}, "sky": block::<crate::settings::Sky>()}, "required": ["kind"]},
            {"type": "object", "properties": {"kind": {"const": "hdri"}, "path": {"type": "string"}}, "required": ["kind", "path"]},
            {"type": "object", "properties": {"kind": {"const": "uniform"}, "colour": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}}, "required": ["kind", "colour"]}
        ], "description": "Procedural sky, equirectangular HDR image or uniform colour"}),
    );
    set_prop(&mut s, "background", str_enum(&["environment", "colour", "transparent"], "What the camera sees behind the scene"));
    for (k, v) in crate::lighting::schema::environment_props() {
        set_prop(&mut s, k, v);
    }
    s
}

fn image_schema() -> Value {
    let mut s = block::<ImageStyle>();
    let d = ImageStyle::default();
    let num = |lo: f32, hi: f32, def: f32, desc: &str| json!({"type": "number", "minimum": lo, "maximum": hi, "default": def, "description": desc});
    let ocio = json!({"type": "object", "properties": {"ocio": {"type": "object", "properties": {
        "config": string("Path of the config.ocio file"),
        "display": string("Display; the config's default when empty"),
        "view": string("View; the display's default when empty"),
        "looks": {"type": "array", "items": {"type": "string"}, "description": "Looks applied in order"}
    }, "required": ["config"], "additionalProperties": false}}, "required": ["ocio"], "additionalProperties": false});
    set_prop(
        &mut s,
        "tone_map",
        json!({"anyOf": [str_enum(&["neutral", "agx", "aces", "srgb", "raw"], "Built-in display transform"), ocio],
            "default": "neutral", "description": "Display transform: Khronos PBR Neutral, AgX, ACES 1.3 sRGB, clipped sRGB, raw, or an OpenColorIO display and view"}),
    );
    set_prop(&mut s, "exposure", num(-20.0, 20.0, d.exposure, "Exposure in stops"));
    set_prop(&mut s, "temperature", num(1667.0, 25000.0, d.temperature, "White balance: kelvin of the white that becomes neutral (6000 is the ACES white)"));
    set_prop(&mut s, "tint", num(-100.0, 100.0, d.tint, "White balance tint; positive turns the picture magenta"));
    set_prop(&mut s, "highlights", num(-1.0, 1.0, d.highlights, "Highlights, up to 1.25 stops on tones 2.5 to 3 stops over mid grey"));
    set_prop(&mut s, "shadows", num(-1.0, 1.0, d.shadows, "Shadows, up to 1.25 stops on tones 2.5 to 4 stops under mid grey"));
    set_prop(&mut s, "whites", num(-1.0, 1.0, d.whites, "Whites, up to 1.25 stops on tones from 3 stops over mid grey"));
    set_prop(&mut s, "blacks", num(-1.0, 1.0, d.blacks, "Blacks, up to 1.25 stops on tones under 4 stops below mid grey"));
    set_prop(&mut s, "saturation", num(0.0, 4.0, d.saturation, "Saturation about ACEScg luminance"));
    set_prop(&mut s, "contrast", num(0.25, 4.0, d.contrast, "Contrast: power about mid grey 0.18"));
    set_prop(&mut s, "bloom", num(0.0, 1.0, d.bloom, "Bloom: share of the light above the threshold spread by the glow (0 is off)"));
    set_prop(&mut s, "bloom_threshold", num(-4.0, 16.0, d.bloom_threshold, "Bloom threshold in stops above mid grey"));
    set_prop(&mut s, "bloom_knee", num(0.0, 1.0, d.bloom_knee, "Bloom soft knee as a fraction of the threshold"));
    set_prop(&mut s, "bloom_size", num(0.001, 0.25, d.bloom_size, "Bloom size: Gaussian standard deviation as a fraction of the short side"));
    set_prop(&mut s, "sharpen", num(0.0, 4.0, d.sharpen, "Sharpening amount (0 is off)"));
    set_prop(&mut s, "sharpen_radius", num(0.3, 10.0, d.sharpen_radius, "Sharpening radius in pixels"));
    set_prop(&mut s, "chromatic_aberration", num(-0.05, 0.05, d.chromatic_aberration, "Lateral chromatic aberration: red scales out and blue in by this fraction"));
    set_prop(&mut s, "vignette", num(0.0, 0.95, d.vignette, "Vignette: light lost in the corners (0 is off)"));
    set_prop(&mut s, "vignette_roundness", num(0.0, 1.0, d.vignette_roundness, "Vignette roundness: 0 follows the frame, 1 is circular"));
    s["additionalProperties"] = json!(false);
    s
}

fn texture_schema() -> Value {
    let mut s = block::<TextureRef>();
    set_prop(
        &mut s,
        "role",
        str_enum(
            &["base_colour", "roughness", "metalness", "normal", "bump", "opacity", "emission", "occlusion_roughness_metalness", "other"],
            "Map role",
        ),
    );
    set_prop(&mut s, "colour_space", opt(string("Colour-space override")));
    s
}

fn mesh_schema() -> Value {
    let flat = |d: &str| json!({"type": "array", "items": {"type": "number"}, "description": d});
    obj(
        vec![
            ("name", string("Mesh name")),
            ("positions", flat("Flat [x, y, z, ...] in metres")),
            ("normals", flat("Flat normals, empty for none")),
            ("uvs", json!({"type": "array", "items": {"type": "array", "items": {"type": "number"}}, "description": "UV sets, each flat [u, v, ...]"})),
            ("colours", flat("Flat linear RGBA, empty for none")),
            ("tangents", flat("Flat [x, y, z, sign, ...], empty for none")),
            ("indices", json!({"type": "array", "items": {"type": "integer", "minimum": 0}, "description": "Triangle list"})),
        ],
        &["positions", "indices"],
    )
}

fn type_ids() -> Vec<&'static str> {
    crate::types::material_types().iter().map(|t| t.id).collect()
}

fn input_names(slottable: bool) -> Vec<&'static str> {
    MaterialInput::ALL.iter().filter(|i| !slottable || i.slottable()).map(|i| i.name()).collect()
}

fn projection_schema() -> Value {
    json!({"oneOf": [
        {"type": "object", "properties": {"kind": {"const": "uv"}, "set": {"type": "integer", "minimum": 0, "maximum": 3, "default": 0}}, "required": ["kind"]},
        {"type": "object", "properties": {"kind": {"const": "box"}, "blend": {"type": "number", "minimum": 0, "maximum": 1, "default": 0.5}}, "required": ["kind"]},
        {"type": "object", "properties": {"kind": {"const": "planar"}}, "required": ["kind"]},
        {"type": "object", "properties": {"kind": {"const": "cylindrical"}}, "required": ["kind"]},
        {"type": "object", "properties": {"kind": {"const": "spherical"}}, "required": ["kind"]}
    ], "description": "Coordinate source: a uv set, or a projection of the object-space position in metres"})
}

fn uv_transform_schema() -> Value {
    let pair = |d: &str, v: f32| json!({"type": "array", "items": {"type": "number"}, "minItems": 2, "maxItems": 2, "default": [v, v], "description": d});
    obj(
        vec![
            ("offset", pair("Added after rotation", 0.0)),
            ("scale", pair("Repeats per uv unit, or per metre for projections", 1.0)),
            ("rotation", json!({"type": "number", "default": 0.0, "description": "Radians, counter-clockwise"})),
            ("space", str_enum(&["object", "world"], "Space projections read positions in")),
        ],
        &[],
    )
}

fn colour_space_schema() -> Value {
    opt(str_enum(&["srgb", "linear", "acescg", "data"], "Colour space; by default sRGB for colour inputs and data otherwise"))
}

fn slot_schema() -> Value {
    obj(
        vec![
            ("texture", key("Document texture")),
            ("projection", projection_schema()),
            ("transform", uv_transform_schema()),
            ("wrap", str_enum(&["repeat", "clamp", "mirror"], "Wrapping outside 0..1")),
            ("filter", str_enum(&["nearest", "bilinear", "trilinear"], "Filtering")),
            ("colour_space", colour_space_schema()),
            ("channel", str_enum(&["rgb", "r", "g", "b", "a", "luminance"], "Channel a number input reads (rgb reads the luminance)")),
            ("range", json!({"type": "array", "items": {"type": "number"}, "minItems": 2, "maxItems": 2, "default": [0.0, 1.0], "description": "Number inputs: value = range[0] + t * (range[1] - range[0])"})),
            ("invert", boolean("t = 1 - t before the range")),
            ("multiply", boolean("Multiply by the input's constant value")),
            ("strength", json!({"type": "number", "description": "Normal: tangent xy scale; bump: metres of height per unit; displacement: metres per unit"})),
            ("flip_y", boolean("Normal map green points down (DirectX)")),
            ("fallback", opt(json!({"type": "array", "items": {"type": "number"}, "minItems": 4, "maxItems": 4, "description": "RGBA used when the image is missing; the input's constant when null"}))),
        ],
        &[],
    )
}

fn graph_schema() -> Value {
    let sock = json!({"type": "array", "prefixItems": [{"type": "integer", "minimum": 1}, {"type": "string"}], "minItems": 2, "maxItems": 2, "description": "[node id, socket name]"});
    let kinds: Vec<&str> = crate::graph::graph_kinds().iter().map(|k| k.id).collect();
    obj(
        vec![
            (
                "nodes",
                json!({"type": "object", "description": "Nodes by id (decimal string); settings sit beside kind (see material.node_kinds)",
                    "additionalProperties": {"type": "object", "properties": {
                        "kind": {"type": "string", "enum": kinds},
                        "inputs": {"type": "object", "description": "Values of unlinked inputs: a number or [r, g, b]"},
                        "position": {"type": "array", "items": {"type": "number"}, "minItems": 2, "maxItems": 2},
                        "label": {"type": "string"}
                    }, "required": ["kind"]}}),
            ),
            ("links", json!({"type": "array", "items": {"type": "object", "properties": {"from": sock, "to": sock}, "required": ["from", "to"]}})),
            (
                "outputs",
                json!({"type": "object", "description": "Material input driven by an output socket", "propertyNames": {"enum": input_names(false)}, "additionalProperties": sock}),
            ),
        ],
        &[],
    )
}

fn label_schema() -> Value {
    let unit = |d: &str| json!({"anyOf": [{"type": "number", "minimum": 0, "maximum": 1}, {"type": "null"}], "description": d});
    obj(
        vec![
            ("id", json!({"type": "integer", "minimum": 0, "description": "Id unique within the material; allocated when 0 or absent"})),
            ("name", string("Display name")),
            ("texture", opt(key("Image texture; the label draws nothing without one"))),
            ("colour_space", colour_space_schema()),
            ("origin", triple("Centre on the surface, object space of the part (metres)")),
            ("normal", triple("Direction the label faces, object space")),
            ("up", triple("Direction of the image's top before rotation, object space; not parallel to normal")),
            ("size", json!({"type": "array", "items": {"type": "number", "exclusiveMinimum": 0}, "minItems": 2, "maxItems": 2, "description": "Width and height in metres"})),
            ("rotation", json!({"type": "number", "description": "Radians about the normal, counter-clockwise seen from the front"})),
            ("depth", json!({"type": "number", "exclusiveMinimum": 0, "description": "Thickness of the projection volume in metres, centred on the origin"})),
            ("opacity", json!({"type": "number", "minimum": 0, "maximum": 1})),
            ("two_sided", boolean("Also print on surfaces facing away from the normal")),
            ("visible", boolean("Draw the label")),
            ("roughness", unit("Specular roughness under the label; null keeps the surface's")),
            ("metalness", unit("Metalness under the label; null keeps the surface's")),
        ],
        &[],
    )
}

fn material_schema() -> Value {
    obj(
        vec![
            ("name", string("Display name")),
            ("type_id", string("Material type id (material.types): generic, plastic, metal, glass, paint, ...")),
            ("params", describe(fields::full::<SurfaceParams>(), "Surface parameters")),
            ("textures", keys("Texture keys")),
            ("slots", json!({"type": "object", "description": "Texture slots by input", "propertyNames": {"enum": input_names(true)}, "additionalProperties": slot_schema()})),
            ("graph", opt(describe(graph_schema(), "Node graph"))),
            ("labels", json!({"type": "array", "items": label_schema(), "description": "Images projected onto the parts, printed in order"})),
        ],
        &[],
    )
}

fn primitive_schema() -> Value {
    json!({"oneOf": [
        {"type": "object", "properties": {"kind": {"const": "plane"}, "width": {"type": "number", "default": 1.0}, "depth": {"type": "number", "default": 1.0}, "subdivisions": {"type": "integer", "default": 1}}, "required": ["kind"]},
        {"type": "object", "properties": {"kind": {"const": "cube"}, "size": {"type": "number", "default": 1.0}}, "required": ["kind"]},
        {"type": "object", "properties": {"kind": {"const": "sphere"}, "radius": {"type": "number", "default": 0.5}, "segments": {"type": "integer", "default": 48}, "rings": {"type": "integer", "default": 24}}, "required": ["kind"]},
        {"type": "object", "properties": {"kind": {"const": "cylinder"}, "radius": {"type": "number", "default": 0.5}, "height": {"type": "number", "default": 1.0}, "segments": {"type": "integer", "default": 48}, "capped": {"type": "boolean", "default": true}}, "required": ["kind"]}
    ], "description": "Primitive shape; sizes in metres"})
}

fn placement(mut extra: Vec<(&'static str, Value)>, required: &[&str]) -> Value {
    let mut props = vec![
        ("id", key("Id for the new node; allocated when absent")),
        ("name", string("Name")),
        ("parent", key("Parent node; root level when absent")),
        ("index", index("Position among the siblings; last when absent")),
        ("transform", trs()),
    ];
    props.append(&mut extra);
    obj(props, required)
}

fn patch_node(what: Value) -> Value {
    obj(vec![("id", key("Node")), ("values", describe(what, "Only the fields to change"))], &["id", "values"])
}

fn patch(what: Value) -> Value {
    obj(vec![("values", describe(what, "Only the fields to change"))], &["values"])
}

fn schema(name: &str) -> Value {
    match name {
        "scene.add_group" => placement(vec![], &[]),
        "scene.add_part" => placement(
            vec![("mesh", key("Shared mesh key")), ("material", opt(key("Material key")))],
            &["mesh"],
        ),
        "scene.add_primitive" => placement(
            vec![
                ("primitive", primitive_schema()),
                ("mesh_key", key("Key for the new mesh; allocated when absent")),
                ("material", opt(key("Material key"))),
            ],
            &["primitive"],
        ),
        "scene.add_light" => placement(vec![("light", describe(light_schema(), "Light settings"))], &[]),
        "scene.add_cutaway" => placement(vec![("cutaway", cutaway_schema())], &[]),
        "scene.remove" => obj(vec![("ids", keys("Nodes to remove with their descendants"))], &["ids"]),
        "scene.rename" => obj(vec![("id", key("Node")), ("name", string("New name"))], &["id", "name"]),
        "scene.set_transform" => obj(vec![("id", key("Node")), ("transform", trs())], &["id", "transform"]),
        "scene.set_visible" => obj(vec![("ids", keys("Nodes")), ("visible", boolean("Visibility"))], &["ids", "visible"]),
        "scene.set_locked" => obj(vec![("ids", keys("Nodes")), ("locked", boolean("Lock"))], &["ids", "locked"]),
        "scene.set_ray_visibility" => obj(
            vec![("ids", keys("Nodes")), ("rays", describe(block::<RayVisibility>(), "Ray types that see the nodes"))],
            &["ids", "rays"],
        ),
        "scene.set_part_colour" => obj(
            vec![("ids", keys("Nodes")), ("colour", opt(rgb("Per-part colour, null clears")))],
            &["ids"],
        ),
        "scene.set_metadata" => obj(
            vec![("id", key("Node")), ("key", string("Field name")), ("value", opt(string("Value, null deletes")))],
            &["id", "key"],
        ),
        "scene.set_pivot" => obj(vec![("id", key("Node")), ("pivot", opt(triple("Local pivot, null clears")))], &["id"]),
        "scene.set_part_mesh" => obj(
            vec![
                ("id", key("Part")),
                ("mesh", key("Existing mesh the part shows from now on (add it first with mesh.add)")),
                ("remove_unused", json!({"type": "boolean", "default": true, "description": "Remove the old mesh when no other part uses it"})),
            ],
            &["id", "mesh"],
        ),
        "scene.set_light" => patch_node(light_schema()),
        "scene.set_cutaway" => patch_node(cutaway_schema()),
        "cutaway.set_enabled" => obj(vec![("ids", keys("Cutaway nodes")), ("enabled", boolean("Whether they cut"))], &["ids", "enabled"]),
        "cutaway.set_targets" => obj(
            vec![
                ("ids", keys("Cutaway nodes")),
                ("op", str_enum(&["set", "add", "remove", "clear"], "set replaces the list (default)")),
                ("nodes", keys("Nodes; a group stands for its descendants")),
            ],
            &["ids"],
        ),
        "scene.reparent" => obj(
            vec![
                ("ids", keys("Nodes to move")),
                ("parent", opt(key("New parent; null for root level"))),
                ("index", index("Position among the new siblings")),
                ("keep_world", json!({"type": "boolean", "default": true, "description": "Keep the world placement"})),
            ],
            &["ids"],
        ),
        "scene.duplicate" => obj(
            vec![("ids", keys("Nodes to copy")), ("new_ids", keys("Ids for the copies in pre-order; allocated when empty"))],
            &["ids"],
        ),
        "scene.import" => obj(
            vec![
                ("parent", opt(key("Where imported roots go"))),
                (
                    "payload",
                    obj(
                        vec![
                            ("meshes", json!({"type": "array", "items": obj(vec![("key", key("Payload mesh key")), ("mesh", mesh_schema())], &["key", "mesh"])})),
                            ("materials", json!({"type": "array", "items": obj(vec![("key", key("Payload material key")), ("material", material_schema())], &["key", "material"])})),
                            ("textures", json!({"type": "array", "items": obj(vec![("key", key("Payload texture key")), ("texture", texture_schema())], &["key", "texture"])})),
                            ("nodes", json!({"type": "array", "description": "Parent-first; node.parent names an earlier payload node or is null", "items": {"type": "object", "properties": {"id": {"type": "integer"}, "node": {"type": "object"}}, "required": ["id", "node"]}})),
                        ],
                        &[],
                    ),
                ),
            ],
            &["payload"],
        ),
        "mesh.add" => obj(vec![("key", key("Key; allocated when absent")), ("mesh", mesh_schema())], &["mesh"]),
        "mesh.remove" => obj(vec![("key", key("Mesh"))], &["key"]),
        "mesh.replace" => obj(
            vec![("key", key("Mesh to replace")), ("mesh", mesh_schema()), ("merge", boolean("Merge with the previous replace of the same mesh until history.barrier"))],
            &["key", "mesh"],
        ),
        "material.create" => obj(
            vec![
                ("key", key("Key; allocated when absent")),
                ("material", material_schema()),
                ("type", str_enum(&type_ids(), "Start from this material type's preset (ignores material)")),
                ("name", string("Name; the type's name when absent")),
            ],
            &[],
        ),
        "material.set_slot" => obj(
            vec![
                ("key", key("Material (alias: material)")),
                ("input", str_enum(&input_names(true), "Input the texture drives")),
                ("slot", describe(slot_schema(), "Only the slot fields to change; a new slot starts from the defaults")),
                ("path", string("Image file to add as a new texture in the same step (instead of slot.texture)")),
                ("colour_space", string("Colour-space hint for the new texture")),
            ],
            &["key", "input"],
        ),
        "material.clear_slot" => obj(
            vec![("key", key("Material (alias: material)")), ("input", str_enum(&input_names(true), "Input"))],
            &["key", "input"],
        ),
        "material.set_graph" => obj(
            vec![
                ("key", key("Material (alias: material)")),
                ("graph", opt(describe(graph_schema(), "The whole graph; null removes it"))),
                ("merge", json!({"type": "boolean", "default": false, "description": "Merge into the previous merging set_graph of this material until history.barrier, so a value drag is one undo step"})),
            ],
            &["key", "graph"],
        ),
        "material.label_add" => obj(
            vec![
                ("key", key("Material (alias: material)")),
                ("label", describe(label_schema(), "Label fields over the defaults (0.1 m square facing +Z, 10 mm deep)")),
                ("index", index("Position in the list; last when absent")),
                ("path", string("Image file to add as the label's texture in the same step")),
                ("colour_space", string("Colour-space hint for the new texture")),
            ],
            &["key"],
        ),
        "material.label_set" => obj(
            vec![
                ("key", key("Material (alias: material)")),
                ("id", key("Label id")),
                ("label", describe(label_schema(), "Only the label fields to change")),
                ("path", string("Image file to add as the label's new texture in the same step")),
                ("colour_space", string("Colour-space hint for the new texture")),
            ],
            &["key", "id"],
        ),
        "material.label_remove" => obj(vec![("key", key("Material (alias: material)")), ("id", key("Label id"))], &["key", "id"]),
        "material.label_move" => obj(
            vec![
                ("key", key("Material (alias: material)")),
                ("id", key("Label id")),
                ("index", index("New position; later labels print over earlier ones")),
            ],
            &["key", "id", "index"],
        ),
        "material.set_params" => obj(
            vec![("key", key("Material")), ("values", describe(fields::full::<SurfaceParams>(), "Only the parameters to change"))],
            &["key", "values"],
        ),
        "material.set_type" => obj(
            vec![
                ("key", key("Material (alias: material)")),
                ("type_id", string("Material type id (alias: type); see material.types")),
                ("keep", json!({"type": "boolean", "default": true, "description": "Keep parameters and graph; false resets them to the type's preset"})),
            ],
            &["key", "type_id"],
        ),
        "material.assign" => obj(
            vec![("ids", keys("Nodes; every part beneath is assigned")), ("material", opt(key("Material; null for default")))],
            &["ids"],
        ),
        "material.rename" => obj(vec![("key", key("Material")), ("name", string("New name"))], &["key", "name"]),
        "material.remove" => obj(vec![("key", key("Material"))], &["key"]),
        "texture.add" => obj(
            vec![
                ("key", key("Key; allocated when absent")),
                ("texture", texture_schema()),
                ("material", opt(key("Material that should use it"))),
            ],
            &["texture"],
        ),
        "texture.remove" => obj(vec![("key", key("Texture"))], &["key"]),
        "camera.add" => obj(
            vec![
                ("camera", camera_schema()),
                ("index", index("Position in the list")),
                ("activate", boolean("Make it the active camera")),
            ],
            &[],
        ),
        "camera.set" => obj(
            vec![("index", index("Camera index")), ("values", describe(camera_schema(), "Only the fields to change"))],
            &["index", "values"],
        ),
        "camera.set_active" | "camera.remove" => obj(vec![("index", index("Camera index"))], &["index"]),
        "camera.duplicate" => obj(
            vec![
                ("index", index("Camera to copy")),
                ("name", json!({"type": "string", "description": "Name of the copy; the original's name with \" copy\" when absent"})),
                ("activate", boolean("Make the copy the active camera")),
            ],
            &["index"],
        ),
        "camera.rename" => obj(
            vec![("index", index("Camera index")), ("name", json!({"type": "string", "minLength": 1, "description": "New name"}))],
            &["index", "name"],
        ),
        "environment.set" => patch(environment_schema()),
        "ground.set" => patch(block::<Ground>()),
        "image.set_style" => patch(image_schema()),
        "image.set" => image_schema(),
        "render.set_settings" => patch(render_settings_schema()),
        "units.set_display" => obj(
            vec![("unit", str_enum(&["unspecified", "mm", "cm", "m", "in", "ft"], "Display unit"))],
            &["unit"],
        ),
        "document.set_info" => patch(block::<DocumentInfo>()),
        "anim.add_rig" | "anim.set_rig" | "anim.remove_rig" | "anim.turntable" | "anim.orbit" | "anim.camera_path" => {
            crate::animation::rigs::schema::command_schema(name).unwrap_or_else(|| obj(vec![], &[]))
        }
        n if n.starts_with("config.") => crate::configurator::schema::command_schema(n).unwrap_or_else(|| obj(vec![], &[])),
        "shot.add" | "shot.update" | "shot.set" | "shot.remove" | "shot.move" | "shot.duplicate" | "shot.apply" => shot_schema(name),
        n if n.starts_with("measure.") => crate::measure::schema::command_schema(n).unwrap_or_else(|| obj(vec![], &[])),
        n if n.starts_with("variant.") || n.starts_with("model_set.") => {
            crate::variants::schema::command_schema(n).unwrap_or_else(|| obj(vec![], &[]))
        }
        "anim.set" | "anim.key" | "anim.set_key" | "anim.remove_key" | "anim.move_key" | "anim.remove_track" | "anim.set_track" | "anim.clear" => {
            crate::animation::schema::command_schema(name).unwrap_or_else(|| obj(vec![], &[]))
        }
        _ => crate::lighting::schema::command_schema(name, lighting_block).unwrap_or_else(|| obj(vec![], &[])),
    }
}

fn shot_schema(name: &str) -> Value {
    let id = || json!({"type": "string", "minLength": 1, "maxLength": 64, "description": "Shot id (shot.list lists them)"});
    let flags: Vec<(&str, Value)> = crate::shots::Include::FIELDS
        .iter()
        .map(|f| (*f, json!({"type": "boolean", "default": true})))
        .collect();
    let include = json!({
        "anyOf": [
            obj(flags, &[]),
            {"type": "array", "items": {"type": "string", "enum": crate::shots::Include::FIELDS}, "uniqueItems": true},
        ],
        "description": "What applying the shot restores: an object of the flags to change (camera, image, environment with the ground, render, lights, visibility, variants; all on for a new shot), or a list of the parts to include",
    });
    let name_s = |d: &str| json!({"type": "string", "minLength": 1, "description": d});
    match name {
        "shot.add" => obj(
            vec![
                ("id", json!({"type": "string", "minLength": 1, "maxLength": 64, "description": "Id for the new shot; the lowest free shot<n> when absent"})),
                ("name", name_s("Name; Shot <n> when absent")),
                ("include", include),
                ("index", index("Position in the list; last when absent")),
            ],
            &[],
        ),
        "shot.update" => obj(vec![("id", id()), ("include", include)], &["id"]),
        "shot.set" => obj(vec![("id", id()), ("name", name_s("New name")), ("include", include)], &["id"]),
        "shot.move" => obj(vec![("id", id()), ("index", index("New position in the list (clamped)"))], &["id", "index"]),
        "shot.duplicate" => obj(
            vec![
                ("id", id()),
                ("new_id", json!({"type": "string", "minLength": 1, "maxLength": 64, "description": "Id of the copy; the lowest free shot<n> when absent"})),
                ("name", name_s("Name of the copy; the original's name with \" copy\" when absent")),
            ],
            &["id"],
        ),
        _ => obj(vec![("id", id())], &["id"]),
    }
}

fn lighting_block(name: &str) -> Value {
    match name {
        "light" => light_schema(),
        "environment" => environment_schema(),
        "ground" => block::<Ground>(),
        "camera" => camera_schema(),
        "image" => image_schema(),
        "render" => describe(render_settings_schema(), "Only the render settings to change"),
        "transform" => trs(),
        _ => json!({}),
    }
}
