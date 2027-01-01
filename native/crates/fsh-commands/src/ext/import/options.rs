use crate::engine::clean_options;
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_f32, get_str};
use fsh_core::LengthUnit;
use fsh_io::{CleanOptions, ImportOptions, Moment, UpAxis};
use serde_json::{json, Map, Value};

pub(crate) const UNITS: &[&str] = &["auto", "mm", "cm", "m", "in", "ft"];
pub(crate) const UP_AXES: &[&str] = &["auto", "y", "z"];
pub(crate) const CAD_QUALITIES: &[&str] = &["draft", "medium", "high", "ultra"];

#[derive(Clone, Debug, PartialEq)]
pub(crate) enum CadQuality {
    Preset(String),
    Custom { chord: f32, angle: f32 },
}

impl CadQuality {
    fn parse(v: &Value) -> Result<CadQuality> {
        match v {
            Value::String(s) if CAD_QUALITIES.contains(&s.as_str()) => Ok(CadQuality::Preset(s.clone())),
            Value::Object(_) => {
                let need = |k: &str| {
                    get_f32(v, k)?
                        .filter(|x| x.is_finite() && *x > 0.0)
                        .ok_or_else(|| EngineError::args(format!("cad_quality.{k} must be a number above 0")))
                };
                Ok(CadQuality::Custom { chord: need("chord")?, angle: need("angle")? })
            }
            _ => Err(EngineError::args("cad_quality must be draft, medium, high, ultra or {chord, angle}")),
        }
    }

    pub(crate) fn json(&self) -> Value {
        match self {
            CadQuality::Preset(s) => json!(s),
            CadQuality::Custom { chord, angle } => json!({"chord": chord, "angle": angle}),
        }
    }
}

/// Everything `file.import`, `import.start` and `file.reimport` read from their arguments.
#[derive(Clone, Debug)]
pub(crate) struct ImportArgs {
    pub clean: CleanOptions,
    pub place: ImportOptions,
    pub merge: bool,
    pub cad_quality: Option<CadQuality>,
    pub frame: Option<bool>,
    pub name: Option<String>,
    pub geometry: Map<String, Value>,
    pub template: Option<String>,
    pub native: bool,
    pub moment: Option<Moment>,
}

const GEOMETRY_KEYS: &[&str] = &["options", "units", "up_axis", "stand_on_floor", "center", "merge", "cad_quality", "clip", "clip_time"];

fn unit(s: &str) -> Result<Option<LengthUnit>> {
    if s == "auto" {
        return Ok(None);
    }
    if !UNITS.contains(&s) {
        return Err(EngineError::args(format!("unknown units \"{s}\" (auto, mm, cm, m, in or ft)")));
    }
    s.parse::<LengthUnit>().map(Some).map_err(|e| EngineError::args(e.to_string()))
}

fn up_axis(s: &str) -> Result<Option<UpAxis>> {
    if s == "auto" {
        return Ok(None);
    }
    UpAxis::parse(s).map(Some).ok_or_else(|| EngineError::args(format!("unknown up_axis \"{s}\" (auto, y or z)")))
}

fn flag(args: &Value, k: &str) -> Result<Option<bool>> {
    match args.get(k) {
        None | Some(Value::Null) => Ok(None),
        Some(Value::Bool(b)) => Ok(Some(*b)),
        Some(_) => Err(EngineError::args(format!("{k} must be true or false"))),
    }
}

impl ImportArgs {
    /// Reads the options: the original `options` object first, then the top-level ones, which win.
    pub(crate) fn parse(args: &Value, frame: Option<bool>) -> Result<ImportArgs> {
        let empty = json!({});
        let legacy = args.get("options").filter(|o| o.is_object()).unwrap_or(&empty);
        let mut clean = clean_options(legacy)?;
        let place = ImportOptions { wrap_in_group: get_bool(legacy, "wrap_in_group").unwrap_or(true), ..ImportOptions::default() };
        if let Some(u) = get_str(args, "units") {
            clean.unit = unit(u)?.or(clean.unit);
        }
        if let Some(a) = get_str(args, "up_axis") {
            clean.up_axis = up_axis(a)?.or(clean.up_axis);
        }
        if let Some(b) = flag(args, "stand_on_floor")? {
            clean.stand_on_floor = b;
        }
        if let Some(b) = flag(args, "center")? {
            clean.centre = b;
        }
        let merge = flag(args, "merge")?.unwrap_or(false);
        let cad_quality = match args.get("cad_quality") {
            None | Some(Value::Null) => None,
            Some(v) => Some(CadQuality::parse(v)?),
        };
        Ok(ImportArgs {
            clean,
            place,
            merge,
            cad_quality,
            frame,
            name: get_str(args, "name").filter(|n| !n.is_empty()).map(str::to_string),
            geometry: GEOMETRY_KEYS
                .iter()
                .filter_map(|k| args.get(*k).filter(|v| !v.is_null()).map(|v| ((*k).to_string(), v.clone())))
                .collect(),
            template: match args.get("template") {
                None | Some(Value::Null) => None,
                Some(Value::String(t)) => Some(crate::ext::templates::load(t)?.0.id),
                Some(_) => return Err(EngineError::args("template must be a material template id")),
            },
            native: flag(args, "native")?.unwrap_or(true),
            moment: match get_str(args, "clip").filter(|c| !c.is_empty()) {
                Some(clip) => Some(Moment { clip: clip.to_string(), time: get_f32(args, "clip_time")?.filter(|t| t.is_finite()).unwrap_or(0.0).max(0.0) }),
                None => None,
            },
        })
    }
    /// The options as the reply reports them.
    pub(crate) fn json(&self) -> Value {
        json!({
            "units": self.clean.unit.map(|u| u.as_str()).unwrap_or("auto"),
            "up_axis": self.clean.up_axis.map(|a| a.as_str()).unwrap_or("auto"),
            "stand_on_floor": self.clean.stand_on_floor,
            "center": self.clean.centre,
            "merge": self.merge,
            "cad_quality": self.cad_quality.as_ref().map(CadQuality::json),
            "clip": self.moment.as_ref().map(|m| m.clip.as_str()),
            "clip_time": self.moment.as_ref().map(|m| m.time),
        })
    }
}

