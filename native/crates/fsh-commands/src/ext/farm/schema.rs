use serde_json::{json, Value};

pub(super) fn none() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

pub(super) fn address() -> Value {
    json!({"type": "object", "properties": {
        "address": {"type": "string", "minLength": 1, "maxLength": 300, "description": "host or host:port of a machine running formshot-engine worker (port 7740 when absent); an IPv6 address in brackets, as [::1]:7740"}
    }, "required": ["address"], "additionalProperties": false})
}

pub(super) fn token() -> Value {
    json!({"type": "object", "properties": {
        "action": {"type": "string", "enum": ["status", "create", "import", "export"], "description": "status says whether there is a token; create makes one; import reads a file another machine exported; export writes this machine's token to a new file"},
        "path": {"type": "string", "description": "Absolute path of the token file to import from or export to (export refuses an existing file)"},
        "replace": {"type": "boolean", "default": false, "description": "create only: replace the token there is (every machine of the farm then needs the new one)"}
    }, "required": ["action"], "additionalProperties": false})
}

pub(super) fn submit() -> Value {
    let i = |min: u32, max: u32, d: &str| json!({"type": "integer", "minimum": min, "maximum": max, "description": d});
    json!({"type": "object", "properties": {
        "jobs": {"type": "string", "enum": ["shots", "configs", "frames", "current"], "description": "shots: one picture per shot; configs: one per valid configuration of the configurator; frames: one per frame of the animation (frames and step); current: the current view"},
        "frames": {"type": "string", "pattern": "^[0-9]+(-[0-9]+)?$", "description": "jobs frames only: A-B or A, frame numbers from 1; every frame of the animation when absent"},
        "step": i(1, 100000, "jobs frames only: render every step-th frame of the range (default 1)"),
        "folder": {"type": "string", "description": "Absolute output folder; created when missing. Each picture is written as a part file and renamed when whole."},
        "name": {"type": "string", "description": "File name template without extension; tokens {name} (the shot or configuration, else the document's title), {shot}, {config}, {frame} (4 digits). Default <title>_{name} for shots and configurations, <title>_{frame} for frames, <title> for the current view; equal names get _2, _3"},
        "width": i(1, 16384, "Picture width; the document's when absent"),
        "height": i(1, 16384, "Picture height; the document's when absent"),
        "samples": i(1, 1 << 20, "Samples per pixel; the document's when absent"),
        "format": {"type": "string", "enum": ["png", "jpeg", "exr"], "default": "png", "description": "Picture format of every job"},
        "device": {"type": "string", "enum": ["cpu", "gpu", "auto"], "description": "Device on the workers; each worker's own setting when absent"},
        "transparent": {"type": "boolean", "description": "Transparent background; the document's when absent"},
        "seed": {"type": "integer", "minimum": 0, "description": "Sampler seed; the document's when absent"},
        "skip_existing": {"type": "boolean", "default": false, "description": "Leave out jobs whose picture is already in the folder"},
        "label": {"type": "string", "maxLength": 200, "description": "Text shown for the batch; the document's title and what it renders when absent"}
    }, "required": ["jobs", "folder"], "additionalProperties": false})
}

pub(super) fn status() -> Value {
    json!({"type": "object", "properties": {
        "batch": {"type": "integer", "minimum": 1, "description": "Batch id from farm.submit; every batch of this session when absent"}
    }, "additionalProperties": false})
}

pub(super) fn cancel() -> Value {
    json!({"type": "object", "properties": {
        "batch": {"type": "integer", "minimum": 1, "description": "Batch id from farm.submit"}
    }, "required": ["batch"], "additionalProperties": false})
}
