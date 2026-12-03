//! File name templates of queued renders.
#![cfg_attr(target_arch = "wasm32", allow(dead_code))]

use std::collections::BTreeMap;
use std::time::{SystemTime, UNIX_EPOCH};

pub(crate) const DEFAULT_NAME: &str = "{project}_{camera}_{pass}";

pub(crate) const TOKENS: [&str; 13] =
    ["project", "camera", "pass", "date", "time", "frame", "job", "width", "height", "samples", "shot", "config", "variant"];

const MAX_NAME: usize = 200;

/// Checks a template: tokens known, no folder parts, not empty.
pub(crate) fn check(template: &str) -> Result<(), String> {
    if template.trim().is_empty() {
        return Err("name is empty".into());
    }
    if template.contains('/') || template.contains('\\') || template.contains("..") {
        return Err(format!("name \"{template}\" must be a file name without folders or \"..\""));
    }
    let mut rest = template;
    while let Some(open) = rest.find('{') {
        let after = &rest[open + 1..];
        let close = after.find('}').ok_or_else(|| format!("name \"{template}\" has a {{ without }}"))?;
        let token = &after[..close];
        if !TOKENS.contains(&token) {
            return Err(format!("name \"{template}\" uses unknown token {{{token}}} (known: {})", TOKENS.join(", ")));
        }
        rest = &after[close + 1..];
    }
    if rest.contains('}') {
        return Err(format!("name \"{template}\" has a }} without {{"));
    }
    Ok(())
}

/// A token value made safe for a file name.
pub(crate) fn safe(v: &str) -> String {
    let s: String = v
        .chars()
        .map(|c| if c.is_alphanumeric() || matches!(c, ' ' | '-' | '_' | '.' | '(' | ')') { c } else { '_' })
        .collect();
    let s = s.trim().trim_matches('.').to_string();
    if s.is_empty() {
        "_".into()
    } else {
        s
    }
}

/// Fills the template's tokens from `values` (already safe); a checked template has no other token.
pub(crate) fn expand(template: &str, values: &BTreeMap<&'static str, String>) -> String {
    let mut out = String::new();
    let mut rest = template;
    while let Some(open) = rest.find('{') {
        out.push_str(&rest[..open]);
        let after = &rest[open + 1..];
        match after.find('}') {
            Some(close) => {
                let token = &after[..close];
                out.push_str(values.get(token).map(String::as_str).unwrap_or(""));
                rest = &after[close + 1..];
            }
            None => {
                out.push_str(&rest[open..]);
                rest = "";
            }
        }
    }
    out.push_str(rest);
    let mut s = out.trim().to_string();
    if s.len() > MAX_NAME {
        let mut cut = MAX_NAME;
        while !s.is_char_boundary(cut) {
            cut -= 1;
        }
        s.truncate(cut);
    }
    if s.is_empty() || s.chars().all(|c| c == '.') {
        "render".into()
    } else {
        s
    }
}

/// Today's date (YYYY-MM-DD) and time (HHMMSS) in UTC.
pub(crate) fn date_time_utc() -> (String, String) {
    let secs = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);
    let days = (secs / 86_400) as i64;
    let t = secs % 86_400;
    let (y, m, d) = civil(days);
    (format!("{y:04}-{m:02}-{d:02}"), format!("{:02}{:02}{:02}", t / 3600, t / 60 % 60, t % 60))
}

fn civil(days: i64) -> (i64, u32, u32) {
    let z = days + 719_468;
    let era = z.div_euclid(146_097);
    let doe = z.rem_euclid(146_097);
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = (doy - (153 * mp + 2) / 5 + 1) as u32;
    let m = if mp < 10 { mp + 3 } else { mp - 9 } as u32;
    let y = yoe + era * 400 + i64::from(m <= 2);
    (y, m, d)
}

/// Milliseconds since the Unix epoch.
pub(crate) fn now_ms() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_millis() as u64).unwrap_or(0)
}
