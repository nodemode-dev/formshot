use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use crate::build::Builder;
use crate::error::{config_err, OcioError, Result};
use crate::lut::LutFile;
use crate::processor::Processor;
use crate::transform::Transform;
use crate::yaml::{self, Node};

/// Which reference space a colour space is defined against.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ReferenceKind {
    Scene,
    Display,
}

/// A colour space of the configuration.
#[derive(Clone, Debug)]
pub struct ColourSpace {
    pub name: String,
    pub aliases: Vec<String>,
    pub family: String,
    pub encoding: String,
    pub categories: Vec<String>,
    pub description: String,
    pub is_data: bool,
    pub reference: ReferenceKind,
    pub to_reference: Option<Transform>,
    pub from_reference: Option<Transform>,
}

/// A named transform (v2): a transform usable by name in place of a colour space.
#[derive(Clone, Debug)]
pub struct NamedTransform {
    pub name: String,
    pub aliases: Vec<String>,
    pub family: String,
    pub forward: Option<Transform>,
    pub inverse: Option<Transform>,
}

/// A view: either a colour space (v1 style) or a view transform onto a display colour space.
#[derive(Clone, Debug)]
pub struct View {
    pub name: String,
    pub colour_space: Option<String>,
    pub view_transform: Option<String>,
    pub display_colour_space: Option<String>,
    pub looks: String,
    pub rule: String,
    pub description: String,
}

#[derive(Clone, Debug)]
pub(crate) enum ViewEntry {
    Own(View),
    Shared(String),
}

#[derive(Clone, Debug)]
pub(crate) struct Display {
    pub name: String,
    pub views: Vec<ViewEntry>,
}

/// A view transform: from the scene reference (or the display reference) to the display reference.
#[derive(Clone, Debug)]
pub struct ViewTransform {
    pub name: String,
    pub family: String,
    pub description: String,
    pub from_scene: Option<Transform>,
    pub to_scene: Option<Transform>,
    pub from_display: Option<Transform>,
    pub to_display: Option<Transform>,
}

/// A look: a creative transform applied in its process space.
#[derive(Clone, Debug)]
pub struct Look {
    pub name: String,
    pub process_space: String,
    pub description: String,
    pub transform: Option<Transform>,
    pub inverse_transform: Option<Transform>,
}

/// A file rule, used to guess a file's colour space from its path.
#[derive(Clone, Debug)]
pub struct FileRule {
    pub name: String,
    pub colour_space: String,
    pub pattern: Option<String>,
    pub extension: Option<String>,
    pub regex: Option<String>,
}

/// A viewing rule: views naming it suit the listed colour spaces and encodings.
#[derive(Clone, Debug)]
pub struct ViewingRule {
    pub name: String,
    pub colour_spaces: Vec<String>,
    pub encodings: Vec<String>,
}

/// An OpenColorIO configuration, read from YAML, with the LUT files it uses.
#[derive(Clone, Debug)]
pub struct Config {
    pub(crate) version: (u32, u32),
    pub(crate) name: String,
    pub(crate) description: String,
    pub(crate) dir: PathBuf,
    pub(crate) search_paths: Vec<String>,
    pub(crate) environment: Vec<(String, String)>,
    pub(crate) roles: Vec<(String, String)>,
    pub(crate) spaces: Vec<ColourSpace>,
    pub(crate) named_transforms: Vec<NamedTransform>,
    pub(crate) displays_list: Vec<Display>,
    pub(crate) shared_views: Vec<View>,
    pub(crate) view_transforms: Vec<ViewTransform>,
    pub(crate) default_view_transform: Option<String>,
    pub(crate) looks_list: Vec<Look>,
    pub(crate) active_displays: Vec<String>,
    pub(crate) active_views: Vec<String>,
    pub(crate) inactive_spaces: Vec<String>,
    pub(crate) file_rules: Vec<FileRule>,
    pub(crate) viewing_rules: Vec<ViewingRule>,
    pub(crate) luma: [f64; 3],
    pub(crate) files: HashMap<String, core::result::Result<Arc<LutFile>, String>>,
}

pub(crate) const USE_DISPLAY_NAME: &str = "<USE_DISPLAY_NAME>";

