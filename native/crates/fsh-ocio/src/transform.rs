use crate::error::{config_err, Result};
use crate::yaml::{Node, Value};

/// Whether a transform runs forward or inverted.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Direction {
    Forward,
    Inverse,
}

impl Direction {
    pub fn flip(self) -> Self {
        match self {
            Self::Forward => Self::Inverse,
            Self::Inverse => Self::Forward,
        }
    }

    pub fn combine(self, other: Direction) -> Self {
        if self == other {
            Self::Forward
        } else {
            Self::Inverse
        }
    }
}

/// How a power curve treats negative input.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum NegativeStyle {
    Clamp,
    Mirror,
    PassThru,
    Linear,
}

/// Interpolation asked of a LUT file.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Interpolation {
    Nearest,
    Linear,
    Tetrahedral,
    Best,
    Default,
}

/// A transform as written in the configuration, before it is compiled into operations.
#[derive(Clone, Debug, PartialEq)]
pub enum Transform {
    Matrix { matrix: [f64; 16], offset: [f64; 4], dir: Direction },
    Exponent { value: [f64; 4], style: NegativeStyle, dir: Direction },
    ExponentWithLinear { gamma: [f64; 4], offset: [f64; 4], style: NegativeStyle, dir: Direction },
    Log { base: f64, dir: Direction },
    LogAffine { p: LogParams, dir: Direction },
    LogCamera { p: LogParams, lin_break: [f64; 3], linear_slope: Option<[f64; 3]>, dir: Direction },
    Cdl { slope: [f64; 3], offset: [f64; 3], power: [f64; 3], sat: f64, clamp: bool, dir: Direction },
    Range { min_in: Option<f64>, max_in: Option<f64>, min_out: Option<f64>, max_out: Option<f64>, clamp: bool, dir: Direction },
    ExposureContrast { style: String, exposure: f64, contrast: f64, gamma: f64, pivot: f64, log_step: f64, log_mid: f64, dir: Direction },
    Allocation { log2: bool, vars: Vec<f64>, dir: Direction },
    Group { children: Vec<Transform>, dir: Direction },
    ColourSpace { src: String, dst: String, data_bypass: bool, dir: Direction },
    DisplayView { src: String, display: String, view: String, looks_bypass: bool, data_bypass: bool, dir: Direction },
    Look { src: String, dst: String, looks: String, skip_conversion: bool, dir: Direction },
    File { src: String, cccid: String, interp: Interpolation, dir: Direction },
    Builtin { style: String, dir: Direction },
    FixedFunction { style: String, params: Vec<f64>, dir: Direction },
    Unsupported { tag: String, line: usize },
}

/// Parameters shared by the log-affine and log-camera transforms, per channel.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LogParams {
    pub base: f64,
    pub log_slope: [f64; 3],
    pub log_offset: [f64; 3],
    pub lin_slope: [f64; 3],
    pub lin_offset: [f64; 3],
}

impl Transform {
    pub fn direction(&self) -> Direction {
        match self {
            Self::Matrix { dir, .. }
            | Self::Exponent { dir, .. }
            | Self::ExponentWithLinear { dir, .. }
            | Self::Log { dir, .. }
            | Self::LogAffine { dir, .. }
            | Self::LogCamera { dir, .. }
            | Self::Cdl { dir, .. }
            | Self::Range { dir, .. }
            | Self::ExposureContrast { dir, .. }
            | Self::Allocation { dir, .. }
            | Self::Group { dir, .. }
            | Self::ColourSpace { dir, .. }
            | Self::DisplayView { dir, .. }
            | Self::Look { dir, .. }
            | Self::File { dir, .. }
            | Self::Builtin { dir, .. }
            | Self::FixedFunction { dir, .. } => *dir,
            Self::Unsupported { .. } => Direction::Forward,
        }
    }

    /// Calls `f` on this transform and every transform nested in a group.
    pub fn visit(&self, f: &mut dyn FnMut(&Transform)) {
        f(self);
        if let Self::Group { children, .. } = self {
            for c in children {
                c.visit(f);
            }
        }
    }

