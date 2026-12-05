//! The farm's messages (contract B): each is one JSON header record, and `bundle` and `result` carry a payload.

use crate::{FarmError, Result};
use serde_json::{json, Map, Value};

/// Longest text field in a header.
pub const MAX_TEXT: usize = 4096;

/// Picture formats a job may ask for.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Format {
    Png,
    Jpeg,
    Exr,
}

impl Format {
    pub fn as_str(self) -> &'static str {
        match self {
            Format::Png => "png",
            Format::Jpeg => "jpeg",
            Format::Exr => "exr",
        }
    }

    /// The file extension written for this format.
    pub fn extension(self) -> &'static str {
        match self {
            Format::Png => "png",
            Format::Jpeg => "jpg",
            Format::Exr => "exr",
        }
    }

    pub fn parse(s: &str) -> Option<Format> {
        match s {
            "png" => Some(Format::Png),
            "jpeg" | "jpg" => Some(Format::Jpeg),
            "exr" => Some(Format::Exr),
            _ => None,
        }
    }
}

/// One picture to render: the selectors of the project's render setups and the output settings.
#[derive(Clone, Debug, PartialEq)]
pub struct JobSpec {
    /// The output's name without extension, already expanded by the dispatcher.
    pub name: String,
    pub width: Option<u32>,
    pub height: Option<u32>,
    pub samples: Option<u32>,
    pub camera: Option<String>,
    pub shot: Option<String>,
    pub config: Option<String>,
    /// Animation frame, from 1.
    pub frame: Option<u32>,
    pub studio: Option<String>,
    pub format: Format,
    /// "cpu", "gpu" or "auto"; the worker's own `--device` when absent.
    pub device: Option<String>,
    pub transparent: Option<bool>,
    pub seed: Option<u64>,
}

impl JobSpec {
    pub fn new(name: impl Into<String>, format: Format) -> JobSpec {
        JobSpec {
            name: name.into(),
            width: None,
            height: None,
            samples: None,
            camera: None,
            shot: None,
            config: None,
            frame: None,
            studio: None,
            format,
            device: None,
            transparent: None,
            seed: None,
        }
    }

    pub fn to_json(&self) -> Value {
        let mut m = Map::new();
        m.insert("name".into(), json!(self.name));
        m.insert("format".into(), json!(self.format.as_str()));
        let mut put = |k: &str, v: Value| {
            if !v.is_null() {
                m.insert(k.into(), v);
            }
        };
        put("width", json!(self.width));
        put("height", json!(self.height));
        put("samples", json!(self.samples));
        put("camera", json!(self.camera));
        put("shot", json!(self.shot));
        put("config", json!(self.config));
        put("frame", json!(self.frame));
        put("studio", json!(self.studio));
        put("device", json!(self.device));
        put("transparent", json!(self.transparent));
        put("seed", json!(self.seed));
        Value::Object(m)
    }

    pub fn from_json(v: &Value) -> Result<JobSpec> {
        let o = v.as_object().ok_or_else(|| bad("a job spec must be an object"))?;
        for k in o.keys() {
            if !SPEC_KEYS.contains(&k.as_str()) {
                return Err(bad(format!("a job spec has no field {k}")));
            }
        }
        let format = Format::parse(&text(v, "format")?).ok_or_else(|| bad("a job's format is png, jpeg or exr"))?;
        let device = opt_text(v, "device")?;
        if let Some(d) = &device {
            if !matches!(d.as_str(), "cpu" | "gpu" | "auto") {
                return Err(bad("a job's device is cpu, gpu or auto"));
            }
        }
        let name = text(v, "name")?;
        if name.is_empty() || name.contains(['/', '\\']) || name == "." || name == ".." {
            return Err(bad("a job's name is a file name without a folder"));
        }
        Ok(JobSpec {
            name,
            width: opt_u32(v, "width")?,
            height: opt_u32(v, "height")?,
            samples: opt_u32(v, "samples")?,
            camera: opt_text(v, "camera")?,
            shot: opt_text(v, "shot")?,
            config: opt_text(v, "config")?,
            frame: opt_u32(v, "frame")?,
            studio: opt_text(v, "studio")?,
            format,
            device,
            transparent: match v.get("transparent") {
                None | Some(Value::Null) => None,
                Some(Value::Bool(b)) => Some(*b),
                Some(_) => return Err(bad("transparent is true or false")),
            },
            seed: match v.get("seed") {
                None | Some(Value::Null) => None,
                Some(s) => Some(s.as_u64().ok_or_else(|| bad("seed is a whole number"))?),
            },
        })
    }
}