fn eq_name(a: &str, b: &str) -> bool {
    a.eq_ignore_ascii_case(b)
}

impl Config {
    /// Reads `config.ocio` and every LUT file its transforms name, resolved through its search paths.
    pub fn from_file(path: &Path) -> Result<Config> {
        let text = std::fs::read_to_string(path)
            .map_err(|e| OcioError::File { path: path.display().to_string(), message: e.to_string() })?;
        let dir = path.parent().map(Path::to_path_buf).unwrap_or_default();
        let mut config = Config::from_text(&text, &dir)?;
        for src in config.file_sources() {
            for candidate in config.candidates(&src) {
                if config.files.contains_key(&candidate) {
                    break;
                }
                if let Ok(bytes) = std::fs::read(&candidate) {
                    config.add_file_resolved(candidate, &bytes);
                    break;
                }
            }
        }
        Ok(config)
    }

    /// Reads a configuration from its text. `dir` is the folder the configuration lives in; LUT files
    /// are not read here (give them with `add_file`), so this works without a filesystem.
    pub fn from_text(yaml: &str, dir: &Path) -> Result<Config> {
        let root = yaml::parse(yaml)?;
        if root.as_map().is_none() {
            return config_err(root.line, "the configuration must be a mapping");
        }
        let mut c = Config {
            version: (1, 0),
            name: String::new(),
            description: String::new(),
            dir: dir.to_path_buf(),
            search_paths: Vec::new(),
            environment: Vec::new(),
            roles: Vec::new(),
            spaces: Vec::new(),
            named_transforms: Vec::new(),
            displays_list: Vec::new(),
            shared_views: Vec::new(),
            view_transforms: Vec::new(),
            default_view_transform: None,
            looks_list: Vec::new(),
            active_displays: Vec::new(),
            active_views: Vec::new(),
            inactive_spaces: Vec::new(),
            file_rules: Vec::new(),
            viewing_rules: Vec::new(),
            luma: [0.2126, 0.7152, 0.0722],
            files: HashMap::new(),
        };
        c.read(&root)?;
        Ok(c)
    }

    /// Gives the bytes of a file the configuration refers to, by its path relative to the configuration's folder.
    pub fn add_file(&mut self, relative_path: &str, bytes: &[u8]) {
        let key = normalise(&self.dir.join(relative_path));
        self.add_file_resolved(key, bytes);
    }

    /// Gives the bytes of a file by one of the paths `file_candidates` lists.
    pub fn add_file_at(&mut self, path: &str, bytes: &[u8]) {
        self.add_file_resolved(normalise(Path::new(path)), bytes);
    }

    fn add_file_resolved(&mut self, key: String, bytes: &[u8]) {
        let parsed = LutFile::parse(&key, bytes).map(Arc::new);
        self.files.insert(key, parsed);
    }

    /// The context variables (`$NAME` in file paths and search paths) and their current values.
    pub fn environment(&self) -> Vec<(String, String)> {
        self.environment.clone()
    }

    /// Sets a context variable. Files under a newly reachable path are not read: give them with `add_file`.
    pub fn set_environment(&mut self, name: &str, value: &str) {
        match self.environment.iter_mut().find(|(k, _)| k == name) {
            Some(slot) => slot.1 = value.to_string(),
            None => self.environment.push((name.to_string(), value.to_string())),
        }
    }

    /// The search paths as written, before context variables are expanded.
    pub fn search_paths(&self) -> Vec<String> {
        self.search_paths.clone()
    }

    /// Every path its file transforms may read (the configuration's folder joined with each search path), in
    /// search order; a caller without a filesystem fetches the ones that exist and gives them to `add_file_at`.
    pub fn file_candidates(&self) -> Vec<String> {
        let mut out = Vec::new();
        for src in self.file_sources() {
            for c in self.candidates(&src) {
                if !out.contains(&c) {
                    out.push(c);
                }
            }
        }
        out
    }

    /// The configuration's name.
    pub fn name(&self) -> &str {
        &self.name
    }

    /// The configuration's description.
    pub fn description(&self) -> &str {
        &self.description
    }

