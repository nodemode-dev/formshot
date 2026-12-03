use std::sync::Arc;

use crate::colorimetry::M3;
use crate::config::{ColourSpace, Config, NamedTransform, ReferenceKind, View, USE_DISPLAY_NAME};
use crate::error::{OcioError, Result};
use crate::lut::LutFile;
use crate::ops::{LogCurve, MonCurve, Op, Sample3d};
use crate::processor::Step;
use crate::transform::{Direction, Interpolation, LogParams, NegativeStyle, Transform};

const MAX_DEPTH: usize = 48;

enum Named<'a> {
    Space(&'a ColourSpace),
    Transform(&'a NamedTransform),
}

/// Compiles configuration transforms into processor steps.
pub(crate) struct Builder<'a> {
    cfg: &'a Config,
    pub steps: Vec<Step>,
    depth: usize,
}

impl<'a> Builder<'a> {
    pub fn new(cfg: &'a Config) -> Self {
        Self { cfg, steps: Vec::new(), depth: 0 }
    }

    fn push(&mut self, op: Op) {
        self.steps.push(Step::Op(op));
    }

    fn enter(&mut self, what: &str) -> Result<()> {
        self.depth += 1;
        if self.depth > MAX_DEPTH {
            return Err(OcioError::Cycle(what.to_string()));
        }
        Ok(())
    }

