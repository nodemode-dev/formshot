//! A material template as data: ordered rules, each a field, a case-insensitive glob and the material it puts on the
//! parts it matches; first match wins. Reading, checking and writing the template file format.

use fsh_scene::Material;
use serde_json::{json, Map, Value};
use std::collections::BTreeMap;

/// `format` of a template file.
pub(crate) const FORMAT: &str = "formshot-material-template";
/// `version` of a template file.
pub(crate) const VERSION: u64 = 1;
/// Longest template name, in characters.
pub(crate) const MAX_NAME: usize = 64;
const MAX_DESCRIPTION: usize = 500;
const MAX_RULES: usize = 1000;
const MAX_PATTERN: usize = 256;
const MAX_KEY: usize = 128;
/// The fields a rule matches on.
pub(crate) const FIELDS: [&str; 3] = ["material", "part", "metadata"];

/// What a rule looks at on a part.
#[derive(Clone, Debug, PartialEq)]
pub(crate) enum Field {
    /// The name of the material the part came in with.
    Material,
    /// The part's name.
    Part,
    /// The value of one metadata key.
    Metadata(String),
}

/// The material a rule puts on its parts.
#[derive(Clone, Debug, PartialEq)]
pub(crate) enum Target {
    /// A library preset by id.
    Preset(String),
    /// A material stored in the template.
    Inline(Box<Material>),
}

/// One rule.
#[derive(Clone, Debug, PartialEq)]
pub(crate) struct Rule {
    pub field: Field,
    pub pattern: String,
    pub target: Target,
}

/// A template: identity, words and rules.
#[derive(Clone, Debug, PartialEq)]
pub(crate) struct Template {
    pub id: String,
    pub name: String,
    pub description: String,
    pub rules: Vec<Rule>,
}

/// What a rule can be matched against on one part.
pub(crate) struct Facts<'a> {
    pub name: &'a str,
    pub material: &'a str,
    pub metadata: &'a BTreeMap<String, String>,
}

#[derive(Clone, Copy, PartialEq)]
enum Token {
    Lit(char),
    One,
    Many,
}

fn tokens(pattern: &str) -> Vec<Token> {
    let mut out = Vec::new();
    let mut chars = pattern.chars();
    while let Some(c) = chars.next() {
        out.push(match c {
            '*' => Token::Many,
            '?' => Token::One,
            '\\' => Token::Lit(chars.next().unwrap_or('\\')),
            c => Token::Lit(c),
        });
    }
    out
}

fn same(a: char, b: char) -> bool {
    a == b || a.to_lowercase().eq(b.to_lowercase())
}

/// Case-insensitive glob: `*` any run of characters, `?` one character, `\` makes the next character literal.
pub(crate) fn glob(pattern: &str, text: &str) -> bool {
    let p = tokens(pattern);
    let t: Vec<char> = text.chars().collect();
    let (mut i, mut j) = (0usize, 0usize);
    let mut back: Option<(usize, usize)> = None;
    while j < t.len() {
        match p.get(i) {
            Some(Token::Many) => {
                back = Some((i, j));
                i += 1;
            }
            Some(Token::One) => {
                i += 1;
                j += 1;
            }
            Some(Token::Lit(c)) if same(*c, t[j]) => {
                i += 1;
                j += 1;
            }
            _ => match back {
                Some((bi, bj)) => {
                    i = bi + 1;
                    j = bj + 1;
                    back = Some((bi, bj + 1));
                }
                None => return false,
            },
        }
    }
    p[i..].iter().all(|t| *t == Token::Many)
}

/// A pattern matching exactly `text` (its `*`, `?` and `\` made literal).
pub(crate) fn literal(text: &str) -> String {
    let mut s = String::with_capacity(text.len());
    for c in text.chars() {
        if matches!(c, '*' | '?' | '\\') {
            s.push('\\');
        }
        s.push(c);
    }
    s
}

impl Rule {
    /// True when the rule matches a part.
    pub(crate) fn matches(&self, f: &Facts) -> bool {
        match &self.field {
            Field::Material => glob(&self.pattern, f.material),
            Field::Part => glob(&self.pattern, f.name),
            Field::Metadata(k) => f.metadata.get(k).is_some_and(|v| glob(&self.pattern, v)),
        }
    }

    /// A rule from its JSON form; `at` names it in errors.
    pub(crate) fn from_json(v: &Value, at: &str) -> Result<Rule, String> {
        let o = v.as_object().ok_or_else(|| format!("{at} is not an object"))?;
        for k in o.keys() {
            if !["field", "key", "pattern", "preset", "material"].contains(&k.as_str()) {
                return Err(format!("{at} has an unknown field \"{k}\""));
            }
        }
        let text = |k: &str| o.get(k).and_then(Value::as_str);
        let field = match text("field").unwrap_or("material") {
            "material" => Field::Material,
            "part" => Field::Part,
            "metadata" => {
                let key = text("key").map(str::trim).filter(|k| !k.is_empty()).ok_or_else(|| format!("{at}: a metadata rule needs key"))?;
                if key.chars().count() > MAX_KEY {
                    return Err(format!("{at}: key is longer than {MAX_KEY} characters"));
                }
                Field::Metadata(key.to_string())
            }
            other => return Err(format!("{at}: field \"{other}\" is not one of {}", FIELDS.join(", "))),
        };
        if o.contains_key("key") && !matches!(field, Field::Metadata(_)) {
            return Err(format!("{at}: key is only for metadata rules"));
        }
        let pattern = text("pattern").ok_or_else(|| format!("{at} needs pattern (a glob such as abs*black)"))?;
        if pattern.is_empty() {
            return Err(format!("{at}: pattern is empty"));
        }
        if pattern.chars().count() > MAX_PATTERN {
            return Err(format!("{at}: pattern is longer than {MAX_PATTERN} characters"));
        }
        if pattern.chars().any(char::is_control) {
            return Err(format!("{at}: pattern holds a control character"));
        }
        let target = match (o.get("preset"), o.get("material")) {
            (Some(Value::String(id)), None) if !id.trim().is_empty() => Target::Preset(id.trim().to_string()),
            (Some(_), None) => return Err(format!("{at}: preset must be a preset id such as plastic/abs-black-gloss")),
            (None, Some(m)) => Target::Inline(Box::new(inline_material(m).map_err(|e| format!("{at}: material {e}"))?)),
            (Some(_), Some(_)) => return Err(format!("{at} gives both preset and material; give one")),
            (None, None) => return Err(format!("{at} needs preset (a library preset id) or material (a document material)")),
        };
        Ok(Rule { field, pattern: pattern.to_string(), target })
    }

