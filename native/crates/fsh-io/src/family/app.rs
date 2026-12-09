use crate::deflate;
use serde_json::Value;
use std::path::Path;

/// A Form app whose exports FormShot receives.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum FamilyApp {
    /// FormCAD (CAD; GLB, 3MF, STEP, STL, OBJ, PLY).
    FormCad,
    /// FormSculpt (sculpting; GoF folder with GLB, OBJ, FBX).
    FormSculpt,
    /// FormSurface (texture painting; map folders and an OBJ).
    FormSurface,
    /// FormFabric (garments; GLB, OBJ, FBX and GoF entries).
    FormFabric,
    /// FormBlocks (brick models; GLB through GoF entries).
    FormBlocks,
}

impl FamilyApp {
    /// Every app.
    pub const ALL: [FamilyApp; 5] = [FamilyApp::FormCad, FamilyApp::FormSculpt, FamilyApp::FormSurface, FamilyApp::FormFabric, FamilyApp::FormBlocks];

    /// Lower-case id as the family writes it ("formsculpt" in gof.json).
    pub fn id(self) -> &'static str {
        match self {
            FamilyApp::FormCad => "formcad",
            FamilyApp::FormSculpt => "formsculpt",
            FamilyApp::FormSurface => "formsurface",
            FamilyApp::FormFabric => "formfabric",
            FamilyApp::FormBlocks => "formblocks",
        }
    }

    /// Display name.
    pub fn name(self) -> &'static str {
        match self {
            FamilyApp::FormCad => "FormCAD",
            FamilyApp::FormSculpt => "FormSculpt",
            FamilyApp::FormSurface => "FormSurface",
            FamilyApp::FormFabric => "FormFabric",
            FamilyApp::FormBlocks => "FormBlocks",
        }
    }

    /// Parses an id or a display name, ignoring case.
    pub fn parse(s: &str) -> Option<FamilyApp> {
        let s = s.trim();
        Self::ALL.into_iter().find(|a| a.id().eq_ignore_ascii_case(s) || a.name().eq_ignore_ascii_case(s))
    }
}

/// What a model file says about the program that wrote it.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Origin {
    /// The family app, when the file names one.
    pub app: Option<FamilyApp>,
    /// The writer as the file names it (glTF generator, OBJ first comment, 3MF Application).
    pub writer: Option<String>,
    /// A title the file carries (FormCAD's glTF extras and 3MF Title).
    pub title: Option<String>,
    /// The unit the model was designed in, when the file records it apart from its own unit (FormCAD's sourceUnit).
    pub design_unit: Option<String>,
}

fn app_of_writer(writer: &str) -> Option<FamilyApp> {
    let w = writer.trim();
    let first = w.split_whitespace().next().unwrap_or("");
    FamilyApp::parse(first)
}

pub(crate) fn glb_json(bytes: &[u8]) -> Option<Value> {
    if bytes.len() < 20 || &bytes[..4] != b"glTF" {
        return None;
    }
    let len = u32::from_le_bytes(bytes[12..16].try_into().ok()?) as usize;
    if &bytes[16..20] != b"JSON" || 20 + len > bytes.len() {
        return None;
    }
    serde_json::from_slice(&bytes[20..20 + len]).ok()
}

fn gltf_origin(json: &Value) -> Origin {
    let asset = json.get("asset");
    let writer = asset.and_then(|a| a.get("generator")).and_then(Value::as_str).map(str::to_string);
    let extras = asset.and_then(|a| a.get("extras"));
    let text = |k: &str| extras.and_then(|e| e.get(k)).and_then(Value::as_str).filter(|s| !s.trim().is_empty()).map(str::to_string);
    Origin { app: writer.as_deref().and_then(app_of_writer), writer, title: text("title"), design_unit: text("sourceUnit") }
}

fn obj_origin(bytes: &[u8]) -> Origin {
    let head = String::from_utf8_lossy(&bytes[..bytes.len().min(512)]);
    let Some(first) = head.lines().next().and_then(|l| l.strip_prefix('#')) else { return Origin::default() };
    let writer = first.trim().to_string();
    match app_of_writer(&writer) {
        Some(app) => Origin { app: Some(app), writer: Some(writer), ..Origin::default() },
        None => Origin::default(),
    }
}

fn zip_member(bytes: &[u8], wanted: &str) -> Option<Vec<u8>> {
    let tail = bytes.len().saturating_sub(65_557);
    let eocd = (tail..bytes.len().saturating_sub(21)).rev().find(|&i| bytes[i..i + 4] == [0x50, 0x4b, 0x05, 0x06])?;
    let u16_at = |i: usize| -> Option<usize> { Some(u16::from_le_bytes(bytes.get(i..i + 2)?.try_into().ok()?) as usize) };
    let u32_at = |i: usize| -> Option<usize> { Some(u32::from_le_bytes(bytes.get(i..i + 4)?.try_into().ok()?) as usize) };
    let count = u16_at(eocd + 10)?;
    let mut at = u32_at(eocd + 16)?;
    for _ in 0..count {
        if bytes.get(at..at + 4)? != [0x50, 0x4b, 0x01, 0x02] {
            return None;
        }
        let method = u16_at(at + 10)?;
        let packed = u32_at(at + 20)?;
        let size = u32_at(at + 24)?;
        let (name_len, extra_len, note_len) = (u16_at(at + 28)?, u16_at(at + 30)?, u16_at(at + 32)?);
        let local = u32_at(at + 42)?;
        let name = String::from_utf8_lossy(bytes.get(at + 46..at + 46 + name_len)?).to_string();
        at += 46 + name_len + extra_len + note_len;
        if !name.trim_start_matches('/').eq_ignore_ascii_case(wanted) || size > 64 << 20 {
            continue;
        }
        let start = local + 30 + u16_at(local + 26)? + u16_at(local + 28)?;
        let data = bytes.get(start..start + packed)?;
        return match method {
            0 => Some(data.to_vec()),
            8 => deflate::inflate(data, size.max(1)).ok().map(|(out, _)| out),
            _ => None,
        };
    }
    None
}

fn xml_metadata(xml: &str, name: &str) -> Option<String> {
    let key = format!("name=\"{name}\"");
    let at = xml.find(&key)?;
    let open = at + xml[at..].find('>')? + 1;
    let close = open + xml[open..].find("</metadata>")?;
    let value = xml[open..close].replace("&amp;", "&").replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"");
    Some(value.trim().to_string()).filter(|v| !v.is_empty())
}

fn threemf_origin(bytes: &[u8]) -> Origin {
    let Some(model) = zip_member(bytes, "3D/3dmodel.model") else { return Origin::default() };
    let xml = String::from_utf8_lossy(&model[..model.len().min(1 << 20)]).to_string();
    let writer = xml_metadata(&xml, "Application");
    Origin { app: writer.as_deref().and_then(app_of_writer), title: xml_metadata(&xml, "Title"), writer, design_unit: None }
}

/// Reads who wrote a model file from its content: the glTF generator and extras, the first comment of an OBJ, the
/// Application metadata of a 3MF.
pub fn origin_of(path: &Path, bytes: &[u8]) -> Origin {
    if let Some(json) = glb_json(bytes) {
        return gltf_origin(&json);
    }
    let ext = path.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default();
    match ext.as_str() {
        "gltf" => serde_json::from_slice::<Value>(bytes).map(|j| gltf_origin(&j)).unwrap_or_default(),
        "obj" => obj_origin(bytes),
        "3mf" => threemf_origin(bytes),
        _ => Origin::default(),
    }
}