    fn named(&self, name: &str) -> Result<Named<'a>> {
        let cfg: &'a Config = self.cfg;
        if let Some(cs) = cfg.colour_space(name) {
            return Ok(Named::Space(cs));
        }
        if let Some(nt) = cfg.named_transform(name) {
            return Ok(Named::Transform(nt));
        }
        if let Some(target) = cfg.role(name) {
            if let Some(nt) = cfg.named_transform(target) {
                return Ok(Named::Transform(nt));
            }
        }
        Err(OcioError::UnknownColourSpace(name.to_string()))
    }

    pub fn space(&self, name: &str) -> Result<&'a ColourSpace> {
        match self.named(name)? {
            Named::Space(cs) => Ok(cs),
            Named::Transform(_) => Err(OcioError::Unsupported(format!("{name:?} is a named transform, not a colour space"))),
        }
    }

    fn named_transform(&mut self, nt: &NamedTransform, dir: Direction) -> Result<()> {
        match (dir, &nt.forward, &nt.inverse) {
            (Direction::Forward, Some(t), _) => self.transform(t, Direction::Forward),
            (Direction::Forward, None, Some(t)) => self.transform(t, Direction::Inverse),
            (Direction::Inverse, _, Some(t)) => self.transform(t, Direction::Forward),
            (Direction::Inverse, Some(t), None) => self.transform(t, Direction::Inverse),
            _ => Ok(()),
        }
    }

    fn space_to_ref(&mut self, cs: &ColourSpace) -> Result<()> {
        self.enter(&cs.name)?;
        match (&cs.to_reference, &cs.from_reference) {
            (Some(t), _) => self.transform(t, Direction::Forward)?,
            (None, Some(t)) => self.transform(t, Direction::Inverse)?,
            _ => {}
        }
        self.depth -= 1;
        Ok(())
    }

    fn space_from_ref(&mut self, cs: &ColourSpace) -> Result<()> {
        self.enter(&cs.name)?;
        match (&cs.from_reference, &cs.to_reference) {
            (Some(t), _) => self.transform(t, Direction::Forward)?,
            (None, Some(t)) => self.transform(t, Direction::Inverse)?,
            _ => {}
        }
        self.depth -= 1;
        Ok(())
    }

    fn default_view_transform(&self) -> Result<&'a crate::config::ViewTransform> {
        let cfg: &'a Config = self.cfg;
        if let Some(name) = &cfg.default_view_transform {
            if let Some(vt) = cfg.view_transform(name) {
                if vt.from_scene.is_some() || vt.to_scene.is_some() {
                    return Ok(vt);
                }
            }
        }
        cfg.view_transforms.iter().find(|v| v.from_scene.is_some() || v.to_scene.is_some()).ok_or_else(|| OcioError::Config {
            line: 0,
            message: "no view transform links the scene and display references".into(),
        })
    }

    fn reference_change(&mut self, from: ReferenceKind, to: ReferenceKind) -> Result<()> {
        if from == to {
            return Ok(());
        }
        let vt = self.default_view_transform()?;
        self.enter(&vt.name)?;
        let dir = if from == ReferenceKind::Scene { Direction::Forward } else { Direction::Inverse };
        match (&vt.from_scene, &vt.to_scene) {
            (Some(t), _) => self.transform(t, dir)?,
            (None, Some(t)) => self.transform(t, dir.flip())?,
            _ => {}
        }
        self.depth -= 1;
        Ok(())
    }

    /// Converts between two colour spaces (or named transforms) of the configuration.
    pub fn spaces(&mut self, src: &str, dst: &str, data_bypass: bool) -> Result<()> {
        let (s, d) = (self.named(src)?, self.named(dst)?);
        let (s, d) = match (s, d) {
            (Named::Transform(nt), _) => return self.named_transform(nt, Direction::Forward),
            (_, Named::Transform(nt)) => return self.named_transform(nt, Direction::Inverse),
            (Named::Space(s), Named::Space(d)) => (s, d),
        };
        if std::ptr::eq(s, d) || (data_bypass && (s.is_data || d.is_data)) {
            return Ok(());
        }
        self.space_to_ref(s)?;
        self.reference_change(s.reference, d.reference)?;
        self.space_from_ref(d)
    }

    fn look_tokens(expr: &str) -> Vec<(String, bool)> {
        expr.split([',', ':'])
            .map(str::trim)
            .filter(|t| !t.is_empty())
            .map(|t| match t.strip_prefix('-') {
                Some(n) => (n.trim().to_string(), true),
                None => (t.trim_start_matches('+').trim().to_string(), false),
            })
            .collect()
    }

    /// Applies a look expression starting in colour space `current`; returns the colour space the result is in.
    pub fn looks(&mut self, expr: &str, current: &str, invert: bool) -> Result<String> {
        let options: Vec<&str> = expr.split('|').collect();
        let cfg: &'a Config = self.cfg;
        let chosen = options
            .iter()
            .find(|o| Self::look_tokens(o).iter().all(|(n, _)| cfg.look(n).is_some()))
            .copied()
            .unwrap_or(options[0]);
        let mut tokens = Self::look_tokens(chosen);
        if invert {
            tokens.reverse();
            for t in &mut tokens {
                t.1 = !t.1;
            }
        }
        let mut current = current.to_string();
        for (name, inverse) in tokens {
            let look = cfg.look(&name).ok_or_else(|| OcioError::UnknownLook(name.clone()))?;
            let process = if look.process_space.is_empty() { current.clone() } else { look.process_space.clone() };
            self.spaces(&current, &process, true)?;
            self.enter(&look.name)?;
            match (inverse, &look.transform, &look.inverse_transform) {
                (false, Some(t), _) => self.transform(t, Direction::Forward)?,
                (false, None, Some(t)) => self.transform(t, Direction::Inverse)?,
                (true, _, Some(t)) => self.transform(t, Direction::Forward)?,
                (true, Some(t), None) => self.transform(t, Direction::Inverse)?,
                _ => {}
            }
            self.depth -= 1;
            current = process;
        }
        Ok(current)
    }

    /// The display and view chain: source to reference, looks, view transform, display colour space.
    pub fn display_view(
        &mut self,
        src: &str,
        display: &str,
        view: &View,
        extra_looks: &[String],
        looks_bypass: bool,
        data_bypass: bool,
    ) -> Result<()> {
        let src_cs = self.space(src)?;
        let target_name = match (&view.view_transform, &view.display_colour_space, &view.colour_space) {
            (Some(_), Some(d), _) | (None, Some(d), None) => d.clone(),
            (_, _, Some(c)) => c.clone(),
            _ => return Err(OcioError::Config { line: 0, message: format!("view {:?} has no colour space", view.name) }),
        };
        let target_name = if target_name == USE_DISPLAY_NAME { display.to_string() } else { target_name };
        let target = self.space(&target_name)?;
        if data_bypass && (src_cs.is_data || target.is_data) {
            return Ok(());
        }
        let mut expr = if looks_bypass { String::new() } else { view.looks.clone() };
        for l in extra_looks {
            if !l.trim().is_empty() {
                if !expr.is_empty() {
                    expr.push(',');
                }
                expr.push_str(l);
            }
        }
        let current = if expr.trim().is_empty() { src_cs.name.clone() } else { self.looks(&expr, &src_cs.name, false)? };
        let Some(vt_name) = &view.view_transform else {
            return self.spaces(&current, &target.name, data_bypass);
        };
        let cfg: &'a Config = self.cfg;
        let vt = cfg.view_transform(vt_name).ok_or_else(|| OcioError::UnknownViewTransform(vt_name.clone()))?;
        let cur = self.space(&current)?;
        self.space_to_ref(cur)?;
        let has_scene = vt.from_scene.is_some() || vt.to_scene.is_some();
        let has_display = vt.from_display.is_some() || vt.to_display.is_some();
        let mut kind = cur.reference;
        if kind == ReferenceKind::Scene && !has_scene && has_display {
            self.reference_change(ReferenceKind::Scene, ReferenceKind::Display)?;
            kind = ReferenceKind::Display;
        } else if kind == ReferenceKind::Display && !has_display && has_scene {
            self.reference_change(ReferenceKind::Display, ReferenceKind::Scene)?;
            kind = ReferenceKind::Scene;
        }
        self.enter(&vt.name)?;
        let (from, to) = match kind {
            ReferenceKind::Scene => (&vt.from_scene, &vt.to_scene),
            ReferenceKind::Display => (&vt.from_display, &vt.to_display),
        };
        match (from, to) {
            (Some(t), _) => self.transform(t, Direction::Forward)?,
            (None, Some(t)) => self.transform(t, Direction::Inverse)?,
            _ => {}
        }
        self.depth -= 1;
        self.reference_change(ReferenceKind::Display, target.reference)?;
        self.space_from_ref(target)
    }

    fn looks_end(&self, expr: &str, start: &str) -> String {
        let cfg: &'a Config = self.cfg;
        let option = expr
            .split('|')
            .find(|o| Self::look_tokens(o).iter().all(|(n, _)| cfg.look(n).is_some()))
            .unwrap_or_else(|| expr.split('|').next().unwrap_or(""));
        let mut end = start.to_string();
        for (name, _) in Self::look_tokens(option) {
            if let Some(l) = cfg.look(&name) {
                if !l.process_space.is_empty() {
                    end = l.process_space.clone();
                }
            }
        }
        end
    }

    /// The display and view chain run backwards: from the display colour space to `src`.
    pub fn display_view_inverse(&mut self, src: &str, display: &str, view: &View, looks_bypass: bool, data_bypass: bool) -> Result<()> {
        let src_cs = self.space(src)?;
        let target_name = match (&view.view_transform, &view.display_colour_space, &view.colour_space) {
            (Some(_), Some(d), _) | (None, Some(d), None) => d.clone(),
            (_, _, Some(c)) => c.clone(),
            _ => return Err(OcioError::Config { line: 0, message: format!("view {:?} has no colour space", view.name) }),
        };
        let target_name = if target_name == USE_DISPLAY_NAME { display.to_string() } else { target_name };
        let target = self.space(&target_name)?;
        if data_bypass && (src_cs.is_data || target.is_data) {
            return Ok(());
        }
        let expr = if looks_bypass { String::new() } else { view.looks.clone() };
        let current = if expr.trim().is_empty() { src_cs.name.clone() } else { self.looks_end(&expr, &src_cs.name) };
        match &view.view_transform {
            None => self.spaces(&target.name, &current, data_bypass)?,
            Some(vt_name) => {
                let cfg: &'a Config = self.cfg;
                let vt = cfg.view_transform(vt_name).ok_or_else(|| OcioError::UnknownViewTransform(vt_name.clone()))?;
                let cur = self.space(&current)?;
                let has_scene = vt.from_scene.is_some() || vt.to_scene.is_some();
                let has_display = vt.from_display.is_some() || vt.to_display.is_some();
                let kind = match cur.reference {
                    ReferenceKind::Scene if !has_scene && has_display => ReferenceKind::Display,
                    ReferenceKind::Display if !has_display && has_scene => ReferenceKind::Scene,
                    k => k,
                };
                self.space_to_ref(target)?;
                self.reference_change(target.reference, ReferenceKind::Display)?;
                self.enter(&vt.name)?;
                let (from, to) = match kind {
                    ReferenceKind::Scene => (&vt.from_scene, &vt.to_scene),
                    ReferenceKind::Display => (&vt.from_display, &vt.to_display),
                };
                match (from, to) {
                    (Some(t), _) => self.transform(t, Direction::Inverse)?,
                    (None, Some(t)) => self.transform(t, Direction::Forward)?,
                    _ => {}
                }
                self.depth -= 1;
                self.reference_change(kind, cur.reference)?;
                self.space_from_ref(cur)?;
            }
        }
        let end = if expr.trim().is_empty() { current } else { self.looks(&expr, &current, true)? };
        self.spaces(&end, &src_cs.name, data_bypass)
    }

    /// Compiles one transform, run in direction `outer` on top of its own direction.
    pub fn transform(&mut self, t: &Transform, outer: Direction) -> Result<()> {
        let dir = t.direction().combine(outer);
        let fwd = dir == Direction::Forward;
        match t {
            Transform::Matrix { matrix, offset, .. } => {
                let m: M3 = [
                    [matrix[0], matrix[1], matrix[2]],
                    [matrix[4], matrix[5], matrix[6]],
                    [matrix[8], matrix[9], matrix[10]],
                ];
                let o = [offset[0], offset[1], offset[2]];
                if fwd {
                    self.steps.push(Step::Affine { m, offset: o });
                } else {
                    let s = Step::inverse_affine(&m, o)
                        .ok_or_else(|| OcioError::Unsupported("inverse of a singular MatrixTransform".into()))?;
                    self.steps.push(s);
                }
            }
            Transform::Exponent { value, style, .. } => {
                let exp = [0, 1, 2].map(|c| if fwd { value[c] } else { 1.0 / value[c] } as f32);
                if exp != [1.0; 3] || *style == NegativeStyle::Clamp {
                    self.push(Op::Power { exp, style: *style });
                }
            }
            Transform::ExponentWithLinear { gamma, offset, style, .. } => {
                let p = [0, 1, 2].map(|c| MonCurve::new(gamma[c], offset[c]));
                self.push(Op::MonCurve { decode: fwd, p, mirror: *style == NegativeStyle::Mirror });
            }
            Transform::Log { base, .. } => {
                let p = LogParams { base: *base, log_slope: [1.0; 3], log_offset: [0.0; 3], lin_slope: [1.0; 3], lin_offset: [0.0; 3] };
                self.push(Op::LogAffine { encode: fwd, p: log_curves(&p, None, None) });
            }
            Transform::LogAffine { p, .. } => self.push(Op::LogAffine { encode: fwd, p: log_curves(p, None, None) }),
            Transform::LogCamera { p, lin_break, linear_slope, .. } => {
                self.push(Op::LogAffine { encode: fwd, p: log_curves(p, Some(*lin_break), *linear_slope) })
            }
            Transform::Cdl { slope, offset, power, sat, clamp, .. } => {
                self.cdl(*slope, *offset, *power, *sat, *clamp, !fwd);
            }
            Transform::Range { min_in, max_in, min_out, max_out, clamp, .. } => {
                let (a, b, c, d) = if fwd { (*min_in, *max_in, *min_out, *max_out) } else { (*min_out, *max_out, *min_in, *max_in) };
                self.range(a, b, c, d, *clamp)?;
            }
            Transform::ExposureContrast { style, exposure, contrast, gamma, pivot, log_step, log_mid, .. } => {
                self.exposure_contrast(style, *exposure, *contrast, *gamma, *pivot, *log_step, *log_mid, fwd)?;
            }
            Transform::Allocation { log2, vars, .. } => self.allocation(*log2, vars, fwd)?,
            Transform::Group { children, .. } => {
                self.enter("group")?;
                if fwd {
                    for c in children {
                        self.transform(c, Direction::Forward)?;
                    }
                } else {
                    for c in children.iter().rev() {
                        self.transform(c, Direction::Inverse)?;
                    }
                }
                self.depth -= 1;
            }
            Transform::ColourSpace { src, dst, data_bypass, .. } => {
                self.enter(src)?;
                if fwd {
                    self.spaces(src, dst, *data_bypass)?;
                } else {
                    self.spaces(dst, src, *data_bypass)?;
                }
                self.depth -= 1;
            }
            Transform::DisplayView { src, display, view, looks_bypass, data_bypass, .. } => {
                let v = self.cfg.find_view(display, view)?;
                self.enter(display)?;
                if fwd {
                    self.display_view(src, display, &v, &[], *looks_bypass, *data_bypass)?;
                } else {
                    self.display_view_inverse(src, display, &v, *looks_bypass, *data_bypass)?;
                }
                self.depth -= 1;
            }
            Transform::Look { src, dst, looks, skip_conversion, .. } => {
                self.enter(src)?;
                let (from, to) = if fwd { (src, dst) } else { (dst, src) };
                let end = self.looks(looks, from, !fwd)?;
                if !skip_conversion {
                    self.spaces(&end, to, true)?;
                }
                self.depth -= 1;
            }
            Transform::File { src, cccid, interp, .. } => self.file(src, cccid, *interp, fwd)?,
            Transform::Builtin { style, .. } => crate::builtin::compile(style, dir, &mut self.steps)?,
            Transform::FixedFunction { style, params, .. } => crate::builtin::fixed_function(style, params, dir, &mut self.steps)?,
            Transform::Unsupported { tag, line } => {
                return Err(OcioError::Unsupported(format!("{tag} (line {line}) is not implemented by this evaluator")))
            }
        }
        Ok(())
    }

    fn cdl(&mut self, slope: [f64; 3], offset: [f64; 3], power: [f64; 3], sat: f64, clamp: bool, inverse: bool) {
        let f = |v: [f64; 3]| v.map(|x| x as f32);
        let luma = [0.2126, 0.7152, 0.0722];
        self.push(Op::Cdl { slope: f(slope), offset: f(offset), power: f(power), sat: sat as f32, luma, clamp, inverse });
    }

    fn range(&mut self, min_in: Option<f64>, max_in: Option<f64>, min_out: Option<f64>, max_out: Option<f64>, clamp: bool) -> Result<()> {
        if min_in.is_some() != min_out.is_some() || max_in.is_some() != max_out.is_some() {
            return Err(OcioError::Unsupported("a RangeTransform must set both the in and out value of a bound".into()));
        }
        let (scale, offset) = match (min_in, max_in, min_out, max_out) {
            (Some(a), Some(b), Some(c), Some(d)) => {
                let s = if b != a { (d - c) / (b - a) } else { 0.0 };
                (s, c - a * s)
            }
            (Some(a), None, Some(c), None) => (1.0, c - a),
            (None, Some(b), None, Some(d)) => (1.0, d - b),
            _ => (1.0, 0.0),
        };
        let lo = if clamp { min_out.map(|v| v as f32).unwrap_or(f32::NEG_INFINITY) } else { f32::NEG_INFINITY };
        let hi = if clamp { max_out.map(|v| v as f32).unwrap_or(f32::INFINITY) } else { f32::INFINITY };
        if lo == f32::NEG_INFINITY && hi == f32::INFINITY {
            self.steps.push(Step::Affine { m: diag(scale), offset: [offset; 3] });
        } else {
            self.push(Op::Range { scale: scale as f32, offset: offset as f32, lo, hi });
        }
        Ok(())
    }

    #[allow(clippy::too_many_arguments)]
    fn exposure_contrast(&mut self, style: &str, exposure: f64, contrast: f64, gamma: f64, pivot: f64, log_step: f64, log_mid: f64, fwd: bool) -> Result<()> {
        let k = (contrast * gamma) as f32;
        match style {
            "linear" | "linearRev" => {
                let gain = 2f64.powf(exposure) as f32;
                let pivot = pivot.max(1e-6) as f32;
                let linear_fwd = fwd == (style == "linear");
                self.push(Op::Func(
                    "exposure_contrast_linear",
                    Arc::new(move |p: [f32; 3]| {
                        p.map(|x| {
                            if linear_fwd {
                                let v = (x * gain / pivot).max(0.0);
                                v.powf(k) * pivot
                            } else {
                                let v = (x / pivot).max(0.0);
                                v.powf(1.0 / k) * pivot / gain
                            }
                        })
                    }),
                ));
            }
            "log" | "logRev" => {
                let shift = (exposure * log_step) as f32;
                let lp = ((pivot.max(1e-6) / 0.18).log2() * log_step + log_mid) as f32;
                let log_fwd = fwd == (style == "log");
                self.push(Op::Func(
                    "exposure_contrast_log",
                    Arc::new(move |p: [f32; 3]| {
                        p.map(|x| if log_fwd { (x + shift - lp) * k + lp } else { (x - lp) / k + lp - shift })
                    }),
                ));
            }
            other => return Err(OcioError::Unsupported(format!("ExposureContrastTransform style {other:?} (linear and log are supported)"))),
        }
        Ok(())
    }

    fn allocation(&mut self, log2: bool, vars: &[f64], fwd: bool) -> Result<()> {
        let (min, max) = match vars {
            [] => (if log2 { -10.0 } else { 0.0 }, if log2 { 6.0 } else { 1.0 }),
            [a, b, ..] => (*a, *b),
            _ => return Err(OcioError::Unsupported("an AllocationTransform needs two or three vars".into())),
        };
        let offset = if log2 { vars.get(2).copied().unwrap_or(0.0) } else { 0.0 };
        let span = max - min;
        if span == 0.0 {
            return Err(OcioError::Unsupported("an AllocationTransform with an empty range".into()));
        }
        let scale = 1.0 / span;
        if !log2 {
            if fwd {
                self.steps.push(Step::Affine { m: diag(scale), offset: [-min * scale; 3] });
            } else {
                self.steps.push(Step::Affine { m: diag(span), offset: [min; 3] });
            }
            return Ok(());
        }
        let p = LogParams { base: 2.0, log_slope: [1.0; 3], log_offset: [0.0; 3], lin_slope: [1.0; 3], lin_offset: [offset; 3] };
        if fwd {
            self.push(Op::LogAffine { encode: true, p: log_curves(&p, None, None) });
            self.steps.push(Step::Affine { m: diag(scale), offset: [-min * scale; 3] });
        } else {
            self.steps.push(Step::Affine { m: diag(span), offset: [min; 3] });
            self.push(Op::LogAffine { encode: false, p: log_curves(&p, None, None) });
        }
        Ok(())
    }

    fn file(&mut self, src: &str, cccid: &str, interp: Interpolation, fwd: bool) -> Result<()> {
        let lut = self.cfg.lut(src)?;
        match &*lut {
            LutFile::Lut1d(l) => {
                self.push(Op::Lut1d { lut: Arc::new(l.clone()), inverse: !fwd, nearest: false });
            }
            LutFile::Lut3d { shaper, lut } => {
                if !fwd {
                    self.push(Op::Lut3d { lut: Arc::new(lut.inverted()), sample: Sample3d::Tetrahedral });
                    if let Some(s) = shaper {
                        self.push(Op::Lut1d { lut: Arc::new(s.clone()), inverse: true, nearest: false });
                    }
                    return Ok(());
                }
                if let Some(s) = shaper {
                    self.push(Op::Lut1d { lut: Arc::new(s.clone()), inverse: false, nearest: false });
                }
                let sample = match interp {
                    Interpolation::Tetrahedral | Interpolation::Best => Sample3d::Tetrahedral,
                    Interpolation::Nearest => Sample3d::Nearest,
                    _ => Sample3d::Trilinear,
                };
                self.push(Op::Lut3d { lut: Arc::new(lut.clone()), sample });
            }
            LutFile::Matrix(m) => {
                let m3: M3 = [[m[0][0], m[0][1], m[0][2]], [m[1][0], m[1][1], m[1][2]], [m[2][0], m[2][1], m[2][2]]];
                let o = [m[0][3], m[1][3], m[2][3]];
                if fwd {
                    self.steps.push(Step::Affine { m: m3, offset: o });
                } else {
                    let s = Step::inverse_affine(&m3, o).ok_or_else(|| OcioError::Unsupported(format!("{src:?} is a singular matrix")))?;
                    self.steps.push(s);
                }
            }
            LutFile::Cdl(entries) => {
                let e = if cccid.is_empty() {
                    entries.first()
                } else {
                    entries.iter().find(|e| e.id == cccid).or_else(|| cccid.parse::<usize>().ok().and_then(|i| entries.get(i)))
                };
                let e = e.ok_or_else(|| OcioError::File { path: src.to_string(), message: format!("no colour correction {cccid:?}") })?;
                self.cdl(e.slope, e.offset, e.power, e.sat, false, !fwd);
            }
        }
        Ok(())
    }
}