    /// Reads a tagged transform node; a list of transforms becomes a group.
    pub fn parse(node: &Node) -> Result<Transform> {
        if let (None, Value::Seq(items)) = (&node.tag, &node.value) {
            let children = items.iter().map(Transform::parse).collect::<Result<Vec<_>>>()?;
            return Ok(Self::Group { children, dir: Direction::Forward });
        }
        let Some(tag) = node.tag.as_deref() else {
            return config_err(node.line, "a transform needs a tag such as !<MatrixTransform>");
        };
        let r = Reader { node };
        let dir = r.direction()?;
        Ok(match tag {
            "MatrixTransform" => {
                let mut matrix = [0.0; 16];
                for i in 0..4 {
                    matrix[i * 5] = 1.0;
                }
                if let Some(v) = r.floats("matrix")? {
                    if v.len() != 16 {
                        return config_err(node.line, "matrix needs 16 values");
                    }
                    matrix.copy_from_slice(&v);
                }
                let mut offset = [0.0; 4];
                if let Some(v) = r.floats("offset")? {
                    if v.len() != 4 {
                        return config_err(node.line, "offset needs 4 values");
                    }
                    offset.copy_from_slice(&v);
                }
                Self::Matrix { matrix, offset, dir }
            }
            "ExponentTransform" => {
                let value = r.vec4("value", 1.0)?;
                let style = r.negative_style(NegativeStyle::Clamp)?;
                Self::Exponent { value, style, dir }
            }
            "ExponentWithLinearTransform" => {
                let gamma = r.vec4("gamma", 1.0)?;
                let offset = r.vec4("offset", 0.0)?;
                let style = r.negative_style(NegativeStyle::Linear)?;
                Self::ExponentWithLinear { gamma, offset, style, dir }
            }
            "LogTransform" => Self::Log { base: r.float("base")?.unwrap_or(2.0), dir },
            "LogAffineTransform" => Self::LogAffine { p: r.log_params()?, dir },
            "LogCameraTransform" => {
                let Some(lin_break) = r.vec3("lin_side_break")? else {
                    return config_err(node.line, "LogCameraTransform needs lin_side_break");
                };
                Self::LogCamera { p: r.log_params()?, lin_break, linear_slope: r.vec3("linear_slope")?, dir }
            }
            "CDLTransform" => {
                let clamp = match r.string("style").as_deref() {
                    Some("asc") | Some("Fwd") | Some("ASC") | Some("v1.2") => true,
                    None | Some("noclamp") | Some("FwdNoClamp") | Some("noClamp") => false,
                    Some(s) => return config_err(node.line, format!("unknown CDL style {s:?}")),
                };
                Self::Cdl {
                    slope: r.vec3("slope")?.unwrap_or([1.0; 3]),
                    offset: r.vec3("offset")?.unwrap_or([0.0; 3]),
                    power: r.vec3("power")?.unwrap_or([1.0; 3]),
                    sat: r.float("sat")?.unwrap_or(1.0),
                    clamp,
                    dir,
                }
            }
            "RangeTransform" => {
                let clamp = match r.string("style").as_deref() {
                    None | Some("clamp") | Some("Clamp") => true,
                    Some("noClamp") | Some("noclamp") => false,
                    Some(s) => return config_err(node.line, format!("unknown range style {s:?}")),
                };
                Self::Range {
                    min_in: r.float("min_in_value")?,
                    max_in: r.float("max_in_value")?,
                    min_out: r.float("min_out_value")?,
                    max_out: r.float("max_out_value")?,
                    clamp,
                    dir,
                }
            }
            "ExposureContrastTransform" => Self::ExposureContrast {
                style: r.string("style").unwrap_or_else(|| "linear".into()),
                exposure: r.float("exposure")?.unwrap_or(0.0),
                contrast: r.float("contrast")?.unwrap_or(1.0),
                gamma: r.float("gamma")?.unwrap_or(1.0),
                pivot: r.float("pivot")?.unwrap_or(0.18),
                log_step: r.float("log_exposure_step")?.unwrap_or(0.088),
                log_mid: r.float("log_midway_gray")?.unwrap_or(0.435),
                dir,
            },
            "AllocationTransform" => {
                let log2 = match r.string("allocation").as_deref() {
                    None | Some("uniform") => false,
                    Some("lg2") => true,
                    Some(s) => return config_err(node.line, format!("unknown allocation {s:?}")),
                };
                Self::Allocation { log2, vars: r.floats("vars")?.unwrap_or_default(), dir }
            }
            "GroupTransform" => {
                let children = match node.get("children") {
                    Some(c) => match c.as_seq() {
                        Some(items) => items.iter().map(Transform::parse).collect::<Result<Vec<_>>>()?,
                        None => return config_err(c.line, "children must be a list of transforms"),
                    },
                    None => Vec::new(),
                };
                Self::Group { children, dir }
            }
            "ColorSpaceTransform" => Self::ColourSpace {
                src: r.required("src")?,
                dst: r.required("dst")?,
                data_bypass: r.boolean("data_bypass")?.unwrap_or(true),
                dir,
            },
            "DisplayViewTransform" => Self::DisplayView {
                src: r.required("src")?,
                display: r.required("display")?,
                view: r.required("view")?,
                looks_bypass: r.boolean("looks_bypass")?.unwrap_or(false),
                data_bypass: r.boolean("data_bypass")?.unwrap_or(true),
                dir,
            },
            "LookTransform" => Self::Look {
                src: r.required("src")?,
                dst: r.required("dst")?,
                looks: r.string("looks").unwrap_or_default(),
                skip_conversion: r.boolean("skip_color_space_conversion")?.unwrap_or(false),
                dir,
            },
            "FileTransform" => {
                let interp = match r.string("interpolation").as_deref() {
                    None | Some("") | Some("default") | Some("unknown") => Interpolation::Default,
                    Some("nearest") => Interpolation::Nearest,
                    Some("linear") => Interpolation::Linear,
                    Some("tetrahedral") => Interpolation::Tetrahedral,
                    Some("best") => Interpolation::Best,
                    Some("cubic") => Interpolation::Linear,
                    Some(s) => return config_err(node.line, format!("unknown interpolation {s:?}")),
                };
                Self::File { src: r.required("src")?, cccid: r.string("cccid").unwrap_or_default(), interp, dir }
            }
            "BuiltinTransform" => Self::Builtin { style: r.required("style")?, dir },
            "FixedFunctionTransform" => {
                Self::FixedFunction { style: r.required("style")?, params: r.floats("params")?.unwrap_or_default(), dir }
            }
            other => Self::Unsupported { tag: other.to_string(), line: node.line },
        })
    }
}