    /// The rule's JSON form, as the file stores it.
    pub(crate) fn json(&self) -> Value {
        let mut o = Map::new();
        match &self.field {
            Field::Material => o.insert("field".into(), json!("material")),
            Field::Part => o.insert("field".into(), json!("part")),
            Field::Metadata(k) => {
                o.insert("field".into(), json!("metadata"));
                o.insert("key".into(), json!(k))
            }
        };
        o.insert("pattern".into(), json!(self.pattern));
        match &self.target {
            Target::Preset(id) => o.insert("preset".into(), json!(id)),
            Target::Inline(m) => o.insert("material".into(), serde_json::to_value(m).unwrap_or(Value::Null)),
        };
        Value::Object(o)
    }
}

/// A material stored in a template: a document material without texture references (they belong to one document).
pub(crate) fn portable(mut m: Material) -> Material {
    m.map_textures(|_| None);
    m.labels.clear();
    m
}

fn inline_material(v: &Value) -> Result<Material, String> {
    if !v.is_object() {
        return Err("is not an object".into());
    }
    let m: Material = serde_json::from_value(v.clone()).map_err(|e| format!("is not a material: {e}"))?;
    m.validate().map_err(|e| format!("is not valid: {e}"))?;
    if !m.texture_keys().is_empty() || !m.labels.is_empty() {
        return Err("uses textures or labels, which a template cannot carry".into());
    }
    m.validate_refs(&BTreeMap::new()).map_err(|e| format!("is not valid: {e}"))?;
    Ok(m)
}

/// The rules of a `rules` value; every problem is reported, not only the first.
pub(crate) fn rules_from(v: Option<&Value>) -> Result<Vec<Rule>, String> {
    let list = match v {
        Some(Value::Array(a)) => a,
        Some(_) => return Err("rules must be a list".into()),
        None => return Err("needs rules (a list)".into()),
    };
    if list.len() > MAX_RULES {
        return Err(format!("a template holds at most {MAX_RULES} rules"));
    }
    let mut rules = Vec::with_capacity(list.len());
    let mut errors = Vec::new();
    for (i, r) in list.iter().enumerate() {
        match Rule::from_json(r, &format!("rule {}", i + 1)) {
            Ok(r) => rules.push(r),
            Err(e) => errors.push(e),
        }
    }
    if errors.is_empty() {
        Ok(rules)
    } else {
        Err(errors.join("; "))
    }
}

/// Checks a name and a description.
pub(crate) fn check_words(name: &str, description: &str) -> Result<(), String> {
    if name.trim().is_empty() {
        return Err("name is empty".into());
    }
    if name.chars().count() > MAX_NAME {
        return Err(format!("name is longer than {MAX_NAME} characters"));
    }
    if description.chars().count() > MAX_DESCRIPTION {
        return Err(format!("description is longer than {MAX_DESCRIPTION} characters"));
    }
    Ok(())
}

impl Template {
    /// A template from a file's JSON; `id` is the id its place gives it.
    pub(crate) fn from_json(v: &Value, id: &str) -> Result<Template, String> {
        if v.get("format").and_then(Value::as_str) != Some(FORMAT) {
            return Err(format!("not a {FORMAT}"));
        }
        if v.get("version").and_then(Value::as_u64) != Some(VERSION) {
            return Err(format!("not version {VERSION} of the template format"));
        }
        let name = v.get("name").and_then(Value::as_str).unwrap_or("").trim().to_string();
        let description = v.get("description").and_then(Value::as_str).unwrap_or("").to_string();
        check_words(&name, &description)?;
        let rules = rules_from(v.get("rules"))?;
        Ok(Template { id: id.to_string(), name, description, rules })
    }

    /// The file's JSON.
    pub(crate) fn json(&self) -> Value {
        json!({
            "format": FORMAT,
            "version": VERSION,
            "id": self.id,
            "name": self.name,
            "description": self.description,
            "rules": self.rules.iter().map(Rule::json).collect::<Vec<_>>(),
        })
    }

    /// The preset ids the rules use, each once, in rule order.
    pub(crate) fn presets(&self) -> Vec<&str> {
        let mut out: Vec<&str> = Vec::new();
        for r in &self.rules {
            if let Target::Preset(id) = &r.target {
                if !out.contains(&id.as_str()) {
                    out.push(id);
                }
            }
        }
        out
    }

    /// The first rule matching a part.
    pub(crate) fn first_match(&self, f: &Facts) -> Option<usize> {
        self.rules.iter().position(|r| r.matches(f))
    }
}