    /// The `ocio_profile_version` as (major, minor).
    pub fn version(&self) -> (u32, u32) {
        self.version
    }

    fn read(&mut self, root: &Node) -> Result<()> {
        if let Some(v) = root.get("ocio_profile_version") {
            let s = v.as_str().unwrap_or("1").trim().to_string();
            let mut it = s.split('.');
            let major = it.next().and_then(|m| m.parse().ok());
            let minor = it.next().and_then(|m| m.parse().ok()).unwrap_or(0);
            match major {
                Some(m @ 1..=2) => self.version = (m, minor),
                _ => return config_err(v.line, format!("unsupported ocio_profile_version {s:?}")),
            }
        }
        self.name = text(root, "name");
        self.description = text(root, "description");
        if let Some(sp) = root.get("search_path") {
            self.search_paths = match sp.as_seq() {
                Some(items) if !sp.is_null() => items.iter().filter_map(|i| i.as_str()).map(str::to_string).collect(),
                _ => sp.as_str().unwrap_or("").split(':').map(str::to_string).collect(),
            };
            self.search_paths.retain(|s| !s.trim().is_empty());
        }
        if let Some(env) = root.get("environment").and_then(|e| e.as_map()) {
            self.environment = env.iter().map(|(k, v)| (k.clone(), v.as_str().unwrap_or("").to_string())).collect();
        }
        if let Some(roles) = root.get("roles") {
            let Some(m) = roles.as_map() else { return config_err(roles.line, "roles must be a mapping") };
            self.roles = m.iter().map(|(k, v)| (k.clone(), v.as_str().unwrap_or("").to_string())).collect();
        }
        if let Some(l) = root.get("luma").and_then(|l| l.as_seq()) {
            if l.len() == 3 {
                for (i, n) in l.iter().enumerate() {
                    self.luma[i] = n.as_f64().unwrap_or(self.luma[i]);
                }
            }
        }
        for (key, kind) in [("colorspaces", ReferenceKind::Scene), ("display_colorspaces", ReferenceKind::Display)] {
            let Some(list) = root.get(key) else { continue };
            let Some(items) = list.as_seq() else { return config_err(list.line, format!("{key} must be a list")) };
            for item in items {
                let cs = read_colour_space(item, kind)?;
                if self.space_index(&cs.name).is_some() {
                    return config_err(item.line, format!("colour space {:?} is defined twice", cs.name));
                }
                self.spaces.push(cs);
            }
        }
        if let Some(list) = root.get("named_transforms").and_then(|l| l.as_seq()) {
            for item in list {
                let m = item.as_map();
                if m.is_none() {
                    return config_err(item.line, "a named transform must be a mapping");
                }
                self.named_transforms.push(NamedTransform {
                    name: required(item, "name")?,
                    aliases: strings(item, "aliases"),
                    family: text(item, "family"),
                    forward: opt_transform(item, "transform")?,
                    inverse: opt_transform(item, "inverse_transform")?,
                });
            }
        }
        if let Some(list) = root.get("shared_views").and_then(|l| l.as_seq()) {
            for item in list {
                self.shared_views.push(read_view(item)?);
            }
        }
        if let Some(displays) = root.get("displays") {
            let Some(m) = displays.as_map() else { return config_err(displays.line, "displays must be a mapping") };
            for (name, views) in m {
                let mut entries = Vec::new();
                for v in views.as_seq().unwrap_or(&[]) {
                    match v.tag.as_deref() {
                        Some("Views") => {
                            for s in v.as_seq().unwrap_or(&[]) {
                                entries.push(ViewEntry::Shared(s.as_str().unwrap_or("").to_string()));
                            }
                        }
                        _ => entries.push(ViewEntry::Own(read_view(v)?)),
                    }
                }
                self.displays_list.push(Display { name: name.clone(), views: entries });
            }
        }
        if let Some(list) = root.get("view_transforms").and_then(|l| l.as_seq()) {
            for item in list {
                self.view_transforms.push(ViewTransform {
                    name: required(item, "name")?,
                    family: text(item, "family"),
                    description: text(item, "description"),
                    from_scene: opt_transform(item, "from_scene_reference")?
                        .or(opt_transform(item, "from_reference")?),
                    to_scene: opt_transform(item, "to_scene_reference")?.or(opt_transform(item, "to_reference")?),
                    from_display: opt_transform(item, "from_display_reference")?,
                    to_display: opt_transform(item, "to_display_reference")?,
                });
            }
        }
        let dvt = text(root, "default_view_transform");
        self.default_view_transform = (!dvt.is_empty()).then_some(dvt);
        if let Some(list) = root.get("looks").and_then(|l| l.as_seq()) {
            for item in list {
                self.looks_list.push(Look {
                    name: required(item, "name")?,
                    process_space: text(item, "process_space"),
                    description: text(item, "description"),
                    transform: opt_transform(item, "transform")?,
                    inverse_transform: opt_transform(item, "inverse_transform")?,
                });
            }
        }
        self.active_displays = name_list(root, "active_displays");
        self.active_views = name_list(root, "active_views");
        self.inactive_spaces = name_list(root, "inactive_colorspaces");
        if let Some(list) = root.get("viewing_rules").and_then(|l| l.as_seq()) {
            for item in list {
                self.viewing_rules.push(ViewingRule {
                    name: required(item, "name")?,
                    colour_spaces: strings(item, "colorspaces"),
                    encodings: strings(item, "encodings"),
                });
            }
        }
        if let Some(list) = root.get("file_rules").and_then(|l| l.as_seq()) {
            for item in list {
                let opt = |k: &str| item.get(k).and_then(|n| n.as_str()).filter(|s| !s.is_empty()).map(str::to_string);
                self.file_rules.push(FileRule {
                    name: required(item, "name")?,
                    colour_space: text(item, "colorspace"),
                    pattern: opt("pattern"),
                    extension: opt("extension"),
                    regex: opt("regex"),
                });
            }
        }
        Ok(())
    }

