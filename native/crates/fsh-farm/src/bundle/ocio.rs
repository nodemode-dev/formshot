use crate::Result;
use std::path::{Path, PathBuf};

fn unquote(s: &str) -> String {
    let s = s.trim();
    for q in ['"', '\''] {
        if let Some(inner) = s.strip_prefix(q).and_then(|r| r.strip_suffix(q)) {
            return inner.to_string();
        }
    }
    s.to_string()
}

fn top_level(text: &str, key: &str) -> Option<(String, Vec<String>)> {
    let mut lines = text.lines();
    while let Some(line) = lines.next() {
        let Some(rest) = line.strip_prefix(key).and_then(|r| r.strip_prefix(':')) else { continue };
        let block: Vec<String> = lines
            .by_ref()
            .take_while(|l| l.is_empty() || l.starts_with(' ') || l.starts_with('\t') || l.trim_start().starts_with('#'))
            .map(str::to_string)
            .collect();
        return Some((rest.trim().to_string(), block));
    }
    None
}

fn search_paths(text: &str) -> Vec<String> {
    let Some((value, block)) = top_level(text, "search_path") else { return Vec::new() };
    let items: Vec<String> = if value.is_empty() {
        block.iter().filter_map(|l| l.trim_start().strip_prefix('-')).map(unquote).collect()
    } else if let Some(inner) = value.strip_prefix('[').and_then(|v| v.strip_suffix(']')) {
        inner.split(',').map(unquote).collect()
    } else {
        unquote(&value).split(':').map(str::to_string).collect()
    };
    items.into_iter().filter(|s| !s.trim().is_empty()).collect()
}

fn environment(text: &str) -> Vec<(String, String)> {
    let Some((_, block)) = top_level(text, "environment") else { return Vec::new() };
    block
        .iter()
        .filter_map(|l| l.trim().split_once(':'))
        .map(|(k, v)| (unquote(k), unquote(v)))
        .filter(|(k, _)| !k.is_empty() && !k.starts_with('#'))
        .collect()
}

fn expand(s: &str, env: &[(String, String)]) -> Option<String> {
    let mut out = String::new();
    let mut rest = s;
    while let Some(i) = rest.find('$') {
        out.push_str(&rest[..i]);
        let after = &rest[i + 1..];
        let (name, tail) = match after.strip_prefix('{') {
            Some(inner) => {
                let e = inner.find('}')?;
                (&inner[..e], &inner[e + 1..])
            }
            None => {
                let e = after.find(|c: char| !(c.is_ascii_alphanumeric() || c == '_')).unwrap_or(after.len());
                (&after[..e], &after[e..])
            }
        };
        out.push_str(&env.iter().find(|(k, _)| k == name)?.1);
        rest = tail;
    }
    out.push_str(rest);
    Some(out)
}

/// Byte ranges of the `src` values of every `FileTransform`, quotes included.
fn file_sources(text: &str) -> Vec<(usize, usize)> {
    let mut out = Vec::new();
    let mut pos = 0;
    while let Some(i) = text[pos..].find("FileTransform") {
        let start = pos + i + "FileTransform".len();
        let limit = text[start..].find("!<").map_or(text.len(), |j| start + j);
        let scope = &text[start..limit];
        let mut from = 0;
        while let Some(k) = scope[from..].find("src:") {
            let at = from + k;
            let before = scope[..at].chars().next_back();
            if before.is_none_or(|c| c == '{' || c == ',' || c.is_whitespace()) {
                let vstart = at + 4 + scope[at + 4..].len() - scope[at + 4..].trim_start_matches([' ', '\t']).len();
                let v = &scope[vstart..];
                let vlen = match v.chars().next() {
                    Some(q @ ('"' | '\'')) => v[1..].find(q).map_or(0, |e| e + 2),
                    _ => {
                        let end = v.find([',', '}', '\n', '\r']).unwrap_or(v.len());
                        let end = v[..end].find(" #").unwrap_or(end);
                        v[..end].trim_end().len()
                    }
                };
                if vlen > 0 {
                    out.push((start + vstart, start + vstart + vlen));
                }
                break;
            }
            from = at + 4;
        }
        pos = start;
    }
    out
}

/// What carrying one config found: its text with every LUT it reaches renamed to its flat bundle name, and the
/// `src` values that could not be found.
pub(super) struct Carried {
    pub text: String,
    pub missing: Vec<String>,
}

/// Rewrites a config so that every file its `FileTransform`s name, resolved as the evaluator resolves them (absolute,
/// else each search path under the config's folder, then the folder itself), is named by the flat name `carry` gives.
pub(super) fn carry(text: &str, dir: &Path, carry: &mut dyn FnMut(&Path) -> Result<String>) -> Result<Carried> {
    let sps = search_paths(text);
    let env = environment(text);
    let mut edits: Vec<(usize, usize, String)> = Vec::new();
    let mut missing = Vec::new();
    for (a, b) in file_sources(text) {
        let raw = unquote(&text[a..b]);
        let found = expand(&raw, &env).and_then(|src| {
            let p = Path::new(&src);
            let mut c: Vec<PathBuf> = Vec::new();
            if p.is_absolute() {
                c.push(p.to_path_buf());
            } else {
                c.extend(sps.iter().filter_map(|sp| expand(sp, &env)).map(|sp| dir.join(sp.trim()).join(p)));
                c.push(dir.join(p));
            }
            c.into_iter().find(|x| std::fs::metadata(x).is_ok_and(|m| m.is_file()))
        });
        match found {
            Some(path) => edits.push((a, b, carry(&path)?)),
            None => missing.push(raw),
        }
    }
    let mut out = text.to_string();
    for (a, b, name) in edits.into_iter().rev() {
        out.replace_range(a..b, &name);
    }
    Ok(Carried { text: out, missing })
}
