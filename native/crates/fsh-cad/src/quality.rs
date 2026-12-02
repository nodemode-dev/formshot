use serde_json::{json, Value};

/// Smallest chord deviation sent to the worker, in millimetres.
pub const MIN_LINEAR_MM: f64 = 1.0e-4;

/// How finely CAD surfaces become triangles.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum Quality {
    /// Quick look: coarse curves.
    Draft,
    /// The default.
    #[default]
    Medium,
    /// Close-ups.
    High,
    /// Hero shots of curved parts.
    Ultra,
    /// `chord`: largest distance between a triangle and the surface, as a fraction of the model's
    /// bounding-box diagonal; `angle`: largest angle between neighbouring triangle normals, in degrees.
    Custom { chord: f64, angle: f64 },
}

impl Quality {
    /// The named presets.
    pub const PRESETS: [Quality; 4] = [Quality::Draft, Quality::Medium, Quality::High, Quality::Ultra];

    /// Chord as a fraction of the diagonal and angle in degrees.
    pub fn chord_angle(self) -> (f64, f64) {
        match self {
            Quality::Draft => (2.0e-3, 30.0),
            Quality::Medium => (5.0e-4, 20.0),
            Quality::High => (1.5e-4, 12.0),
            Quality::Ultra => (5.0e-5, 6.0),
            Quality::Custom { chord, angle } => (chord, angle),
        }
    }

    /// Worker deflections for a model whose bounding-box diagonal is `diagonal_mm`: linear in mm, angular in radians.
    pub fn deflection(self, diagonal_mm: f64) -> (f64, f64) {
        let (chord, angle) = self.chord_angle();
        let d = if diagonal_mm.is_finite() && diagonal_mm > 0.0 { diagonal_mm } else { 1.0 };
        ((chord * d).max(MIN_LINEAR_MM), angle.to_radians())
    }

    /// Preset name, or "custom".
    pub fn name(self) -> &'static str {
        match self {
            Quality::Draft => "draft",
            Quality::Medium => "medium",
            Quality::High => "high",
            Quality::Ultra => "ultra",
            Quality::Custom { .. } => "custom",
        }
    }

    /// `"draft"` .. `"ultra"`, or `{chord, angle}` for a custom setting.
    pub fn to_json(self) -> Value {
        match self {
            Quality::Custom { chord, angle } => json!({"chord": chord, "angle": angle}),
            q => json!(q.name()),
        }
    }

    /// Compact text kept in node metadata: the preset name, or `chord,angle`.
    pub fn to_text(self) -> String {
        match self {
            Quality::Custom { chord, angle } => format!("{chord},{angle}"),
            q => q.name().to_string(),
        }
    }

    /// Reads [`Quality::to_text`] back.
    pub fn from_text(s: &str) -> Option<Quality> {
        if let Some((c, a)) = s.split_once(',') {
            return Quality::custom(c.trim().parse().ok()?, a.trim().parse().ok()?).ok();
        }
        Quality::PRESETS.into_iter().find(|q| q.name() == s.trim().to_ascii_lowercase())
    }

    /// A checked custom quality: chord in (0, 0.1], angle in [1, 90] degrees.
    pub fn custom(chord: f64, angle: f64) -> Result<Quality, String> {
        if !(chord.is_finite() && chord > 0.0 && chord <= 0.1) {
            return Err(format!("chord {chord} must be above 0 and at most 0.1 (a fraction of the model's diagonal)"));
        }
        if !(angle.is_finite() && (1.0..=90.0).contains(&angle)) {
            return Err(format!("angle {angle} must be 1 to 90 degrees"));
        }
        Ok(Quality::Custom { chord, angle })
    }

    /// Parses `"draft"`, `"medium"`, `"high"`, `"ultra"` or `{chord, angle}`; null means the default.
    pub fn from_json(v: &Value) -> Result<Quality, String> {
        match v {
            Value::Null => Ok(Quality::default()),
            Value::String(s) => Quality::PRESETS
                .into_iter()
                .find(|q| q.name() == s.trim().to_ascii_lowercase())
                .ok_or_else(|| format!("cad_quality {s:?} is not draft, medium, high, ultra or {{chord, angle}}")),
            Value::Object(o) => {
                let num = |k: &str| o.get(k).and_then(Value::as_f64).ok_or_else(|| format!("cad_quality needs a number {k}"));
                Quality::custom(num("chord")?, num("angle")?)
            }
            other => Err(format!("cad_quality {other} is not draft, medium, high, ultra or {{chord, angle}}")),
        }
    }
}