    pub(crate) fn space_index(&self, name: &str) -> Option<usize> {
        let name = name.trim();
        self.spaces
            .iter()
            .position(|c| eq_name(&c.name, name))
            .or_else(|| self.spaces.iter().position(|c| c.aliases.iter().any(|a| eq_name(a, name))))
    }

    pub(crate) fn role(&self, name: &str) -> Option<&str> {
        self.roles.iter().find(|(r, _)| eq_name(r, name)).map(|(_, v)| v.as_str())
    }

    /// Looks up a colour space by name, alias or role.
    pub fn colour_space(&self, name: &str) -> Option<&ColourSpace> {
        if let Some(i) = self.space_index(name) {
            return Some(&self.spaces[i]);
        }
        let target = self.role(name)?;
        self.space_index(target).map(|i| &self.spaces[i])
    }

    pub(crate) fn named_transform(&self, name: &str) -> Option<&NamedTransform> {
        let name = name.trim();
        self.named_transforms
            .iter()
            .find(|n| eq_name(&n.name, name))
            .or_else(|| self.named_transforms.iter().find(|n| n.aliases.iter().any(|a| eq_name(a, name))))
    }

    /// The names of the active colour spaces, scene-referred and display-referred, in file order.
    pub fn colour_spaces(&self) -> Vec<String> {
        self.spaces
            .iter()
            .filter(|c| !self.inactive_spaces.iter().any(|i| eq_name(i, &c.name)))
            .map(|c| c.name.clone())
            .collect()
    }

    /// Every colour space name, the inactive ones included.
    pub fn all_colour_spaces(&self) -> Vec<String> {
        self.spaces.iter().map(|c| c.name.clone()).collect()
    }

    /// The role names and the colour space each points at.
    pub fn roles(&self) -> Vec<(String, String)> {
        self.roles.clone()
    }

    /// The active displays: in `active_displays` order when that list is set, else in file order.
    pub fn displays(&self) -> Vec<String> {
        if self.active_displays.is_empty() {
            return self.displays_list.iter().map(|d| d.name.clone()).collect();
        }
        self.active_displays
            .iter()
            .filter_map(|a| self.displays_list.iter().find(|d| eq_name(&d.name, a)))
            .map(|d| d.name.clone())
            .collect()
    }