fn enum_of(values: &[&str], desc: &str) -> Value {
    json!({"type": "string", "enum": values, "description": desc})
}

/// Schema properties shared by `file.import` and `import.start`.
pub(crate) fn properties() -> Map<String, Value> {
    let mut p = Map::new();
    p.insert("path".into(), json!({"type": "string", "description": "Model file: glb, gltf, obj, stl, ply, 3mf, fbx, usd, usda, usdc, usdz, 3dm, ifc, or step, stp, iges, igs through the CAD worker"}));
    p.insert("native".into(), json!({"type": "boolean", "default": true, "description": "Restore the FormShot materials a FormShot export wrote into the file (GLB extras, USD custom data); false reads the file's own materials only"}));
    p.insert("name".into(), json!({"type": "string", "description": "Name for the imported group (the original file name)"}));
    p.insert("units".into(), enum_of(UNITS, "Unit the file is in; auto takes what the file declares, else a guess from its size"));
    p.insert("up_axis".into(), enum_of(UP_AXES, "Axis that points up in the file; auto takes what the file declares, else y"));
    p.insert("stand_on_floor".into(), json!({"type": "boolean", "default": true, "description": "Lift the model so its lowest point rests at height 0"}));
    p.insert("center".into(), json!({"type": "boolean", "default": false, "description": "Move the model's footprint centre to the origin"}));
    p.insert("frame".into(), json!({"type": "boolean", "description": "Frame the camera on the result (default: only when the document had no parts)"}));
    p.insert("merge".into(), json!({"type": "boolean", "default": false, "description": "Put everything the file holds under one group"}));
    p.insert("clip".into(), json!({"type": "string", "description": "glTF and GLB: pose the model as one of its clips has it, by the clip's name or its number from 0; left out, the model stands as the file has it, with its skeleton and face shapes"}));
    p.insert("clip_time".into(), json!({"type": "number", "minimum": 0, "default": 0, "description": "Seconds into the clip"}));
    p.insert("template".into(), json!({"type": "string", "description": "Material template id (template.list) applied to the imported parts when the import finishes, in the same undo step"}));
    p.insert(
        "cad_quality".into(),
        json!({
            "description": "Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}",
            "oneOf": [
                {"type": "string", "enum": CAD_QUALITIES},
                {"type": "object", "properties": {
                    "chord": {"type": "number", "exclusiveMinimum": 0, "maximum": 0.1, "description": "Largest distance between the surface and its triangles, as a fraction of the model's bounding-box diagonal"},
                    "angle": {"type": "number", "minimum": 1, "maximum": 90, "description": "Largest angle between neighbouring triangle normals, in degrees"}
                }, "required": ["chord", "angle"]}
            ]
        }),
    );
    p.insert(
        "options".into(),
        json!({
            "type": "object",
            "description": "Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here)",
            "properties": {
                "unit": {"type": "string", "enum": ["m", "cm", "mm", "in", "ft"], "description": "Unit the file is in"},
                "up_axis": {"type": "string", "enum": ["y", "z", "x", "-y", "-z", "-x"]},
                "smoothing_angle_deg": {"type": "number", "default": 30},
                "weld": {"type": "boolean", "default": true},
                "generate_normals": {"type": "boolean", "default": true},
                "detect_instances": {"type": "boolean", "default": true},
                "stand_on_floor": {"type": "boolean", "default": true},
                "centre": {"type": "boolean", "default": false},
                "wrap_in_group": {"type": "boolean", "default": true}
            },
            "required": []
        }),
    );
    p
}