const SPEC_KEYS: &[&str] = &[
    "name", "width", "height", "samples", "camera", "shot", "config", "frame", "studio", "format", "device", "transparent", "seed",
];

/// Every message of the farm protocol. Job ids are the dispatcher's; bundle hashes are lowercase hex SHA-256.
#[derive(Clone, Debug, PartialEq)]
pub enum Message {
    /// Both ends, first after the handshake. The dispatcher sends `cores: 0` and no devices.
    Hello { name: String, version: String, protocol: u32, cores: u32, slots: u32, devices: Vec<String>, busy: u32 },
    /// Worker to dispatcher: this bundle is in my cache (after a `bundle`, or at once for a `render` whose bundle it has).
    BundleHave { hash: String },
    /// Worker to dispatcher: send me this bundle.
    BundleNeed { hash: String },
    /// Dispatcher to worker, with the bundle's bytes as the payload.
    Bundle { hash: String, size: u64 },
    /// Dispatcher to worker: render this job of that bundle.
    Render { job: u64, bundle: String, spec: JobSpec },
    /// Worker to dispatcher, about once a second while a job runs.
    Working { job: u64, progress: f32, elapsed: f64 },
    /// Worker to dispatcher, with the picture's bytes as the payload.
    Result { job: u64, format: Format, width: u32, height: u32, seconds: f64 },
    /// Worker to dispatcher: the job did not render. `retry` says whether another worker might do better.
    Failed { job: u64, message: String, code: String, retry: bool },
    /// Dispatcher to worker.
    Cancel { job: u64 },
    /// Either end, before closing.
    Bye { reason: Option<String> },
}