    pub(crate) fn display(&self, name: &str) -> Option<&Display> {
        self.displays_list.iter().find(|d| eq_name(&d.name, name.trim()))
    }

    pub(crate) fn display_views(&self, display: &Display) -> Vec<View> {
        let own = display.views.iter().filter_map(|e| match e {
            ViewEntry::Own(v) => Some(v.clone()),
            ViewEntry::Shared(_) => None,
        });
        let shared = display.views.iter().filter_map(|e| match e {
            ViewEntry::Shared(n) => self.shared_views.iter().find(|v| eq_name(&v.name, n)).cloned(),
            ViewEntry::Own(_) => None,
        });
        own.chain(shared).collect()
    }

    /// The active views of a display: in `active_views` order when that list is set, else in file order.
    pub fn views(&self, display: &str) -> Vec<String> {
        let Some(d) = self.display(display) else { return Vec::new() };
        let all = self.display_views(d);
        if self.active_views.is_empty() {
            return all.into_iter().map(|v| v.name).collect();
        }
        self.active_views
            .iter()
            .filter_map(|a| all.iter().find(|v| eq_name(&v.name, a)))
            .map(|v| v.name.clone())
            .collect()
    }

    /// The active views of a display that suit a colour space: views without a viewing rule, and views whose
    /// rule names the colour space (or an alias or role of it) or its encoding.
    pub fn views_for_space(&self, display: &str, colour_space: &str) -> Vec<String> {
        let Some(d) = self.display(display) else { return Vec::new() };
        let all = self.display_views(d);
        let cs = self.colour_space(colour_space);
        let suits = |name: &str| {
            let Some(v) = all.iter().find(|v| eq_name(&v.name, name)) else { return false };
            if v.rule.is_empty() {
                return true;
            }
            let Some(rule) = self.viewing_rules.iter().find(|r| eq_name(&r.name, &v.rule)) else { return false };
            let Some(cs) = cs else { return false };
            let named = rule.colour_spaces.iter().any(|n| self.colour_space(n).is_some_and(|c| std::ptr::eq(c, cs)));
            let encoded = !cs.encoding.is_empty() && rule.encodings.iter().any(|e| eq_name(e, &cs.encoding));
            named || encoded
        };
        self.views(display).into_iter().filter(|v| suits(v)).collect()
    }

    /// Every view a display lists, active or not, in file order.
    pub fn all_views(&self, display: &str) -> Vec<String> {
        self.display(display).map(|d| self.display_views(d).into_iter().map(|v| v.name).collect()).unwrap_or_default()
    }

    /// The looks, in file order.
    pub fn looks(&self) -> Vec<String> {
        self.looks_list.iter().map(|l| l.name.clone()).collect()
    }

    pub(crate) fn look(&self, name: &str) -> Option<&Look> {
        self.looks_list.iter().find(|l| eq_name(&l.name, name.trim()))
    }

    /// The view transforms, in file order.
    pub fn view_transforms(&self) -> Vec<String> {
        self.view_transforms.iter().map(|v| v.name.clone()).collect()
    }

    pub(crate) fn view_transform(&self, name: &str) -> Option<&ViewTransform> {
        self.view_transforms.iter().find(|v| eq_name(&v.name, name.trim()))
    }

    /// The named transforms, in file order.
    pub fn named_transforms(&self) -> Vec<String> {
        self.named_transforms.iter().map(|n| n.name.clone()).collect()
    }

    /// The first active display.
    pub fn default_display(&self) -> Option<String> {
        self.displays().into_iter().next()
    }

    /// The first active view of a display.
    pub fn default_view(&self, display: &str) -> Option<String> {
        self.views(display).into_iter().next()
    }

    pub(crate) fn find_view(&self, display: &str, view: &str) -> Result<View> {
        let d = self.display(display).ok_or_else(|| OcioError::UnknownDisplay(display.to_string()))?;
        self.display_views(d)
            .into_iter()
            .find(|v| eq_name(&v.name, view.trim()))
            .ok_or_else(|| OcioError::UnknownView { display: display.to_string(), view: view.to_string() })
    }