fn diag(s: f64) -> M3 {
    [[s, 0.0, 0.0], [0.0, s, 0.0], [0.0, 0.0, s]]
}

fn log_curves(p: &LogParams, lin_break: Option<[f64; 3]>, linear_slope: Option<[f64; 3]>) -> [LogCurve; 3] {
    [0, 1, 2].map(|c| {
        let ln_base = p.base.ln();
        let enc = |x: f64| p.log_slope[c] * ((p.lin_slope[c] * x + p.lin_offset[c]).max(f64::MIN_POSITIVE)).ln() / ln_base + p.log_offset[c];
        let camera = lin_break.map(|lb| {
            let lb = lb[c];
            let slope = match linear_slope {
                Some(s) => s[c],
                None => p.log_slope[c] * p.lin_slope[c] / ((p.lin_slope[c] * lb + p.lin_offset[c]) * ln_base),
            };
            let log_break = enc(lb);
            let offset = log_break - slope * lb;
            (lb as f32, slope as f32, offset as f32, log_break as f32)
        });
        LogCurve {
            inv_ln_base: (1.0 / ln_base) as f32,
            ln_base: ln_base as f32,
            log_slope: p.log_slope[c] as f32,
            log_offset: p.log_offset[c] as f32,
            lin_slope: p.lin_slope[c] as f32,
            lin_offset: p.lin_offset[c] as f32,
            camera,
        }
    })
}