impl Message {
    /// The `type` field of the header.
    pub fn kind(&self) -> &'static str {
        match self {
            Message::Hello { .. } => "hello",
            Message::BundleHave { .. } => "bundle_have",
            Message::BundleNeed { .. } => "bundle_need",
            Message::Bundle { .. } => "bundle",
            Message::Render { .. } => "render",
            Message::Working { .. } => "working",
            Message::Result { .. } => "result",
            Message::Failed { .. } => "failed",
            Message::Cancel { .. } => "cancel",
            Message::Bye { .. } => "bye",
        }
    }

    /// Whether a payload follows the header (`bundle` and `result` only).
    pub fn carries_payload(&self) -> bool {
        matches!(self, Message::Bundle { .. } | Message::Result { .. })
    }

    pub fn to_json(&self) -> Value {
        let mut v = match self {
            Message::Hello { name, version, protocol, cores, slots, devices, busy } => {
                json!({"name": name, "version": version, "protocol": protocol, "cores": cores, "slots": slots, "devices": devices, "busy": busy})
            }
            Message::BundleHave { hash } | Message::BundleNeed { hash } => json!({"hash": hash}),
            Message::Bundle { hash, size } => json!({"hash": hash, "size": size}),
            Message::Render { job, bundle, spec } => json!({"job": job, "bundle": bundle, "spec": spec.to_json()}),
            Message::Working { job, progress, elapsed } => json!({"job": job, "progress": progress, "elapsed": elapsed}),
            Message::Result { job, format, width, height, seconds } => {
                json!({"job": job, "format": format.as_str(), "width": width, "height": height, "seconds": seconds})
            }
            Message::Failed { job, message, code, retry } => json!({"job": job, "message": message, "code": code, "retry": retry}),
            Message::Cancel { job } => json!({"job": job}),
            Message::Bye { reason } => match reason {
                Some(r) => json!({"reason": r}),
                None => json!({}),
            },
        };
        v["type"] = json!(self.kind());
        v
    }

    pub fn from_json(v: &Value) -> Result<Message> {
        let kind = text(v, "type")?;
        Ok(match kind.as_str() {
            "hello" => Message::Hello {
                name: text(v, "name")?,
                version: text(v, "version")?,
                protocol: u32_of(v, "protocol")?,
                cores: u32_of(v, "cores")?,
                slots: u32_of(v, "slots")?,
                devices: match v.get("devices") {
                    Some(Value::Array(a)) if a.len() <= 64 => a
                        .iter()
                        .map(|d| d.as_str().filter(|s| s.len() <= MAX_TEXT).map(str::to_string).ok_or_else(|| bad("devices are names")))
                        .collect::<Result<_>>()?,
                    _ => return Err(bad("hello needs devices, a list of at most 64 names")),
                },
                busy: u32_of(v, "busy")?,
            },
            "bundle_have" => Message::BundleHave { hash: hash_of(v)? },
            "bundle_need" => Message::BundleNeed { hash: hash_of(v)? },
            "bundle" => Message::Bundle { hash: hash_of(v)?, size: u64_of(v, "size")? },
            "render" => Message::Render {
                job: u64_of(v, "job")?,
                bundle: hash_field(v, "bundle")?,
                spec: JobSpec::from_json(v.get("spec").unwrap_or(&Value::Null))?,
            },
            "working" => Message::Working {
                job: u64_of(v, "job")?,
                progress: num(v, "progress")?.clamp(0.0, 1.0) as f32,
                elapsed: num(v, "elapsed")?.max(0.0),
            },
            "result" => Message::Result {
                job: u64_of(v, "job")?,
                format: Format::parse(&text(v, "format")?).ok_or_else(|| bad("a result's format is png, jpeg or exr"))?,
                width: u32_of(v, "width")?,
                height: u32_of(v, "height")?,
                seconds: num(v, "seconds")?.max(0.0),
            },
            "failed" => Message::Failed {
                job: u64_of(v, "job")?,
                message: text(v, "message")?,
                code: text(v, "code")?,
                retry: v.get("retry").and_then(Value::as_bool).ok_or_else(|| bad("failed needs retry"))?,
            },
            "cancel" => Message::Cancel { job: u64_of(v, "job")? },
            "bye" => Message::Bye { reason: opt_text(v, "reason")? },
            other => return Err(bad(format!("unknown message type {other:?}"))),
        })
    }

    /// The header record's bytes.
    pub fn encode(&self) -> Vec<u8> {
        serde_json::to_vec(&self.to_json()).unwrap_or_default()
    }

    pub fn decode(bytes: &[u8]) -> Result<Message> {
        let v: Value = serde_json::from_slice(bytes).map_err(|e| bad(format!("a header is not JSON: {e}")))?;
        Message::from_json(&v)
    }
}

fn bad(m: impl Into<String>) -> FarmError {
    FarmError::Protocol(m.into())
}

fn text(v: &Value, k: &str) -> Result<String> {
    match v.get(k).and_then(Value::as_str) {
        Some(s) if s.len() <= MAX_TEXT => Ok(s.to_string()),
        Some(_) => Err(bad(format!("{k} is longer than {MAX_TEXT} bytes"))),
        None => Err(bad(format!("{k} is missing or not text"))),
    }
}

fn opt_text(v: &Value, k: &str) -> Result<Option<String>> {
    match v.get(k) {
        None | Some(Value::Null) => Ok(None),
        Some(_) => text(v, k).map(Some),
    }
}

fn u64_of(v: &Value, k: &str) -> Result<u64> {
    v.get(k).and_then(Value::as_u64).ok_or_else(|| bad(format!("{k} is missing or not a whole number")))
}

fn u32_of(v: &Value, k: &str) -> Result<u32> {
    u32::try_from(u64_of(v, k)?).map_err(|_| bad(format!("{k} is too large")))
}

fn opt_u32(v: &Value, k: &str) -> Result<Option<u32>> {
    match v.get(k) {
        None | Some(Value::Null) => Ok(None),
        Some(_) => u32_of(v, k).map(Some),
    }
}

fn num(v: &Value, k: &str) -> Result<f64> {
    v.get(k).and_then(Value::as_f64).filter(|x| x.is_finite()).ok_or_else(|| bad(format!("{k} is missing or not a number")))
}

fn hash_field(v: &Value, k: &str) -> Result<String> {
    let h = text(v, k)?;
    if h.len() == 64 && h.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b)) {
        Ok(h)
    } else {
        Err(bad(format!("{k} is not a lowercase SHA-256 hash")))
    }
}

fn hash_of(v: &Value) -> Result<String> {
    hash_field(v, "hash")
}