    /// The colour space the file rules give for a file path (glob patterns and extensions; regex rules are skipped).
    pub fn colour_space_for_path(&self, path: &str) -> Option<String> {
        let file = path.rsplit(['/', '\\']).next().unwrap_or(path);
        for rule in &self.file_rules {
            if eq_name(&rule.name, "Default") {
                return Some(rule.colour_space.clone());
            }
            if eq_name(&rule.name, "ColorSpaceNamePathSearch") {
                let lower = path.to_ascii_lowercase();
                let hit = self
                    .spaces
                    .iter()
                    .filter(|c| lower.contains(&c.name.to_ascii_lowercase()))
                    .max_by_key(|c| c.name.len());
                if let Some(c) = hit {
                    return Some(c.name.clone());
                }
                continue;
            }
            if rule.regex.is_some() {
                continue;
            }
            let (stem, ext) = match file.rfind('.') {
                Some(i) => (&file[..i], &file[i + 1..]),
                None => (file, ""),
            };
            let pat_ok = rule.pattern.as_deref().is_none_or(|p| glob(p, stem) || glob(p, file));
            let ext_ok = rule.extension.as_deref().is_none_or(|e| glob(&e.to_ascii_lowercase(), &ext.to_ascii_lowercase()));
            if pat_ok && ext_ok {
                return Some(rule.colour_space.clone());
            }
        }
        None
    }

    pub(crate) fn expand(&self, s: &str) -> Result<String> {
        let mut out = String::new();
        let mut rest = s;
        while let Some(i) = rest.find('$') {
            out.push_str(&rest[..i]);
            let after = &rest[i + 1..];
            let (name, tail) = if let Some(inner) = after.strip_prefix('{') {
                match inner.find('}') {
                    Some(e) => (&inner[..e], &inner[e + 1..]),
                    None => return Err(OcioError::Unsupported(format!("unterminated variable in {s:?}"))),
                }
            } else {
                let e = after.find(|c: char| !(c.is_ascii_alphanumeric() || c == '_')).unwrap_or(after.len());
                (&after[..e], &after[e..])
            };
            match self.environment.iter().find(|(k, _)| k == name) {
                Some((_, v)) => out.push_str(v),
                None => {
                    return Err(OcioError::Unsupported(format!(
                        "context variable ${name} in {s:?} has no value in the configuration's environment"
                    )))
                }
            }
            rest = tail;
        }
        out.push_str(rest);
        Ok(out)
    }

    pub(crate) fn candidates(&self, src: &str) -> Vec<String> {
        let Ok(src) = self.expand(src) else { return Vec::new() };
        let p = Path::new(&src);
        if p.is_absolute() {
            return vec![normalise(p)];
        }
        let mut out = Vec::new();
        for sp in &self.search_paths {
            let Ok(sp) = self.expand(sp) else { continue };
            let base = self.dir.join(sp.trim());
            out.push(normalise(&base.join(&src)));
        }
        out.push(normalise(&self.dir.join(&src)));
        out.dedup();
        out
    }

    pub(crate) fn file_sources(&self) -> Vec<String> {
        let mut out = Vec::new();
        let mut visit = |t: &Option<Transform>| {
            if let Some(t) = t {
                t.visit(&mut |x| {
                    if let Transform::File { src, .. } = x {
                        if !out.contains(src) {
                            out.push(src.clone());
                        }
                    }
                });
            }
        };
        for c in &self.spaces {
            visit(&c.to_reference);
            visit(&c.from_reference);
        }
        for n in &self.named_transforms {
            visit(&n.forward);
            visit(&n.inverse);
        }
        for v in &self.view_transforms {
            visit(&v.from_scene);
            visit(&v.to_scene);
            visit(&v.from_display);
            visit(&v.to_display);
        }
        for l in &self.looks_list {
            visit(&l.transform);
            visit(&l.inverse_transform);
        }
        out
    }

    /// The processor from colour space `src` through `looks` (after the view's own looks) and the view onto the display.
    pub fn processor(&self, src: &str, display: &str, view: &str, looks: &[String]) -> Result<Processor> {
        let v = self.find_view(display, view)?;
        let mut b = Builder::new(self);
        b.display_view(src, display, &v, looks, false, true)?;
        Ok(Processor::from_steps(b.steps))
    }