struct Reader<'a> {
    node: &'a Node,
}

impl Reader<'_> {
    fn string(&self, key: &str) -> Option<String> {
        self.node.get(key).and_then(|n| n.as_str()).map(str::to_string)
    }

    fn required(&self, key: &str) -> Result<String> {
        match self.string(key) {
            Some(s) if !s.is_empty() => Ok(s),
            _ => config_err(self.node.line, format!("{} needs `{key}`", self.node.tag.as_deref().unwrap_or("transform"))),
        }
    }

    fn boolean(&self, key: &str) -> Result<Option<bool>> {
        match self.node.get(key) {
            None => Ok(None),
            Some(n) if n.is_null() => Ok(None),
            Some(n) => match n.as_bool() {
                Some(b) => Ok(Some(b)),
                None => config_err(n.line, format!("`{key}` must be true or false")),
            },
        }
    }

    fn float(&self, key: &str) -> Result<Option<f64>> {
        match self.node.get(key) {
            None => Ok(None),
            Some(n) if n.is_null() => Ok(None),
            Some(n) => match n.as_f64() {
                Some(v) => Ok(Some(v)),
                None => config_err(n.line, format!("`{key}` must be a number")),
            },
        }
    }

    fn floats(&self, key: &str) -> Result<Option<Vec<f64>>> {
        let Some(n) = self.node.get(key) else { return Ok(None) };
        if n.is_null() {
            return Ok(None);
        }
        if let Some(v) = n.as_f64() {
            return Ok(Some(vec![v]));
        }
        let Some(items) = n.as_seq() else {
            return config_err(n.line, format!("`{key}` must be a number or a list of numbers"));
        };
        items
            .iter()
            .map(|i| i.as_f64().ok_or(()))
            .collect::<core::result::Result<Vec<_>, _>>()
            .map(Some)
            .or_else(|_| config_err(n.line, format!("`{key}` must hold numbers only")))
    }

    fn vec4(&self, key: &str, default: f64) -> Result<[f64; 4]> {
        match self.floats(key)? {
            None => Ok([default, default, default, 1.0]),
            Some(v) if v.len() == 1 => Ok([v[0], v[0], v[0], 1.0]),
            Some(v) if v.len() == 3 => Ok([v[0], v[1], v[2], 1.0]),
            Some(v) if v.len() == 4 => Ok([v[0], v[1], v[2], v[3]]),
            Some(_) => config_err(self.node.line, format!("`{key}` needs 1, 3 or 4 values")),
        }
    }

    fn vec3(&self, key: &str) -> Result<Option<[f64; 3]>> {
        match self.floats(key)? {
            None => Ok(None),
            Some(v) if v.len() == 1 => Ok(Some([v[0]; 3])),
            Some(v) if v.len() == 3 => Ok(Some([v[0], v[1], v[2]])),
            Some(_) => config_err(self.node.line, format!("`{key}` needs 1 or 3 values")),
        }
    }

    fn log_params(&self) -> Result<LogParams> {
        Ok(LogParams {
            base: self.float("base")?.unwrap_or(2.0),
            log_slope: self.vec3("log_side_slope")?.unwrap_or([1.0; 3]),
            log_offset: self.vec3("log_side_offset")?.unwrap_or([0.0; 3]),
            lin_slope: self.vec3("lin_side_slope")?.unwrap_or([1.0; 3]),
            lin_offset: self.vec3("lin_side_offset")?.unwrap_or([0.0; 3]),
        })
    }

    fn negative_style(&self, default: NegativeStyle) -> Result<NegativeStyle> {
        Ok(match self.string("style").as_deref() {
            None => default,
            Some("clamp") => NegativeStyle::Clamp,
            Some("mirror") => NegativeStyle::Mirror,
            Some("pass_thru") => NegativeStyle::PassThru,
            Some("linear") => NegativeStyle::Linear,
            Some(s) => return config_err(self.node.line, format!("unknown negative style {s:?}")),
        })
    }

    fn direction(&self) -> Result<Direction> {
        Ok(match self.string("direction").as_deref() {
            None | Some("forward") => Direction::Forward,
            Some("inverse") => Direction::Inverse,
            Some(s) => return config_err(self.node.line, format!("unknown direction {s:?}")),
        })
    }
}