    /// The processor from one colour space (or named transform) to another.
    pub fn processor_spaces(&self, src: &str, dst: &str) -> Result<Processor> {
        let mut b = Builder::new(self);
        b.spaces(src, dst, true)?;
        Ok(Processor::from_steps(b.steps))
    }

    /// The processor for any transform, resolved against this configuration.
    pub fn processor_for(&self, transform: &Transform) -> Result<Processor> {
        let mut b = Builder::new(self);
        b.transform(transform, crate::transform::Direction::Forward)?;
        Ok(Processor::from_steps(b.steps))
    }

    /// The configuration's ACEScg space: by name or alias, else the scene_linear role or any colour space
    /// whose conversion to the ACES interchange (or CIE XYZ D65) matches AP1 primaries.
    pub fn scene_linear_ap1(&self) -> Option<String> {
        for name in ["ACEScg", "ACES - ACEScg", "lin_ap1", "acescg", "Linear AP1", "lin_ap1_scene"] {
            if let Some(i) = self.space_index(name) {
                if !self.spaces[i].is_data && self.is_ap1(&self.spaces[i].name) != Some(false) {
                    return Some(self.spaces[i].name.clone());
                }
            }
        }
        let mut candidates: Vec<String> = Vec::new();
        if let Some(r) = self.role("scene_linear") {
            if let Some(cs) = self.colour_space(r) {
                candidates.push(cs.name.clone());
            }
        }
        for cs in &self.spaces {
            if cs.reference == ReferenceKind::Scene && !cs.is_data && !candidates.contains(&cs.name) {
                candidates.push(cs.name.clone());
            }
        }
        candidates.into_iter().find(|c| self.is_ap1(c) == Some(true))
    }

    fn is_ap1(&self, name: &str) -> Option<bool> {
        use crate::colorimetry as cm;
        let known = |r: &&str| self.colour_space(r).is_some();
        let (target, expect) = match self.role("aces_interchange").filter(known) {
            Some(r) => (r.to_string(), cm::rgb_to_rgb(&cm::AP1, &cm::AP0, &cm::BRADFORD)),
            None => {
                let r = self.role("cie_xyz_d65_interchange").filter(known)?;
                let m = cm::mul(&cm::adaptation(cm::WHITE_ACES, cm::WHITE_D65, &cm::BRADFORD), &cm::rgb_to_xyz(&cm::AP1));
                (r.to_string(), m)
            }
        };
        let p = self.processor_spaces(name, &target).ok()?;
        let probe = |v: [f32; 3]| p.apply_one(v);
        let zero = probe([0.0; 3]);
        for (c, unit) in [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]].into_iter().enumerate() {
            let half = probe(unit.map(|v| v * 0.5));
            let out = probe(unit);
            for r in 0..3 {
                let col = (out[r] - zero[r]) as f64;
                if (col - expect[r][c]).abs() > 2e-3 || ((half[r] - zero[r]) as f64 * 2.0 - col).abs() > 1e-4 {
                    return Some(false);
                }
            }
        }
        Some(true)
    }

    pub(crate) fn lut(&self, src: &str) -> Result<Arc<LutFile>> {
        let cands = self.candidates(src);
        if cands.is_empty() {
            self.expand(src)?;
        }
        for c in &cands {
            match self.files.get(c) {
                Some(Ok(l)) => return Ok(l.clone()),
                Some(Err(e)) => return Err(OcioError::File { path: c.clone(), message: e.clone() }),
                None => {}
            }
        }
        Err(OcioError::File { path: src.to_string(), message: format!("not loaded; looked for {}", cands.join(", ")) })
    }
}

fn glob(pattern: &str, s: &str) -> bool {
    let p: Vec<char> = pattern.chars().collect();
    let t: Vec<char> = s.chars().collect();
    fn go(p: &[char], t: &[char]) -> bool {
        match p.first() {
            None => t.is_empty(),
            Some('*') => (0..=t.len()).any(|i| go(&p[1..], &t[i..])),
            Some('?') => !t.is_empty() && go(&p[1..], &t[1..]),
            Some(c) => t.first() == Some(c) && go(&p[1..], &t[1..]),
        }
    }
    go(&p, &t)
}

pub(crate) fn normalise(p: &Path) -> String {
    let mut parts: Vec<String> = Vec::new();
    let s = p.to_string_lossy().replace('\\', "/");
    let absolute = s.starts_with('/');
    for part in s.split('/') {
        match part {
            "" | "." => {}
            ".." if parts.last().is_some_and(|l| l != "..") => {
                parts.pop();
            }
            other => parts.push(other.to_string()),
        }
    }
    let joined = parts.join("/");
    if absolute {
        format!("/{joined}")
    } else {
        joined
    }
}

fn text(n: &Node, key: &str) -> String {
    n.get(key).and_then(|v| v.as_str()).unwrap_or("").to_string()
}

fn required(n: &Node, key: &str) -> Result<String> {
    match n.get(key).and_then(|v| v.as_str()) {
        Some(s) if !s.trim().is_empty() => Ok(s.trim().to_string()),
        _ => config_err(n.line, format!("`{key}` is required")),
    }
}

fn strings(n: &Node, key: &str) -> Vec<String> {
    match n.get(key) {
        Some(v) => match v.as_seq() {
            Some(items) if !v.is_null() => {
                items.iter().filter_map(|i| i.as_str()).map(str::to_string).filter(|s| !s.is_empty()).collect()
            }
            _ => v.as_str().map(|s| s.split(',').map(|x| x.trim().to_string()).filter(|x| !x.is_empty()).collect()).unwrap_or_default(),
        },
        None => Vec::new(),
    }
}

fn name_list(n: &Node, key: &str) -> Vec<String> {
    strings(n, key)
}

fn opt_transform(n: &Node, key: &str) -> Result<Option<Transform>> {
    match n.get(key) {
        Some(t) if !t.is_null() => Ok(Some(Transform::parse(t)?)),
        _ => Ok(None),
    }
}

fn read_colour_space(item: &Node, default_kind: ReferenceKind) -> Result<ColourSpace> {
    if item.as_map().is_none() {
        return config_err(item.line, "a colour space must be a mapping");
    }
    let mut kind = default_kind;
    if let Some(r) = item.get("reference_space").and_then(|r| r.as_str()) {
        if r.eq_ignore_ascii_case("display") {
            kind = ReferenceKind::Display;
        }
    }
    let (to, from) = match kind {
        ReferenceKind::Scene => (
            opt_transform(item, "to_scene_reference")?.or(opt_transform(item, "to_reference")?),
            opt_transform(item, "from_scene_reference")?.or(opt_transform(item, "from_reference")?),
        ),
        ReferenceKind::Display => (
            opt_transform(item, "to_display_reference")?.or(opt_transform(item, "to_reference")?),
            opt_transform(item, "from_display_reference")?.or(opt_transform(item, "from_reference")?),
        ),
    };
    Ok(ColourSpace {
        name: required(item, "name")?,
        aliases: strings(item, "aliases"),
        family: text(item, "family"),
        encoding: text(item, "encoding"),
        categories: strings(item, "categories"),
        description: text(item, "description"),
        is_data: item.get("isdata").and_then(|b| b.as_bool()).unwrap_or(false),
        reference: kind,
        to_reference: to,
        from_reference: from,
    })
}

fn read_view(item: &Node) -> Result<View> {
    let opt = |k: &str| item.get(k).and_then(|n| n.as_str()).map(str::trim).filter(|s| !s.is_empty()).map(str::to_string);
    let view = View {
        name: required(item, "name")?,
        colour_space: opt("colorspace"),
        view_transform: opt("view_transform"),
        display_colour_space: opt("display_colorspace"),
        looks: opt("looks").or(opt("look")).unwrap_or_default(),
        rule: opt("rule").unwrap_or_default(),
        description: opt("description").unwrap_or_default(),
    };
    if view.colour_space.is_none() && view.display_colour_space.is_none() {
        return config_err(item.line, format!("view {:?} needs a colorspace or a display_colorspace", view.name));
    }
    Ok(view)
}
